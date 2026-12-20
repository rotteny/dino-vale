class_name Dino
extends CharacterBody3D
## Dino selvagem: passeia, revida quando apanha, foge quando está fraco e morre.
##
## A IA é uma máquina de estados: o dino está sempre em um único State, e cada
## estado tem uma função que decide o que fazer e quando trocar.

enum State { IDLE, WANDER, CHASE, ATTACK, FLEE, DEAD }

## Camada de física "world".
const WORLD_MASK: int = 1
## Desvios testados, em graus, quando o caminho está bloqueado.
const DETOURS: Array[float] = [0.0, 35.0, -35.0, 70.0, -70.0, 110.0, -110.0, 180.0]
## Segundos até desistir de um passeio que não chega ao destino.
const WANDER_TIMEOUT: float = 12.0

@export var species: DinoSpecies
## Rapidez com que o dino vira, em graus por segundo.
@export var turn_speed: float = 150.0
## Distância à frente em que ele procura obstáculos e buracos, em metros.
@export var look_ahead: float = 4.5

var _state: State = State.IDLE
var _state_time: float = 0.0
var _idle_duration: float = 2.0
var _cooldown_left: float = 0.0
var _has_hit: bool = false
var _home: Vector3
var _destination: Vector3
var _target: Player
var _animation: AnimationPlayer

@onready var health: Health = $Health
@onready var _visual: Node3D = $Visual
@onready var _shape: CollisionShape3D = $CollisionShape3D
@onready var _label: Label3D = $Label3D


func _ready() -> void:
	_home = global_position
	_setup_body()
	_setup_model()
	health.changed.connect(_on_health_changed)
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)
	health.reset(species.max_health)
	_enter(State.IDLE)


func _physics_process(delta: float) -> void:
	# No co-op, só quem hospeda a partida controla os dinos.
	if not is_multiplayer_authority():
		return
	_state_time += delta
	_cooldown_left -= delta
	match _state:
		State.IDLE:
			_process_idle()
		State.WANDER:
			_process_wander(delta)
		State.CHASE:
			_process_chase(delta)
		State.ATTACK:
			_process_attack()
		State.FLEE:
			_process_flee(delta)
		State.DEAD:
			_stop()
	if not is_on_floor():
		velocity += get_gravity() * delta
	move_and_slide()


func get_state() -> State:
	return _state


func _process_idle() -> void:
	_stop()
	if _state_time >= _idle_duration:
		var offset := Vector2.from_angle(randf() * TAU) * randf_range(3.0, species.wander_radius)
		_destination = _home + Vector3(offset.x, 0.0, offset.y)
		_enter(State.WANDER)


func _process_wander(delta: float) -> void:
	var to_destination := _flat(_destination - global_position)
	if to_destination.length() < 1.5 or _state_time > WANDER_TIMEOUT:
		_enter(State.IDLE)
		return
	_move_towards(to_destination, species.walk_speed, delta)


func _process_chase(delta: float) -> void:
	if _has_lost_target():
		_calm_down()
		return
	var to_target := _flat(_target.global_position - global_position)
	if to_target.length() > species.attack_range:
		_play("Run")
		_move_towards(to_target, species.run_speed, delta)
		return
	_stop()
	_play("Idle")
	_turn_to(to_target, delta)
	if _cooldown_left <= 0.0 and _is_facing(to_target):
		_enter(State.ATTACK)


func _process_attack() -> void:
	_stop()
	if not _has_hit and _state_time >= species.attack_hit_time:
		_has_hit = true
		_try_hit()
	if _state == State.ATTACK and not _animation.is_playing():
		_cooldown_left = species.attack_cooldown
		_enter(State.CHASE)


func _process_flee(delta: float) -> void:
	if _has_lost_target():
		_calm_down()
		return
	_move_towards(_flat(global_position - _target.global_position), species.run_speed, delta)


## O golpe só acerta se o alvo ainda estiver perto e na frente: dá para esquivar.
func _try_hit() -> void:
	if not is_instance_valid(_target):
		return
	var to_target := _flat(_target.global_position - global_position)
	var height_gap := absf(_target.global_position.y - global_position.y)
	if to_target.length() > species.attack_range + 0.5 or height_gap > 2.0:
		return
	if _is_facing(to_target) and _target.health.take_damage(species.strength, self):
		_calm_down()


func _has_lost_target() -> bool:
	return (
		not is_instance_valid(_target)
		or global_position.distance_to(_target.global_position) > species.forget_distance
	)


func _calm_down() -> void:
	_target = null
	# Passa a morar onde parou, em vez de atravessar o mapa de volta.
	_home = global_position
	_enter(State.IDLE)


func _enter(state: State) -> void:
	_state = state
	_state_time = 0.0
	match state:
		State.IDLE:
			_idle_duration = randf_range(2.0, 5.0)
			_play("Idle")
		State.WANDER:
			_play("Walk")
		State.FLEE, State.CHASE:
			_play("Run")
		State.ATTACK:
			_has_hit = false
			_play("Attack")
		State.DEAD:
			_play("Death")


func _move_towards(direction: Vector3, speed: float, delta: float) -> void:
	_turn_to(_find_clear_direction(direction.normalized()), delta)
	# Anda sempre para a própria frente: um bicho pesado faz a curva, não desliza.
	var forward := -global_basis.z
	# Sem caminho livre à frente, vira parado. Senão cairia do mapa na curva.
	if not _is_clear(forward):
		_stop()
		return
	velocity.x = forward.x * speed
	velocity.z = forward.z * speed


func _turn_to(direction: Vector3, delta: float) -> void:
	if direction.is_zero_approx():
		return
	var angle := atan2(-direction.x, -direction.z)
	rotation.y = rotate_toward(rotation.y, angle, deg_to_rad(turn_speed) * delta)


func _stop() -> void:
	velocity.x = 0.0
	velocity.z = 0.0


func _is_facing(direction: Vector3) -> bool:
	return (-global_basis.z).dot(direction.normalized()) > 0.8


func _find_clear_direction(wanted: Vector3) -> Vector3:
	for degrees in DETOURS:
		var direction := wanted.rotated(Vector3.UP, deg_to_rad(degrees))
		if _is_clear(direction):
			return direction
	return wanted


## Um caminho é livre se não tem obstáculo à frente e tem chão para pisar.
func _is_clear(direction: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var start := global_position + Vector3.UP * 0.8
	var end := start + direction * look_ahead
	var forward := PhysicsRayQueryParameters3D.create(start, end, WORLD_MASK)
	if not space.intersect_ray(forward).is_empty():
		return false
	var down := PhysicsRayQueryParameters3D.create(end, end + Vector3.DOWN * 3.0, WORLD_MASK)
	return not space.intersect_ray(down).is_empty()


func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)


func _setup_body() -> void:
	var capsule := CapsuleShape3D.new()
	capsule.radius = species.body_radius
	capsule.height = species.body_length
	_shape.shape = capsule
	_shape.position.y = species.body_radius
	_label.position.y = species.body_radius * 2.0 + 1.2


func _setup_model() -> void:
	var model := species.model.instantiate() as Node3D
	model.scale = Vector3.ONE * species.model_scale
	_visual.add_child(model)
	_animation = model.get_node("AnimationPlayer") as AnimationPlayer
	for action: String in ["Idle", "Walk", "Run"]:
		_animation.get_animation(species.animation_prefix + action).loop_mode = Animation.LOOP_LINEAR


func _play(action: String) -> void:
	# O segundo valor é a mistura: 0.2 s de transição entre uma animação e outra.
	_animation.play(species.animation_prefix + action, 0.2)


func _on_health_changed(current: float, maximum: float) -> void:
	_label.text = "%s %d/%d" % [tr(species.name_key), ceili(current), roundi(maximum)]


func _on_damaged(source: Node3D) -> void:
	if source is Player:
		_target = source
	if health.get_fraction() <= species.flee_health_fraction:
		_enter(State.FLEE)
	elif _state != State.ATTACK:
		_enter(State.CHASE)


func _on_died() -> void:
	_target = null
	_enter(State.DEAD)
	# O corpo fica no lugar (o loot virá dele), mas não bloqueia a passagem.
	collision_layer = 0
