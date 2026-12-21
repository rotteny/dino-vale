class_name Health
extends Node
## Vida de qualquer ser vivo, jogador ou dino. Único lugar que altera a vida.
## No co-op, só quem hospeda chama take_damage e reset.

signal changed(current: float, maximum: float)
## Emitido a cada golpe. O source é quem causou o dano.
signal damaged(source: Node3D)
signal died

@export var max_health: float = 100.0

## Fator do dano de um golpe (de quem tem source), por causa da sela. Cada bônus
## tem o próprio fator e os dois se multiplicam.
var saddle_multiplier: float = 1.0
## Fator do dano de um golpe por causa do bônus de casal.
var pair_multiplier: float = 1.0

var _health: float = 0.0


## Acha a vida de um ser vivo. Jogador e dinos têm um nó chamado Health.
static func of(being: Node3D) -> Health:
	return being.get_node("Health") as Health


func _ready() -> void:
	# Nos outros computadores, a vida chega de quem hospeda.
	if is_multiplayer_authority():
		_health = max_health


func get_health() -> float:
	return _health


func get_fraction() -> float:
	return _health / max_health


func is_dead() -> bool:
	return _health <= 0.0


## Define a vida máxima e enche a vida. Também serve para reviver o jogador.
func reset(maximum: float) -> void:
	max_health = maximum
	_health = maximum
	changed.emit(_health, max_health)


## Põe a vida num valor, sem passar do máximo. Usado ao carregar o mundo.
func set_health(value: float) -> void:
	_health = clampf(value, 0.0, max_health)
	changed.emit(_health, max_health)


## Avisa a interface depois que a vida chega pela rede.
func notify_changed() -> void:
	changed.emit(_health, max_health)


## Aplica dano e devolve true se este golpe matou.
func take_damage(amount: float, source: Node3D) -> bool:
	if is_dead():
		return false
	# Só golpe tem fonte: fome e outros danos sem fonte passam inteiros.
	if source != null:
		amount *= saddle_multiplier * pair_multiplier
	_health = maxf(_health - amount, 0.0)
	changed.emit(_health, max_health)
	if is_dead():
		died.emit()
		return true
	damaged.emit(source)
	return false
