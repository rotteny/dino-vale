class_name Mortar
extends Interactable
## Pilão: estação rústica de chão que mói misturas (narcótico, fósforo...) sozinha, como a panela,
## mas com até `max_lots` lotes da mesma receita por vez. O jogador entrega os ingredientes com
## o [E] e depois pega o que ficou pronto. Receitas em `data/receitas/mistura/` (Catalog.get_mixes);
## as desligadas (`enabled = false`: pólvora, pasta de cimento) não aparecem aqui.
##
## Só quem hospeda altera o estado; os outros recebem pela rede.

## Quantos lotes da mesma receita cabem de uma vez.
@export var max_lots: int = 5
## Multiplica o tempo da receita. Pilão = 1; a bancada química (futuro) usa 0,5.
@export var time_multiplier: float = 1.0

## Id do resultado em preparo. Vazio: o pilão está ocioso.
var cooking: String = ""
## Segundos que faltam do lote atual.
var time_left: float = 0.0
## Quantos lotes ainda faltam moer (inclui o atual).
var lots: int = 0
## Id do que já está pronto esperando o jogador e quantas unidades.
var batch: String = ""
var batch_amount: int = 0

var _last_prompt: String = ""

@onready var _status_label: Label3D = $StatusLabel
@onready var _pestle: Node3D = $Pestle


func _ready() -> void:
	$StateSync.delta_synchronized.connect(_refresh)
	_refresh()


func _physics_process(delta: float) -> void:
	tick(delta)
	# O aviso depende também do inventário do jogador local, que o pilão não vê.
	_emit_prompt_if_changed()


## Avança a moagem. Público para os testes não precisarem esperar quadros.
func tick(delta: float) -> void:
	if not is_multiplayer_authority() or cooking.is_empty() or delta <= 0.0:
		return
	var left := delta
	while left > 0.0 and lots > 0:
		if left < time_left:
			time_left -= left
			left = 0.0
		else:
			left -= time_left
			_finish_lot()
	_refresh()


func is_busy() -> bool:
	return not cooking.is_empty()


func has_ready_batch() -> bool:
	return not batch.is_empty() and batch_amount > 0


## Segundos até acabar todos os lotes.
func get_total_seconds_left() -> float:
	var recipe := find_recipe(cooking)
	if recipe == null:
		return 0.0
	return time_left + maxf(lots - 1, 0) * get_lot_seconds(recipe)


func get_lot_seconds(recipe: RecipeData) -> float:
	return recipe.process_seconds * time_multiplier


## As receitas ligadas, na ordem do Catalog.
func get_recipes() -> Array[RecipeData]:
	var list: Array[RecipeData] = []
	for recipe in Catalog.get_mixes():
		if recipe.enabled and recipe.is_mix() and recipe.result_item != null:
			list.append(recipe)
	return list


func find_recipe(item_id: String) -> RecipeData:
	if item_id.is_empty():
		return null
	for recipe in get_recipes():
		if String(recipe.result_item.id) == item_id:
			return recipe
	return null


## Quantos lotes (até `max_lots`) o inventário cobre para a receita.
func lots_for(recipe: RecipeData, inventory: Inventory) -> int:
	var count := max_lots
	for item: ItemData in recipe.ingredients:
		count = mini(count, inventory.get_amount(item) / maxi(recipe.ingredients[item], 1))
	return maxi(count, 0)


## A primeira receita (na ordem) para a qual o inventário cobre ao menos 1 lote, ou null.
func find_grindable(inventory: Inventory) -> RecipeData:
	for recipe in get_recipes():
		if lots_for(recipe, inventory) > 0:
			return recipe
	return null


## O que está pronto, como {id: quantidade}, para cair no chão se o pilão quebrar. Os ingredientes
## dos lotes que ainda moem se perdem com ele (como na panela).
func get_drop_contents() -> Dictionary:
	return {batch: batch_amount} if has_ready_batch() else {}


func get_prompt() -> String:
	if has_ready_batch():
		var item := Catalog.find_item(StringName(batch))
		return tr("PROMPT_MORTAR_TAKE").format({"item": tr(item.name_key) if item else batch, "count": batch_amount})
	if is_busy():
		return tr("PROMPT_MORTAR_BUSY").format({
			"item": tr(find_recipe(cooking).result_item.name_key), "seconds": ceili(get_total_seconds_left()),
		})
	var player := Player.get_local(get_tree())
	var recipe := find_grindable(player.inventory) if player else null
	if recipe:
		return tr("PROMPT_MORTAR_GRIND").format({
			"item": tr(recipe.result_item.name_key), "n": lots_for(recipe, player.inventory),
		})
	var lines: Array[String] = []
	for each in get_recipes():
		var parts: Array[String] = []
		for item: ItemData in each.ingredients:
			parts.append("%d %s" % [each.ingredients[item], tr(item.name_key)])
		lines.append("%s: %s" % [tr(each.result_item.name_key), ", ".join(parts)])
	return tr("PROMPT_MORTAR_MISSING") + "\n" + "\n".join(lines)


## Pega o que está pronto; se estiver ociosa, começa a moer o máximo de lotes que o jogador cobre.
func interact(player: Player) -> void:
	if has_ready_batch():
		var item := Catalog.find_item(StringName(batch))
		if item != null:
			batch_amount -= player.inventory.add_item(item, batch_amount)
		if batch_amount <= 0:
			batch = ""
			batch_amount = 0
	elif not is_busy():
		var recipe := find_grindable(player.inventory)
		if recipe == null:
			return
		var count := lots_for(recipe, player.inventory)
		var cost: Dictionary[ItemData, int] = {}
		for item: ItemData in recipe.ingredients:
			cost[item] = recipe.ingredients[item] * count
		if not player.inventory.spend(cost):
			return
		cooking = String(recipe.result_item.id)
		lots = count
		time_left = get_lot_seconds(recipe)
	_refresh()


func _finish_lot() -> void:
	var recipe := find_recipe(cooking)
	if recipe != null:
		batch = cooking
		batch_amount += recipe.result_amount
	lots -= 1
	if lots <= 0 or recipe == null:
		cooking = ""
		lots = 0
		time_left = 0.0
	else:
		time_left = get_lot_seconds(recipe)


func get_save_data() -> Dictionary:
	return {"cooking": cooking, "time_left": time_left, "lots": lots, "batch": batch, "batch_amount": batch_amount}


## Save é dado não confiável: receita desconhecida é descartada e os números ficam na faixa.
func load_save_data(data: Dictionary) -> void:
	cooking = ""
	time_left = 0.0
	lots = 0
	batch = ""
	batch_amount = 0
	var saved_cooking := String(data.get("cooking", ""))
	var recipe := find_recipe(saved_cooking)
	if recipe != null:
		var saved_lots := clampi(DinoGenes.to_int(data.get("lots"), 0), 0, max_lots)
		if saved_lots > 0:
			cooking = saved_cooking
			lots = saved_lots
			var saved_time: Variant = data.get("time_left")
			var seconds := float(saved_time) if (saved_time is float or saved_time is int) else 0.0
			time_left = clampf(seconds, 0.0, get_lot_seconds(recipe)) if is_finite(seconds) else 0.0
	var saved_batch := String(data.get("batch", ""))
	var ready_recipe := find_recipe(saved_batch)
	if ready_recipe != null:
		var limit := ready_recipe.result_amount * max_lots
		batch_amount = clampi(DinoGenes.to_int(data.get("batch_amount"), 0), 0, limit)
		batch = saved_batch if batch_amount > 0 else ""
	_refresh()


func _process(delta: float) -> void:
	if is_busy():
		_pestle.rotate_y(6.0 * delta)
		_pestle.position.y = 0.55 + 0.05 * sin(Time.get_ticks_msec() * 0.012)


func _refresh() -> void:
	if has_ready_batch():
		var item := Catalog.find_item(StringName(batch))
		_status_label.text = "%s x%d" % [tr(item.name_key) if item else batch, batch_amount]
	elif is_busy():
		_status_label.text = "%s %ds" % [tr(find_recipe(cooking).result_item.name_key), ceili(get_total_seconds_left())]
	else:
		_status_label.text = ""
	_emit_prompt_if_changed()


func _emit_prompt_if_changed() -> void:
	var prompt := get_prompt()
	if prompt != _last_prompt:
		_last_prompt = prompt
		prompt_changed.emit()
