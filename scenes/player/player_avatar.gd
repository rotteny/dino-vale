class_name PlayerAvatar
extends Node3D
## O boneco humano do jogador: modelo, animações e a ferramenta na mão.
##
## Só apresentação. A regra do jogo (movimento, golpe, vida) é do Player, que avisa
## o boneco: `tick` a cada passo de física, `play_swing` no golpe, `on_health_changed`
## na vida e `set_held_item` na ferramenta equipada.
##
## O que se anima vem do que já existe em todos os computadores: a posição (que dá a
## velocidade), `net_grounded`, a montaria e a ferramenta equipada. Por isso os outros
## jogadores veem o mesmo boneco sem nada a mais na rede.
##
## Num servidor dedicado o boneco fica desligado (set_enabled): nada é carregado nem animado.
##
## Os modelos olham para +Z e o jogo usa -Z como frente; o nó Pivot gira meia volta.

## Poses de corpo inteiro, na ordem dos encaixes do nó de transição.
const POSES: Array[StringName] = [
	&"idle", &"walk", &"jog", &"sprint", &"jump_start", &"air", &"land", &"sit",
]
const POSE_ANIMATIONS: Dictionary[StringName, StringName] = {
	&"idle": &"Idle", &"walk": &"Walk", &"jog": &"Jog_Fwd", &"sprint": &"Sprint",
	&"jump_start": &"Jump_Start", &"air": &"Jump", &"land": &"Jump_Land", &"sit": &"Sitting_Idle",
}
## Do osso daqui para cima (tronco, braços, cabeça) vale a animação de cima (golpe, mira).
const UPPER_BODY_ROOT: StringName = &"spine_02"
const HAND_BONE: StringName = &"hand_r"
const SKELETON_NAME: StringName = &"Skeleton3D"
const ARROW_TOOL: StringName = &"bow"
## Passo entre uma pose e outra, em segundos.
const CROSSFADE: float = 0.18
## Tempo no ar antes de valer a pose de queda (ignora um solo que falha por um passo).
const AIR_DELAY: float = 0.12
## Quanto da subida de um pulo mostra a pose de impulso, em segundos.
const JUMP_START_TIME: float = 0.3
const JUMP_RISE_SPEED: float = 1.0
## Só uma queda mais longa que isto mostra a aterrissagem.
const LAND_MIN_AIR_TIME: float = 0.45
const LAND_DURATION: float = 0.3
## Mais longe que isto num passo é teleporte, e não corrida.
const TELEPORT_DISTANCE: float = 3.0
## Corte do chão pelo qual não conta velocidade nenhuma, em m/s.
const MOVE_THRESHOLD: float = 0.3
## Abaixo disto anda; acima, corre; acima do último, corre forte.
const WALK_LIMIT: float = 2.5
const SPRINT_LIMIT: float = 5.5

@export var player: Player
@export_group("Passo")
## Velocidade em que cada animação, no ritmo original, não escorrega no chão. O ritmo
## toca mais rápido ou mais lento em proporção à velocidade real do jogador.
@export var walk_native_speed: float = 0.9
@export var jog_native_speed: float = 5.7
@export var sprint_native_speed: float = 8.5
@export_group("Montaria")
## Quanto o boneco desce na sela, para as pernas não atravessarem tanto o dino.
@export var mounted_drop: float = 0.05

var _gender: StringName = PlayerAppearance.DEFAULT
var _enabled: bool = true
var _model: Node3D
var _tree: AnimationTree
var _action_animation: AnimationNodeAnimation
var _hand: BoneAttachment3D
var _held_mesh: MeshInstance3D
var _held_item: ItemData

var _last_position: Vector3
var _has_last_position: bool = false
var _speed: float = 0.0
var _pose: StringName = &""
var _air_time: float = 0.0
var _was_grounded: bool = true
var _land_left: float = 0.0
var _aim_amount: float = 0.0
var _last_health: float = -1.0
var _punch_index: int = 0

@onready var _pivot: Node3D = $Pivot


## Liga ou desliga o boneco. Desligado (servidor dedicado, que ninguém vê), nada é
## carregado nem animado. Deve vir antes de set_gender.
func set_enabled(on: bool) -> void:
	_enabled = on
	visible = on


## Escolhe o modelo (masculino ou feminino). Valor desconhecido vira o padrão.
func set_gender(value: StringName) -> void:
	_gender = PlayerAppearance.sanitize(value)
	if _enabled and is_inside_tree():
		_build_model()


func get_gender() -> StringName:
	return _gender


## A ferramenta que está na mão (null = mão livre).
func set_held_item(item: ItemData) -> void:
	_held_item = item
	_apply_held_item()


## Um passo de física: decide a pose pelo movimento. Chamado pelo Player, depois de ele se mover.
func tick(delta: float) -> void:
	if _tree == null or delta <= 0.0:
		return
	var velocity := _measure_velocity(delta)
	var mounted := player.rider.is_mounted()
	_pivot.position.y = move_toward(_pivot.position.y, -mounted_drop if mounted else 0.0, delta * 2.0)
	_update_air(delta, mounted)
	var pose := &"sit" if mounted else _pick_pose(velocity)
	_set_pose(pose)
	_tree.set("parameters/Scale/scale", _get_time_scale(pose))
	_update_aim(delta, mounted)


## Golpe com a ferramenta equipada (ou soco, com a mão livre). Toca no corpo de cima,
## e as pernas seguem andando.
func play_swing() -> void:
	if _tree == null or player.rider.is_mounted():
		return
	if _held_item == null:
		_punch_index += 1
		_fire_action(&"Punch_Cross" if _punch_index % 2 == 0 else &"Punch_Jab", 1.8)
	else:
		_fire_action(&"Sword_Attack", 2.0)


## Vida mudou: uma queda mostra o tranco do dano; cura e vida cheia ao renascer, não.
func on_health_changed(current: float, _maximum: float) -> void:
	if _last_health >= 0.0 and current < _last_health - 0.01 and current > 0.0 and _tree != null:
		_fire_action(&"Hit_Chest", 1.0)
	_last_health = current


## Pose de corpo inteiro tocando agora (para os testes).
func get_pose() -> StringName:
	return _pose


func is_aiming() -> bool:
	return _aim_amount > 0.5


func get_skeleton() -> Skeleton3D:
	return _model.find_child(SKELETON_NAME, true, false) as Skeleton3D if _model else null


func get_held_mesh() -> MeshInstance3D:
	return _held_mesh


func get_animation_tree() -> AnimationTree:
	return _tree


func _build_model() -> void:
	if _model:
		_model.queue_free()
		_model = null
		_tree = null
	_pose = &""
	var scene := load(PlayerAppearance.MODEL_PATHS[_gender]) as PackedScene
	_model = scene.instantiate() as Node3D
	_pivot.add_child(_model)
	var skeleton := get_skeleton()
	_build_hand(skeleton)
	_build_animation_tree(skeleton)
	_apply_held_item()


func _build_hand(skeleton: Skeleton3D) -> void:
	_hand = BoneAttachment3D.new()
	_hand.name = "HandAttachment"
	_hand.bone_name = HAND_BONE
	skeleton.add_child(_hand)
	_held_mesh = MeshInstance3D.new()
	_held_mesh.name = "HeldTool"
	_held_mesh.visible = false
	_hand.add_child(_held_mesh)


func _build_animation_tree(skeleton: Skeleton3D) -> void:
	var animation_player := AnimationPlayer.new()
	animation_player.name = "AnimationPlayer"
	_model.add_child(animation_player)
	animation_player.root_node = NodePath("..")
	animation_player.add_animation_library(&"", PlayerAnimations.build_library())
	_tree = AnimationTree.new()
	_tree.name = "AnimationTree"
	_model.add_child(_tree)
	_tree.root_node = NodePath("..")
	_tree.anim_player = _tree.get_path_to(animation_player)
	_tree.tree_root = _make_blend_tree(_get_upper_body_paths(skeleton))
	_tree.active = true


## Caminhos dos trilhos de cada osso do corpo de cima, como o filtro dos nós pede.
func _get_upper_body_paths(skeleton: Skeleton3D) -> Array[NodePath]:
	var paths: Array[NodePath] = []
	var skeleton_path := _model.get_path_to(skeleton)
	var pending: Array[int] = [skeleton.find_bone(UPPER_BODY_ROOT)]
	while not pending.is_empty():
		var bone: int = pending.pop_back()
		paths.append(NodePath("%s:%s" % [skeleton_path, skeleton.get_bone_name(bone)]))
		pending.append_array(skeleton.get_bone_children(bone))
	return paths


## Pose de corpo inteiro (com troca suave) -> ritmo -> mira (corpo de cima) -> golpe (corpo de cima).
func _make_blend_tree(upper_body: Array[NodePath]) -> AnimationNodeBlendTree:
	var blend := AnimationNodeBlendTree.new()
	var poses := AnimationNodeTransition.new()
	poses.input_count = POSES.size()
	poses.xfade_time = CROSSFADE
	blend.add_node(&"Poses", poses)
	for index in POSES.size():
		poses.set_input_name(index, POSES[index])
		_add_animation(blend, "Pose_" + POSES[index], POSE_ANIMATIONS[POSES[index]], &"Poses", index)
	blend.add_node(&"Scale", AnimationNodeTimeScale.new())
	blend.connect_node(&"Scale", 0, &"Poses")
	var aim := AnimationNodeBlend2.new()
	_set_filter(aim, upper_body)
	blend.add_node(&"Aim", aim)
	blend.connect_node(&"Aim", 0, &"Scale")
	_add_animation(blend, "AimPose", &"Pistol_Aim_Neutral", &"Aim", 1)
	var action := AnimationNodeOneShot.new()
	_set_filter(action, upper_body)
	action.fadein_time = 0.08
	action.fadeout_time = 0.2
	blend.add_node(&"Action", action)
	blend.connect_node(&"Action", 0, &"Aim")
	blend.add_node(&"ActionScale", AnimationNodeTimeScale.new())
	_action_animation = _add_animation(blend, "ActionAnimation", &"Hit_Chest", &"ActionScale", 0)
	blend.connect_node(&"Action", 1, &"ActionScale")
	blend.connect_node(&"output", 0, &"Action")
	return blend


func _add_animation(
	blend: AnimationNodeBlendTree, node_name: String, animation: StringName, target: StringName, port: int
) -> AnimationNodeAnimation:
	var node := AnimationNodeAnimation.new()
	node.animation = animation
	blend.add_node(StringName(node_name), node)
	blend.connect_node(target, port, StringName(node_name))
	return node


func _set_filter(node: AnimationNode, paths: Array[NodePath]) -> void:
	node.filter_enabled = true
	for path in paths:
		node.set_filter_path(path, true)


func _fire_action(animation: StringName, time_scale: float) -> void:
	_action_animation.animation = animation
	_tree.set("parameters/ActionScale/scale", time_scale)
	_tree.set("parameters/Action/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


## Velocidade do corpo pelo deslocamento de um passo para o outro. Funciona igual
## no dono e nos outros computadores, onde a posição chega pela rede.
func _measure_velocity(delta: float) -> Vector3:
	var position := player.global_position
	var velocity := Vector3.ZERO
	if _has_last_position and position.distance_to(_last_position) < TELEPORT_DISTANCE:
		velocity = (position - _last_position) / delta
	_last_position = position
	_has_last_position = true
	return velocity


func _update_air(delta: float, mounted: bool) -> void:
	var grounded := mounted or player.net_grounded
	if grounded:
		if not _was_grounded and _air_time > LAND_MIN_AIR_TIME:
			_land_left = LAND_DURATION
		_air_time = 0.0
	else:
		_air_time += delta
		_land_left = 0.0
	_was_grounded = grounded
	_land_left = maxf(_land_left - delta, 0.0)


func _pick_pose(velocity: Vector3) -> StringName:
	if _air_time > 0.0:
		if _air_time < JUMP_START_TIME and velocity.y > JUMP_RISE_SPEED:
			return &"jump_start"
		if _air_time >= AIR_DELAY:
			return &"air"
	if _land_left > 0.0:
		return &"land"
	var horizontal := Vector2(velocity.x, velocity.z).length()
	# Suaviza, para a pose não piscar entre andar e correr perto do limite.
	_speed = lerpf(_speed, horizontal, 0.35)
	if _speed < MOVE_THRESHOLD:
		return &"idle"
	if _speed < WALK_LIMIT:
		return &"walk"
	return &"jog" if _speed < SPRINT_LIMIT else &"sprint"


func _set_pose(pose: StringName) -> void:
	if pose == _pose:
		return
	_pose = pose
	_tree.set("parameters/Poses/transition_request", String(pose))


## O ritmo do passo acompanha a velocidade real: mais depressa, mais passos.
func _get_time_scale(pose: StringName) -> float:
	match pose:
		&"walk":
			return clampf(_speed / walk_native_speed, 0.6, 2.2)
		&"jog":
			return clampf(_speed / jog_native_speed, 0.55, 1.6)
		&"sprint":
			return clampf(_speed / sprint_native_speed, 0.8, 1.6)
		&"jump_start":
			return 2.0
		&"land":
			return 3.0
	return 1.0


## Com o arco na mão, o corpo de cima fica na pose de mira (improvisada: a do pacote é de pistola).
func _update_aim(delta: float, mounted: bool) -> void:
	var wants := _held_item != null and _held_item.tool_kind == ARROW_TOOL and not mounted
	_aim_amount = move_toward(_aim_amount, 1.0 if wants else 0.0, delta * 6.0)
	_tree.set("parameters/Aim/blend_amount", _aim_amount)


func _apply_held_item() -> void:
	if _held_mesh == null:
		return
	_held_mesh.mesh = _held_item.world_mesh if _held_item else null
	_held_mesh.visible = _held_item != null
	if _held_item:
		_held_mesh.transform = _get_held_transform(_held_item.tool_kind)


## Posição da ferramenta na mão, no espaço do osso da mão direita.
## No osso da mão, Y aponta pelos dedos e Z atravessa o punho (do mindinho ao indicador).
## O cabo da ferramenta (eixo Y da malha) vai em Z, para passar pelo punho; a lâmina
## (eixo X da malha) vai pelos dedos, e a ferramenta fica com a cabeça à frente.
func _get_held_transform(kind: StringName) -> Transform3D:
	var basis := Basis(Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0))
	# O punho fica um pouco além do osso, no rumo dos dedos e para o lado da palma.
	var fist := Vector3(-0.03, 0.06, 0.0)
	# Em arma de cabo longo a mão segura perto da ponta de baixo; o arco, no meio.
	var grip_along_handle := 0.0 if kind == ARROW_TOOL else 0.2
	return Transform3D(basis, fist + basis.y * grip_along_handle)
