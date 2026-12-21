class_name CameraRig
extends Node3D
## Câmera em terceira pessoa, girada pelo mouse ou pelo analógico direito.
##
## Este nó gira para os lados e o SpringArm3D gira para cima e para baixo.
## O SpringArm3D é um braço que encurta quando bate em algo, para a câmera
## não atravessar paredes.

## Camadas "world", "dino" e "structure": o que a mira acerta.
const AIM_MASK: int = 41

## Graus de giro por pixel de movimento do mouse.
@export var mouse_sensitivity: float = 0.15
## Graus por segundo com o analógico no máximo.
@export var stick_speed: float = 150.0
@export var min_pitch: float = -70.0
@export var max_pitch: float = 30.0

## O braço da câmera encurtou tanto que a câmera está quase na cabeça do jogador
## (dentro de um abrigo, por exemplo). Só vale no dono do jogador.
signal arm_close_changed(is_close: bool)

## Abaixo desta distância, em metros, a câmera conta como colada no jogador.
const CLOSE_LENGTH: float = 1.0

## Com um menu aberto o mouse fica livre e a câmera não gira.
var _cursor_free: bool = false
var _is_close: bool = false

@onready var _spring_arm: SpringArm3D = $SpringArm3D
@onready var _camera: Camera3D = $SpringArm3D/Camera3D


func _ready() -> void:
	# No co-op existem vários Players na cena, mas só o meu controla a tela.
	if not is_multiplayer_authority():
		set_process(false)
		set_process_unhandled_input(false)
		return
	_camera.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	var is_close := _spring_arm.get_hit_length() < CLOSE_LENGTH
	if is_close != _is_close:
		_is_close = is_close
		arm_close_changed.emit(is_close)
	if _cursor_free:
		return
	var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	_turn(stick * stick_speed * delta)


func _unhandled_input(event: InputEvent) -> void:
	if _cursor_free:
		return
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.is_pressed():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		# O mouse já informa quanto andou desde o último evento, então não usa delta.
		_turn((event as InputEventMouseMotion).screen_relative * mouse_sensitivity)


## Liga ou desliga o mouse livre (menus). Desligado, o mouse volta a ser preso à tela.
func set_cursor_free(free: bool) -> void:
	_cursor_free = free
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if free else Input.MOUSE_MODE_CAPTURED


## Converte o comando (x = lados, y = frente/trás) em direção no mundo,
## do ponto de vista da câmera.
func get_move_direction(input: Vector2) -> Vector3:
	return global_basis * Vector3(input.x, 0.0, input.y)


## Afasta ou aproxima a câmera aos poucos.
func set_distance(distance: float) -> void:
	var tween := create_tween()
	tween.tween_property(_spring_arm, "spring_length", distance, 0.4).set_trans(Tween.TRANS_SINE)


## Ponto do mundo que está no centro da tela, até max_distance metros.
func get_aim_point(max_distance: float = 60.0) -> Vector3:
	var forward := get_forward()
	# Começa na altura do jogador, para ignorar o que está entre ele e a câmera.
	var start := _camera.global_position + forward * _spring_arm.get_hit_length()
	var end := start + forward * max_distance
	var query := PhysicsRayQueryParameters3D.create(start, end, AIM_MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return end if hit.is_empty() else hit.position


## O primeiro corpo que a mira acerta nas camadas pedidas (vazio se nenhum): um raio
## que sai do jogador, na direção da câmera, e vai até max_distance metros.
func get_aim_hit(mask: int, max_distance: float) -> Dictionary:
	var forward := get_forward()
	var start := _camera.global_position + forward * _spring_arm.get_hit_length()
	var query := PhysicsRayQueryParameters3D.create(start, start + forward * max_distance, mask)
	return get_world_3d().direct_space_state.intersect_ray(query)


func get_forward() -> Vector3:
	return -_camera.global_basis.z


func _turn(degrees: Vector2) -> void:
	rotation_degrees.y = wrapf(rotation_degrees.y - degrees.x, -180.0, 180.0)
	_spring_arm.rotation_degrees.x = clampf(
		_spring_arm.rotation_degrees.x - degrees.y, min_pitch, max_pitch
	)
