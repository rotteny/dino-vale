class_name Composter
extends Interactable
## Composteira (spec docs/specs/horta.md, 3.4): 2 esterco viram 1 adubo em 5 min. É uma máquina:
## só transforma o que o jogador leva. [E] recolhe o adubo pronto e põe o esterco da mochila na
## fila. Só quem hospeda altera o estado; os outros recebem pela rede. O relógio anda só com o
## mundo aberto.

const DUNG_ID: StringName = &"dung"
const FERTILIZER_ID: StringName = &"fertilizer"

@export var dung_per_fertilizer: int = 2
@export var seconds_per_fertilizer: float = 300.0
## Esterco na fila (20 = 10 adubos) e adubo pronto esperando.
@export var input_capacity: int = 20
@export var output_capacity: int = 10

var dung: int = 0
var ready_amount: int = 0
## Segundos já contados do adubo atual.
var progress: float = 0.0

var _shown_text: String = ""

@onready var _status_label: Label3D = $StatusLabel
@onready var _compost: MeshInstance3D = $Compost


func _ready() -> void:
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
		if dung < dung_per_fertilizer:
			progress = 0.0
			break
		if ready_amount >= output_capacity:
			break
		var need := seconds_per_fertilizer - progress
		if left + 0.00001 >= need:
			left = maxf(left - need, 0.0)
			progress = 0.0
			dung -= dung_per_fertilizer
			ready_amount += 1
		else:
			progress += left
			left = 0.0
	_refresh()


func is_working() -> bool:
	return dung >= dung_per_fertilizer and ready_amount < output_capacity


func get_prompt() -> String:
	return tr("PROMPT_COMPOSTER").format({
		"dung": dung, "max": input_capacity, "ready": ready_amount,
	})


## Só quem hospeda (o Interactor confere quem pede e a distância).
func interact(player: Player) -> void:
	if not multiplayer.is_server():
		return
	if ready_amount > 0:
		ready_amount -= player.inventory.add_item(Catalog.get_item(FERTILIZER_ID), ready_amount)
	var dung_item := Catalog.get_item(DUNG_ID)
	var count := mini(player.inventory.get_amount(dung_item), input_capacity - dung)
	if count > 0:
		var cost: Dictionary[ItemData, int] = {dung_item: count}
		if player.inventory.spend(cost):
			dung += count
	_refresh()


## O que está guardado, para cair no chão se a fundação debaixo dela quebrar.
func get_drop_contents() -> Dictionary:
	var drops := {}
	if dung > 0:
		drops[String(DUNG_ID)] = dung
	if ready_amount > 0:
		drops[String(FERTILIZER_ID)] = ready_amount
	return drops


func get_save_data() -> Dictionary:
	return {"dung": dung, "ready": ready_amount, "progress": progress}


## Dado de save não é confiável: tudo fica na faixa.
func load_save_data(data: Dictionary) -> void:
	dung = clampi(DinoGenes.to_int(data.get("dung"), 0), 0, input_capacity)
	ready_amount = clampi(DinoGenes.to_int(data.get("ready"), 0), 0, output_capacity)
	var saved: Variant = data.get("progress")
	var seconds := float(saved) if (saved is float or saved is int) else 0.0
	progress = clampf(seconds, 0.0, seconds_per_fertilizer) if is_finite(seconds) else 0.0
	_refresh()


func _refresh() -> void:
	var text := "%s %d/%d\n%s %d/%d" % [
		tr("ITEM_DUNG"), dung, input_capacity, tr("ITEM_FERTILIZER"), ready_amount, output_capacity,
	]
	if is_working():
		text += "\n%d s" % ceili(seconds_per_fertilizer - progress)
	_compost.visible = dung > 0 or ready_amount > 0
	if text == _shown_text:
		return
	_shown_text = text
	_status_label.text = text
	prompt_changed.emit()
