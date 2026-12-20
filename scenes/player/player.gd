class_name Player
extends CharacterBody3D
## Personagem do jogador: andar, correr e pular.
##
## O corpo em si nunca gira, só o nó Visual. Assim a câmera, que é filha do
## corpo, não é arrastada quando o personagem vira.

@export_group("Movimento")
## Velocidades em metros por segundo. São fixas: não sobem de nível (GDD).
@export var walk_speed: float = 4.0
@export var sprint_speed: float = 7.0
@export var acceleration: float = 20.0
## Aceleração no ar: menor, para o pulo ter peso.
@export var air_acceleration: float = 8.0
## Rapidez com que o personagem vira para onde anda.
@export var turn_speed: float = 12.0
## Altura do pulo, em metros.
@export var jump_height: float = 1.1
## Quantas vezes a gravidade normal puxa o personagem na subida e na queda.
## Com 1.0 o pulo é realista, mas parece flutuar; cair mais rápido dá peso.
@export var rise_gravity_scale: float = 2.0
@export var fall_gravity_scale: float = 2.6

@onready var stamina: Stamina = $Stamina
@onready var inventory: Inventory = $Inventory
@onready var interactor: Interactor = $Interactor
@onready var builder: Builder = $Builder
@onready var health: Health = $Health
@onready var crafter: Crafter = $Crafter
@onready var dart_thrower: DartThrower = $DartThrower
@onready var rider: Rider = $Rider
@onready var _melee_attack: MeleeAttack = $MeleeAttack
@onready var _camera_rig: CameraRig = $CameraRig
@onready var _visual: Node3D = $Visual


func _ready() -> void:
	add_to_group(Dino.BEINGS_GROUP)
	_melee_attack.swung.connect(_on_melee_attack_swung)


func _physics_process(delta: float) -> void:
	# No co-op, cada computador só move o próprio personagem.
	if not is_multiplayer_authority():
		return
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := _camera_rig.get_move_direction(input)
	if rider.is_mounted():
		stamina.update_stamina(false, delta)
		rider.drive(direction, Input.is_action_pressed("sprint"))
		return
	var is_sprinting := _wants_to_sprint(direction) and stamina.can_sprint()
	stamina.update_stamina(is_sprinting, delta)
	_apply_vertical_motion(delta)
	_apply_horizontal_motion(direction, sprint_speed if is_sprinting else walk_speed, delta)
	_face_direction(direction, delta)
	move_and_slide()


## Direção para onde o personagem está olhando.
func get_facing() -> Vector3:
	return -_visual.global_basis.z


## Vira o personagem na hora para uma direção, como ao mirar.
func face(direction: Vector3) -> void:
	_visual.rotation.y = atan2(-direction.x, -direction.z)


func set_camera_distance(distance: float) -> void:
	_camera_rig.set_distance(distance)


## Direção de um ponto do corpo até onde a mira aponta.
func get_aim_direction(from: Vector3) -> Vector3:
	var to_aim := _camera_rig.get_aim_point() - from
	# Alvo colado no corpo daria uma direção torta; usa a da câmera.
	return to_aim.normalized() if to_aim.length() > 1.0 else _camera_rig.get_forward()


func _wants_to_sprint(direction: Vector3) -> bool:
	return Input.is_action_pressed("sprint") and is_on_floor() and not direction.is_zero_approx()


func _apply_vertical_motion(delta: float) -> void:
	if not is_on_floor():
		var gravity_scale := rise_gravity_scale if velocity.y > 0.0 else fall_gravity_scale
		velocity += get_gravity() * gravity_scale * delta
	elif Input.is_action_just_pressed("jump"):
		# Velocidade inicial necessária para alcançar jump_height: v = raiz(2 * g * h).
		var gravity := get_gravity().length() * rise_gravity_scale
		velocity.y = sqrt(2.0 * gravity * jump_height)


func _apply_horizontal_motion(direction: Vector3, speed: float, delta: float) -> void:
	var rate := acceleration
	if not is_on_floor():
		rate = air_acceleration
		# Pular correndo mantém o embalo, em vez de frear para a velocidade de andar.
		speed = maxf(speed, Vector2(velocity.x, velocity.z).length())
	var target := direction * speed
	var horizontal := Vector3(velocity.x, 0.0, velocity.z).move_toward(target, rate * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z


func _face_direction(direction: Vector3, delta: float) -> void:
	if direction.is_zero_approx():
		return
	# Na Godot, a "frente" de um nó é o eixo -Z.
	var target_angle := atan2(-direction.x, -direction.z)
	_visual.rotation.y = lerp_angle(_visual.rotation.y, target_angle, 1.0 - exp(-turn_speed * delta))


## Pequeno avanço do corpo, no lugar de uma animação de golpe.
func _on_melee_attack_swung() -> void:
	var tween := create_tween()
	tween.tween_property(_visual, "position", get_facing() * 0.35, 0.08)
	tween.tween_property(_visual, "position", Vector3.ZERO, 0.15)
