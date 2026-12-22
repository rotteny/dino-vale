class_name StructureRules
extends RefCounted
## Regras do encaixe das peças de palha (piso, parede, porta e teto) numa grade de 2 m.
##
## É a ÚNICA função de validação: a prévia do cliente (Builder) e o pedido que chega ao
## host usam `check`. O host nunca confia na posição enviada: ele recalcula a célula (ou
## a borda) e o giro a partir do ponto e do ângulo, e só então confere o resto.
##
## Grade: células de 2 x 2 m, com os centros em coordenadas ímpares (as bordas ficam em
## múltiplos de 2). Uma borda é identificada por Vector3i(x, z, eixo):
##   eixo 0: a linha z = 2*z, que vai de x = 2*x até 2*x + 2 (corre ao longo de X);
##   eixo 1: a linha x = 2*x, que vai de z = 2*z até 2*z + 2 (corre ao longo de Z).

## Grupo de todas as peças da grade, posto por Structure.
const GROUP: StringName = &"thatch_pieces"
const FLOOR: StringName = &"floor"
const WALL: StringName = &"wall"
const DOOR: StringName = &"door"
const ROOF: StringName = &"roof"
const KINDS: Array[StringName] = [&"floor", &"wall", &"door", &"roof"]
## Material da peça (`Structure.tier`). Só se sobe de material: palha para madeira.
const TIER_THATCH: int = 0
const TIER_WOOD: int = 1

## Lado da célula, em metros.
const CELL: float = 2.0
## Espessura do piso acima da cota.
const FLOOR_HEIGHT: float = 0.1
const WALL_HEIGHT: float = 2.4
const WALL_THICKNESS: float = 0.2
## A fundação tem altura: o topo do primeiro piso fica `rise` acima do ponto MAIS ALTO
## do chão da célula (o jogador escolhe na roda do mouse) e o corpo desce até enterrar
## no ponto mais baixo.
const RISE_MIN: float = 0.2
const RISE_MAX: float = 1.8
const RISE_STEP: float = 0.1
const RISE_DEFAULT: float = 0.5
## Maior desnível do chão dentro da célula do primeiro piso.
const MAX_SLOPE: float = 1.0
## Quanto o corpo desce além do ponto mais baixo do chão (fica enterrado).
const BURY: float = 0.3
## O chão de um piso vizinho deve ficar entre estas distâncias abaixo do topo copiado:
## mais perto que o mínimo, o chão sobe acima do piso; mais fundo que o máximo, fica um vão.
const GROUND_BELOW_MIN: float = 0.1
const GROUND_BELOW_MAX: float = RISE_MAX + MAX_SLOPE
## Inclinação máxima da rampa da porta, em graus (o jogador sobe até 45).
const RAMP_MAX_DEGREES: float = 30.0
const RAMP_WIDTH: float = 1.4
## Último `rise` escolhido na sessão (a próxima peça já nasce com ele).
static var last_rise: float = RISE_DEFAULT
## Diferença de cota considerada igual.
const LEVEL_EPSILON: float = 0.01
## Camadas de física: o piso, a parede e a porta ficam em "structure"; o teto, em "roof".
const STRUCTURE_LAYER: int = 32
const ROOF_LAYER: int = 64
const WORLD_MASK: int = 1
## Quem não pode estar dentro da peça: world (rochas e corpos), player e dino.
const BODY_MASK: int = 11
## Folga tirada de cada lado da caixa de teste, em metros.
const SHRINK: float = 0.05

## Limite de peças da grade no mundo. 0 = sem limite (regra do autor: bases gigantes, nunca
## criar teto; quem limita é o hardware). Quem hospeda em máquina fraca pode definir um valor.
## Medido (bloco 47): 5.000 peças rendem ~59 FPS no cliente; 10.000, ~37 FPS.
static var max_pieces: int = 0


## O que `check` devolve: o ponto já encaixado e, se não cabe, a chave do motivo.
class Placement extends RefCounted:
	var kind: StringName
	## Vazio = cabe. Senão, a chave do texto da recusa (NOTICE_...).
	var reason: String = ""
	## Centro da peça na grade (y = cota, o chão onde ela se apoia).
	var position: Vector3 = Vector3.ZERO
	## Giro em radianos, sempre múltiplo de 90 graus.
	var yaw: float = 0.0
	## Célula (piso e teto) ou borda (parede e porta).
	var cell: Vector2i = Vector2i.ZERO
	var edge: Vector3i = Vector3i.ZERO
	## Só o piso: quanto o corpo desce abaixo do topo.
	var depth: float = 0.0
	## A peça de material pior que esta instalação substitui no lugar (null = peça nova).
	## Com ela, posição, giro e profundidade são os da peça velha (a herança).
	var replaces: Structure = null

	func is_ok() -> bool:
		return reason.is_empty()


## As peças que existem agora, indexadas pela grade.
class Index extends RefCounted:
	var floors: Dictionary[Vector2i, Structure] = {}
	var roofs: Dictionary[Vector2i, Structure] = {}
	## Paredes e portas, pela borda.
	var edges: Dictionary[Vector3i, Structure] = {}
	var count: int = 0


static func is_grid_kind(kind: StringName) -> bool:
	return kind in KINDS


## O passo de 90 graus (0 a 3) de um giro em radianos. Parede só tem 2 (0 e 1: virada
## ou não); piso e teto não giram; a porta tem 4 (o lado da dobradiça).
static func yaw_steps(kind: StringName, yaw: float) -> int:
	if not is_finite(yaw):
		return 0
	var steps := posmod(roundi(yaw / (PI / 2.0)), 4)
	match kind:
		WALL:
			return steps % 2
		DOOR:
			return steps
	return 0


static func steps_to_yaw(steps: int) -> float:
	return wrapf(steps * PI / 2.0, -PI, PI)


static func cell_of(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / CELL), floori(point.z / CELL))


static func cell_center(cell: Vector2i) -> Vector3:
	return Vector3(cell.x * CELL + CELL / 2.0, 0.0, cell.y * CELL + CELL / 2.0)


## A borda do eixo pedido mais perto do ponto.
static func edge_near(point: Vector3, axis: int) -> Vector3i:
	if axis == 0:
		return Vector3i(floori(point.x / CELL), roundi(point.z / CELL), 0)
	return Vector3i(roundi(point.x / CELL), floori(point.z / CELL), 1)


static func edge_center(edge: Vector3i) -> Vector3:
	if edge.z == 0:
		return Vector3(edge.x * CELL + CELL / 2.0, 0.0, edge.y * CELL)
	return Vector3(edge.x * CELL, 0.0, edge.y * CELL + CELL / 2.0)


## As duas células que a borda separa.
static func edge_cells(edge: Vector3i) -> Array[Vector2i]:
	if edge.z == 0:
		return [Vector2i(edge.x, edge.y - 1), Vector2i(edge.x, edge.y)]
	return [Vector2i(edge.x - 1, edge.y), Vector2i(edge.x, edge.y)]


## As quatro bordas de uma célula.
static func cell_edges(cell: Vector2i) -> Array[Vector3i]:
	return [
		Vector3i(cell.x, cell.y, 0), Vector3i(cell.x, cell.y + 1, 0),
		Vector3i(cell.x, cell.y, 1), Vector3i(cell.x + 1, cell.y, 1),
	]


static func cell_neighbors(cell: Vector2i) -> Array[Vector2i]:
	return [cell + Vector2i.RIGHT, cell + Vector2i.LEFT, cell + Vector2i.DOWN, cell + Vector2i.UP]


## Nome fixo da peça: igual em todos os computadores, e único por lugar da grade.
static func piece_name(kind: StringName, cell: Vector2i, edge: Vector3i) -> String:
	if kind == WALL or kind == DOOR:
		return "%s_%d_%d_%d" % [String(kind).capitalize(), edge.x, edge.y, edge.z]
	return "%s_%d_%d" % [String(kind).capitalize(), cell.x, cell.y]


## Índice guardado: o mesmo serve até uma peça entrar ou sair da árvore (Structure avisa por
## `invalidate_index`). Antes, cada conferência, cada porta e o corte de teto (a cada 0,15 s)
## percorriam todas as peças; com milhares de peças isso custava milissegundos por chamada.
## Quem recebe o índice só lê: não altere.
static var _cached_index: Index = null
static var _index_version: int = 0
static var _cached_version: int = -1


## Chamado por Structure quando uma peça entra ou sai da árvore.
static func invalidate_index() -> void:
	_index_version += 1
	_cached_index = null


## Monta o índice das peças vivas. `ignored` (uma peça) sai do índice: serve para
## perguntar "e se esta peça não existisse?" (esse caso nunca usa o guardado).
static func build_index(tree: SceneTree, ignored: Structure = null) -> Index:
	if ignored == null and _cached_index != null and _cached_version == _index_version:
		return _cached_index
	var index := _scan_index(tree, ignored)
	if ignored == null:
		_cached_index = index
		_cached_version = _index_version
	return index


static func _scan_index(tree: SceneTree, ignored: Structure) -> Index:
	var index := Index.new()
	for node: Node in tree.get_nodes_in_group(GROUP):
		var piece := node as Structure
		if piece == null or piece == ignored or piece.is_queued_for_deletion():
			continue
		index.count += 1
		match piece.kind:
			FLOOR:
				index.floors[piece.cell] = piece
			ROOF:
				index.roofs[piece.cell] = piece
			WALL, DOOR:
				index.edges[piece.edge] = piece
	return index


## Confere se uma peça cabe. `context` dá o mundo físico e a árvore; `from_position` é onde
## está o jogador (a distância e a altura de referência vêm daí). Devolve sempre o ponto
## encaixado, mesmo recusado, para a prévia poder mostrar onde a peça ficaria.
static func check(
	context: Node3D, kind: StringName, spot: Vector3, yaw: float,
	from_position: Vector3, max_distance: float, rise: float = RISE_DEFAULT,
	tier: int = TIER_THATCH
) -> Placement:
	var result := Placement.new()
	result.kind = kind
	if not is_grid_kind(kind) or not spot.is_finite() or not from_position.is_finite():
		result.reason = "NOTICE_NO_SPACE"
		return result
	var index := build_index(context.get_tree())
	var steps := yaw_steps(kind, yaw)
	result.yaw = steps_to_yaw(steps)
	var spot_cell := cell_of(spot)
	var spot_edge := edge_near(spot, steps % 2)
	var existing: Structure = null
	match kind:
		FLOOR:
			existing = index.floors.get(spot_cell)
		ROOF:
			existing = index.roofs.get(spot_cell)
		WALL, DOOR:
			existing = index.edges.get(spot_edge)
	if existing != null and existing.kind == kind:
		# Lugar ocupado pela mesma peça: ou é melhoria (material melhor) ou é recusa.
		_check_replacement(result, existing, tier)
	else:
		match kind:
			FLOOR:
				_check_floor(context, index, result, spot, from_position, rise)
			WALL, DOOR:
				_check_edge_piece(context, index, result, spot, steps, from_position)
			ROOF:
				_check_roof(index, result, spot, from_position)
	if not result.is_ok():
		return result
	var offset := result.position - from_position
	offset.y = 0.0
	if offset.length() > max_distance:
		result.reason = "NOTICE_STRUCT_FAR"
	elif result.replaces != null:
		# A peça nova ocupa o mesmo corpo da velha: não conta no limite do mundo nem
		# há corpo "no lugar" (quem está sobre o piso ou no vão da porta continua lá).
		return result
	elif max_pieces > 0 and index.count >= max_pieces:
		result.reason = "NOTICE_STRUCT_LIMIT"
	else:
		result.reason = _find_body_reason(context, kind, result.position, result.yaw)
		if result.is_ok() and kind == FLOOR:
			result.reason = _find_buried_reason(context, result.position, result.depth)
	return result


## O lugar já tem esta peça. Material melhor: melhora no lugar, herdando posição, giro e
## profundidade da peça velha (a roda do mouse e o giro do jogador não valem aqui).
## Igual ou pior: recusa, com o texto certo.
static func _check_replacement(result: Placement, existing: Structure, tier: int) -> void:
	result.cell = existing.cell
	result.edge = existing.edge
	result.position = existing.position
	result.yaw = existing.rotation.y
	if existing is ThatchFloor:
		result.depth = (existing as ThatchFloor).depth
	if tier > existing.tier:
		result.replaces = existing
	elif tier < existing.tier:
		result.reason = "NOTICE_STRUCT_NO_DOWNGRADE"
	elif tier >= TIER_WOOD:
		result.reason = "NOTICE_STRUCT_ALREADY_WOOD"
	else:
		result.reason = "NOTICE_STRUCT_TAKEN"


static func _check_floor(
	context: Node3D, index: Index, result: Placement, spot: Vector3, from_position: Vector3,
	rise: float
) -> void:
	var cell := cell_of(spot)
	result.cell = cell
	result.position = cell_center(cell)
	result.position.y = from_position.y
	var heights := _sample_ground(context, result.position, from_position.y)
	if heights.is_empty():
		result.reason = "NOTICE_NO_SPACE"
		return
	var high: float = heights.max()
	var low: float = heights.min()
	result.position.y = high
	if not is_finite(rise) or rise < RISE_MIN - 0.001 or rise > RISE_MAX + 0.001:
		result.reason = "NOTICE_STRUCT_HEIGHT"
		return
	rise = snappedf(clampf(rise, RISE_MIN, RISE_MAX), RISE_STEP)
	if index.floors.has(cell):
		result.reason = "NOTICE_STRUCT_TAKEN"
		return
	var neighbor_level := NAN
	for neighbor in cell_neighbors(cell):
		if not index.floors.has(neighbor):
			continue
		var level := index.floors[neighbor].base_y
		if is_nan(neighbor_level):
			neighbor_level = level
		elif absf(level - neighbor_level) > LEVEL_EPSILON:
			result.reason = "NOTICE_STRUCT_LEVEL"
			return
	if is_nan(neighbor_level):
		# Primeiro piso: o topo sobe `rise` acima do ponto mais alto; o corpo desce até
		# enterrar no mais baixo.
		result.position.y = high + rise - FLOOR_HEIGHT
		result.depth = rise + (high - low) + BURY
		if high - low > MAX_SLOPE + 0.001:
			result.reason = "NOTICE_STRUCT_SLOPE"
		return
	# Piso com vizinho copia a cota dele; a altura pedida não vale aqui.
	result.position.y = neighbor_level
	var top := neighbor_level + FLOOR_HEIGHT
	result.depth = top - low + BURY
	if top - high < GROUND_BELOW_MIN - 0.001:
		result.reason = "NOTICE_STRUCT_GROUND_HIGH"
	elif top - low > GROUND_BELOW_MAX + 0.001:
		result.reason = "NOTICE_STRUCT_GROUND_LOW"


static func _check_edge_piece(
	context: Node3D, index: Index, result: Placement, spot: Vector3, steps: int,
	from_position: Vector3
) -> void:
	var edge := edge_near(spot, steps % 2)
	result.edge = edge
	result.position = edge_center(edge)
	var level := NAN
	var floors: Array[Structure] = []
	for cell in edge_cells(edge):
		if index.floors.has(cell):
			floors.append(index.floors[cell])
	if floors.is_empty():
		result.position.y = _ground_at(context, result.position, from_position.y)
		result.reason = "NOTICE_STRUCT_NEEDS_FLOOR"
	else:
		level = floors[0].base_y
		result.position.y = level
		if floors.size() == 2 and absf(floors[1].base_y - level) > LEVEL_EPSILON:
			result.reason = "NOTICE_STRUCT_LEVEL"
	if index.edges.has(edge):
		result.reason = "NOTICE_STRUCT_TAKEN"


static func _check_roof(
	index: Index, result: Placement, spot: Vector3, from_position: Vector3
) -> void:
	var cell := cell_of(spot)
	result.cell = cell
	result.position = cell_center(cell)
	result.position.y = from_position.y
	if index.roofs.has(cell):
		result.reason = "NOTICE_STRUCT_TAKEN"
		return
	var levels: Array[float] = []
	for edge in cell_edges(cell):
		if index.edges.has(edge):
			levels.append(index.edges[edge].base_y)
	for neighbor in cell_neighbors(cell):
		if index.roofs.has(neighbor):
			levels.append(index.roofs[neighbor].base_y)
	if levels.is_empty():
		result.reason = "NOTICE_STRUCT_ROOF_SUPPORT"
		return
	result.position.y = levels[0]
	for level in levels:
		if absf(level - levels[0]) > LEVEL_EPSILON:
			result.reason = "NOTICE_STRUCT_LEVEL"
			return


## Todo teto precisa de apoio: o grupo de tetos ligados pelos lados tem de ter pelo
## menos um com parede ou porta numa borda. `ignored` sai da conta (desmontagem).
static func roofs_supported(index: Index) -> bool:
	var visited: Dictionary[Vector2i, bool] = {}
	for start in index.roofs:
		if visited.has(start):
			continue
		var supported := false
		var pending: Array[Vector2i] = [start]
		visited[start] = true
		while not pending.is_empty():
			var cell: Vector2i = pending.pop_back()
			for edge in cell_edges(cell):
				if index.edges.has(edge):
					supported = true
			for neighbor in cell_neighbors(cell):
				if index.roofs.has(neighbor) and not visited.has(neighbor):
					visited[neighbor] = true
					pending.append(neighbor)
		if not supported:
			return false
	return true


## Pode desmontar esta peça sem deixar outra sem apoio? Devolve vazio ou a chave do motivo.
static func check_dismantle(tree: SceneTree, piece: Structure) -> String:
	var index := build_index(tree, piece)
	match piece.kind:
		FLOOR:
			for edge in cell_edges(piece.cell):
				if not index.edges.has(edge):
					continue
				var has_floor := false
				for cell in edge_cells(edge):
					has_floor = has_floor or index.floors.has(cell)
				if not has_floor:
					return "NOTICE_STRUCT_REMOVE_ABOVE"
		WALL, DOOR, ROOF:
			if not roofs_supported(index):
				return "NOTICE_STRUCT_REMOVE_ROOF"
	return ""


## As construções soltas (saco de dormir, bancada, comedouro...) apoiadas na fundação.
## Quando a fundação some, elas quebram junto (veja TestWorld.break_items_on).
static func get_items_on(tree: SceneTree, floor_piece: Structure) -> Array[Node3D]:
	var found: Array[Node3D] = []
	if not floor_piece.is_foundation():
		return found
	var half := CELL / 2.0
	for node: Node in tree.get_nodes_in_group(Bush.STRUCTURES_GROUP):
		var other := node as Node3D
		if other == null or other is Structure or other.is_queued_for_deletion():
			continue
		var offset := other.global_position - floor_piece.global_position
		if absf(offset.x) <= half and absf(offset.z) <= half and offset.y > -0.2 and offset.y < 1.0:
			found.append(other)
	return found


## Raios para baixo nos quatro cantos e no centro da célula: as alturas do terreno.
## Vazio se algum não acha chão.
static func _sample_ground(context: Node3D, center: Vector3, reference_y: float) -> Array[float]:
	var heights: Array[float] = []
	var half := CELL / 2.0
	for offset in [Vector2.ZERO, Vector2(-half, -half), Vector2(half, -half), Vector2(-half, half), Vector2(half, half)]:
		var height := _ground_at(context, center + Vector3(offset.x, 0.0, offset.y), reference_y)
		if is_nan(height):
			return []
		heights.append(height)
	return heights


## Altura do terreno num ponto (NAN sem chão). O raio sai um pouco acima do jogador.
static func _ground_at(context: Node3D, point: Vector3, reference_y: float) -> float:
	var query := PhysicsRayQueryParameters3D.create(
		Vector3(point.x, reference_y + 2.0, point.z), Vector3(point.x, reference_y - 6.0, point.z), WORLD_MASK
	)
	var hit := context.get_world_3d().direct_space_state.intersect_ray(query)
	return NAN if hit.is_empty() else float(hit.position.y)


## A caixa onde a peça ficará, em coordenadas locais da peça (já com a folga).
static func get_body_box(kind: StringName) -> AABB:
	var s := SHRINK
	match kind:
		FLOOR:
			return AABB(Vector3(-CELL / 2.0 + s, FLOOR_HEIGHT / 2.0, -CELL / 2.0 + s), Vector3(CELL - 2.0 * s, 0.5, CELL - 2.0 * s))
		ROOF:
			return AABB(Vector3(-CELL / 2.0 + s, WALL_HEIGHT - 0.1, -CELL / 2.0 + s), Vector3(CELL - 2.0 * s, 0.5, CELL - 2.0 * s))
	# Parede e porta: o corpo da peça, sem o chão.
	return AABB(
		Vector3(-CELL / 2.0 + s, FLOOR_HEIGHT + s, -WALL_THICKNESS / 2.0 + s),
		Vector3(CELL - 2.0 * s, WALL_HEIGHT - FLOOR_HEIGHT - 2.0 * s, WALL_THICKNESS - 2.0 * s)
	)


## A parte enterrada do corpo do piso: jogador, dino, árvore e pedra dentro dela
## barram a instalação. O terreno (só a camada "world") não conta.
const BURIED_MASK: int = 26


static func _find_buried_reason(context: Node3D, at: Vector3, depth: float) -> String:
	var bottom := FLOOR_HEIGHT - depth + BURY
	var height := 0.05 - bottom
	if height <= 0.05:
		return ""
	var shape := BoxShape3D.new()
	shape.size = Vector3(CELL - 2.0 * SHRINK, height, CELL - 2.0 * SHRINK)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, at + Vector3(0.0, bottom + height / 2.0, 0.0))
	query.collision_mask = BURIED_MASK
	var hits := context.get_world_3d().direct_space_state.intersect_shape(query, 8)
	for hit in hits:
		var collider: Object = hit.collider
		if collider is Player or collider is Dino:
			return "NOTICE_STRUCT_BODY"
	return "NOTICE_NO_SPACE" if not hits.is_empty() else ""


## "" se não há ninguém nem nada dentro da caixa da peça; senão o motivo.
static func _find_body_reason(context: Node3D, kind: StringName, at: Vector3, yaw: float) -> String:
	var box := get_body_box(kind)
	var shape := BoxShape3D.new()
	shape.size = box.size
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis(Vector3.UP, yaw), at + Basis(Vector3.UP, yaw) * box.get_center())
	query.collision_mask = BODY_MASK
	var hits := context.get_world_3d().direct_space_state.intersect_shape(query, 8)
	for hit in hits:
		var collider: Object = hit.collider
		if collider is Player or collider is Dino:
			return "NOTICE_STRUCT_BODY"
	return "NOTICE_NO_SPACE" if not hits.is_empty() else ""
