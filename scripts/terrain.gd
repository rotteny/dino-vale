class_name Terrain
extends StaticBody3D
## Terreno do mundo: malha e colisão de relevo suave, geradas da altura do MapLayout, mais
## quatro paredes invisíveis nas bordas. Tudo sai do mesmo vetor de alturas, então o que se
## vê é o que se pisa. O filho `Mesh` (com o material do chão) e o `CollisionShape3D` são
## trocados na entrada na árvore, antes de qualquer `_ready` (o mapa de pintura do chão
## precisa da malha pronta).

## Lado de cada quadrado da malha, em metros.
@export var cell_size: float = 2.0
## Altura das paredes invisíveis, em metros.
@export var wall_height: float = 170.0

var layout: MapLayout


func _enter_tree() -> void:
	layout = MapLayout.load_default()
	var heights := _sample_heights()
	var count := int(layout.half_size * 2.0 / cell_size) + 1
	_build_mesh(heights, count)
	_build_collision(heights, count)
	_build_walls()
	_build_smoke()


func _build_smoke() -> void:
	var relief := layout.relief
	var smoke := VolcanoSmoke.new()
	var center := relief.volcano_center
	smoke.position = layout.ground_point(center.x, center.y) + Vector3.UP * 3.0
	add_child(smoke)


func _sample_heights() -> PackedFloat32Array:
	var count := int(layout.half_size * 2.0 / cell_size) + 1
	var heights := PackedFloat32Array()
	heights.resize(count * count)
	for row in count:
		for col in count:
			heights[row * count + col] = layout.height_at(
				col * cell_size - layout.half_size, row * cell_size - layout.half_size)
	return heights


func _build_mesh(heights: PackedFloat32Array, count: int) -> void:
	var mesh_node := $Mesh as MeshInstance3D
	var material: Material = mesh_node.material_override
	if material == null and mesh_node.mesh is PrimitiveMesh:
		material = (mesh_node.mesh as PrimitiveMesh).material
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	vertices.resize(count * count)
	normals.resize(count * count)
	for row in count:
		for col in count:
			var index := row * count + col
			vertices[index] = Vector3(col * cell_size - layout.half_size, heights[index], row * cell_size - layout.half_size)
			var left := heights[row * count + maxi(col - 1, 0)]
			var right := heights[row * count + mini(col + 1, count - 1)]
			var up := heights[maxi(row - 1, 0) * count + col]
			var down := heights[mini(row + 1, count - 1) * count + col]
			normals[index] = Vector3(left - right, 2.0 * cell_size, up - down).normalized()
	var indices := PackedInt32Array()
	indices.resize((count - 1) * (count - 1) * 6)
	var cursor := 0
	for row in count - 1:
		for col in count - 1:
			var a := row * count + col
			var b := a + 1
			var c := a + count
			var d := c + 1
			# Sentido que deixa a face voltada para cima (frente = horário no Godot).
			indices[cursor] = a
			indices[cursor + 1] = b
			indices[cursor + 2] = c
			indices[cursor + 3] = b
			indices[cursor + 4] = d
			indices[cursor + 5] = c
			cursor += 6
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh_node.mesh = mesh
	mesh_node.material_override = material


func _build_collision(heights: PackedFloat32Array, count: int) -> void:
	var shape_node := $CollisionShape3D as CollisionShape3D
	var shape := HeightMapShape3D.new()
	shape.map_width = count
	shape.map_depth = count
	shape.map_data = heights
	shape_node.shape = shape
	shape_node.scale = Vector3(cell_size, 1.0, cell_size)


func _build_walls() -> void:
	var span := layout.half_size * 2.0 + 4.0
	for side in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var wall := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(span, wall_height, 2.0) if side.x == 0.0 else Vector3(2.0, wall_height, span)
		wall.shape = box
		wall.position = side * (layout.half_size + 1.0) + Vector3.UP * (wall_height * 0.5 - 5.0)
		add_child(wall)
