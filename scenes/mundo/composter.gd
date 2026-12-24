class_name Composter
extends Machine
## Composteira (spec docs/specs/horta.md, 3.4): 2 esterco viram 1 adubo em 5 min. Comida estragada
## (fruta e legume) entra no lugar do esterco, 1 por 1. É uma máquina:
## só transforma o que o jogador leva. [E] abre a tela (MachinePanel), com "Pegar tudo" e
## "Depositar tudo". Só quem hospeda altera o estado; os outros recebem pela rede. O relógio anda só com o
## mundo aberto.

const DUNG_ID: StringName = &"dung"
const SCRAPS_ID: StringName = &"food_rotten"
const FERTILIZER_ID: StringName = &"fertilizer"

@export var dung_per_fertilizer: int = 2
@export var seconds_per_fertilizer: float = 300.0
## Fila de esterco e restos somados (20 = 10 adubos) e adubo pronto esperando.
@export var input_capacity: int = 20
@export var output_capacity: int = 10

var dung: int = 0
## Comida estragada na fila. Divide o espaço com o esterco e é gasta primeiro.
var scraps: int = 0
var ready_amount: int = 0
## Segundos já contados do adubo atual.
var progress: float = 0.0

var _shown_text: String = ""

@onready var _status_label: Label3D = $StatusLabel
@onready var _compost: MeshInstance3D = $Compost


func _ready() -> void:
	super()
	$StateSync.delta_synchronized.connect(_refresh)
	set_physics_process(multiplayer.is_server())
	_refresh()


func _physics_process(delta: float) -> void:
	tick(delta)


## Público para os testes não esperarem quadros.
func tick(delta: float) -> void:
	if not multiplayer.is_server() or delta <= 0.0 or not is_finite(delta):
		return
	var left := delta
	while left > 0.0:
		if get_input_total() < dung_per_fertilizer:
			progress = 0.0
			break
		if ready_amount >= output_capacity:
			break
		var need := seconds_per_fertilizer - progress
		if left + 0.00001 >= need:
			left = maxf(left - need, 0.0)
			progress = 0.0
			var from_scraps := mini(scraps, dung_per_fertilizer)
			scraps -= from_scraps
			dung -= dung_per_fertilizer - from_scraps
			ready_amount += 1
		else:
			progress += left
			left = 0.0
	_refresh()


func get_input_total() -> int:
	return dung + scraps


func is_working() -> bool:
	return get_input_total() >= dung_per_fertilizer and ready_amount < output_capacity


func get_prompt() -> String:
	return tr("PROMPT_COMPOSTER").format({
		"dung": get_input_total(), "max": input_capacity, "ready": ready_amount,
	})


func get_title_key() -> String:
	return "RECIPE_COMPOSTER"


func can_store(item: ItemData) -> bool:
	return item.id == DUNG_ID or item.id == SCRAPS_ID


func get_input_title() -> String:
	return "%s %d/%d" % [tr("COMPOSTER_INPUT"), get_input_total(), input_capacity]


func get_output_title() -> String:
	return "%s %d/%d" % [tr("ITEM_FERTILIZER"), ready_amount, output_capacity]


func get_input_stacks() -> Array:
	return stacks_of({String(DUNG_ID): dung, String(SCRAPS_ID): scraps})


func get_output_stacks() -> Array:
	return stacks_of({String(FERTILIZER_ID): ready_amount})


func has_put_all() -> bool:
	return true


func get_put_all_items() -> Array[ItemData]:
	return [Catalog.get_item(DUNG_ID), Catalog.get_item(SCRAPS_ID)]


func get_bars() -> Array:
	return [["", progress, seconds_per_fertilizer]]


func get_state_text() -> String:
	return tr("MACHINE_NEXT_IN").format({"seconds": ceili(seconds_per_fertilizer - progress)}) if is_working() else ""


## Esterco e restos entram (e podem sair de volta); o adubo só sai.
func apply_move(player: Player, item: ItemData, amount: int, into: bool) -> String:
	var id := item.id
	if into:
		if not can_store(item) or player.inventory.get_amount(item) < 1:
			return ""
		var count := mini(mini(amount, player.inventory.get_amount(item)), input_capacity - get_input_total())
		if count <= 0:
			return "NOTICE_MACHINE_FULL"
		var cost: Dictionary[ItemData, int] = {item: count}
		if player.inventory.spend(cost):
			if id == DUNG_ID:
				dung += count
			else:
				scraps += count
	elif id == FERTILIZER_ID and ready_amount > 0:
		ready_amount -= player.inventory.add_item(item, mini(amount, ready_amount))
	elif id == DUNG_ID and dung > 0:
		dung -= player.inventory.add_item(item, mini(amount, dung))
	elif id == SCRAPS_ID and scraps > 0:
		scraps -= player.inventory.add_item(item, mini(amount, scraps))
	_refresh()
	return ""


## O que está guardado, para cair no chão se a fundação debaixo dela quebrar.
func get_drop_contents() -> Dictionary:
	var drops := {}
	if dung > 0:
		drops[String(DUNG_ID)] = dung
	if scraps > 0:
		drops[String(SCRAPS_ID)] = scraps
	if ready_amount > 0:
		drops[String(FERTILIZER_ID)] = ready_amount
	return drops


func get_save_data() -> Dictionary:
	return {"dung": dung, "scraps": scraps, "ready": ready_amount, "progress": progress}


## Dado de save não é confiável: tudo fica na faixa.
func load_save_data(data: Dictionary) -> void:
	dung = clampi(DinoGenes.to_int(data.get("dung"), 0), 0, input_capacity)
	scraps = clampi(DinoGenes.to_int(data.get("scraps"), 0), 0, input_capacity - dung)
	ready_amount = clampi(DinoGenes.to_int(data.get("ready"), 0), 0, output_capacity)
	var saved: Variant = data.get("progress")
	var seconds := float(saved) if (saved is float or saved is int) else 0.0
	progress = clampf(seconds, 0.0, seconds_per_fertilizer) if is_finite(seconds) else 0.0
	_refresh()


func _refresh() -> void:
	var text := "%s %d/%d\n%s %d/%d" % [
		tr("COMPOSTER_INPUT"), get_input_total(), input_capacity, tr("ITEM_FERTILIZER"), ready_amount, output_capacity,
	]
	if is_working():
		text += "\n%d s" % ceili(seconds_per_fertilizer - progress)
	_compost.visible = get_input_total() > 0 or ready_amount > 0
	if text == _shown_text:
		return
	_shown_text = text
	_status_label.text = text
	changed.emit()
	prompt_changed.emit()
