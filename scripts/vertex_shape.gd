class_name VertexShape
extends RefCounted
## Monta uma malha de caixas e bolotas coloridas por vértice (sem arte: horta, flores e itens).

const RINGS: int = 4
const SEGMENTS: int = 6

var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()


func box(center: Vector3, size: Vector3, color: Color) -> void:
	var half := size / 2.0
	for axis in 3:
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		for side: float in [-1.0, 1.0]:
			var normal := Vector3.ZERO
			normal[axis] = side
			var corners: Array[Vector3] = []
			for step: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var point := center
				point[axis] += side * half[axis]
				point[u] += step.x * half[u]
				point[v] += step.y * half[v]
				corners.append(point)
			_quad(corners, [normal, normal, normal, normal], color)


func blob(center: Vector3, radii: Vector3, color: Color) -> void:
	for ring in RINGS:
		for segment in SEGMENTS:
			var corners: Array[Vector3] = []
			var normals: Array[Vector3] = []
			for step: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var lat := PI * float(ring + step.y) / float(RINGS) - PI / 2.0
				var lon := TAU * float(segment + step.x) / float(SEGMENTS)
				var unit := Vector3(cos(lat) * cos(lon), sin(lat), cos(lat) * sin(lon))
				corners.append(center + unit * radii)
				normals.append(unit)
			_quad(corners, normals, color)


func to_mesh(material: Material) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	fill(mesh, material)
	return mesh


func fill(mesh: ArrayMesh, material: Material) -> void:
	mesh.clear_surfaces()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material)


func _quad(corners: Array[Vector3], normals: Array[Vector3], color: Color) -> void:
	for index: int in [0, 1, 2, 0, 2, 3]:
		_vertices.append(corners[index])
		_normals.append(normals[index])
		_colors.append(color)
