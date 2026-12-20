class_name PlayerStats
extends Node
## Vigor de um jogador.
##
## Cada jogador tem o seu, como filho da cena do Player. No co-op, este é o nó
## que será sincronizado pela rede. A Vida fica no Health e a Carga no Inventory.

## Emitido quando o Vigor muda. A interface escuta isso para se atualizar.
signal stamina_changed(current: float, maximum: float)

@export_group("Vigor")
@export var max_stamina: float = 100.0
## Vigor gasto por segundo correndo.
@export var sprint_cost: float = 15.0
## Vigor recuperado por segundo em descanso.
@export var stamina_regen: float = 20.0
## Segundos sem gastar Vigor até ele começar a voltar.
@export var regen_delay: float = 1.0
## Depois de zerar, só volta a correr ao passar desta fração do máximo.
@export_range(0.0, 1.0) var recovery_fraction: float = 0.25

var _stamina: float = 0.0
var _rest_time: float = 0.0
var _is_exhausted: bool = false


func _ready() -> void:
	_stamina = max_stamina


func get_stamina() -> float:
	return _stamina


func can_sprint() -> bool:
	return not _is_exhausted and _stamina > 0.0


## Gasta Vigor de uma vez, como num golpe. Devolve false se não houver o bastante.
func spend_stamina(amount: float) -> bool:
	if _is_exhausted or _stamina < amount:
		return false
	_rest_time = 0.0
	_set_stamina(_stamina - amount)
	return true


## Chamado pelo Player a cada passo de física.
func update_stamina(is_sprinting: bool, delta: float) -> void:
	if is_sprinting:
		_rest_time = 0.0
		_set_stamina(_stamina - sprint_cost * delta)
		return
	_rest_time += delta
	if _rest_time >= regen_delay:
		_set_stamina(_stamina + stamina_regen * delta)


func _set_stamina(value: float) -> void:
	var new_value := clampf(value, 0.0, max_stamina)
	if is_equal_approx(new_value, _stamina):
		return
	_stamina = new_value
	# Sem esta trava, o jogador correria aos soluços com o Vigor perto de zero.
	if is_zero_approx(_stamina):
		_is_exhausted = true
	elif _stamina >= max_stamina * recovery_fraction:
		_is_exhausted = false
	stamina_changed.emit(_stamina, max_stamina)
