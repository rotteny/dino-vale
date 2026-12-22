class_name RangeRing
extends MeshInstance3D
## Anel fino no chão que mostra um alcance (cocho, cuidado do Parasauro). Só visual e local.
##
## A altura de cada ponto vem de dois raios para baixo: um do alto, só no terreno, e um baixo,
## perto do nível do centro, que também enxerga o piso da base sem subir nos telhados.

const SEGMENTS: int = 128
const WIDTH: float = 0.14
## Folga acima do chão, para o relevo entre dois pontos não engolir o anel.
const LIFT: float = 0.12
const RAY_REACH: float = 60.0
## Até quanto acima do centro um piso ainda conta (abaixo da altura de um andar).
const FLOOR_REACH: float = 2.0
const TERRAIN_MASK: int = 1
const FLOOR_MASK: int = 161
## Só refaz o anel se o centro andar isto, em metros.
const REBUILD_DISTANCE: float = 0.1

var radius: float = 0.0
var _center: Vector3 = Vector3.INF
var _material := StandardMaterial3D.new()


func _init(ring_radius: float = 0.0) -> void:
	radius = ring_radius
	# top_level: os pontos da malha são relativos ao mundo, não ao pai.
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = _material


func set_color(color: Color) -> void:
	_material.albedo_color = color


func get_color() -> Color:
	return _material.albedo_color


## Leva o anel para este centro. O nó precisa estar na árvore.
func place(center: Vector3) -> void:
	if _center.distance_to(center) < REBUILD_DISTANCE:
		return
	_center = center
	global_position = center
	var space := get_world_3d().direct_space_state
	var vertices := PackedVector3Array()
	for i in SEGMENTS + 1:
		var angle := TAU * (i % SEGMENTS) / SEGMENTS
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		for edge: float in [radius - WIDTH, radius]:
			var point := center + direction * edge
			point.y = _ground_height(space, point) + LIFT
			vertices.append(point - center)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var ring := ArrayMesh.new()
	ring.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, arrays)
	mesh = ring


## Altura do chão sob o ponto; sem chão nenhum, a do próprio ponto.
func _ground_height(space: PhysicsDirectSpaceState3D, point: Vector3) -> float:
	var terrain := space.intersect_ray(PhysicsRayQueryParameters3D.create(
		point + Vector3.UP * RAY_REACH, point + Vector3.DOWN * RAY_REACH, TERRAIN_MASK
	))
	var height: float = point.y if terrain.is_empty() else (terrain.position as Vector3).y
	if height > point.y + FLOOR_REACH:
		return height
	var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
		Vector3(point.x, point.y + FLOOR_REACH, point.z), Vector3(point.x, height, point.z), FLOOR_MASK
	))
	return height if floor_hit.is_empty() else maxf(height, (floor_hit.position as Vector3).y)
