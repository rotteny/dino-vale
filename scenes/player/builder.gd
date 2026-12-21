class_name Builder
extends Node3D
## Instala construções a partir de kits: fogueira, comedouro, serraria, galinheiro e panela.
##
## Fluxo: criar e instalar são coisas separadas. A receita (menu do Tab) só gera um
## kit no inventário. Para instalar, o jogador escolhe o kit (botão do Tab ou atalho), entra no
## "modo de posicionamento" e vê uma prévia translúcida que segue a mira:
## verde onde cabe, vermelha onde não cabe. Roda do mouse, Q e E giram a prévia;
## clique confirma; botão direito ou Esc cancela.
##
## O dono do jogador confere antes, para avisar na hora, e pede. Quem hospeda
## confere de novo (espaço, distância e se há o kit), gasta 1 kit e avisa o mundo,
## que coloca a construção.

signal structure_built(scene: PackedScene, at: Vector3, yaw: float)
## Emitido quando não deu para construir, com a chave do texto do motivo.
signal build_failed(reason_key: String)
## O modo de posicionamento começou ou terminou (confirmou, cancelou ou faltou material).
signal placement_started(kit: ItemData)
signal placement_ended

## Camada de física "world".
const WORLD_MASK: int = 1
## Camadas "world" e "dino": o que impede uma construção.
const OBSTACLE_MASK: int = 9
## Quanto cada passo de rotação gira a construção, em graus.
const ROTATE_STEP_DEGREES: float = 15.0
## Distância máxima, em metros, entre o jogador e o ponto que ele pede para construir.
## Folgada em relação a placement_max_distance por causa do atraso da rede.
const MAX_REQUEST_DISTANCE: float = 7.0
## Tempo, em ms, em que o jogador ainda é considerado "ocupado" depois de sair do
## modo. Sem isso, o A do controle que confirma também faria o personagem pular.
const AFTERGLOW_MSEC: int = 200

const GHOST_OK_COLOR := Color(0.2, 0.9, 0.3, 0.45)
const GHOST_BLOCKED_COLOR := Color(0.95, 0.2, 0.15, 0.45)

## Atalho de teclado de cada kit (ação do Input Map), pelo id do item.
const SHORTCUTS: Dictionary[StringName, StringName] = {
	&"kit_campfire": &"build_campfire",
	&"kit_feeder": &"build_feeder",
	&"kit_sawmill": &"build_sawmill",
	&"kit_henhouse": &"build_henhouse",
	&"kit_cooking_pot": &"build_cooking_pot",
}

@export var player: Player
## Distância mínima e máxima do jogador até a prévia, em metros.
@export var placement_min_distance: float = 1.2
@export var placement_max_distance: float = 4.0
## Raio livre necessário em volta da construção.
@export var clearance: float = 0.5

## Kit que está sendo posicionado, ou null fora do modo.
var _placing: ItemData
## Giro da prévia em graus, de 0 a 360.
var _yaw_degrees: float = 0.0
## Estado da última conferência: se cabe e onde fica o chão.
var _placement_ok: bool = false
var _placement_ground: Vector3 = Vector3.ZERO
var _ghost: Node3D
var _ghost_material: StandardMaterial3D
var _ended_msec: int = -AFTERGLOW_MSEC


func _ready() -> void:
	if not is_multiplayer_authority():
		set_process_input(false)
		set_process_unhandled_input(false)
	# A prévia só precisa ser atualizada durante o modo de posicionamento.
	set_physics_process(false)


func _physics_process(_delta: float) -> void:
	update_placement()


func _exit_tree() -> void:
	_clear_ghost()


## Atalhos F, G, H, J e K: instalam o kit correspondente. Sem o kit, só avisam:
## criar é no inventário (Tab), nunca escondido dentro do atalho.
func _unhandled_input(event: InputEvent) -> void:
	if is_placing() or player.is_menu_open():
		return
	for kit_id in SHORTCUTS:
		if event.is_action_pressed(SHORTCUTS[kit_id]):
			use_shortcut(Catalog.get_item(kit_id))
			return


## O que o atalho de um kit faz: instala se tem o kit; senão manda criar.
func use_shortcut(kit: ItemData) -> void:
	if player.inventory.get_amount(kit) > 0:
		start_placement(kit)
	else:
		var recipe := Catalog.find_recipe_for(kit)
		var has_materials := recipe != null and player.inventory.has_items(recipe.ingredients)
		build_failed.emit("NOTICE_CRAFT_FIRST" if has_materials else "NOTICE_NO_KIT")


## Nome da ação de atalho do kit, ou vazio se não tiver.
static func get_shortcut_action(kit: ItemData) -> StringName:
	return SHORTCUTS.get(kit.id, &"")


## Nome da tecla do atalho do kit (lido do Input Map), ou "?" se não tiver.
static func get_shortcut_key_name(kit: ItemData) -> String:
	var action := get_shortcut_action(kit)
	if action == &"" or not InputMap.has_action(action):
		return "?"
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			return OS.get_keycode_string((event as InputEventKey).physical_keycode)
	return "?"


## Durante o posicionamento, ele usa _input (que roda antes de tudo) para
## "engolir" o clique, o Esc e as teclas de giro: assim o clique que confirma
## não vira golpe, nem o Esc solta o mouse.
func _input(event: InputEvent) -> void:
	if not is_placing():
		return
	if event.is_action_pressed("build_confirm"):
		confirm_placement()
	elif event.is_action_pressed("build_cancel"):
		cancel_placement()
	elif event.is_action_pressed("build_rotate_left", true):
		rotate_placement(-1)
	elif event.is_action_pressed("build_rotate_right", true):
		rotate_placement(1)
	else:
		return
	get_viewport().set_input_as_handled()


func is_placing() -> bool:
	return _placing != null


## Verdadeiro durante o posicionamento e por um instante depois dele.
func is_input_locked() -> bool:
	return is_placing() or Time.get_ticks_msec() - _ended_msec < AFTERGLOW_MSEC


## O kit que está sendo posicionado (null fora do modo).
func get_placing_kit() -> ItemData:
	return _placing


func get_yaw_degrees() -> float:
	return _yaw_degrees


## A prévia cabe no ponto onde está agora?
func is_placement_ok() -> bool:
	return _placement_ok


## A prévia (nula fora do modo). Só para quem precisa conferir ou testar.
func get_ghost() -> Node3D:
	return _ghost


## Entra no modo de posicionamento de um kit que o jogador tem no inventário.
func start_placement(kit: ItemData) -> void:
	if kit == null or kit.placed_scene == null:
		return
	if player.inventory.get_amount(kit) < 1:
		build_failed.emit("NOTICE_NO_KIT")
		return
	cancel_placement()
	# Fecha qualquer menu e prende o mouse de novo: a mira volta a mandar.
	player.set_menu_open(false)
	_placing = kit
	_yaw_degrees = 0.0
	_placement_ok = false
	_make_ghost(kit.placed_scene)
	set_physics_process(true)
	update_placement()
	placement_started.emit(kit)


## Sai do modo sem construir nada.
func cancel_placement() -> void:
	if not is_placing():
		return
	_placing = null
	_ended_msec = Time.get_ticks_msec()
	set_physics_process(false)
	_clear_ghost()
	placement_ended.emit()


## Gira a prévia um passo: -1 para a esquerda, 1 para a direita.
func rotate_placement(direction: int) -> void:
	if not is_placing():
		return
	_yaw_degrees = fposmod(_yaw_degrees + ROTATE_STEP_DEGREES * signf(direction), 360.0)
	_ghost.rotation.y = deg_to_rad(_yaw_degrees)


## Leva a prévia ao ponto da mira e confere se cabe.
func update_placement() -> void:
	if is_placing():
		set_placement_spot(_get_aim_spot())


## Coloca a prévia num ponto (a posição do chão sob ele, se houver) e a pinta de
## verde ou vermelho. Público para o teste poder escolher o ponto.
func set_placement_spot(spot: Vector3) -> void:
	if not is_placing():
		return
	var ground := _find_free_ground_at(spot)
	_placement_ok = not ground.is_empty()
	if _placement_ok:
		_placement_ground = ground.position
	# Sem chão livre, a prévia fica onde a mira apontou, só que vermelha.
	_ghost.global_position = _placement_ground if _placement_ok else spot
	_ghost.rotation.y = deg_to_rad(_yaw_degrees)
	_ghost_material.albedo_color = GHOST_OK_COLOR if _placement_ok else GHOST_BLOCKED_COLOR


## Confirma o ponto atual: pede a instalação ao host e sai do modo.
## Cancelar (ou não confirmar) nunca gasta o kit.
func confirm_placement() -> void:
	if not is_placing():
		return
	var kit := _placing
	if player.inventory.get_amount(kit) < 1:
		build_failed.emit("NOTICE_NO_KIT")
		cancel_placement()
		return
	if not _placement_ok:
		# Continua no modo: o jogador só precisa mover a prévia para um lugar livre.
		build_failed.emit("NOTICE_NO_SPACE")
		return
	_request_build.rpc_id(1, kit.id, _placement_ground, deg_to_rad(_yaw_degrees))
	cancel_placement()


## Quem hospeda confere tudo de novo: o pedido veio da rede e não é confiável.
## O kit é identificado pelo id do item (curto e estável), nunca por caminho.
@rpc("authority", "call_local", "reliable")
func _request_build(kit_id: StringName, spot: Vector3, yaw: float) -> void:
	if not multiplayer.is_server() or not spot.is_finite() or not is_finite(yaw):
		return
	var kit := Catalog.find_item(kit_id)
	if kit == null or kit.placed_scene == null:
		return
	# Não aceita construir longe do jogador (só na horizontal; altura é do chão).
	var offset := spot - player.global_position
	offset.y = 0.0
	if offset.length() > MAX_REQUEST_DISTANCE:
		return
	var ground := _find_free_ground_at(spot)
	var cost: Dictionary[ItemData, int] = {kit: 1}
	if not ground.is_empty() and player.inventory.spend(cost):
		structure_built.emit(kit.placed_scene, ground.position, wrapf(yaw, -PI, PI))


## O ponto do chão onde a mira aponta, a no mínimo e no máximo tantos metros do jogador.
func _get_aim_spot() -> Vector3:
	var offset := player.get_aim_point() - global_position
	offset.y = 0.0
	if offset.length() < 0.01:
		offset = player.get_facing()
	var distance := clampf(offset.length(), placement_min_distance, placement_max_distance)
	return global_position + offset.normalized() * distance


## O chão neste ponto, ou vazio se não couber uma construção ali.
func _find_free_ground_at(spot: Vector3) -> Dictionary:
	var ground := _find_ground(spot)
	# O corpo de um dino é chão para pisar, mas não para construir.
	if ground.is_empty() or ground.collider is Dino or not _is_clear(ground.position):
		return {}
	return ground


## Lança um raio para baixo e devolve o ponto do chão, ou vazio se não houver.
func _find_ground(spot: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(
		spot + Vector3.UP, spot + Vector3.DOWN, WORLD_MASK
	)
	return get_world_3d().direct_space_state.intersect_ray(query)


func _is_clear(ground: Vector3) -> bool:
	var shape := SphereShape3D.new()
	shape.radius = clearance
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	# Um pouco acima do chão, para o próprio chão não contar como obstáculo.
	query.transform.origin = ground + Vector3.UP * (clearance + 0.1)
	query.collision_mask = OBSTACLE_MASK
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## Monta a prévia copiando só as malhas da cena da construção.
##
## Instanciar a cena inteira e colocá-la na árvore rodaria os scripts dela: ela
## entraria nos grupos de postos e comedouros, teria colisão e seria sincronizada
## pela rede. Por isso a cena é instanciada FORA da árvore (os scripts não rodam),
## só as malhas são copiadas para a prévia e a cópia é descartada.
func _make_ghost(scene: PackedScene) -> void:
	_clear_ghost()
	_ghost_material = StandardMaterial3D.new()
	_ghost_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_material.albedo_color = GHOST_BLOCKED_COLOR
	_ghost = Node3D.new()
	_ghost.name = "PlacementGhost"
	# top_level: a prévia fica no mundo, não anda junto com o jogador.
	_ghost.top_level = true
	var source := scene.instantiate() as Node3D
	_copy_meshes(source, source, _ghost)
	source.free()
	add_child(_ghost)


## Copia as malhas de "node" (e dos filhos) para "target", mantendo a posição
## de cada uma em relação à raiz da cena.
func _copy_meshes(node: Node, root: Node3D, target: Node3D) -> void:
	for child in node.get_children():
		var mesh_node := child as MeshInstance3D
		if mesh_node and mesh_node.mesh:
			var copy := MeshInstance3D.new()
			copy.mesh = mesh_node.mesh
			copy.transform = _get_transform_in(mesh_node, root)
			copy.material_override = _ghost_material
			copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			target.add_child(copy)
		_copy_meshes(child, root, target)


## Posição, giro e escala de um nó em relação à raiz da cena.
func _get_transform_in(node: Node3D, root: Node3D) -> Transform3D:
	var result := Transform3D.IDENTITY
	var current := node
	while current != root and current != null:
		result = current.transform * result
		current = current.get_parent() as Node3D
	return result


func _clear_ghost() -> void:
	if is_instance_valid(_ghost):
		_ghost.queue_free()
	_ghost = null
