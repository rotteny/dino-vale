class_name ThatchDoor
extends Structure
## Porta de palha ou de madeira (a cena escolhe). Aberta, o vão de 1,2 m fica livre; fechada, a folha bloqueia.
##
## Qualquer jogador abre e fecha. Quem hospeda decide e `open` é replicado e salvo.
## Dino não abre porta: para ele é parede, a menos que alguém a deixe aberta.

## Folga do vão: a caixa onde ninguém pode estar para a porta fechar.
const GAP_SIZE: Vector3 = Vector3(1.2, 2.0, 0.5)
## Camadas "player" e "dino".
const BODY_MASK: int = 10
## Quanto a folha gira ao abrir, em graus.
const OPEN_DEGREES: float = 100.0

## Cor da rampa de fora (a da palha por padrão; a porta de madeira põe a dela).
@export var ramp_color: Color = Color(0.74, 0.62, 0.34)

## Aberta ou fechada. Replicado pela rede; o setter liga ou desliga a colisão.
var open: bool = false:
	set(value):
		open = value
		_apply_open()

@onready var _leaf_shape: CollisionShape3D = $LeafShape
@onready var _leaf: Node3D = $Leaf


func _ready() -> void:
	# Quer saber quando outra peça entra ou sai (a rampa de fora depende das vizinhas).
	add_to_group(StructureRules.LISTENER_GROUP)
	_apply_open()


func get_save_data() -> Dictionary:
	var data := super.get_save_data()
	data["open"] = open
	return data


func load_save_data(data: Dictionary) -> void:
	super.load_save_data(data)
	if data.get("open", false) is bool:
		open = data["open"]


func get_inherited_state() -> Dictionary:
	var data := super.get_inherited_state()
	data["open"] = open
	return data


func get_prompt() -> String:
	return tr("PROMPT_DOOR_CLOSE" if open else "PROMPT_DOOR_OPEN")


## Só quem hospeda chega aqui. Fechar com alguém no vão é recusado.
func toggle(player: Player) -> void:
	if open and _has_body_in_gap():
		player.send_activity(&"warn", "LOG_STRUCT_DOOR_BLOCKED")
		return
	open = not open


## Tem jogador ou dino dentro do vão da porta?
func _has_body_in_gap() -> bool:
	var shape := BoxShape3D.new()
	shape.size = GAP_SIZE
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, GAP_SIZE.y / 2.0, 0.0))
	query.collision_mask = BODY_MASK
	return not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _apply_open() -> void:
	if not is_node_ready():
		return
	# Mudar a física no meio de um passo da simulação dá erro: espera o fim dele.
	_leaf_shape.set_deferred("disabled", open)
	_leaf.rotation_degrees.y = OPEN_DEGREES if open else 0.0


# ---- Rampa -------------------------------------------------------------------
# A fundação é alta. A porta numa borda EXTERNA (só um lado tem piso) ganha uma rampa
# para o chão do lado de fora, parte da própria porta: sem peça nem custo. Quando um
# piso é instalado do lado de fora, ela some; se o piso sair, volta.

const RAMP_GROUP: StringName = &"door_ramps"
## Camadas "resource" (árvore, pedra) e "structure": o que atrapalha o espaço da rampa.
const RAMP_BLOCK_MASK: int = 48
const RAMP_MIN_LENGTH: float = 0.8
const RAMP_THICKNESS: float = 0.3

var _ramp: StaticBody3D
var _ramp_pending: bool = false
var _ramp_report_sent: bool = false
## "none" (sem rampa: porta interna), "full", "short" ou "blocked" (sem espaço). Para teste e aviso.
var ramp_state: StringName = &"none"
var ramp_length: float = 0.0


## Até onde (em metros, no plano) uma peça que entra ou sai pode mudar a rampa desta porta:
## as duas células da borda e o espaço da rampa. Começa infinito para a primeira conta sempre rodar.
var _reach: float = INF


func on_pieces_changed(changed: PackedVector3Array = PackedVector3Array()) -> void:
	if _ramp_pending:
		return
	# Peça longe demais não muda a rampa: sem este corte, cada peça posta refazia a rampa
	# de todas as portas do mundo.
	if not changed.is_empty() and not _is_any_within_reach(changed):
		return
	_ramp_pending = true
	_update_ramp.call_deferred()


func _is_any_within_reach(points: PackedVector3Array) -> bool:
	var here := Vector2(global_position.x, global_position.z)
	var reach_squared := _reach * _reach
	for point in points:
		if here.distance_squared_to(Vector2(point.x, point.z)) <= reach_squared:
			return true
	return false


func has_ramp() -> bool:
	return is_instance_valid(_ramp) and _ramp.visible


func _update_ramp() -> void:
	_ramp_pending = false
	if not is_inside_tree():
		return
	var outside := _find_outside_dir()
	if outside == Vector3.ZERO:
		_reach = StructureRules.CELL * 3.0
		_set_ramp(null, 0.0, 0.0, Vector3.ZERO)
		ramp_state = &"none"
		return
	var top := global_position.y + StructureRules.FLOOR_HEIGHT
	var tan_max := tan(deg_to_rad(StructureRules.RAMP_MAX_DEGREES))
	var spot := global_position + outside * 1.0
	var drop := maxf(top - StructureRules._ground_at(self, spot, top), 0.05)
	var length := maxf(drop / tan_max, RAMP_MIN_LENGTH)
	# Refaz a conta no ponto onde a rampa de fato termina.
	spot = global_position + outside * length
	drop = maxf(top - StructureRules._ground_at(self, spot, top), 0.05)
	length = maxf(drop / tan_max, RAMP_MIN_LENGTH)
	_reach = length + StructureRules.CELL * 3.0
	var state: StringName = &"full"
	var usable := length
	while usable >= RAMP_MIN_LENGTH and not _ramp_space_free(outside, usable, top):
		usable -= 0.4
		state = &"short"
	if usable < RAMP_MIN_LENGTH:
		_set_ramp(null, 0.0, 0.0, Vector3.ZERO)
		ramp_state = &"blocked"
	else:
		spot = global_position + outside * usable
		drop = maxf(top - StructureRules._ground_at(self, spot, top), 0.05)
		_set_ramp(outside, usable, drop, outside)
		ramp_state = state
	ramp_length = usable if has_ramp() else 0.0
	_report_ramp()


## A direção (horizontal) para a célula sem piso, se este é um limite externo.
func _find_outside_dir() -> Vector3:
	# No andar de cima não há rampa para o terreno.
	if level > 0:
		return Vector3.ZERO
	var index := StructureRules.build_index(get_tree())
	var with_floor: Array[Vector2i] = []
	var without: Array[Vector2i] = []
	for cell in StructureRules.edge_cells(edge):
		if index.floors.has(cell):
			with_floor.append(cell)
		else:
			without.append(cell)
	if with_floor.size() != 1:
		return Vector3.ZERO
	var delta := StructureRules.cell_center(without[0]) - global_position
	delta.y = 0.0
	return delta.normalized()


func _ramp_space_free(dir: Vector3, length: float, top: float) -> bool:
	var shape := BoxShape3D.new()
	shape.size = Vector3(StructureRules.RAMP_WIDTH, 0.6, length)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	var basis := Basis.looking_at(dir, Vector3.UP)
	query.transform = Transform3D(basis, global_position + dir * (length / 2.0 + 0.15) + Vector3(0.0, top + 0.3 - global_position.y, 0.0))
	query.collision_mask = RAMP_BLOCK_MASK
	var exclude: Array[RID] = []
	if is_instance_valid(_ramp):
		exclude.append(_ramp.get_rid())
	query.exclude = exclude
	for hit in get_world_3d().direct_space_state.intersect_shape(query, 8):
		var collider: Object = hit.collider
		if collider is Structure and collider != self:
			continue
		if collider != self:
			return false
	return true


func _set_ramp(dir_marker: Variant, length: float, drop: float, dir: Vector3) -> void:
	if dir_marker == null:
		if is_instance_valid(_ramp):
			_ramp.visible = false
			for child in _ramp.get_children():
				if child is CollisionShape3D:
					(child as CollisionShape3D).set_deferred("disabled", true)
		return
	if not is_instance_valid(_ramp):
		_ramp = StaticBody3D.new()
		_ramp.name = "Ramp"
		_ramp.collision_layer = StructureRules.STRUCTURE_LAYER
		_ramp.collision_mask = 0
		_ramp.add_to_group(RAMP_GROUP)
		_ramp.top_level = true
		var mesh_node := MeshInstance3D.new()
		mesh_node.name = "Mesh"
		var material := StandardMaterial3D.new()
		material.albedo_color = ramp_color
		material.roughness = 1.0
		mesh_node.material_override = material
		_ramp.add_child(mesh_node)
		var shape_node := CollisionShape3D.new()
		shape_node.name = "Shape"
		_ramp.add_child(shape_node)
		add_child(_ramp)
	# Laje inclinada: o topo vai do piso até o chão; o fim fica enterrado.
	var slope := Vector3(0.0, -drop, -length)
	var origin := global_position + Vector3(0.0, StructureRules.FLOOR_HEIGHT, 0.0)
	var yaw_basis := Basis.looking_at(dir, Vector3.UP)
	var tilt := Basis.looking_at(slope.normalized(), Vector3.UP)
	var normal := tilt.y
	var center := slope / 2.0 - normal * (RAMP_THICKNESS / 2.0)
	var slab := Vector3(StructureRules.RAMP_WIDTH, RAMP_THICKNESS, slope.length() + 0.3)
	_ramp.global_transform = Transform3D(yaw_basis, origin) * Transform3D(tilt, center)
	var mesh := BoxMesh.new()
	mesh.size = slab
	(_ramp.get_node("Mesh") as MeshInstance3D).mesh = mesh
	var box := BoxShape3D.new()
	box.size = slab
	var shape_node := _ramp.get_node("Shape") as CollisionShape3D
	shape_node.shape = box
	shape_node.set_deferred("disabled", false)
	_ramp.visible = true


## Só o host fala: avisa quem instalou a porta se a rampa saiu mais curta ou não coube.
func _report_ramp() -> void:
	if _ramp_report_sent or not multiplayer.is_server() or ramp_state == &"none":
		return
	_ramp_report_sent = true
	var key := ""
	match ramp_state:
		&"short":
			key = "LOG_STRUCT_RAMP_SHORT"
		&"blocked":
			key = "LOG_STRUCT_RAMP_NONE"
	if key.is_empty():
		return
	for player: Player in get_tree().get_nodes_in_group("players"):
		if player.player_name == built_by:
			player.send_activity(&"warn", key)
