class_name MeleeAttack
extends Node3D
## Golpe corpo a corpo do jogador. Por enquanto, só com as mãos.
##
## O dono do jogador gasta o Vigor e pede; quem hospeda decide se acertou.

## Emitido a cada golpe dado, tenha acertado ou não.
signal swung

## Camada de física "dino".
const DINO_MASK: int = 8

@export var player: Player
@export var damage: float = 10.0
## Vigor gasto por golpe.
@export var stamina_cost: float = 8.0
@export var cooldown: float = 0.5
## Distância do jogador ao centro do golpe e raio dele, em metros.
@export var reach: float = 1.2
@export var radius: float = 0.8

var _cooldown_left: float = 0.0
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
	if event.is_action_pressed("attack"):
		attack()


func attack() -> void:
	# Montado, quem ataca é o dino.
	if player.rider.is_mounted():
		_request_strike.rpc_id(1)
		return
	if _cooldown_left > 0.0 or not player.stamina.spend_stamina(stamina_cost):
		return
	_cooldown_left = cooldown
	_show_swing.rpc()
	_request_hit.rpc_id(1, player.get_facing())


@rpc("authority", "call_local", "unreliable")
func _show_swing() -> void:
	swung.emit()


@rpc("authority", "call_local", "reliable")
func _request_strike() -> void:
	if multiplayer.is_server() and player.rider.is_mounted():
		player.rider.get_mount().strike()


@rpc("authority", "call_local", "reliable")
func _request_hit(facing: Vector3) -> void:
	if not multiplayer.is_server() or _server_cooldown_left > 0.0 or not facing.is_finite():
		return
	# A folga evita recusar um pedido legítimo que a rede entregou adiantado.
	_server_cooldown_left = cooldown * 0.8
	var dino := _find_dino(facing.normalized())
	# Ninguém machuca dino domado por engano.
	if dino and not dino.taming.is_tamed():
		dino.health.take_damage(damage, player)


func _find_dino(facing: Vector3) -> Dino:
	var shape := SphereShape3D.new()
	shape.radius = radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform.origin = global_position + facing * reach
	query.collision_mask = DINO_MASK
	for hit in get_world_3d().direct_space_state.intersect_shape(query):
		if hit.collider is Dino:
			return hit.collider
	return null
