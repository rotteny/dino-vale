class_name GardenRules
extends RefCounted
## Regras de onde o canteiro cabe. É a mesma função para a prévia do cliente (Builder) e para o
## pedido que chega ao host. O canteiro ocupa uma célula de 2 m da grade das peças, só em terra.

const KIT_ID: StringName = &"kit_garden_bed"
## Maior diferença de altura do chão dentro da célula, em metros.
const MAX_HEIGHT_DIFF: float = 0.3
## Meia folga com que se mede o chão (um pouco para dentro da borda).
const SAMPLE_HALF: float = 0.95
## Camadas "world" e "structure": o chão e o que o cobre.
const GROUND_MASK: int = 161
## Camadas "world", "resource" e "structure": o que ocupa a célula.
const OCCUPIED_MASK: int = 1 | 16 | 32


static func is_garden_kit(kit: ItemData) -> bool:
	return kit != null and kit.id == KIT_ID


## Nome do nó do canteiro: um por célula, igual em todos os computadores.
static func bed_name(cell: Vector2i) -> String:
	return "Garden_%d_%d" % [cell.x, cell.y]


## {"reason": "" se cabe ou a chave do motivo, "position": onde o canteiro ficaria}.
static func check(context: Node3D, spot: Vector3, player_position: Vector3, max_distance: float) -> Dictionary:
	var cell := StructureRules.cell_of(spot)
	var center := StructureRules.cell_center(cell)
	center.y = spot.y
	var offset := center - player_position
	offset.y = 0.0
	if offset.length() > max_distance:
		return {"reason": "NOTICE_NO_SPACE", "position": center}
	var space := context.get_world_3d().direct_space_state
	var lowest := INF
	var highest := -INF
	for corner: Vector2 in [Vector2.ZERO, Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var at := center + Vector3(corner.x, 0.0, corner.y) * SAMPLE_HALF
		var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 4.0, at + Vector3.DOWN * 4.0, GROUND_MASK)
		# Um bicho em cima não esconde a terra.
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			return {"reason": "NOTICE_GARDEN_SOIL", "position": center}
		if not _is_soil(hit.collider as Node):
			return {"reason": "NOTICE_GARDEN_SOIL", "position": center}
		var height: float = (hit.position as Vector3).y
		lowest = minf(lowest, height)
		highest = maxf(highest, height)
	center.y = (lowest + highest) / 2.0
	if highest - lowest > MAX_HEIGHT_DIFF:
		return {"reason": "NOTICE_GARDEN_SLOPE", "position": center}
	if bed_at(context.get_tree(), center) != null:
		return {"reason": "NOTICE_GARDEN_TAKEN", "position": center}
	var box := BoxShape3D.new()
	box.size = Vector3(1.7, 1.0, 1.7)
	var shape_query := PhysicsShapeQueryParameters3D.new()
	shape_query.shape = box
	shape_query.transform.origin = Vector3(center.x, highest + 0.65, center.z)
	shape_query.collision_mask = OCCUPIED_MASK
	if not space.intersect_shape(shape_query, 1).is_empty():
		return {"reason": "NOTICE_NO_SPACE", "position": center}
	# Construção sem corpo (saco de dormir, por exemplo) também ocupa.
	for node: Node in context.get_tree().get_nodes_in_group(Bush.STRUCTURES_GROUP):
		var other := node as Node3D
		if other == null or other is Structure or other is GardenBed or other.is_queued_for_deletion():
			continue
		var delta := other.global_position - center
		if absf(delta.x) < 1.2 and absf(delta.z) < 1.2 and absf(delta.y) < 1.0:
			return {"reason": "NOTICE_NO_SPACE", "position": center}
	return {"reason": "", "position": center}


## O canteiro da célula do ponto, ou null.
static func bed_at(tree: SceneTree, point: Vector3) -> GardenBed:
	var manager := GardenManager.find(tree)
	return manager.get_bed(StructureRules.cell_of(point)) if manager != null else null


## Terra: o terreno do mapa e a área de chão irregular. Nada de piso, pedra, árvore ou porta.
static func _is_soil(collider: Node) -> bool:
	if collider == null:
		return false
	if collider.name == &"Ground":
		return true
	var parent := collider.get_parent()
	return parent != null and parent.name == &"RoughTerrain"
