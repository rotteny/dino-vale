class_name RecipeMachine
extends Machine
## Máquina de receita escolhida (panela e pilão): o material fica na entrada, o jogador escolhe o
## que fazer e o lote pronto sai na saída. Na hora de começar, o custo sai primeiro da entrada e o
## que faltar vem da mochila de quem pediu (o atalho de antes: cozinhar com o que se carrega).
##
## O que fica na entrada estraga como na mochila (grupo `spoilers`, veja SpoilRules), para a
## máquina não virar geladeira.

## Unidades que cabem na entrada, somando todos os itens.
@export var input_capacity: int = 40

## Entrada {id: quantidade}; só o host altera (vira um dicionário novo a cada mudança, para a rede).
var input: Dictionary = {}
## Quantas de cada são velhas (só no host).
var input_old: Dictionary = {}
## Id do item pronto esperando o jogador e quantas unidades.
var batch: String = ""
var batch_amount: int = 0


func _ready() -> void:
	super()
	add_to_group(SpoilClock.GROUP)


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
		var old_part := mini(SpoilRules.old_of(input, input_old, id), count)
		var accepted := player.inventory.add_item_split(item, count, old_part)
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


## Virada de época: a comida velha da entrada apodrece e fica ali para o jogador tirar.
func on_epoch_turned(item: ItemData) -> void:
	if not multiplayer.is_server() or not item.is_perishable():
		return
	var new_input := input.duplicate()
	var new_old := input_old.duplicate()
	SpoilRules.turn(new_input, new_old, String(item.id), String(item.spoils_into.id))
	input = new_input
	input_old = new_old
	changed.emit()


## O que cai no chão se a máquina quebrar: a entrada e o lote pronto (o que já está preparando se
## perde, como antes).
func get_drop_contents() -> Dictionary:
	var drops := input.duplicate()
	if has_ready_batch():
		drops[batch] = int(drops.get(batch, 0)) + batch_amount
	return drops


func get_drop_old() -> Dictionary:
	return input_old.duplicate()


## Preenche a entrada no save.
func get_input_save() -> Dictionary:
	return {"input": input, "input_old": input_old}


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
	var saved_old: Variant = data.get("input_old")
	input_old = SpoilRules.sanitize(input, saved_old if saved_old is Dictionary else {})


func _is_spoiled_input(item: ItemData) -> bool:
	for recipe in get_recipes():
		for ingredient: ItemData in get_cost(recipe):
			if ingredient.is_perishable() and ingredient.spoils_into == item:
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
	var old_part := mini(player.inventory.get_old_amount(item), count)
	var cost: Dictionary[ItemData, int] = {item: count}
	if not player.inventory.spend(cost):
		return "NOTICE_MISSING_ITEMS"
	var new_input := input.duplicate()
	var new_old := input_old.duplicate()
	var id := String(item.id)
	SpoilRules.add_fresh(new_input, id, count)
	if old_part > 0:
		new_old[id] = SpoilRules.old_of(new_input, new_old, id) + old_part
	input = new_input
	input_old = new_old
	return ""


func _take_input(id: String, amount: int) -> void:
	var new_input := input.duplicate()
	var new_old := input_old.duplicate()
	SpoilRules.take(new_input, new_old, id, amount)
	input = new_input
	input_old = new_old
