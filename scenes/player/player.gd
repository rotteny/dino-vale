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
@export var acceleration: float = 30.0
## Aceleração no ar: menor, para o pulo ter peso.
@export var air_acceleration: float = 8.0
## Rapidez com que o personagem vira para onde anda.
@export var turn_speed: float = 12.0
## Altura do pulo, em metros.
@export var jump_height: float = 1.2

@onready var stats: PlayerStats = $PlayerStats
@onready var inventory: Inventory = $Inventory
@onready var interactor: Interactor = $Interactor
@onready var builder: Builder = $Builder
@onready var _camera_rig: CameraRig = $CameraRig
@onready var _visual: Node3D = $Visual


func _physics_process(delta: float) -> void:
	# No co-op, cada computador só move o próprio personagem.
	if not is_multiplayer_authority():
		return
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := _camera_rig.get_move_direction(input)
	var is_sprinting := _wants_to_sprint(direction) and stats.can_sprint()
	stats.update_stamina(is_sprinting, delta)
	_apply_vertical_motion(delta)
	_apply_horizontal_motion(direction, sprint_speed if is_sprinting else walk_speed, delta)
	_face_direction(direction, delta)
	move_and_slide()


## Direção para onde o personagem está olhando.
func get_facing() -> Vector3:
	return -_visual.global_basis.z


func _wants_to_sprint(direction: Vector3) -> bool:
	return Input.is_action_pressed("sprint") and is_on_floor() and not direction.is_zero_approx()


func _apply_vertical_motion(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta
	elif Input.is_action_just_pressed("jump"):
		# Velocidade inicial necessária para alcançar jump_height: v = raiz(2 * g * h).
		velocity.y = sqrt(2.0 * get_gravity().length() * jump_height)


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
