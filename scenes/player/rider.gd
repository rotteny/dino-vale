class_name Rider
extends Node3D
## Montar, conduzir e desmontar um dino domado.
##
## Montado, o jogador não anda: ele só diz ao dino para onde ir e fica preso à
## sela. Quem decide e move o dino é quem hospeda; o dono deste jogador só pede.

signal mounted(dino: Dino)
signal dismounted
## O pedido de montar não foi aceito; reason_key é a chave do aviso.
signal mount_failed(reason_key: String)

## Camadas "world", "dino" e "structure": o que impede de descer num lugar.
const OBSTACLE_MASK: int = 169
## Camadas "world" e "structure": onde se pisa ao descer.
const WORLD_MASK: int = 161
## Folga acima da velocidade de sela para contar como corrida, em m/s.
const RUN_MARGIN: float = 0.3
## O quanto o cavaleiro se vira na sela para atirar, para cada lado, em radianos.
const MAX_TWIST: float = deg_to_rad(80.0)

@export var player: Player
## Distância da câmera a pé e montado, em metros.
@export var foot_camera_distance: float = 5.0
@export var mounted_camera_distance: float = 8.0

## Caminho do dino montado, ou vazio. Só quem hospeda altera; os outros recebem.
var mount_path: String = ""

var _mount: Dino
## Dino de que se saltou no ar: sem colisão com o jogador até ele pousar.
var _air_dino: Dino
var _foot_layer: int = 0
var _foot_mask: int = 0
## Velocidade da montaria medida pelo deslocamento: nos clientes o dino só segue a rede.
var _mount_speed: float = 0.0
var _mount_last: Vector3


func _ready() -> void:
	_foot_layer = player.collision_layer
	_foot_mask = player.collision_mask
	# O jogador é atualizado depois dos dinos, para não ficar um passo atrás da sela.
	player.process_physics_priority = 1
	if not is_multiplayer_authority():
		set_process_unhandled_input(false)


func _unhandled_input(event: InputEvent) -> void:
	if player.is_ui_busy():
		return
	if not event.is_action_pressed("mount"):
		return
	if is_mounted():
		_request_dismount.rpc_id(1)
		return
	var target := player.interactor.get_target() as DinoInteraction
	if target == null:
		return
	if target.dino.can_be_ridden():
		_request_mount.rpc_id(1, target.dino.get_path())
	elif target.dino.needs_saddle():
		mount_failed.emit("NOTICE_SADDLE_NEEDED")


func is_mounted() -> bool:
	return is_instance_valid(_mount)


func get_mount() -> Dino:
	return _mount


## A montaria está correndo? Quem hospeda pergunta ao dino; o cliente mede o deslocamento.
func is_running() -> bool:
	if not is_mounted():
		return false
	if multiplayer.is_server():
		return _mount.is_ride_running()
	return _mount_speed > _mount.species.ride_speed + RUN_MARGIN


## O giro do boneco do cavaleiro para apontar a `yaw`, sem passar do que a sela permite.
func limit_yaw(yaw: float) -> float:
	var forward := -_mount.global_basis.z
	var mount_yaw := atan2(-forward.x, -forward.z)
	return mount_yaw + clampf(wrapf(yaw - mount_yaw, -PI, PI), -MAX_TWIST, MAX_TWIST)


## Só em quem hospeda.
func mount(dino: Dino) -> void:
	mount_path = String(dino.get_path())
	dino.health.died.connect(dismount)
	dino.start_ride()
	_attach(dino)


## Só em quem hospeda.
func dismount() -> void:
	if not is_mounted():
		return
	var dino := _mount
	dino.health.died.disconnect(dismount)
	if dino.is_airborne():
		_dismount_in_air(dino)
		return
	dino.end_ride()
	var spot := _find_dismount_spot(dino)
	_detach.rpc()
	player.move_to(spot)


## Desce no meio da queda: nada de teleporte nem carência. O corpo segue com a velocidade do
## dino, e a queda de cada um continua contando até o pouso.
func _dismount_in_air(dino: Dino) -> void:
	var peak_y := player.global_position.y + dino.get_fall_height()
	var fall_velocity := dino.velocity
	var aside := dino.global_basis.x * (dino.species.body_radius + 0.7)
	dino.keep_rider_fall()
	dino.end_ride()
	_detach_in_air.rpc(dino.get_path(), fall_velocity, peak_y, aside)
	if not player.is_multiplayer_authority():
		player.watch_fall_from(peak_y, dino)


## O jogador pousou (ou subiu em outra sela): volta a colidir com o dino de que saltou.
func end_air_fall() -> void:
	if is_instance_valid(_air_dino):
		player.remove_collision_exception_with(_air_dino)
	_air_dino = null


## Nos outros computadores: monta quando o dino informado já existe aqui.
func catch_up() -> void:
	if mount_path.is_empty() or is_mounted():
		return
	var dino := get_node_or_null(mount_path) as Dino
	if dino:
		_attach(dino)


## Prende o jogador à sela. Roda em todos os computadores.
func follow_mount() -> void:
	var step := _mount.global_position - _mount_last
	_mount_last = _mount.global_position
	step.y = 0.0
	_mount_speed = lerpf(_mount_speed, step.length() / get_physics_process_delta_time(), 0.2)
	player.velocity = Vector3.ZERO
	player.global_position = _mount.get_seat_position()
	player.face(-_mount.global_basis.z)


func drive(direction: Vector3, wants_run: bool) -> void:
	_request_ride.rpc_id(1, direction, wants_run)


func _attach(dino: Dino) -> void:
	end_air_fall()
	player.clear_fall()
	_mount = dino
	_mount_speed = 0.0
	_mount_last = dino.global_position
	# Sem colisão, para o corpo do jogador não empurrar o próprio dino.
	player.collision_layer = 0
	player.collision_mask = 0
	if is_multiplayer_authority():
		player.interactor.set_enabled(false)
		player.set_camera_distance(mounted_camera_distance, true)
	mounted.emit(_mount)


@rpc("any_peer", "call_local", "reliable")
func _detach() -> void:
	if multiplayer.get_remote_sender_id() == 1:
		_leave_saddle()


@rpc("any_peer", "call_local", "reliable")
func _detach_in_air(dino_path: NodePath, fall_velocity: Vector3, peak_y: float, aside: Vector3) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	_leave_saddle()
	_air_dino = get_node_or_null(dino_path) as Dino
	if _air_dino:
		player.add_collision_exception_with(_air_dino)
	if is_multiplayer_authority():
		player.fall_from_saddle(fall_velocity, peak_y, aside)


func _leave_saddle() -> void:
	mount_path = ""
	_mount = null
	player.collision_layer = _foot_layer
	player.collision_mask = _foot_mask
	if is_multiplayer_authority():
		player.interactor.set_enabled(true)
		player.set_camera_distance(foot_camera_distance, false)
	dismounted.emit()


@rpc("authority", "call_local", "reliable")
func _request_mount(dino_path: NodePath) -> void:
	var dino := get_node_or_null(dino_path) as Dino
	if multiplayer.is_server() and dino and not is_mounted() and not player.is_dead():
		if player.is_near(dino) and dino.can_be_ridden():
			mount(dino)


@rpc("authority", "call_local", "reliable")
func _request_dismount() -> void:
	if multiplayer.is_server():
		dismount()


## Vai a cada passo de física; se um pedido se perder, o próximo já corrige.
@rpc("authority", "call_local", "unreliable_ordered")
func _request_ride(direction: Vector3, wants_run: bool) -> void:
	if multiplayer.is_server() and is_mounted() and direction.is_finite():
		direction.y = 0.0
		_mount.set_ride_command(direction.limit_length(1.0), wants_run)


## Tenta descer pelos lados e por trás. Se tudo estiver bloqueado, fica em cima.
func _find_dismount_spot(dino: Dino) -> Vector3:
	var side := dino.global_basis.x * (dino.species.body_radius + 0.7)
	var back := dino.global_basis.z * (dino.species.body_length * 0.5 + 0.7)
	for offset: Vector3 in [side, -side, back]:
		var ground := _find_ground(dino.global_position + offset)
		if not ground.is_empty() and _is_free(ground.position):
			return ground.position + Vector3.UP * 0.05
	return dino.get_seat_position() + Vector3.UP * 0.5


func _find_ground(spot: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(
		spot + Vector3.UP * 1.5, spot + Vector3.DOWN * 3.0, WORLD_MASK
	)
	return get_world_3d().direct_space_state.intersect_ray(query)


func _is_free(ground: Vector3) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.7
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	# Um pouco acima do chão, para uma rampa não contar como obstáculo.
	query.transform.origin = ground + Vector3.UP * 1.05
	query.collision_mask = OBSTACLE_MASK
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()
