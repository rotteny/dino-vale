class_name DartThrower
extends Node3D
## Arremessa dardos soníferos na direção da mira.
##
## O dono do jogador mira e pede. Quem hospeda gasta o dardo e avisa o mundo,
## que cria o dardo em voo.

signal dart_thrown(scene: PackedScene, from: Vector3, direction: Vector3)
## Emitido quando não há dardo, com a chave do texto do motivo.
signal throw_failed(reason_key: String)

@export var player: Player
@export var dart_item: ItemData
@export var dart_scene: PackedScene
@export var cooldown: float = 0.6

var _cooldown_left: float = 0.0
## Contado por quem hospeda, para ninguém arremessar mais rápido que o permitido.
var _server_cooldown_left: float = 0.0


func _ready() -> void:
	set_physics_process(is_multiplayer_authority() or multiplayer.is_server())
	set_process_unhandled_input(is_multiplayer_authority())


func _physics_process(delta: float) -> void:
	_cooldown_left -= delta
	_server_cooldown_left -= delta


func _unhandled_input(event: InputEvent) -> void:
	if player.is_ui_busy():
		return
	if event.is_action_pressed("throw_dart"):
		throw_dart()


func throw_dart() -> void:
	if _cooldown_left > 0.0:
		return
	if not player.inventory.has_items({dart_item: 1}):
		throw_failed.emit("NOTICE_NO_DARTS")
		return
	_cooldown_left = cooldown
	var direction := player.get_aim_direction(global_position)
	player.face(direction)
	_request_throw.rpc_id(1, direction)


@rpc("authority", "call_local", "reliable")
func _request_throw(direction: Vector3) -> void:
	if not multiplayer.is_server() or _server_cooldown_left > 0.0 or not direction.is_finite():
		return
	if direction.is_zero_approx() or not player.inventory.spend({dart_item: 1}):
		return
	# A folga evita recusar um pedido legítimo que a rede entregou adiantado.
	_server_cooldown_left = cooldown * 0.8
	direction = direction.normalized()
	dart_thrown.emit(dart_scene, global_position + direction * 0.5, direction)
