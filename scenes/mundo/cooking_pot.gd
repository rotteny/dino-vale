class_name CookingPot
extends RecipeMachine
## Panela: o jogador escolhe o prato na tela (MachinePanel), ela cozinha em 20 s e guarda o lote
## pronto até ele pegar. Um lote por vez, sem fila. Cada lote gasta a lenha junto.
##
## Só quem hospeda altera o estado; os outros recebem pela rede.

## Receitas, na ordem em que a tela mostra.
@export var recipes: Array[RecipeData] = []
## Lenha gasta em cada lote, na hora de começar.
@export var fuel_item: ItemData
@export var fuel_amount: int = 1
@export var cook_seconds: float = 20.0

## Receita em preparo (nome do arquivo dela, pois duas receitas podem dar a mesma ração) e o
## tempo que falta. Vazio: a panela está ociosa.
var cooking: String = ""
var time_left: float = 0.0

var _last_prompt: String = ""

@onready var _fire: Node3D = $Fire
@onready var _status_label: Label3D = $StatusLabel
## Calor que a panela dá em volta enquanto cozinha (ver Climate).
@onready var _heat: HeatSource = $HeatSource


func _ready() -> void:
	super()
	$StateSync.delta_synchronized.connect(_refresh)
	_refresh()


func _physics_process(delta: float) -> void:
	tick(delta)


## Avança o preparo. Público para os testes não precisarem esperar quadros.
func tick(delta: float) -> void:
	if not is_multiplayer_authority() or cooking.is_empty():
		return
	time_left = maxf(time_left - delta, 0.0)
	if time_left <= 0.0:
		var recipe := find_recipe(cooking)
		batch = String(recipe.result_item.id) if recipe else ""
		batch_amount = recipe.result_amount if recipe else 0
		cooking = ""
	_refresh()


func is_cooking() -> bool:
	return not cooking.is_empty()


func get_recipes() -> Array[RecipeData]:
	return recipes


## Ingredientes da receita mais a lenha.
func get_cost(recipe: RecipeData) -> Dictionary[ItemData, int]:
	var cost: Dictionary[ItemData, int] = recipe.ingredients.duplicate()
	cost[fuel_item] = cost.get(fuel_item, 0) + fuel_amount
	return cost


func is_busy() -> bool:
	return is_cooking()


func get_title_key() -> String:
	return "RECIPE_COOKING_POT"


func get_input_title() -> String:
	return tr("MACHINE_INPUT").format({"current": get_input_total(), "max": input_capacity})


func get_output_title() -> String:
	return tr("MACHINE_OUTPUT")


func get_bars() -> Array:
	return [["", cook_seconds - time_left if is_cooking() else 0.0, cook_seconds]]


func get_state_text() -> String:
	if not is_cooking():
		return ""
	return tr("PROMPT_POT_COOKING").format({
		"item": tr(find_recipe(cooking).result_item.name_key), "seconds": ceili(time_left),
	})


func get_prompt() -> String:
	if has_ready_batch():
		return tr("PROMPT_POT_TAKE").format({
			"item": tr(_find_result(batch).result_item.name_key), "count": batch_amount,
		})
	if is_cooking():
		return get_state_text()
	return tr("PROMPT_POT_OPEN")


func _begin(recipe: RecipeData, _lots: int) -> void:
	cooking = key_of(recipe)
	time_left = cook_seconds


func get_save_data() -> Dictionary:
	return {"cooking": cooking, "time_left": time_left, "batch": batch, "batch_amount": batch_amount}.merged(get_input_save())


## Save é dado não confiável: ração desconhecida é descartada e os números
## ficam dentro da faixa.
func load_save_data(data: Dictionary) -> void:
	load_input_save(data)
	cooking = ""
	time_left = 0.0
	batch = ""
	batch_amount = 0
	var saved_cooking := String(data.get("cooking", ""))
	var saved_ready := String(data.get("batch", ""))
	if find_recipe(saved_cooking):
		cooking = saved_cooking
		time_left = clampf(float(data.get("time_left", 0.0)), 0.0, cook_seconds)
	if _find_result(saved_ready):
		batch = saved_ready
		batch_amount = clampi(int(data.get("batch_amount", 0)), 0, _find_result(saved_ready).result_amount)
		if batch_amount == 0:
			batch = ""
	_refresh()


## A receita que dá este item (a de maior lote, para validar o que veio do save), ou null.
func _find_result(item_id: String) -> RecipeData:
	var found: RecipeData = null
	for recipe in recipes:
		if String(recipe.result_item.id) == item_id and (found == null or recipe.result_amount > found.result_amount):
			found = recipe
	return found


func _refresh() -> void:
	_fire.visible = is_cooking()
	_heat.active = is_cooking()
	if has_ready_batch():
		_status_label.text = "%s x%d" % [tr(_find_result(batch).result_item.name_key), batch_amount]
	elif is_cooking():
		_status_label.text = "%s %ds" % [tr(find_recipe(cooking).result_item.name_key), ceili(time_left)]
	else:
		_status_label.text = ""
	changed.emit()
	_emit_prompt_if_changed()


func _emit_prompt_if_changed() -> void:
	var prompt := get_prompt()
	if prompt != _last_prompt:
		_last_prompt = prompt
		prompt_changed.emit()
