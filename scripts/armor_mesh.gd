class_name ArmorMesh
extends RefCounted
## Placas de ferro que o boneco veste: peitoral, costas e ombreiras; escarcela, joelheiras e
## caneleiras; cano e biqueira das botas. Só visual.
##
## Cada peça vira UMA malha com pele (um desenho por peça, sem nós presos a osso), e cada
## vértice segue um osso só, para a placa ficar rígida. As placas são ajustadas ao corpo:
## o raio de cada ponto vem de um raio lançado do eixo do membro contra a roupa, então servem
## nos dois modelos sem medida por sexo. A malha pronta é guardada e dividida entre todos os
## jogadores do mesmo modelo.

const IRON: Color = Color(0.56, 0.6, 0.67)
const IRON_EDGE: Color = Color(0.3, 0.32, 0.37)
const RIVET: Color = Color(0.86, 0.88, 0.92)
const THICKNESS: float = 0.014

static var _cache: Dictionary[String, ArrayMesh] = {}
static var _material: StandardMaterial3D

var _skeleton: Skeleton3D
var _skin: Skin
var _triangles := PackedVector3Array()
var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _bones := PackedInt32Array()
var _weights := PackedFloat32Array()
var _bind: int = 0


## A malha da peça `slot` para este esqueleto. `body` são as malhas da roupa que ela cobre,
## `key` identifica o modelo (para o cache). Todas usam o mesmo Skin.
static func build(skeleton: Skeleton3D, body: Array[MeshInstance3D], slot: EquipmentRules.Slot, key: String) -> ArrayMesh:
	var id := "%s/%d" % [key, slot]
	if not _cache.has(id):
		var builder := ArmorMesh.new()
		builder._skeleton = skeleton
		builder._skin = body[0].skin
		builder._read_body(body)
		match slot:
			EquipmentRules.Slot.CHEST:
				builder._build_chest()
			EquipmentRules.Slot.LEGS:
				builder._build_legs()
			_:
				builder._build_boots()
		_cache[id] = builder._commit()
	return _cache[id]


func _build_chest() -> void:
	var waist := _joint(&"spine_01").y
	var middle := _joint(&"spine_02").y
	var neck := _joint(&"neck_01").y
	var z := _joint(&"spine_02").z
	for front: bool in [true, false]:
		var turn := 0.0 if front else PI
		# Placa do peito (ou das costas) e, por baixo dela, a lâmina da barriga.
		_use_bone(&"spine_03")
		_vertical_band(middle + 0.02, neck - 0.045, z, turn - 1.3, turn + 1.3, 6, 3, 0.022, 0.24)
		_use_bone(&"spine_01")
		_vertical_band(waist - 0.035, middle + 0.045, z, turn - 1.15, turn + 1.15, 5, 2, 0.015, 0.22)
	for side: float in [1.0, -1.0]:
		var suffix := "l" if side > 0.0 else "r"
		var shoulder := _joint(StringName("upperarm_" + suffix))
		_use_bone(StringName("upperarm_" + suffix))
		# Ombreira em duas lâminas: a de dentro, mais alta, cobre a junta.
		var out := Vector3(side, 0.0, 0.0)
		_band(shoulder - out * 0.04, shoulder + out * 0.08, Vector3.UP, Vector3.BACK, -1.9, 1.9, 6, 2, 0.05, 0.07, 0.13)
		_band(shoulder + out * 0.065, shoulder + out * 0.16, Vector3.UP, Vector3.BACK, -1.7, 1.7, 5, 1, 0.026, 0.05, 0.1)


func _build_legs() -> void:
	var hip := _joint(&"pelvis")
	_use_bone(&"pelvis")
	# Raio folgado: atrás, o quadril passa de 23 cm do eixo e ficava fora do ajuste.
	_vertical_band(hip.y - 0.015, hip.y + 0.055, hip.z, -PI, PI, 16, 1, 0.033, 0.3)
	for side: float in [1.0, -1.0]:
		var suffix := "l" if side > 0.0 else "r"
		var thigh := _joint(StringName("thigh_" + suffix))
		var knee := _joint(StringName("calf_" + suffix))
		var ankle := _joint(StringName("foot_" + suffix))
		var front := Vector3.BACK
		var right := Vector3.RIGHT
		_use_bone(StringName("thigh_" + suffix))
		_band(thigh.lerp(knee, 0.2), thigh.lerp(knee, 0.76), front, right, -1.25, 1.25, 5, 2, 0.02, 0.06, 0.12)
		# Atrás da coxa, duas tiras que fecham a placa da frente.
		for start: float in [0.3, 0.6]:
			# Do lado de fora até pouco depois do meio: por dentro, as duas pernas virariam uma barra só.
			var from := 1.2 if side > 0.0 else PI - 0.55
			var to := PI + 0.55 if side > 0.0 else TAU - 1.2
			_band(thigh.lerp(knee, start), thigh.lerp(knee, start + 0.09), front, right, from, to, 6, 1, 0.018, 0.06, 0.13)
		_use_bone(StringName("calf_" + suffix))
		_band(knee.lerp(ankle, 0.13), knee.lerp(ankle, 0.66), front, right, -1.5, 1.5, 8, 5, 0.024, 0.05, 0.13)
		# Panturrilha: uma placa curta atrás, antes do cano da bota, que ligada à da frente a prende.
		_band(knee.lerp(ankle, 0.14), knee.lerp(ankle, 0.34), front, right, PI - 1.0, PI + 1.0, 5, 2, 0.016, 0.05, 0.12)
		var at := knee + Vector3(0.0, -0.005, 0.0)
		var reach := _radius(_near(at, at, 0.12), at, front, 0.05, 0.12)
		_dome(at + front * (reach + 0.018), front, 0.072, 0.08, 0.045)


func _build_boots() -> void:
	for side: float in [1.0, -1.0]:
		var suffix := "l" if side > 0.0 else "r"
		var knee := _joint(StringName("calf_" + suffix))
		var ankle := _joint(StringName("foot_" + suffix))
		var ball := _joint(StringName("ball_" + suffix))
		var tip := _joint(StringName("ball_leaf_" + suffix))
		# Cano: anel de ferro em volta do tornozelo.
		_use_bone(StringName("calf_" + suffix))
		_band(ankle.lerp(knee, 0.16), ankle.lerp(knee, 0.33), Vector3.BACK, Vector3.RIGHT, -PI, PI, 9, 1, 0.022, 0.05, 0.11)
		# Peito do pé.
		_use_bone(StringName("foot_" + suffix))
		_band(Vector3(ball.x, 0.04, ankle.z + 0.075), Vector3(ball.x, 0.035, ball.z - 0.005), Vector3.UP, Vector3.RIGHT, -1.6, 1.6, 6, 2, 0.017, 0.045, 0.1)
		# Biqueira fechada na ponta.
		_use_bone(StringName("ball_" + suffix))
		_band(Vector3(ball.x, 0.028, ball.z - 0.015), Vector3(ball.x, 0.028, tip.z - 0.01), Vector3.UP, Vector3.RIGHT, -1.75, 1.75, 6, 2, 0.022, 0.035, 0.1, true)


func _vertical_band(
	low: float, high: float, z: float, from_angle: float, to_angle: float, columns: int, rows: int,
	margin: float, max_radius: float
) -> void:
	_band(Vector3(0.0, low, z), Vector3(0.0, high, z), Vector3.BACK, Vector3.RIGHT, from_angle, to_angle, columns, rows, margin, 0.08, max_radius)


## Chapa curva em volta do eixo `a`-`b`. O ângulo 0 aponta para `zero`, e PI/2 para `quarter`.
## Tem espessura nas bordas, friso escuro e rebites nos cantos.
func _band(
	a: Vector3, b: Vector3, zero: Vector3, quarter: Vector3, from_angle: float, to_angle: float,
	columns: int, rows: int, margin: float, min_radius: float, max_radius: float, cap: bool = false
) -> void:
	var closed := is_equal_approx(to_angle - from_angle, TAU)
	var step_angle := (to_angle - from_angle) / columns
	var around := _near(a, b, max_radius)
	var outer: Array[PackedVector3Array] = []
	var inner: Array[PackedVector3Array] = []
	var outward: Array[PackedVector3Array] = []
	# Raios do corpo numa grade de meio passo, medidos uma vez só: vizinhos os dividem.
	# Linha 0 a 2*rows; coluna -1 a 2*columns+1 (guardada a partir do índice 0).
	var half_angle := step_angle / 2.0
	var plane := zero.cross(quarter).normalized()
	var radii: Array[PackedFloat32Array] = []
	for half_row in rows * 2 + 1:
		var near := a.lerp(b, float(half_row) / (rows * 2))
		var slice := _slice(around, near, plane)
		var line := PackedFloat32Array()
		for half_column in range(-1, columns * 2 + 2):
			var turned := from_angle + half_angle * half_column
			var aim := zero * cos(turned) + quarter * sin(turned)
			line.append(_radius(slice, near, aim, min_radius, max_radius))
		radii.append(line)
	for row in rows + 1:
		var t := float(row) / rows
		var center := a.lerp(b, t)
		var outer_row := PackedVector3Array()
		var inner_row := PackedVector3Array()
		var normal_row := PackedVector3Array()
		for column in columns + 1:
			var angle := from_angle + step_angle * column
			var direction := zero * cos(angle) + quarter * sin(angle)
			# O maior raio da vizinhança: senão o corpo fura a chapa entre dois pontos.
			var radius := min_radius
			for near_row: int in [-1, 0, 1]:
				var line := radii[clampi(row * 2 + near_row, 0, rows * 2)]
				for near_column in 3:
					radius = maxf(radius, line[column * 2 + near_column])
			outer_row.append(center + direction * (radius + margin))
			inner_row.append(center + direction * (radius + margin - THICKNESS))
			normal_row.append(direction)
		outer.append(outer_row)
		inner.append(inner_row)
		outward.append(normal_row)
	var axis := (b - a).normalized()
	for row in rows:
		for column in columns:
			var facing := outward[row][column] + outward[row + 1][column + 1]
			_add_quad(outer[row][column], outer[row][column + 1], outer[row + 1][column + 1], outer[row + 1][column], facing, IRON)
	# Friso: a espessura nas quatro bordas.
	for column in columns:
		_add_quad(outer[0][column], outer[0][column + 1], inner[0][column + 1], inner[0][column], -axis, IRON_EDGE)
		if not cap:
			_add_quad(outer[rows][column], outer[rows][column + 1], inner[rows][column + 1], inner[rows][column], axis, IRON_EDGE)
	if not closed:
		for row in rows:
			for column: int in [0, columns]:
				var side := outward[row][column].cross(axis)
				if side.dot(outward[row][column] - outward[row][columns / 2]) < 0.0:
					side = -side
				_add_quad(outer[row][column], outer[row + 1][column], inner[row + 1][column], inner[row][column], side, IRON_EDGE)
	if cap:
		var point := b + axis * 0.035
		for column in columns:
			_add_triangle(outer[rows][column], outer[rows][column + 1], point, axis + outward[rows][column], IRON)
	# Filete em cada borda e rebites nos cantos, que é o que se lê de longe.
	for row: int in ([0] if cap else [0, rows]):
		var toward := 1 if row == 0 else -1
		for column in columns:
			var lift := (outward[row][column] + outward[row][column + 1]).normalized() * 0.003
			var next := row + toward
			_add_quad(
				outer[row][column] + lift, outer[row][column + 1] + lift,
				outer[row][column + 1].lerp(outer[next][column + 1], 0.09 * rows) + lift,
				outer[row][column].lerp(outer[next][column], 0.09 * rows) + lift,
				lift, IRON_EDGE)
		if not closed:
			for column: int in [0, columns]:
				var inside := column + (1 if column == 0 else -1)
				var spot := outer[row][column].lerp(outer[row][inside], 0.3).lerp(outer[row + toward][column], 0.12 * rows)
				_dome(spot + outward[row][column] * 0.006, outward[row][column], 0.013, 0.013, 0.009, RIVET)


## Cúpula facetada (joelheira e rebite), com a base em volta de `center`.
func _dome(center: Vector3, normal: Vector3, width: float, height: float, depth: float, tint: Color = IRON) -> void:
	var up := Vector3.UP if absf(normal.y) < 0.9 else Vector3.BACK
	var right := up.cross(normal).normalized()
	up = normal.cross(right).normalized()
	var rim := PackedVector3Array()
	var ring := PackedVector3Array()
	for index in 6:
		var angle := TAU * index / 6.0 + PI / 6.0
		var flat := right * cos(angle) * width + up * sin(angle) * height
		rim.append(center + flat - normal * THICKNESS)
		ring.append(center + flat * 0.6 + normal * depth * 0.6)
	var apex := center + normal * depth
	for index in 6:
		var next := (index + 1) % 6
		var facing := (ring[index] + ring[next]) * 0.5 - center + normal * 0.02
		_add_quad(rim[index], rim[next], ring[next], ring[index], facing, IRON_EDGE if tint == IRON else tint)
		_add_triangle(ring[index], ring[next], apex, facing, tint)


func _add_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, facing: Vector3, tint: Color) -> void:
	_add_triangle(a, b, c, facing, tint)
	_add_triangle(a, c, d, facing, tint)


## Triângulo de face plana, virado para `facing` (na Godot a frente é a ordem horária).
func _add_triangle(a: Vector3, b: Vector3, c: Vector3, facing: Vector3, tint: Color) -> void:
	var normal := (b - a).cross(c - a)
	if normal.length_squared() < 1e-12:
		return
	normal = normal.normalized()
	if normal.dot(facing) > 0.0:
		var swap := b
		b = c
		c = swap
	else:
		normal = -normal
	for point: Vector3 in [a, b, c]:
		_vertices.append(point)
		_normals.append(normal)
		_colors.append(tint)
		_bones.append_array([_bind, 0, 0, 0])
		_weights.append_array([1.0, 0.0, 0.0, 0.0])


func _joint(bone: StringName) -> Vector3:
	return _skeleton.get_bone_global_rest(_skeleton.find_bone(bone)).origin


## As próximas peças seguem este osso (índice dele no Skin, que é o que a malha usa).
func _use_bone(bone: StringName) -> void:
	var index := _skeleton.find_bone(bone)
	for bind in _skin.get_bind_count():
		if _skin.get_bind_name(bind) == bone or _skin.get_bind_bone(bind) == index:
			_bind = bind
			return
	push_error("Osso sem vínculo no modelo do boneco: %s" % bone)


func _read_body(body: Array[MeshInstance3D]) -> void:
	for instance in body:
		for surface in instance.mesh.get_surface_count():
			var arrays := instance.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for index: int in arrays[Mesh.ARRAY_INDEX]:
				_triangles.append(points[index])


## Só os triângulos do corpo ao alcance do eixo `a`-`b`: os raios testam bem menos.
func _near(a: Vector3, b: Vector3, reach: float) -> PackedVector3Array:
	var box := AABB(a, Vector3.ZERO).expand(b).grow(reach)
	var near := PackedVector3Array()
	for index in range(0, _triangles.size(), 3):
		var face := AABB(_triangles[index], Vector3.ZERO).expand(_triangles[index + 1]).expand(_triangles[index + 2])
		if box.intersects(face.grow(0.001)):
			for corner in 3:
				near.append(_triangles[index + corner])
	return near


## Só os triângulos que o plano dos raios atravessa (os outros nunca são atingidos).
func _slice(triangles: PackedVector3Array, point: Vector3, normal: Vector3) -> PackedVector3Array:
	var slice := PackedVector3Array()
	var level := normal.dot(point)
	for index in range(0, triangles.size(), 3):
		var first := normal.dot(triangles[index]) - level
		var second := normal.dot(triangles[index + 1]) - level
		var third := normal.dot(triangles[index + 2]) - level
		if minf(first, minf(second, third)) <= 0.0001 and maxf(first, maxf(second, third)) >= -0.0001:
			slice.append(triangles[index])
			slice.append(triangles[index + 1])
			slice.append(triangles[index + 2])
	return slice


## Distância do eixo até a face mais distante do corpo nesta direção, dentro do limite
## (o limite impede a chapa de abraçar o braço ou a outra perna).
func _radius(triangles: PackedVector3Array, from: Vector3, direction: Vector3, min_radius: float, max_radius: float) -> float:
	var farthest := min_radius
	for index in range(0, triangles.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(from, direction, triangles[index], triangles[index + 1], triangles[index + 2])
		if hit != null:
			var distance := from.distance_to(hit)
			if distance <= max_radius:
				farthest = maxf(farthest, distance)
	return farthest


func _commit() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_BONES] = _bones
	arrays[Mesh.ARRAY_WEIGHTS] = _weights
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if _material == null:
		# Ferro fosco: um pouco de metal, sem espelho, para o renderizador Mobile.
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.metallic = 0.45
		_material.roughness = 0.5
	mesh.surface_set_material(0, _material)
	return mesh
