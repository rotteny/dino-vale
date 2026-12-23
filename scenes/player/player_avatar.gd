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
	&"idle", &"walk", &"jog", &"sprint", &"jump_start", &"air", &"land", &"sit", &"dead",
]
const POSE_ANIMATIONS: Dictionary[StringName, StringName] = {
	&"idle": &"Idle", &"walk": &"Walk", &"jog": &"Jog_Fwd", &"sprint": &"Sprint",
	&"jump_start": &"Jump_Start", &"air": &"Jump", &"land": &"Jump_Land", &"sit": &"Sitting_Idle",
	&"dead": &"Death01",
}
## Do osso daqui para cima (tronco, braços, cabeça) vale a animação de cima (golpe, mira).
const UPPER_BODY_ROOT: StringName = &"spine_02"
const HAND_BONE: StringName = &"hand_r"
const SKELETON_NAME: StringName = &"Skeleton3D"
const ARROW_TOOL: StringName = &"bow"
const OFF_HAND_BONE: StringName = &"hand_l"
## Qual parte do modelo Peasant cada peça de roupa tinge (o fim do nome da malha).
const WORN_PARTS: Dictionary[StringName, EquipmentRules.Slot] = {
	&"Peasant_Body": EquipmentRules.Slot.CHEST,
	&"Peasant_Arms": EquipmentRules.Slot.CHEST,
	&"Peasant_Legs": EquipmentRules.Slot.LEGS,
	&"Peasant_Feet": EquipmentRules.Slot.FEET,
}
## Só as superfícies com este material são a roupa (o resto do braço é pele).
const WORN_MATERIAL_PREFIX: String = "MI_Peasant"
## Escudo erguido: onde fica, no espaço do corpo do boneco (frente = +Z, esquerda = +X).
const SHIELD_RAISED_AT: Vector3 = Vector3(0.16, 1.18, 0.42)
## Quanto da pose de mira vale com o arco só na mão (sem mirar).
const HELD_AIM_BLEND: float = 0.6
## Segundos em que o braço fica estendido depois de soltar a flecha.
const SHOT_POSE_TIME: float = 0.5
## Escala da arma na mão em primeira pessoa (corpo escondido).
const FIRST_PERSON_HELD_SCALE: float = 0.45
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
var _hand_left: BoneAttachment3D
var _shield_lowered: MeshInstance3D
var _shield_raised: MeshInstance3D
var _shield_item: ItemData
var _shield_is_raised: bool = false
var _shield_is_suspended: bool = false
var _worn: Dictionary[EquipmentRules.Slot, ItemData] = {}
var _body_hidden: bool = false
## Placas de ferro vestidas, uma malha por peça (criada só quando a peça é de ferro).
var _armor: Dictionary[EquipmentRules.Slot, MeshInstance3D] = {}
var _is_aiming_pose: bool = false

var _last_position: Vector3
var _has_last_position: bool = false
var _speed: float = 0.0
var _pose: StringName = &""
var _air_time: float = 0.0
var _was_grounded: bool = true
var _land_left: float = 0.0
var _aim_amount: float = 0.0
var _shot_left: float = 0.0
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


## A roupa que o boneco veste (null = a Peasant original, sem cor nova). A cor da peça
## troca a cor da roupa Peasant (a textura sai: multiplicada, a calça preta não mudaria de cor);
## pele, cabelo e olhos ficam como estão. Peça de ferro ganha também as placas (ArmorMesh).
func set_worn(chest: ItemData, legs: ItemData, feet: ItemData) -> void:
	_worn = {
		EquipmentRules.Slot.CHEST: chest,
		EquipmentRules.Slot.LEGS: legs,
		EquipmentRules.Slot.FEET: feet,
	}
	_apply_worn()


## O escudo da mão esquerda: baixo ao lado do corpo, erguido à frente (botão direito) ou
## escondido (null, ou suspenso por uma arma de duas mãos).
func set_shield(item: ItemData, raised: bool, suspended: bool) -> void:
	_shield_item = item
	_shield_is_raised = raised
	_shield_is_suspended = suspended
	_apply_shield()


## "none" (sem escudo), "hidden" (suspenso), "lowered" ou "raised". Para os testes.
func get_shield_state() -> StringName:
	if _shield_item == null:
		return &"none"
	if _shield_is_suspended:
		return &"hidden"
	return &"raised" if _shield_is_raised else &"lowered"


## A malha do escudo que está aparecendo agora (null se nenhuma).
func get_visible_shield() -> MeshInstance3D:
	for mesh: MeshInstance3D in [_shield_raised, _shield_lowered]:
		if mesh != null and mesh.visible:
			return mesh
	return null


## Esconde o corpo (não a arma nem o escudo) só neste computador: a primeira pessoa e a
## câmera colada no corpo. A sombra continua, só o desenho some.
func set_body_hidden(hidden: bool) -> void:
	_body_hidden = hidden
	_apply_body_hidden()


func is_body_hidden() -> bool:
	return _body_hidden


## O dono está mirando (botão direito com arma de disparo). Os outros recebem pela rede.
func set_aiming_pose(on: bool) -> void:
	_is_aiming_pose = on


## O material efetivo de uma parte da roupa (null se a malha não existe). Para os testes.
func get_worn_material(slot: EquipmentRules.Slot) -> BaseMaterial3D:
	for mesh in _get_body_meshes():
		if WORN_PARTS.get(_part_of(mesh), -1) != slot:
			continue
		for index in mesh.mesh.get_surface_count():
			var override := mesh.get_surface_override_material(index) as BaseMaterial3D
			if override != null:
				return override
		return mesh.mesh.surface_get_material(0) as BaseMaterial3D
	return null


## Um passo de física: decide a pose pelo movimento. Chamado pelo Player, depois de ele se mover.
func tick(delta: float) -> void:
	if _tree == null or delta <= 0.0:
		return
	var velocity := _measure_velocity(delta)
	var mounted := player.rider.is_mounted()
	_pivot.position.y = move_toward(_pivot.position.y, -mounted_drop if mounted else 0.0, delta * 2.0)
	_update_air(delta, mounted)
	var pose: StringName
	if player.is_dead():
		pose = &"dead"
	elif mounted:
		pose = &"sit"
	else:
		pose = _pick_pose(velocity)
	_set_pose(pose)
	_tree.set("parameters/Scale/scale", _get_time_scale(pose))
	_update_aim(delta)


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


## Soltou uma flecha, a pé ou na sela (improvisado: o tiro do pacote é de pistola).
func play_shot() -> void:
	if _tree == null:
		return
	_shot_left = SHOT_POSE_TIME
	_fire_action(&"Pistol_Shoot", 1.0)


## A animação de ação disparada por último (para os testes).
func get_action_animation() -> StringName:
	return _action_animation.animation if _action_animation else &""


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
		_armor.clear()
	if is_instance_valid(_shield_raised):
		_shield_raised.queue_free()
	_pose = &""
	var scene := load(PlayerAppearance.MODEL_PATHS[_gender]) as PackedScene
	_model = scene.instantiate() as Node3D
	_pivot.add_child(_model)
	var skeleton := get_skeleton()
	_build_hand(skeleton)
	_build_shield_nodes(skeleton)
	_build_animation_tree(skeleton)
	_warm_armor(skeleton)
	_apply_held_item()
	_apply_worn()
	_apply_body_hidden()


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


## Com o arco na mão, o corpo de cima fica na pose de mira (improvisada: a do pacote é de pistola),
## também na sela (as pernas seguem sentadas).
## Só segurando, a pose vem pela metade; mirando (botão direito) ela fecha, e os outros
## jogadores veem a diferença.
func _update_aim(delta: float) -> void:
	_shot_left = maxf(_shot_left - delta, 0.0)
	var wants := _held_item != null and _held_item.tool_kind == ARROW_TOOL
	var target := 0.0
	if wants:
		target = 1.0 if _is_aiming_pose or _shot_left > 0.0 else HELD_AIM_BLEND
	_aim_amount = move_toward(_aim_amount, target, delta * 6.0)
	_tree.set("parameters/Aim/blend_amount", _aim_amount)


func _apply_held_item() -> void:
	if _held_mesh == null:
		return
	_held_mesh.mesh = _held_item.world_mesh if _held_item else null
	_held_mesh.visible = _held_item != null
	if _held_item:
		_held_mesh.transform = _get_held_transform(_held_item.tool_kind)
		_apply_held_scale()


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


## As malhas do corpo (filhas diretas do esqueleto; ferramenta e escudo ficam nos encaixes).
func _get_body_meshes() -> Array[MeshInstance3D]:
	var meshes: Array[MeshInstance3D] = []
	var skeleton := get_skeleton()
	if skeleton == null:
		return meshes
	for child in skeleton.get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).mesh != null:
			meshes.append(child)
	return meshes


## "Peasant_Body" de "Male_Peasant_Body".
func _part_of(mesh: MeshInstance3D) -> StringName:
	var parts := String(mesh.name).split("_")
	return StringName("_".join(parts.slice(maxi(parts.size() - 2, 0))))


func _apply_worn() -> void:
	for mesh in _get_body_meshes():
		var slot: int = WORN_PARTS.get(_part_of(mesh), -1)
		if slot < 0:
			continue
		var worn := _worn.get(slot) as ItemData
		for index in mesh.mesh.get_surface_count():
			var base := mesh.mesh.surface_get_material(index) as BaseMaterial3D
			if base == null or not base.resource_name.begins_with(WORN_MATERIAL_PREFIX):
				continue
			if worn == null:
				mesh.set_surface_override_material(index, null)
				continue
			var tinted := base.duplicate() as BaseMaterial3D
			# A cor multiplica a textura, e a Peasant é escura (calça preta): só tinge de verdade sem ela.
			tinted.albedo_texture = null
			tinted.albedo_color = worn.worn_tint
			mesh.set_surface_override_material(index, tinted)
	_apply_armor()


## Monta as placas de ferro já no carregamento do modelo: ficam no cache do ArmorMesh e a
## primeira vez que a armadura aparece não trava o jogo.
func _warm_armor(skeleton: Skeleton3D) -> void:
	for slot: EquipmentRules.Slot in [EquipmentRules.Slot.CHEST, EquipmentRules.Slot.LEGS, EquipmentRules.Slot.FEET]:
		var covered := _get_covered_meshes(slot)
		if not covered.is_empty():
			ArmorMesh.build(skeleton, covered, slot, String(_gender))


## As malhas da roupa que a peça `slot` cobre (a primeira é a da própria peça: é a pele dela
## que a placa usa). O cinto passa por cima da barra da túnica e a caneleira, do cano da bota:
## sem essas malhas no ajuste, elas furavam a chapa.
func _get_covered_meshes(slot: EquipmentRules.Slot) -> Array[MeshInstance3D]:
	var covered: Array[MeshInstance3D] = []
	covered.assign(_get_body_meshes().filter(
		func(mesh: MeshInstance3D) -> bool: return WORN_PARTS.get(_part_of(mesh), -1) == slot))
	if slot == EquipmentRules.Slot.LEGS and not covered.is_empty():
		covered.append_array(_get_body_meshes().filter(
			func(mesh: MeshInstance3D) -> bool: return _part_of(mesh) in [&"Peasant_Body", &"Peasant_Feet"]))
	return covered


## Põe (ou tira) as placas das peças de ferro. A malha é pronta e dividida entre os
## jogadores; aqui só entra o nó que a veste neste esqueleto.
func _apply_armor() -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	for slot: EquipmentRules.Slot in [EquipmentRules.Slot.CHEST, EquipmentRules.Slot.LEGS, EquipmentRules.Slot.FEET]:
		var worn := _worn.get(slot) as ItemData
		var plated := worn != null and worn.world_mesh is GearMesh and (worn.world_mesh as GearMesh).plated
		if not plated:
			if _armor.has(slot):
				_armor[slot].free()
				_armor.erase(slot)
			continue
		if _armor.has(slot):
			continue
		var covered := _get_covered_meshes(slot)
		if covered.is_empty():
			continue
		var armor := MeshInstance3D.new()
		armor.name = "Armor%d" % slot
		armor.mesh = ArmorMesh.build(skeleton, covered, slot, String(_gender))
		armor.skin = covered[0].skin
		skeleton.add_child(armor)
		armor.skeleton = NodePath("..")
		_armor[slot] = armor
	_apply_body_hidden()


func _apply_body_hidden() -> void:
	var mode := GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if _body_hidden else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for mesh in _get_body_meshes():
		mesh.cast_shadow = mode
	_apply_held_scale()


func _build_shield_nodes(skeleton: Skeleton3D) -> void:
	_hand_left = BoneAttachment3D.new()
	_hand_left.name = "OffHandAttachment"
	_hand_left.bone_name = OFF_HAND_BONE
	skeleton.add_child(_hand_left)
	_shield_lowered = MeshInstance3D.new()
	_shield_lowered.name = "ShieldLowered"
	_hand_left.add_child(_shield_lowered)
	_shield_raised = MeshInstance3D.new()
	_shield_raised.name = "ShieldRaised"
	_shield_raised.position = SHIELD_RAISED_AT
	_pivot.add_child(_shield_raised)
	_apply_shield()


func _apply_shield() -> void:
	if _shield_lowered == null:
		return
	var shown := _shield_item != null and not _shield_is_suspended
	var mesh: Mesh = _shield_item.world_mesh if _shield_item != null else null
	_shield_lowered.mesh = mesh
	_shield_raised.mesh = mesh
	_shield_lowered.visible = shown and not _shield_is_raised
	_shield_raised.visible = shown and _shield_is_raised
	# Escudo baixo: disco de lado, rente à perna, com a face para fora.
	_shield_lowered.transform = Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(0.0, 0.1, 0.0))


## Em primeira pessoa a câmera fica na cabeça e a arma na mão ocuparia metade da tela:
## ela encolhe (só no dono; o osso e a pegada seguem iguais) para deixar a mira livre.
func _apply_held_scale() -> void:
	if _held_mesh == null:
		return
	_held_mesh.transform.basis = _held_mesh.transform.basis.orthonormalized() * Basis.from_scale(Vector3.ONE * (FIRST_PERSON_HELD_SCALE if _body_hidden else 1.0))
