class_name DartThrower
extends Node3D
## Arremessa dardos soníferos na direção da mira.
##
## Como no Builder, aqui só se gasta o item e se avisa. Quem cria o dardo é o
## mundo, que no co-op será controlado por quem hospeda.

signal dart_thrown(scene: PackedScene, from: Vector3, direction: Vector3)
## Emitido quando não há dardo, com a chave do texto do motivo.
signal throw_failed(reason_key: String)

@export var player: Player
@export var dart_item: ItemData
@export var dart_scene: PackedScene
@export var cooldown: float = 0.6

var _cooldown_left: float = 0.0


func _ready() -> void:
	if not is_multiplayer_authority():
		set_physics_process(false)
		set_process_unhandled_input(false)


func _physics_process(delta: float) -> void:
	_cooldown_left -= delta


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("throw_dart"):
		throw_dart()


func throw_dart() -> void:
	if _cooldown_left > 0.0:
		return
	if not player.inventory.spend({dart_item: 1}):
		throw_failed.emit("NOTICE_NO_DARTS")
		return
	_cooldown_left = cooldown
	var direction := player.get_aim_direction(global_position)
	player.face(direction)
	dart_thrown.emit(dart_scene, global_position + direction * 0.5, direction)
