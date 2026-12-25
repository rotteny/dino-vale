class_name RecipeMachine
extends Machine
## Máquina de receita escolhida (panela e pilão): o material fica na entrada, o jogador escolhe o
## que fazer e o lote pronto sai na saída. Na hora de começar, o custo sai primeiro da entrada e o
## que faltar vem da mochila de quem pediu (o atalho de antes: cozinhar com o que se carrega).
##
## O que fica na entrada estraga como na mochila, 1 unidade por vez (SpoilRules), para a
## máquina não virar geladeira.

## Unidades que cabem na entrada, somando todos os itens.
@export var input_capacity: int = 40

## Entrada {id: quantidade}; só o host altera (vira um dicionário novo a cada mudança, para a rede).
var input: Dictionary = {}
## Segundos até cada pilha perder 1 unidade, {id: segundos} (só no host).
var input_left: Dictionary = {}
## Id do item pronto esperando o jogador e quantas unidades.
var batch: String = ""
var batch_amount: int = 0


func _ready() -> void:
	super()
	# Quem herda pode ter o próprio _physics_process: o estrago anda por um sinal à parte.
	if multiplayer.is_server():
		get_tree().physics_frame.connect(_tick_spoil_frame)


func _tick_spoil_frame() -> void:
	if not is_queued_for_deletion() and can_process():
		tick_spoil(get_physics_process_delta_time())


## Todas as receitas que dá para escolher.
func get_recipes() -> Array[RecipeData]:
	return []


## O nome pelo qual a receita é pedida pela rede.
func key_of(recipe: RecipeData) -> String:
	return recipe.resource_path.get_file().get_basename()


func find_recipe(key: String) -> RecipeData:
	if key.is_empty():
		return null
	for recipe in get_recipes():
		if key_of(recipe) == key:
			return recipe
	return null


## O que um lote gasta.
func get_cost(recipe: RecipeData) -> Dictionary[ItemData, int]:
	return recipe.ingredients


## Quantos lotes cabem de uma vez.
func get_max_lots() -> int:
	return 1


## Ocupada: preparando ou com lote pronto esperando.
func is_busy() -> bool:
	return false


func has_ready_batch() -> bool:
	return not batch.is_empty() and batch_amount > 0


func get_input_total() -> int:
	var total := 0
	for id: String in input:
		total += int(input[id])
	return total


## Quantos lotes (até o máximo) a entrada, a mochila e o cantil cobrem.
func lots_for(recipe: RecipeData, player: Player) -> int:
	if recipe == null or player == null or player.needs.canteen_sips < recipe.water_sips:
		return 0
	var count := get_max_lots()
	var cost := get_cost(recipe)
	for item: ItemData in cost:
		var have := int(input.get(String(item.id), 0)) + player.inventory.get_amount(item)
		count = mini(count, have / maxi(cost[item], 1))
	return maxi(count, 0)


func can_store(item: ItemData) -> bool:
	for recipe in get_recipes():
		if get_cost(recipe).has(item):
			return true
	return false


func get_input_stacks() -> Array:
	return stacks_of(input)


func get_output_stacks() -> Array:
	var item := Catalog.find_item(StringName(batch))
	return [[item, batch_amount]] if item != null and batch_amount > 0 else []


func apply_move(player: Player, item: ItemData, amount: int, into: bool) -> String:
	var id := String(item.id)
	if into:
		return _put_input(player, item, amount)
	if input.has(id):
		var count := mini(amount, int(input[id]))
		var accepted := player.inventory.add_item(item, count, float(input_left.get(id, -1.0)))
		if accepted > 0:
			_take_input(id, accepted)
	elif id == batch and batch_amount > 0:
		batch_amount -= player.inventory.add_item(item, mini(amount, batch_amount))
		if batch_amount <= 0:
			batch = ""
			batch_amount = 0
		_refresh()
	return ""


## Escolha do jogador: fazer `lots` lotes da receita.
@rpc("any_peer", "call_local", "reliable")
func request_start(key: String, lots: int) -> void:
	var player := _get_user()
	if player == null:
		return
	if lots < 1 or lots > MAX_REQUEST_AMOUNT or key.length() > MAX_ID_LENGTH:
		print("[maquina] pedido descartado: fora da faixa (lotes %d)" % lots)
		return
	_answer(player, start(player, find_recipe(key), lots))


## Só no host: gasta o custo e começa. Devolve "" ou o motivo da recusa. Público para os testes.
func start(player: Player, recipe: RecipeData, lots: int = 1) -> String:
	if recipe == null:
		print("[maquina] pedido descartado: receita desconhecida")
		return ""
	if is_busy() or has_ready_batch():
		return "NOTICE_MACHINE_BUSY"
	var count := mini(lots, lots_for(recipe, player))
	if count <= 0:
		return "NOTICE_MISSING_ITEMS"
	var cost := get_cost(recipe)
	var from_bag: Dictionary[ItemData, int] = {}
	for item: ItemData in cost:
		var missing := cost[item] * count - int(input.get(String(item.id), 0))
		if missing > 0:
			from_bag[item] = missing
	if not from_bag.is_empty() and not player.inventory.spend(from_bag):
		return "NOTICE_MISSING_ITEMS"
	for item: ItemData in cost:
		var from_input := cost[item] * count - int(from_bag.get(item, 0))
		if from_input > 0:
			_take_input(String(item.id), from_input)
	for sip in recipe.water_sips:
		player.needs.spend_sip()
	_begin(recipe, count)
	_refresh()
	return ""


## Só no host: a comida da entrada estraga e o podre fica ali para o jogador tirar (sem lugar,
## some). Público para os testes.
func tick_spoil(delta: float) -> void:
	var new_input := input.duplicate()
	var rotted := SpoilRules.tick_counts(new_input, input_left, delta)
	if rotted.is_empty():
		return
	input = new_input
	for item: ItemData in rotted:
		var into := item.spoils_into
		if into == null:
			continue
		var count := mini(rotted[item], input_capacity - get_input_total())
		var with_rotten := input.duplicate()
		SpoilRules.put_count(with_rotten, input_left, String(into.id), count, SpoilRules.full_left(into))
		input = with_rotten
	changed.emit()


## O que cai no chão se a máquina quebrar: a entrada e o lote pronto (o que já está preparando se
## perde, como antes).
func get_drop_contents() -> Dictionary:
	var drops := input.duplicate()
	if has_ready_batch():
		drops[batch] = int(drops.get(batch, 0)) + batch_amount
	return drops


## As pilhas de get_drop_contents, com o tempo de estrago de cada.
func get_drop_stacks() -> Array:
	var stacks: Array = []
	for id: String in input:
		stacks.append({"id": id, "n": input[id], "left": input_left.get(id, -1.0)})
	if has_ready_batch():
		stacks.append({"id": batch, "n": batch_amount, "left": -1.0})
	return stacks


## Preenche a entrada no save.
func get_input_save() -> Dictionary:
	return {"input": input, "input_left": input_left}


## Save é dado não confiável: só ingredientes, dentro da capacidade. Save antigo não tem entrada.
func load_input_save(data: Dictionary) -> void:
	var result := {}
	var total := 0
	var saved: Variant = data.get("input")
	if saved is Dictionary:
		for item in Catalog.get_items():
			var amount: Variant = (saved as Dictionary).get(String(item.id))
			# O ingrediente e o que ele vira quando estraga.
			if not (amount is int or amount is float) or not (can_store(item) or _is_spoiled_input(item)):
				continue
			var count := clampi(int(amount), 0, input_capacity - total)
			if count > 0:
				result[String(item.id)] = count
				total += count
	input = result
	input_left = SpoilRules.read_lefts(input, data.get("input_left"), data.get("input_old"))


func _is_spoiled_input(item: ItemData) -> bool:
	for recipe in get_recipes():
		for ingredient: ItemData in get_cost(recipe):
			if ingredient.is_perishable() and ingredient.spoils_into == item:
				return true
			# Save antigo: a fruta virava comida estragada e ela pode ter ficado na entrada.
			if ingredient.is_fruit and item.id == &"food_rotten":
				return true
	return false


## A máquina começa `lots` lotes (o custo já foi pago).
func _begin(_recipe: RecipeData, _lots: int) -> void:
	pass


func _refresh() -> void:
	changed.emit()


func _put_input(player: Player, item: ItemData, amount: int) -> String:
	if not can_store(item):
		return ""
	var have := player.inventory.get_amount(item)
	if have < 1:
		return "NOTICE_MISSING_ITEMS"
	var count := mini(mini(amount, have), input_capacity - get_input_total())
	if count <= 0:
		return "NOTICE_MACHINE_FULL"
	var portions := player.inventory.take_portions(item, count)
	if portions.is_empty():
		return "NOTICE_MISSING_ITEMS"
	var new_input := input.duplicate()
	for portion: Array in portions:
		SpoilRules.put_count(new_input, input_left, String(item.id), portion[0], portion[1])
	input = new_input
	return ""


func _take_input(id: String, amount: int) -> void:
	var new_input := input.duplicate()
	SpoilRules.take_count(new_input, input_left, id, amount)
	input = new_input
