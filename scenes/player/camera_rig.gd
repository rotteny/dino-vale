class_name CameraRig
extends Node3D
## Câmera em terceira pessoa, girada pelo mouse ou pelo analógico direito.
##
## Este nó gira para os lados e o SpringArm3D gira para cima e para baixo.
## O SpringArm3D é um braço que encurta quando bate em algo, para a câmera
## não atravessar paredes.
##
## A roda do mouse aproxima e afasta a câmera, com movimento suave; a escolha fica em
## UiSettings (uma para a pé, outra para montado). Na primeira pessoa (mira com arma de
## disparo) o braço encolhe até a câmera ficar na cabeça e sai do ombro para o centro.

## Camadas "world", "dino" e "structure": o que a mira acerta.
const AIM_MASK: int = 169
## Quantas peças cortadas (teto escondido) a mira atravessa antes de desistir.
const MAX_CUT_SKIPS: int = 16

## Graus de giro por pixel de movimento do mouse.
@export var mouse_sensitivity: float = 0.15
## Graus por segundo com o analógico no máximo.
@export var stick_speed: float = 150.0
@export var min_pitch: float = -70.0
@export var max_pitch: float = 30.0
@export_group("Zoom")
## Menor e maior distância, em metros, a pé e montado (o dino grande pede mais).
@export var foot_range: Vector2 = Vector2(2.0, 10.0)
@export var mounted_range: Vector2 = Vector2(3.5, 16.0)
## Metros por passo da roda.
@export var zoom_step: float = 0.7
## Rapidez do movimento suave (maior = mais rápido) e segundos parado até gravar a escolha.
@export var zoom_smoothing: float = 10.0
@export var save_delay: float = 0.5

## O braço da câmera encurtou tanto que a câmera está quase na cabeça do jogador
## (dentro de um abrigo, por exemplo). Só vale no dono do jogador.
signal arm_close_changed(is_close: bool)
## A câmera entrou ou saiu da primeira pessoa.
signal first_person_changed(on: bool)

## Abaixo desta distância, em metros, a câmera conta como colada no jogador.
const CLOSE_LENGTH: float = 1.0
## Na primeira pessoa o braço fecha até aqui; abaixo disto vira zero.
const FIRST_PERSON_LENGTH: float = 0.0
## O quanto a câmera fica para o lado do ombro, em metros (some na primeira pessoa).
const SHOULDER_OFFSET: float = 0.6
## Folga para considerar que o movimento suave chegou.
const SETTLE_EPSILON: float = 0.01

## Com um menu aberto o mouse fica livre e a câmera não gira.
var _cursor_free: bool = false
var _is_close: bool = false
var _first_person: bool = false
var _mounted: bool = false
## A distância escolhida (padrão ou pela roda) e a que está sendo usada no movimento suave.
var _distance: float = 5.0
var _save_wait: float = 0.0
var _save_pending: bool = false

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
	set_distance(_spring_arm.spring_length, false)
	_spring_arm.spring_length = _distance


func _exit_tree() -> void:
	_save_distance()


func _process(delta: float) -> void:
	_move_arm(delta)
	var is_close := _spring_arm.get_hit_length() < CLOSE_LENGTH
	if is_close != _is_close:
		_is_close = is_close
		arm_close_changed.emit(is_close)
	if _save_pending:
		_save_wait -= delta
		if _save_wait <= 0.0:
			_save_distance()
	if _cursor_free:
		return
	var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	_turn(stick * stick_speed * delta)


func _unhandled_input(event: InputEvent) -> void:
	if _cursor_free:
		return
	# B é a montaria e Start é a pausa (que já solta o mouse): aqui só o Esc.
	if event.is_action_pressed("ui_cancel") and not event is InputEventJoypadButton:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.is_pressed():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_zoom_by_wheel(event as InputEventMouseButton)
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


## Troca entre a pé e montado. A distância vem da última escolha salva para aquele caso
## (ou `default_distance`, na primeira vez), sempre dentro do limite dele. O movimento é suave.
func set_distance(default_distance: float, mounted: bool = false) -> void:
	_mounted = mounted
	var saved := UiSettings.get_camera_distance(mounted)
	_distance = _clamp_distance(saved if saved > 0.0 else default_distance)


## A distância escolhida agora (a câmera chega nela aos poucos).
func get_distance() -> float:
	return _distance


## O comprimento que o braço tem neste instante, sem contar o que a parede encurtou.
func get_arm_length() -> float:
	return _spring_arm.spring_length


func get_distance_range() -> Vector2:
	return mounted_range if _mounted else foot_range


## Aproxima (negativo) ou afasta (positivo) a câmera, dentro do limite. Na primeira pessoa
## não faz nada: a roda nunca leva até lá.
func zoom_by(meters: float) -> void:
	if _first_person:
		return
	_distance = _clamp_distance(_distance + meters)
	_save_wait = save_delay
	_save_pending = true


## Entra ou sai da primeira pessoa: o braço encolhe até a cabeça e a câmera sai do ombro.
func set_first_person(on: bool) -> void:
	if _first_person == on:
		return
	_first_person = on
	first_person_changed.emit(on)


func is_first_person() -> bool:
	return _first_person


## A câmera está colada no corpo (braço encurtado por uma parede, ou primeira pessoa).
func is_close() -> bool:
	return _is_close


## Posição da câmera no mundo (para os testes).
func get_camera_position() -> Vector3:
	return _camera.global_position


## Ponto do mundo que está no centro da tela, até max_distance metros. Com `area_mask`, uma área
## dessas camadas antes do corpo também segura a mira (o arco: lombo e cabeça do dino).
func get_aim_point(max_distance: float = 60.0, exclude: Array[RID] = [], area_mask: int = 0) -> Vector3:
	var forward := get_forward()
	# Começa na altura do jogador, para ignorar o que está entre ele e a câmera.
	var start := _camera.global_position + forward * _spring_arm.get_hit_length()
	var end := start + forward * max_distance
	var query := PhysicsRayQueryParameters3D.create(start, end, AIM_MASK)
	var space := get_world_3d().direct_space_state
	var skipped: Array[RID] = exclude.duplicate()
	for i in MAX_CUT_SKIPS:
		query.exclude = skipped
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			return _get_area_point(start, end, area_mask, exclude)
		# O teto escondido pelo corte não segura a mira de quem está embaixo dele.
		var piece := hit.collider as Structure
		if piece == null or not piece.is_cut():
			return _get_area_point(start, hit.position, area_mask, exclude)
		skipped.append(hit.rid)
	return end


## O primeiro corpo que a mira acerta nas camadas pedidas (vazio se nenhum): um raio
## que sai do jogador, na direção da câmera, e vai até max_distance metros.
func get_aim_hit(mask: int, max_distance: float, with_areas: bool = false) -> Dictionary:
	var forward := get_forward()
	var start := _camera.global_position + forward * _spring_arm.get_hit_length()
	var query := PhysicsRayQueryParameters3D.create(start, start + forward * max_distance, mask)
	query.collide_with_areas = with_areas
	return get_world_3d().direct_space_state.intersect_ray(query)


## O ponto de uma área entre `start` e `end`, ou `end`.
func _get_area_point(start: Vector3, end: Vector3, area_mask: int, exclude: Array[RID]) -> Vector3:
	if area_mask == 0:
		return end
	var query := PhysicsRayQueryParameters3D.create(start, end, area_mask, exclude)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return end if hit.is_empty() else hit.position


func get_forward() -> Vector3:
	return -_camera.global_basis.z


func _turn(degrees: Vector2) -> void:
	rotation_degrees.y = wrapf(rotation_degrees.y - degrees.x, -180.0, 180.0)
	_spring_arm.rotation_degrees.x = clampf(
		_spring_arm.rotation_degrees.x - degrees.y, min_pitch, max_pitch
	)


## Move o braço aos poucos até a distância escolhida (ou até a cabeça, na primeira pessoa).
func _move_arm(delta: float) -> void:
	var rate := zoom_smoothing * (2.0 if _first_person else 1.0)
	var k := 1.0 - exp(-rate * delta)
	var target_length := FIRST_PERSON_LENGTH if _first_person else _distance
	var length := lerpf(_spring_arm.spring_length, target_length, k)
	_spring_arm.spring_length = target_length if absf(length - target_length) < SETTLE_EPSILON else length
	var target_x := 0.0 if _first_person else SHOULDER_OFFSET
	var shoulder := lerpf(_spring_arm.position.x, target_x, k)
	_spring_arm.position.x = target_x if absf(shoulder - target_x) < SETTLE_EPSILON else shoulder


## A roda do mouse para frente aproxima; para trás afasta. Quem engoliu a roda antes (a
## construção que ajusta a altura, uma lista) não chega aqui.
func _zoom_by_wheel(click: InputEventMouseButton) -> void:
	if click.button_index == MOUSE_BUTTON_WHEEL_UP:
		zoom_by(-zoom_step)
	elif click.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		zoom_by(zoom_step)


func _clamp_distance(distance: float) -> float:
	var limits := get_distance_range()
	return clampf(distance, limits.x, limits.y)


func _save_distance() -> void:
	if not _save_pending:
		return
	_save_pending = false
	UiSettings.set_camera_distance(_mounted, _distance)
