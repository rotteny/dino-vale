class_name ResourceNode
extends StaticBody3D
## Fonte de recurso com reserva: árvore, rocha, veio de minério e grama alta. Cada unidade colhida gasta pontos da
## reserva; quando ela chega a zero a fonte tomba (árvore) ou quebra (rocha), some e
## volta depois de um tempo, crescendo. Só uma fundação (piso) impede a volta; jogador,
## dino ou construção no lugar apenas adiam.
##
## Quem hospeda decide tudo (reserva, estado, relógio). Os outros computadores recebem
## `state`, `reserve`, `growth` e `fall_yaw` e só mostram. Quem entra depois vê o estado
## atual sem repetir a animação de queda.

## Emitido em quem hospeda quando a reserva zera (a fonte começou a cair ou quebrar).
signal exhausted(by: Node)

enum State { STANDING, FALLING, GONE, GROWING }
## Como a fonte acaba: a árvore tomba inteira, a rocha treme e estoura em pedaços e o tufo
## de grama achata.
enum Style { TOPPLE, SHATTER, FLATTEN }

## Camadas de física: "world" bloqueia a passagem; "resource" deixa o golpe achar a fonte.
const WORLD_LAYER: int = 1
const STANDING_LAYER: int = 17
## Camadas "player" e "dino": quem pode estar em cima do lugar.
const OCCUPANT_MASK: int = 10
const STRUCTURES_GROUP: StringName = &"structures"
const RETRY_SECONDS: float = 1.0
## Raio da esfera, no pé da fonte, que acusa jogador ou dino no lugar.
const OCCUPANT_RADIUS: float = 0.6
## Tamanho máximo da reserva que um save pode pedir (limite para dado adulterado).
const MAX_RESERVE_LIMIT: int = 1000
## Altura, em fração, a que o tufo de grama achata ao acabar antes de sumir.
const FLAT_SQUASH: float = 0.12

@export var style: Style = Style.TOPPLE
## Reserva cheia, em pontos.
@export var max_reserve: int = 36
## Pontos que cada item gasta, pelo id do item ("wood": 3). Item que não está aqui custa 1.
@export var costs: Dictionary = {}
## Segundos entre o fim da reserva e a fonte voltar a estar de pé.
@export var regrow_seconds: float = 240.0
## Dos `regrow_seconds`, quantos finais a fonte passa crescendo.
@export var grow_seconds: float = 60.0
## Tamanho inicial ao brotar (1 = o tamanho sorteado).
@export var min_growth: float = 0.15
## Segundos da animação ao acabar: tombar + deitada + encolher (árvore) ou tremer + estourar (rocha).
@export var fall_seconds: float = 1.5
@export var rest_seconds: float = 3.0
@export var shrink_seconds: float = 1.0
## Folga, além da borda do piso, em que uma fundação ainda cobre a fonte.
@export var block_margin: float = 1.4
## Se a folga cresce com o tamanho sorteado da fonte (a árvore sim, a rocha não).
@export var margin_follows_size: bool = true
## Chave do aviso que o dono do último golpe recebe.
@export var log_key: String = "LOG_TREE_FELLED"
## Cobre a copa: de 100% a esta fração do tamanho conforme a reserva acaba (1 = não encolhe).
@export var crown_min: float = 0.6
## Raio da fonte para o golpe de dino alcançá-la, em metros no tamanho 1 (cresce com o
## tamanho sorteado quando margin_follows_size). Árvore 0,6; rocha 1,0.
@export var hit_radius: float = 0.6
## Com colisão (árvore, rocha) a fonte bloqueia a passagem e o golpe a acha; sem ela (grama
## alta) dá para atravessar, e só uma fundação a impede de voltar (jogador, dino e caixa não).
@export var solid: bool = true
## Ponto de colheita à mão, se a fonte tem um (a grama). Fica ativo só com a fonte colhível.
@export var picker: GrassPicker

## Estado, reserva (pontos) e progresso do crescimento (0 a 1). Quem hospeda altera; os outros recebem.
var state: State = State.STANDING
var reserve: int = 0
var growth: float = 0.0
## Direção da queda, em radianos: o sentido é Vector3(sin, 0, cos).
var fall_yaw: float = 0.0

## Segundos desde que a reserva zerou. Só quem hospeda conta.
var _time: float = 0.0
var _base_scale: Vector3 = Vector3.ONE
var _shown_state: State = State.STANDING
var _synced_once: bool = false
var _tween: Tween
## Altura da copa inteira e metade da altura da malha: ela encolhe a partir da base.
var _crown_y: float = 0.0
var _crown_half: float = 0.0
var _pose_angle: float = 0.0
var _pose_scale: float = 1.0
var _pose_shake: float = 0.0
var _pose_squash: float = 1.0

@onready var _visual: Node3D = $Visual
@onready var _crown: MeshInstance3D = get_node_or_null("Visual/Leaves")


func _ready() -> void:
	reserve = max_reserve
	_base_scale = _visual.scale
	if _crown != null:
		_crown_y = _crown.position.y
		_crown_half = _crown.mesh.get_aabb().size.y / 2.0
	$StateSync.synchronized.connect(_on_synced)
	set_physics_process(false)
	_apply_now()


## Só roda em quem hospeda, enquanto a fonte espera para voltar.
func _physics_process(delta: float) -> void:
	tick(delta)


## Faz o relógio andar `delta` segundos. Público para os testes não esperarem quadros.
func tick(delta: float) -> void:
	if state == State.STANDING or not is_multiplayer_authority():
		return
	_time += delta
	if state == State.FALLING and _time >= _animation_seconds():
		_set_state(State.GONE)
	var start := _growth_start()
	if state == State.GONE and _time >= start:
		if _is_blocked():
			_time = start - RETRY_SECONDS
			return
		_set_state(State.GROWING)
	if state == State.GROWING:
		growth = clampf((_time - start) / maxf(grow_seconds, 0.001), 0.0, 1.0)
		if growth >= 1.0:
			_stand_again()
		else:
			_apply_now()


## A fonte está de pé e ainda tem reserva: dá para golpear, colher e escolher como alvo.
func is_harvestable() -> bool:
	return state == State.STANDING and reserve > 0


## Raio que o golpe de dino soma ao alcance para pegar esta fonte (hit_radius no tamanho dela).
func get_hit_radius() -> float:
	return hit_radius * (_base_scale.x if margin_follows_size else 1.0)


## Pontos que uma unidade deste item custa.
func get_cost(item: ItemData) -> int:
	return maxi(int(costs.get(String(item.id), 1)), 1)


## Tira da reserva o custo de 1 unidade do item (ou o que restar, se for menos).
## Devolve falso, sem gastar nada, se a fonte não está colhível. Só quem hospeda chama,
## depois de o item ter entrado no inventário ou no posto.
func consume(item: ItemData, from: Vector3, by: Node = null) -> bool:
	if not is_harvestable():
		return false
	reserve = maxi(reserve - get_cost(item), 0)
	if reserve > 0:
		_apply_now()
		return true
	fall_yaw = _yaw_away_from(from)
	_time = 0.0
	growth = 0.0
	_set_state(State.FALLING)
	set_physics_process(true)
	if by is Player and not log_key.is_empty():
		(by as Player).send_activity(&"info", log_key)
	exhausted.emit(by)
	return true


## Só quem hospeda, ao abrir um save de antes desta fonte existir: se há fundação no lugar,
## ela começa sumida (e não volta enquanto a fundação estiver lá).
func hide_if_built_over() -> void:
	if state != State.STANDING or not is_multiplayer_authority() or not _is_under_foundation():
		return
	reserve = 0
	_time = _growth_start()
	_set_state(State.GONE)
	set_physics_process(true)


## Segundos que faltam para a fonte voltar a estar de pé (0 se está de pé).
func get_time_left() -> float:
	return 0.0 if state == State.STANDING else maxf(regrow_seconds - _time, 0.0)


func get_save_data() -> Dictionary:
	# Uma queda em andamento vira "sumida" com o mesmo relógio.
	var saved_state := State.GONE if state == State.FALLING else state
	return {"state": State.keys()[saved_state], "reserve": reserve, "time": _time}


## Dado de save não é confiável: tipo, nome e faixa são conferidos e o resto é limitado.
## Não avisa ninguém e não anima: só põe a fonte no estado salvo.
func load_save_data(data: Variant) -> void:
	if not data is Dictionary:
		return
	var saved: Dictionary = data
	var name_value: Variant = saved.get("state", "STANDING")
	var wanted := String(name_value) if name_value is String else "STANDING"
	var saved_time := _read_number(saved.get("time"), 0.0)
	var saved_reserve := int(clampf(_read_number(saved.get("reserve"), float(max_reserve)), 0.0, float(mini(max_reserve, MAX_RESERVE_LIMIT))))
	_time = clampf(saved_time, 0.0, regrow_seconds)
	if wanted == "STANDING" or not State.has(wanted):
		_time = 0.0
		growth = 0.0
		reserve = saved_reserve
		state = State.STANDING if saved_reserve > 0 else State.GONE
		if state == State.GONE:
			reserve = 0
	else:
		reserve = 0
		var start := _growth_start()
		state = State.GROWING if _time >= start and wanted == "GROWING" else State.GONE
		if _time >= regrow_seconds:
			state = State.STANDING
			reserve = max_reserve
			_time = 0.0
		elif wanted == "FALLING":
			state = State.GONE
		growth = clampf((_time - start) / maxf(grow_seconds, 0.001), 0.0, 1.0) if state == State.GROWING else 0.0
	_shown_state = state
	set_physics_process(state != State.STANDING and is_multiplayer_authority())
	_apply_now()


func _read_number(value: Variant, fallback: float) -> float:
	if (value is float or value is int) and is_finite(float(value)):
		return float(value)
	return fallback


func _animation_seconds() -> float:
	if style != Style.TOPPLE:
		return fall_seconds
	return fall_seconds + rest_seconds + shrink_seconds


func _growth_start() -> float:
	return maxf(regrow_seconds - grow_seconds, _animation_seconds())


func _yaw_away_from(from: Vector3) -> float:
	var away := global_position - from
	away.y = 0.0
	if away.length() < 0.01:
		return 0.0
	return atan2(away.x, away.z)


## Muda o estado em quem hospeda e mostra a mudança (com animação ao cair).
func _set_state(new_state: State) -> void:
	var previous := state
	state = new_state
	if new_state == State.GONE:
		reserve = 0
	_shown_state = new_state
	if previous == State.STANDING and new_state == State.FALLING:
		_apply_collision()
		_play_exhaust()
	else:
		_apply_now()


func _stand_again() -> void:
	state = State.STANDING
	reserve = max_reserve
	growth = 0.0
	_time = 0.0
	_shown_state = State.STANDING
	set_physics_process(false)
	_apply_now()


## Algo impede a fonte de voltar agora: fundação cobrindo o lugar ou, nas fontes com
## colisão, alguém em cima.
func _is_blocked() -> bool:
	return _is_under_foundation() or (solid and _is_occupied())


func _is_under_foundation() -> bool:
	var margin := block_margin * (_base_scale.x if margin_follows_size else 1.0)
	var half := StructureRules.CELL / 2.0 + margin
	for node: Node in get_tree().get_nodes_in_group(STRUCTURES_GROUP):
		var piece := node as Structure
		if piece == null or not piece.is_foundation() or piece.is_queued_for_deletion():
			continue
		var offset := piece.global_position - global_position
		if absf(offset.x) <= half and absf(offset.z) <= half:
			return true
	return false


func _is_occupied() -> bool:
	var shape := SphereShape3D.new()
	shape.radius = OCCUPANT_RADIUS
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform.origin = global_position + Vector3.UP * 0.5
	query.collision_mask = OCCUPANT_MASK
	return not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## Em quem não hospeda: chegou o estado novo. A primeira vez só mostra (quem entra
## depois não vê a queda); depois, uma fonte que acabou de cair anima.
func _on_synced() -> void:
	if not is_finite(fall_yaw):
		fall_yaw = 0.0
	state = clampi(int(state), 0, State.size() - 1) as State
	growth = clampf(growth, 0.0, 1.0) if is_finite(growth) else 0.0
	reserve = clampi(reserve, 0, max_reserve)
	var first := not _synced_once
	_synced_once = true
	var previous := _shown_state
	_shown_state = state
	if not first and previous == State.STANDING and state == State.FALLING:
		_apply_collision()
		_play_exhaust()
	else:
		_apply_now()


func _apply_collision() -> void:
	if picker != null:
		picker.set_active(is_harvestable())
	if not solid:
		collision_layer = 0
		return
	match state:
		State.STANDING:
			collision_layer = STANDING_LAYER
		State.GROWING:
			collision_layer = WORLD_LAYER
		_:
			collision_layer = 0


## Mostra o estado atual de uma vez, sem animação.
func _apply_now() -> void:
	_kill_tween()
	_apply_collision()
	_pose_angle = 0.0
	_pose_shake = 0.0
	_pose_squash = 1.0
	match state:
		State.STANDING:
			_visual.visible = true
			_pose_scale = 1.0
		State.FALLING:
			_visual.visible = style == Style.TOPPLE
			_pose_angle = PI / 2.0
			_pose_scale = 1.0
		State.GONE:
			_visual.visible = false
			_pose_scale = 0.0
		State.GROWING:
			_visual.visible = true
			_pose_scale = lerpf(min_growth, 1.0, growth)
	_update_pose()
	_update_crown()


func _update_pose() -> void:
	var axis := _fall_axis()
	_visual.basis = Basis(axis, _pose_angle) * Basis.from_scale(_base_scale * maxf(_pose_scale, 0.0001) * Vector3(1.0, _pose_squash, 1.0))
	_visual.position = Vector3(_pose_shake, 0.0, 0.0)


## Eixo (no espaço do corpo) em volta do qual a fonte tomba para a direção da queda.
func _fall_axis() -> Vector3:
	var direction := Vector3(sin(fall_yaw), 0.0, cos(fall_yaw))
	var world_axis := Vector3.UP.cross(direction)
	if world_axis.length() < 0.001:
		return Vector3.RIGHT
	return (global_basis.inverse() * world_axis).normalized()


func _update_crown() -> void:
	if _crown == null:
		return
	var fraction := clampf(float(reserve) / float(maxi(max_reserve, 1)), 0.0, 1.0)
	var factor := 1.0 if state != State.STANDING else lerpf(crown_min, 1.0, fraction)
	_crown.scale = Vector3.ONE * factor
	# A base da copa fica presa ao tronco.
	_crown.position.y = _crown_y - _crown_half * (1.0 - factor)


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null


## A animação de quando a fonte acaba. Termina onde `_apply_now` do estado GONE deixaria.
func _play_exhaust() -> void:
	_kill_tween()
	_update_crown()
	_visual.visible = true
	_pose_scale = 1.0
	_pose_angle = 0.0
	_pose_squash = 1.0
	_update_pose()
	_tween = create_tween()
	if style == Style.FLATTEN:
		_tween.tween_method(_set_squash, 1.0, FLAT_SQUASH, fall_seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_tween.tween_callback(func() -> void: _visual.visible = false)
	elif style == Style.TOPPLE:
		_tween.tween_method(_set_angle, 0.0, PI / 2.0, fall_seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_tween.tween_interval(rest_seconds)
		_tween.tween_method(_set_scale, 1.0, 0.0, shrink_seconds)
	else:
		_tween.tween_method(_set_shake, 0.0, 1.0, 0.4)
		_tween.tween_callback(_burst)


func _set_squash(value: float) -> void:
	_pose_squash = value
	_update_pose()


func _set_angle(value: float) -> void:
	_pose_angle = value
	_update_pose()


func _set_scale(value: float) -> void:
	_pose_scale = value
	_update_pose()


func _set_shake(progress: float) -> void:
	_pose_shake = sin(progress * TAU * 6.0) * 0.06
	_update_pose()


## A rocha estoura: some inteira e solta pedaços que voam e caem (só desenho, sem física).
func _burst() -> void:
	_pose_shake = 0.0
	_visual.visible = false
	var source := _find_mesh()
	if source == null:
		return
	var count := 5
	for i in count:
		var piece := MeshInstance3D.new()
		# Cada pedaço é a própria rocha em miniatura, achatada e girada.
		piece.mesh = source.mesh
		piece.material_override = source.material_override
		piece.scale = Vector3(1.0, 0.7, 0.85) * (0.22 + 0.06 * float(i % 3)) * _base_scale.x
		piece.rotation = Vector3(float(i) * 0.9, float(i) * 1.7, 0.0)
		piece.position = Vector3(0.0, 0.4 * _base_scale.x, 0.0)
		add_child(piece)
		var angle := TAU * float(i) / float(count) + float(i)
		var target := Vector3(cos(angle), 0.0, sin(angle)) * (0.9 + 0.2 * float(i % 3)) * _base_scale.x
		var fly := piece.create_tween().set_parallel(true)
		fly.tween_property(piece, "position:x", target.x, 0.9)
		fly.tween_property(piece, "position:z", target.z, 0.9)
		fly.tween_property(piece, "position:y", 0.1, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		fly.chain().tween_callback(piece.queue_free)


func _find_mesh() -> MeshInstance3D:
	for child: Node in _visual.get_children():
		if child is MeshInstance3D:
			return child as MeshInstance3D
	return null
