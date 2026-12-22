class_name SpoilClock
extends Node
## Relógio global de estrago (spec A3): cada item perecível tem o seu, em épocas
## (`ItemData.spoil_epoch_seconds`). Só quem hospeda anda; na virada de uma época o relógio
## avisa o grupo `spoilers` (inventários, comedouros, fogueiras), que chamam
## `on_epoch_turned(item)` e fazem a conversão (SpoilRules.turn).
##
## O relógio só anda com o jogo aberto: ninguém apodrece offline. É salvo como segundos restantes.

signal epoch_turned(item: ItemData)

## Quem ouve a virada de época entra neste grupo e implementa `on_epoch_turned(item: ItemData)`.
const GROUP: StringName = &"spoilers"
const NODE_GROUP: StringName = &"spoil_clock"

## Multiplicador de velocidade (0 desliga o estrago). Constante de servidor.
@export var speed_mult: float = 1.0

var _left: Dictionary[StringName, float] = {}


func _ready() -> void:
	add_to_group(NODE_GROUP)
	set_physics_process(multiplayer.is_server())


func _physics_process(delta: float) -> void:
	tick(delta)


## Anda o relógio. Público para os testes não esperarem quadros.
func tick(delta: float) -> void:
	if not multiplayer.is_server() or delta <= 0.0 or not is_finite(delta) or speed_mult <= 0.0:
		return
	for item: ItemData in Catalog.get_items():
		if not item.is_perishable():
			continue
		var left := get_left(item) - delta * speed_mult
		if left <= 0.0:
			left += item.spoil_epoch_seconds
			_left[item.id] = maxf(left, 0.001)
			_announce(item)
		else:
			_left[item.id] = left


## Segundos que faltam para a virada do item (a época inteira se ainda não andou).
func get_left(item: ItemData) -> float:
	return _left.get(item.id, item.spoil_epoch_seconds)


## Força a virada de época de um item (testes e ferramentas de depuração).
func force_turn(item: ItemData) -> void:
	_announce(item)


func _announce(item: ItemData) -> void:
	epoch_turned.emit(item)
	get_tree().call_group(GROUP, "on_epoch_turned", item)


func get_save_data() -> Dictionary:
	var data := {}
	for id: StringName in _left:
		data[String(id)] = _left[id]
	return data


## Save é dado não confiável: item desconhecido ou fora da época é ignorado.
func load_save_data(data: Variant) -> void:
	_left.clear()
	if not data is Dictionary:
		return
	for id: Variant in data:
		var item := Catalog.find_item(StringName(str(id)))
		var value: Variant = (data as Dictionary)[id]
		if item == null or not item.is_perishable() or not (value is int or value is float):
			continue
		if is_finite(float(value)):
			_left[item.id] = clampf(float(value), 0.001, item.spoil_epoch_seconds)
