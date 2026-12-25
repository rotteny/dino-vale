class_name CookingPot
extends RecipeMachine
## Panela: o jogador escolhe o prato na tela (MachinePanel), ela cozinha em 20 s de fogo e guarda o
## lote pronto até ele pegar. Um lote por vez, sem fila.
##
## Fogo por tempo, como a fogueira e a forja (FuelTable, FireBox): só cozinha e só aquece acesa;
## apagada, o preparo pausa. Cada madeira ou tábua que termina de queimar põe 1 carvão na saída
## (cheia, se perde).
##
## Só quem hospeda altera o estado; os outros recebem pela rede.

## Receitas, na ordem em que a tela mostra.
@export var recipes: Array[RecipeData] = []
@export var cook_seconds: float = 20.0
## Teto do reservatório de fogo.
@export var max_fuel_seconds: float = 300.0
@export var charcoal_item: ItemData
## Carvões que cabem na saída (provisório).
@export var charcoal_capacity: int = 12

## Receita em preparo (nome do arquivo dela, pois duas receitas podem dar a mesma ração) e o
## tempo que falta. Vazio: a panela está ociosa.
var cooking: String = ""
var time_left: float = 0.0
## Carvão esperando na saída.
var coal: int = 0
## Segundos de fogo que restam.
var fuel_seconds: float:
	get:
		return _fire_box.seconds
	set(value):
		_fire_box.seconds = value

var _fire_box := FireBox.new()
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


## Queima o fogo e avança o preparo. Público para os testes não precisarem esperar quadros.
func tick(delta: float) -> void:
	if not is_multiplayer_authority() or delta <= 0.0 or not is_finite(delta) or not is_lit():
		return
	var burned := minf(delta, fuel_seconds)
	var charcoals := mini(_fire_box.burn(delta), charcoal_capacity - coal)
	coal += maxi(charcoals, 0)
	if is_cooking():
		time_left = maxf(time_left - burned, 0.0)
		if time_left <= 0.0:
			var recipe := find_recipe(cooking)
			batch = String(recipe.result_item.id) if recipe else ""
			batch_amount = recipe.result_amount if recipe else 0
			cooking = ""
		_refresh()
	elif charcoals > 0 or not is_lit():
		_refresh()


func is_lit() -> bool:
	return _fire_box.is_lit()


func is_cooking() -> bool:
	return not cooking.is_empty()


func get_recipes() -> Array[RecipeData]:
	return recipes


func can_store(item: ItemData) -> bool:
	return FireBox.find(item) != null or super(item)


## Combustível vai para o fogo; o que já estava na entrada (lenha de save antigo) e o carvão
## voltam para a mochila.
func apply_move(player: Player, item: ItemData, amount: int, into: bool) -> String:
	var fuel := FireBox.find(item)
	if into and fuel != null:
		var count := _fire_box.put(player, fuel, amount, max_fuel_seconds)
		_refresh()
		if count < 0:
			return "NOTICE_MISSING_ITEMS"
		return "NOTICE_FIRE_FUEL_FULL" if count == 0 else ""
	if not into and item == charcoal_item and not input.has(String(item.id)):
		coal -= player.inventory.add_item(item, mini(amount, coal))
		_refresh()
		return ""
	return super(player, item, amount, into)


func get_output_stacks() -> Array:
	var stacks := super()
	if coal > 0:
		stacks.append([charcoal_item, coal])
	return stacks


func get_drop_contents() -> Dictionary:
	var drops := super()
	if coal > 0:
		drops[String(charcoal_item.id)] = int(drops.get(String(charcoal_item.id), 0)) + coal
	return drops


func get_drop_stacks() -> Array:
	var stacks := super()
	if coal > 0:
		stacks.append({"id": String(charcoal_item.id), "n": coal, "left": -1.0})
	return stacks


func is_busy() -> bool:
	return is_cooking()


func get_title_key() -> String:
	return "RECIPE_COOKING_POT"


func get_input_title() -> String:
	return tr("MACHINE_INPUT").format({"current": get_input_total(), "max": input_capacity})


func get_output_title() -> String:
	return tr("MACHINE_OUTPUT")


func get_bars() -> Array:
	return [
		[tr("CAMPFIRE_FUEL").format({"time": Campfire.format_time(fuel_seconds)}), fuel_seconds, max_fuel_seconds],
		["", cook_seconds - time_left if is_cooking() else 0.0, cook_seconds],
	]


func get_state_text() -> String:
	if not is_lit():
		return tr("FIRE_NO_FUEL")
	if not is_cooking():
		return "" if has_ready_batch() else tr("MACHINE_ONLY_INPUT")
	return tr("PROMPT_POT_COOKING").format({
		"item": tr(find_recipe(cooking).result_item.name_key), "seconds": ceili(time_left),
	})


func get_prompt() -> String:
	if has_ready_batch():
		return tr("PROMPT_POT_TAKE").format({
			"item": tr(_find_result(batch).result_item.name_key), "count": batch_amount,
		})
	if is_cooking() and is_lit():
		return get_state_text()
	return tr("PROMPT_POT_OPEN")


func _begin(recipe: RecipeData, _lots: int) -> void:
	cooking = key_of(recipe)
	time_left = cook_seconds


func get_save_data() -> Dictionary:
	return {
		"cooking": cooking, "time_left": time_left, "batch": batch, "batch_amount": batch_amount,
		"coal": coal, "fuel": fuel_seconds, "charcoal_marks": _fire_box.get_marks_save(),
	}.merged(get_input_save())


## Save é dado não confiável: ração desconhecida é descartada e os números
## ficam dentro da faixa. Save antigo não tem `fuel`: carrega apagada, com os ingredientes (e a
## lenha que estivesse na entrada, que o jogador pode tirar).
func load_save_data(data: Dictionary) -> void:
	load_input_save(data)
	_fire_box.load_state(data.get("fuel"), data.get("charcoal_marks"), max_fuel_seconds)
	coal = clampi(DinoGenes.to_int(data.get("coal"), 0), 0, charcoal_capacity)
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
	_fire.visible = is_lit()
	_heat.active = is_lit()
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
