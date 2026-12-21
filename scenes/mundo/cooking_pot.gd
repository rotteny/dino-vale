class_name CookingPot
extends Interactable
## Panela: o jogador leva os ingredientes, ela cozinha uma ração em 20 s e
## guarda o lote pronto até ele pegar. Um lote por vez, sem fila.
##
## Só quem hospeda altera o estado; os outros recebem pela rede.

## Receitas de ração, na ordem em que a panela tenta cozinhar.
@export var recipes: Array[RecipeData] = []
## Lenha gasta em cada lote, na hora de começar.
@export var fuel_item: ItemData
@export var fuel_amount: int = 1
@export var cook_seconds: float = 20.0

## Id da ração em preparo e o tempo que falta. Vazio: a panela está ociosa.
var cooking: String = ""
var time_left: float = 0.0
## Id da ração pronta esperando o jogador e quantas unidades.
var batch: String = ""
var batch_amount: int = 0

var _last_prompt: String = ""

@onready var _fire: Node3D = $Fire
@onready var _status_label: Label3D = $StatusLabel


func _ready() -> void:
	$StateSync.delta_synchronized.connect(_refresh)
	_refresh()


func _physics_process(delta: float) -> void:
	tick(delta)
	# O aviso depende também do inventário do jogador local, que a panela não vê.
	_emit_prompt_if_changed()


## Avança o preparo. Público para os testes não precisarem esperar quadros.
func tick(delta: float) -> void:
	if not is_multiplayer_authority() or cooking.is_empty():
		return
	time_left = maxf(time_left - delta, 0.0)
	if time_left <= 0.0:
		var recipe := _find_recipe(cooking)
		batch = cooking
		batch_amount = recipe.result_amount if recipe else 0
		cooking = ""
	_refresh()


func is_cooking() -> bool:
	return not cooking.is_empty()


## O que está pronto na panela, como {id: quantidade}, para cair no chão se ela quebrar.
func get_drop_contents() -> Dictionary:
	return {batch: batch_amount} if batch_amount > 0 and not batch.is_empty() else {}


func has_ready_batch() -> bool:
	return not batch.is_empty() and batch_amount > 0


## A primeira receita (na ordem da lista) que o inventário cobre, ou null.
func find_cookable(inventory: Inventory) -> RecipeData:
	for recipe in recipes:
		if inventory.has_items(_get_cost(recipe)):
			return recipe
	return null


func get_prompt() -> String:
	if has_ready_batch():
		return tr("PROMPT_POT_TAKE").format({
			"item": tr(_find_recipe(batch).result_item.name_key), "count": batch_amount,
		})
	if is_cooking():
		return tr("PROMPT_POT_COOKING").format({
			"item": tr(_find_recipe(cooking).result_item.name_key), "seconds": ceili(time_left),
		})
	var player := Player.get_local(get_tree())
	var recipe := find_cookable(player.inventory) if player else null
	if recipe:
		return tr("PROMPT_POT_COOK").format({"item": tr(recipe.result_item.name_key)})
	var lines: Array[String] = []
	for each in recipes:
		var parts: Array[String] = []
		var cost := _get_cost(each)
		for item: ItemData in cost:
			parts.append("%d %s" % [cost[item], tr(item.name_key)])
		lines.append("%s: %s" % [tr(each.result_item.name_key), ", ".join(parts)])
	return tr("PROMPT_POT_MISSING") + "\n" + "\n".join(lines)


## Pega o lote pronto; se estiver ociosa, começa a cozinhar o que o jogador tem.
func interact(player: Player) -> void:
	if has_ready_batch():
		var item := _find_recipe(batch).result_item
		batch_amount -= player.inventory.add_item(item, batch_amount)
		if batch_amount <= 0:
			batch = ""
			batch_amount = 0
	elif not is_cooking():
		var recipe := find_cookable(player.inventory)
		if recipe == null or not player.inventory.spend(_get_cost(recipe)):
			return
		cooking = String(recipe.result_item.id)
		time_left = cook_seconds
	_refresh()


func get_save_data() -> Dictionary:
	return {"cooking": cooking, "time_left": time_left, "batch": batch, "batch_amount": batch_amount}


## Save é dado não confiável: ração desconhecida é descartada e os números
## ficam dentro da faixa.
func load_save_data(data: Dictionary) -> void:
	cooking = ""
	time_left = 0.0
	batch = ""
	batch_amount = 0
	var saved_cooking := String(data.get("cooking", ""))
	var saved_ready := String(data.get("batch", ""))
	if _find_recipe(saved_cooking):
		cooking = saved_cooking
		time_left = clampf(float(data.get("time_left", 0.0)), 0.0, cook_seconds)
	if _find_recipe(saved_ready):
		batch = saved_ready
		batch_amount = clampi(int(data.get("batch_amount", 0)), 0, _find_recipe(saved_ready).result_amount)
		if batch_amount == 0:
			batch = ""
	_refresh()


## Ingredientes da receita mais a lenha.
func _get_cost(recipe: RecipeData) -> Dictionary[ItemData, int]:
	var cost: Dictionary[ItemData, int] = recipe.ingredients.duplicate()
	cost[fuel_item] = cost.get(fuel_item, 0) + fuel_amount
	return cost


func _find_recipe(item_id: String) -> RecipeData:
	if item_id.is_empty():
		return null
	for recipe in recipes:
		if String(recipe.result_item.id) == item_id:
			return recipe
	return null


func _refresh() -> void:
	_fire.visible = is_cooking()
	if has_ready_batch():
		_status_label.text = "%s x%d" % [tr(_find_recipe(batch).result_item.name_key), batch_amount]
	elif is_cooking():
		_status_label.text = "%s %ds" % [tr(_find_recipe(cooking).result_item.name_key), ceili(time_left)]
	else:
		_status_label.text = ""
	_emit_prompt_if_changed()


func _emit_prompt_if_changed() -> void:
	var prompt := get_prompt()
	if prompt != _last_prompt:
		_last_prompt = prompt
		prompt_changed.emit()
