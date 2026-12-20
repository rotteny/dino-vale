class_name Dino
extends CharacterBody3D
## Dino selvagem: passeia, revida quando apanha, foge quando está fraco e morre.
## Carnívoros caçam jogadores e dinos de outras espécies, até os que dormem.
## Nocauteado por dardos, pode ser domado e passa a seguir o dono.
##
## A IA é uma máquina de estados: o dino está sempre em um único State, e cada
## estado tem uma função que decide o que fazer e quando trocar.

enum State { IDLE, WANDER, CHASE, ATTACK, FLEE, DEAD, UNCONSCIOUS, FOLLOW, STAY }

## Camada de física "world".
const WORLD_MASK: int = 1
## Desvios testados, em graus, quando o caminho está bloqueado.
const DETOURS: Array[float] = [0.0, 35.0, -35.0, 70.0, -70.0, 110.0, -110.0, 180.0]
## Grupo com todos os seres vivos que podem virar presa.
const BEINGS_GROUP: StringName = &"beings"
## Segundos entre uma procura por presas e outra.
const SCAN_INTERVAL: float = 0.5
## Segundos até desistir de um passeio que não chega ao destino.
const WANDER_TIMEOUT: float = 12.0

@export var species: DinoSpecies
## Nível ao nascer no mundo. Com 0, é sorteado.
@export_range(0, 30) var wild_level: int = 0
## Rapidez com que o dino vira, em graus por segundo.
@export var turn_speed: float = 150.0
## Distância à frente em que ele procura obstáculos e buracos, em metros.
@export var look_ahead: float = 4.5

## Sexo e pontos de nível deste dino.
var genes: DinoGenes

var _state: State = State.IDLE
## Última ordem do dono, para voltar a ela depois de uma luta.
var _order: State = State.FOLLOW
var _state_time: float = 0.0
var _idle_duration: float = 2.0
var _cooldown_left: float = 0.0
var _has_hit: bool = false
var _home: Vector3
var _destination: Vector3
## Quem ele persegue ou de quem foge: um Player ou outro Dino.
var _target: Node3D
var _scan_left: float = 0.0
var _hunt_rest_left: float = 0.0
var _meat_left: int = 0
var _animation: AnimationPlayer
var _strength: float = 0.0
var _is_catching_up: bool = false

@onready var health: Health = $Health
@onready var taming: Taming = $Taming
@onready var _interaction: DinoInteraction = $Interaction
@onready var _interaction_shape: CollisionShape3D = $Interaction/CollisionShape3D
@onready var _visual: Node3D = $Visual
@onready var _shape: CollisionShape3D = $CollisionShape3D
@onready var _label: Label3D = $Label3D


func _ready() -> void:
	_home = global_position
	add_to_group(BEINGS_GROUP)
	var level := wild_level if wild_level > 0 else randi_range(1, DinoGenes.MAX_WILD_LEVEL)
	genes = DinoGenes.roll(level)
	_meat_left = species.meat_amount
	taming.setup(species, genes)
	_setup_body()
	_setup_model()
	taming.knocked_out.connect(_on_knocked_out)
	taming.woke_up.connect(_calm_down)
	taming.tamed.connect(_on_tamed)
	health.changed.connect(_on_health_changed)
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)
	_apply_genes()
	_enter(State.IDLE)
	_interaction.setup()


func _physics_process(delta: float) -> void:
	# No co-op, só quem hospeda a partida controla os dinos.
	if not is_multiplayer_authority():
		return
	_state_time += delta
	_cooldown_left -= delta
	if _state in [State.IDLE, State.WANDER]:
		_look_for_prey(delta)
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
		State.FOLLOW:
			_process_follow(delta)
		State.DEAD, State.UNCONSCIOUS, State.STAY:
			_stop()
	if not is_on_floor():
		velocity += get_gravity() * delta
	move_and_slide()


func get_state() -> State:
	return _state


func is_following() -> bool:
	return _order == State.FOLLOW


## Alterna a ordem de um dino domado entre seguir e ficar.
func toggle_follow() -> void:
	_order = State.STAY if is_following() else State.FOLLOW
	# Uma ordem também interrompe uma luta.
	_target = null
	_enter(_order)
	_refresh_label()
	_interaction.refresh()


## Entrega a carne do corpo, que some quando acaba.
func harvest(player: Player) -> void:
	_meat_left -= player.inventory.add_item(species.meat_item, _meat_left)
	if _meat_left == 0:
		_interaction.queue_free()
		queue_free()


## Quanto o corpo se estende do centro até a borda, numa direção.
func get_extent(direction: Vector3) -> float:
	var alignment := absf(global_basis.z.dot(direction.normalized()))
	return lerpf(species.body_radius, species.body_length * 0.5, alignment)


## Um dardo dá sono, mas também irrita quem ainda está acordado.
func receive_dart(torpor: float, thrower: Player) -> void:
	if health.is_dead() or taming.is_tamed():
		return
	taming.add_torpor(torpor)
	if not taming.is_asleep():
		_react_to(thrower)


func _look_for_prey(delta: float) -> void:
	_hunt_rest_left -= delta
	_scan_left -= delta
	if species.sight_range <= 0.0 or _hunt_rest_left > 0.0 or _scan_left > 0.0:
		return
	_scan_left = SCAN_INTERVAL
	# Ferido demais para caçar.
	if health.get_fraction() <= species.flee_health_fraction:
		return
	var prey := _find_prey()
	if prey:
		_target = prey
		_enter(State.CHASE)


func _find_prey() -> Node3D:
	var nearest: Node3D = null
	var nearest_distance := species.sight_range
	for being: Node3D in get_tree().get_nodes_in_group(BEINGS_GROUP):
		if being is Dino and (being as Dino).species == species:
			continue
		var distance := global_position.distance_to(being.global_position)
		if distance < nearest_distance and not Health.of(being).is_dead():
			nearest = being
			nearest_distance = distance
	return nearest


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
	if to_target.length() > _get_reach(to_target):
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


func _process_follow(delta: float) -> void:
	var to_tamer := _flat(taming.get_tamer().global_position - global_position)
	var distance := to_tamer.length()
	if distance <= species.follow_distance:
		_is_catching_up = false
		_stop()
		_play("Idle")
		return
	# Se ficou para trás, corre até alcançar, em vez de alternar toda hora.
	if distance > species.follow_distance + 3.0:
		_is_catching_up = true
	_play("Run" if _is_catching_up else "Walk")
	_move_towards(to_tamer, species.run_speed if _is_catching_up else species.walk_speed, delta)


## O golpe só acerta se o alvo ainda estiver perto e na frente: dá para esquivar.
func _try_hit() -> void:
	if not is_instance_valid(_target):
		return
	var to_target := _flat(_target.global_position - global_position)
	var height_gap := absf(_target.global_position.y - global_position.y)
	if to_target.length() > _get_reach(to_target) + 0.5 or height_gap > 2.0:
		return
	if _is_facing(to_target) and Health.of(_target).take_damage(_strength, self):
		_hunt_rest_left = species.hunt_rest
		_calm_down()


## Distância em que o golpe alcança o alvo. Um alvo comprido é alcançado antes.
func _get_reach(to_target: Vector3) -> float:
	if _target is Dino:
		return species.attack_range + (_target as Dino).get_extent(to_target)
	return species.attack_range


func _has_lost_target() -> bool:
	return (
		not is_instance_valid(_target)
		or Health.of(_target).is_dead()
		or global_position.distance_to(_target.global_position) > species.forget_distance
	)


func _calm_down() -> void:
	_target = null
	# Passa a morar onde parou, em vez de atravessar o mapa de volta.
	_home = global_position
	_enter(_order if taming.is_tamed() else State.IDLE)
	_refresh_label()


func _enter(state: State) -> void:
	_state = state
	_state_time = 0.0
	match state:
		State.STAY:
			_play("Idle")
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
		State.DEAD, State.UNCONSCIOUS:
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
	_interaction_shape.shape = capsule
	_interaction_shape.position.y = species.body_radius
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


func _refresh_label() -> void:
	var sex_key := "SEX_MALE" if genes.sex == DinoGenes.Sex.MALE else "SEX_FEMALE"
	var text := tr("DINO_TITLE").format(
		{"dino": tr(species.name_key), "sex": tr(sex_key), "level": genes.get_level()}
	)
	text += "\n%d/%d" % [ceili(snappedf(health.get_health(), 0.01)), roundi(health.max_health)]
	if not health.is_dead():
		match _state:
			State.UNCONSCIOUS:
				text += "\n" + tr("STATUS_ASLEEP")
			State.FOLLOW:
				text += "\n" + tr("STATUS_FOLLOWING")
			State.STAY:
				text += "\n" + tr("STATUS_STAYING")
	_label.text = text


func _react_to(attacker: Node3D) -> void:
	_target = attacker
	if health.get_fraction() <= species.flee_health_fraction:
		_enter(State.FLEE)
	elif _state != State.ATTACK:
		_enter(State.CHASE)


func _on_health_changed(_current: float, _maximum: float) -> void:
	_refresh_label()


func _on_damaged(source: Node3D) -> void:
	if taming.is_asleep():
		taming.register_hit()
	# Um dino domado se defende de outros dinos, nunca do jogador.
	elif source is Dino or (source is Player and not taming.is_tamed()):
		_react_to(source)


func _on_knocked_out() -> void:
	_target = null
	_enter(State.UNCONSCIOUS)
	_refresh_label()


## A eficiência da doma vira níveis extras, com pontos sorteados.
func _on_tamed() -> void:
	genes.add_random_points(taming.get_tamed_level() - genes.get_level())
	_order = State.FOLLOW
	_enter(_order)
	_apply_genes()


## Calcula Vida e Força pelos pontos, e enche a vida.
func _apply_genes() -> void:
	var strength_points := genes.get_points(DinoGenes.Attribute.STRENGTH)
	var health_points := genes.get_points(DinoGenes.Attribute.HEALTH)
	_strength = species.strength * (1.0 + species.strength_per_point * strength_points)
	health.reset(species.max_health * (1.0 + species.health_per_point * health_points))


func _on_died() -> void:
	_target = null
	_enter(State.DEAD)
	taming.set_physics_process(false)
	_interaction.refresh()
	# O corpo fica no lugar para coletar a carne, mas não bloqueia a passagem.
	collision_layer = 0
