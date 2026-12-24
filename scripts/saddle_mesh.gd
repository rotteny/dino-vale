class_name SaddleMesh
extends ArrayMesh
## Malha da sela, montada no código só com caixas e um cilindro (como ToolMesh).
##
## A origem fica no meio do assento, na altura do topo da manta; a frente é -Z.
## A mesma malha serve de item no chão, de ícone e de sela nas costas do dino:
## manta vermelha com franja clara pendurada dos dois lados, assento e arção de
## couro, cintas de corda e um rolo de palha atrás.
## Com `back` (o dorso medido da espécie), a manta, as cintas, as placas e o assento
## se moldam ao corpo; sem ele, a manta é plana com abas retas.
## É uma superfície só, com a cor de cada peça nos vértices (poucas chamadas de desenho).

const BLANKET: Color = Color(0.56, 0.2, 0.15)
const TRIM: Color = Color(0.86, 0.76, 0.54)
const LEATHER: Color = Color(0.4, 0.25, 0.14)
const ROPE: Color = Color(0.74, 0.6, 0.38)
const THATCH: Color = Color(0.82, 0.7, 0.4)
const IRON: Color = Color(0.66, 0.7, 0.76)
## Quanto as abas da manta abrem para fora, em radianos, acompanhando a barriga.
const FLAP_ANGLE: float = 0.3
## Folga da manta por cima do dorso, e das peças por cima dela, em metros.
const LIFT: float = 0.04

## Cores da manta e da franja: a sela de couro (nível 2) usa outras que a rústica.
@export var blanket_color: Color = BLANKET:
	set(value):
		blanket_color = value
		_build()
@export var trim_color: Color = TRIM:
	set(value):
		trim_color = value
		_build()
## Medidas da manta, por espécie. Os padrões são as do Trike (o corpo dele tem
## uns 1,5 m de largura). Mudar qualquer uma refaz a malha.
## Metade da largura da manta, em metros.
@export var half_width: float = 0.85:
	set(value):
		half_width = value
		_build()
## Comprimento da manta, na direção do corpo.
@export var length: float = 1.7:
	set(value):
		length = value
		_build()
## Comprimento das abas que pendem dos lados.
@export var flap_length: float = 0.45:
	set(value):
		flap_length = value
		_build()
## Escala do assento de couro com os arções (1 = o do Trike).
@export var seat_scale: float = 1.0:
	set(value):
		seat_scale = value
		_build()
## Rolo de palha atrás do assento. Em corpo curto atrapalha: tire.
@export var has_roll: bool = true:
	set(value):
		has_roll = value
		_build()

## Sela reforçada (nível 3): placas de ferro nas abas e nos arções.
@export var plated: bool = false:
	set(value):
		plated = value
		_build()

## Sela de carga: fardos amarrados dos dois lados, para se distinguir de longe.
@export var packs: bool = false:
	set(value):
		packs = value
		_build()

## Dorso da espécie: com ele, a manta segue o corpo.
@export var back: SaddleBack:
	set(value):
		back = value
		_build()

var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()


func _init() -> void:
	_build()


func _build() -> void:
	_vertices.clear()
	_normals.clear()
	_colors.clear()
	_indices.clear()
	clear_surfaces()
	if back != null and back.stations.size() > 1:
		_build_draped()
		_commit()
		return
	var half_length := length * 0.5
	var strap_z := length * (0.38 / 1.7)
	# Manta por cima e abas dos dois lados.
	_add_box(Vector3(half_width * 2.0, 0.06, length), Vector3(0.0, -0.03, 0.0), blanket_color)
	_add_box(Vector3(half_width * 2.0 + 0.04, 0.07, 0.09), Vector3(0.0, -0.03, -half_length), trim_color)
	_add_box(Vector3(half_width * 2.0 + 0.04, 0.07, 0.09), Vector3(0.0, -0.03, half_length), trim_color)
	for side: float in [1.0, -1.0]:
		var flap_basis := Basis(Vector3(0, 0, 1), -side * FLAP_ANGLE)
		var top_edge := Vector3(side * half_width, -0.06, 0.0)
		# A aba pende da borda da manta; o centro dela fica meio comprimento abaixo.
		var flap_center := top_edge + flap_basis * Vector3(0.0, -flap_length * 0.5, 0.0)
		_add_box(Vector3(0.05, flap_length, length), flap_center, blanket_color, flap_basis)
		_add_box(Vector3(0.07, 0.07, length + 0.04), top_edge + flap_basis * Vector3(0.0, -flap_length, 0.0), trim_color, flap_basis)
		# Cintas de corda: descem pela aba e prendem a barriga.
		for z: float in [-strap_z, strap_z]:
			var strap_center := top_edge + flap_basis * Vector3(0.0, -flap_length * 0.5, 0.0) + Vector3(side * 0.03, 0.0, z)
			_add_box(Vector3(0.06, flap_length + 0.08, 0.07), strap_center, ROPE, flap_basis)
		if plated:
			var plate_center := top_edge + flap_basis * Vector3(0.0, -flap_length * 0.5, 0.0) + Vector3(side * 0.035, 0.0, 0.0)
			_add_box(Vector3(0.06, flap_length * 0.7, strap_z * 1.4), plate_center, IRON, flap_basis)
	for z: float in [-strap_z, strap_z]:
		_add_box(Vector3(half_width * 2.0 + 0.06, 0.04, 0.07), Vector3(0.0, 0.0, z), ROPE)
	# Assento de couro, com arção atrás e na frente.
	var k := seat_scale
	_add_box(Vector3(0.7, 0.12, 0.8) * k, Vector3(0.0, 0.06, 0.05) * k, LEATHER)
	_add_box(Vector3(0.7, 0.3, 0.1) * k, Vector3(0.0, 0.2, 0.45) * k, LEATHER)
	_add_box(Vector3(0.3, 0.22, 0.1) * k, Vector3(0.0, 0.17, -0.4) * k, LEATHER)
	if plated:
		_add_box(Vector3(0.72, 0.06, 0.12) * k, Vector3(0.0, 0.37, 0.45) * k, IRON)
		_add_box(Vector3(0.32, 0.06, 0.12) * k, Vector3(0.0, 0.3, -0.4) * k, IRON)
	if has_roll:
		# Rolo de palha atrás, de lado a lado.
		var roll := CylinderMesh.new()
		roll.top_radius = 0.13
		roll.bottom_radius = 0.13
		roll.height = 0.85
		roll.radial_segments = 8
		roll.rings = 1
		_add_part(roll, Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), Vector3(0.0, 0.17, 0.66)), THATCH)
	if packs:
		for side: float in [-1.0, 1.0]:
			_add_pack(Vector3(side * half_width * 0.75, 0.0, length * 0.22), side)
	_commit()


## Um fardo (dois volumes e a corda) sobre a manta, com a base no ponto `at`.
func _add_pack(at: Vector3, side: float) -> void:
	var k := clampf(seat_scale, 0.55, 1.2)
	_add_box(Vector3(0.3, 0.34, 0.5) * k, at + Vector3(0.0, 0.17 * k, 0.0), THATCH)
	_add_box(Vector3(0.24, 0.16, 0.36) * k, at + Vector3(side * 0.02, 0.42 * k, 0.0), LEATHER)
	_add_box(Vector3(0.33, 0.37, 0.06) * k, at + Vector3(0.0, 0.17 * k, 0.0), ROPE)


## A sela moldada no dorso: manta até `half_width + flap_length` de cada lado do
## alto do corpo, com o resto (cintas, placas, assento) por cima dela.
func _build_draped() -> void:
	var z0 := back.stations[0]
	var z1 := back.stations[back.stations.size() - 1]
	var edge := half_width + flap_length
	var middle := (z0 + z1) * 0.5
	var strap_z := (z1 - z0) * 0.24
	# Manta, com a franja nas quatro bordas.
	_add_band(-edge, edge, z0, z1, LIFT, -1.0, blanket_color)
	for z: float in [z0 - 0.02, z1 - 0.07]:
		_add_band(-edge - 0.02, edge + 0.02, z, z + 0.09, LIFT + 0.012, 0.06, trim_color)
	for side: float in [-1.0, 1.0]:
		_add_band(side * (edge - 0.07), side * (edge + 0.02), z0 - 0.02, z1 + 0.02, LIFT + 0.018, 0.06, trim_color)
		if plated:
			_add_band(side * (half_width + flap_length * 0.05), side * (half_width + flap_length * 0.75),
					middle - strap_z * 0.7, middle + strap_z * 0.7, LIFT + 0.05, 0.05, IRON)
	# Cintas de corda, dando a volta por cima da manta.
	for z: float in [middle - strap_z, middle + strap_z]:
		_add_band(-edge - 0.08, edge + 0.08, z - 0.035, z + 0.035, LIFT + 0.032, 0.04, ROPE)
	# Assento de couro e arções: a base segue a manta, o topo é quase plano.
	var k := seat_scale
	var half_seat := 0.33 * k
	var seat_front := -0.35 * k
	var seat_back := 0.45 * k
	var front_top := maxf(_crown(seat_front, half_seat) + 0.09 * k, back.seat_floor)
	var back_top := maxf(_crown(seat_back, half_seat) + 0.09 * k, back.seat_floor)
	var mid_top := maxf(_crown((seat_front + seat_back) * 0.5, half_seat) + 0.09 * k, back.seat_floor)
	# Sobe o assento inteiro se o meio do dorso passar da reta entre as pontas.
	var rise := maxf(mid_top - (front_top + back_top) * 0.5, 0.0)
	front_top += rise
	back_top += rise
	var seat := Vector2(front_top, back_top)
	_add_cushion(half_seat, seat_front, seat_back, seat, 0.0, LEATHER)
	_add_cushion(half_seat, seat_back - 0.11 * k, seat_back + 0.02, seat, 0.2 * k, LEATHER)
	_add_cushion(0.15 * k, seat_front - 0.09 * k, seat_front + 0.03 * k, seat, 0.14 * k, LEATHER)
	if plated:
		_add_box(Vector3(0.68 * k, 0.06, 0.15 * k), Vector3(0.0, back_top + 0.22 * k, seat_back - 0.045 * k), IRON)
		_add_box(Vector3(0.32 * k, 0.06, 0.13 * k), Vector3(0.0, front_top + 0.16 * k, seat_front - 0.03 * k), IRON)
	if has_roll:
		# Rolo de palha atrás, de lado a lado.
		var roll := CylinderMesh.new()
		roll.top_radius = 0.13
		roll.bottom_radius = 0.13
		roll.height = 0.85
		roll.radial_segments = 8
		roll.rings = 1
		var roll_z := z1 - 0.16
		var at := Vector3(0.0, _crown(roll_z, 0.3) + 0.11, roll_z)
		_add_part(roll, Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), at), THATCH)
	if packs:
		var pack_z := lerpf(seat_back, z1, 0.45)
		for side: float in [-1.0, 1.0]:
			var arc := side * half_width * 0.75
			var point := back.get_point_at(pack_z, arc)
			_add_pack(Vector3(point.x, point.y + LIFT, pack_z), side)


## Altura do topo da manta mais alta sob uma peça de meia largura `half` em `z`.
func _crown(z: float, half: float) -> float:
	var best := -10.0
	for i in 9:
		var arc := lerpf(-half, half, i / 8.0)
		best = maxf(best, back.get_point_at(z, arc).y + LIFT)
	return best


## Faixa moldada no dorso, do arco s0 ao s1 e de z0 a z1. Por cima fica `lift`
## acima do corpo; por baixo, `thickness` abaixo disso (-1 = até o corpo parado).
func _add_band(s0: float, s1: float, z0: float, z1: float, lift: float, thickness: float, color: Color) -> void:
	if s0 > s1:
		var swap := s0
		s0 = s1
		s1 = swap
	var zs := PackedFloat32Array([z0])
	for z in back.stations:
		if z > z0 + 0.01 and z < z1 - 0.01:
			zs.append(z)
	zs.append(z1)
	var columns := maxi(int(ceil((s1 - s0) / back.spacing)), 1)
	var top: Array[PackedVector3Array] = []
	var bottom: Array[PackedVector3Array] = []
	for z in zs:
		var upper := PackedVector3Array()
		var lower := PackedVector3Array()
		for i in columns + 1:
			var arc := lerpf(s0, s1, i / float(columns))
			var point := back.get_point_at(z, arc)
			var normal := _normal_at(z, arc)
			var high := point + normal * lift
			var low := back.get_point_at(z, arc, true) - normal * 0.02 if thickness < 0.0 else high - normal * thickness
			upper.append(Vector3(high.x, high.y, z))
			lower.append(Vector3(low.x, low.y, z))
		top.append(upper)
		bottom.append(lower)
	_add_solid(top, bottom, color)


func _normal_at(z: float, arc: float) -> Vector2:
	var tangent := back.get_point_at(z, arc + back.spacing) - back.get_point_at(z, arc - back.spacing)
	return Vector2(-tangent.y, tangent.x).normalized()


## Peça do assento: base colada na manta e topo na reta `tops` (altura na frente e
## atrás do assento) mais `extra`.
func _add_cushion(half: float, z0: float, z1: float, tops: Vector2, extra: float, color: Color) -> void:
	var top: Array[PackedVector3Array] = []
	var bottom: Array[PackedVector3Array] = []
	for row in 5:
		var z := lerpf(z0, z1, row / 4.0)
		var y := lerpf(tops.x, tops.y, clampf(inverse_lerp(-0.35 * seat_scale, 0.45 * seat_scale, z), 0.0, 1.0)) + extra
		var upper := PackedVector3Array()
		var lower := PackedVector3Array()
		for i in 7:
			var point := back.get_point_at(z, lerpf(-half, half, i / 6.0))
			upper.append(Vector3(point.x, y, z))
			lower.append(Vector3(point.x, minf(point.y + LIFT - 0.02, y - 0.07), z))
		top.append(upper)
		bottom.append(lower)
	_add_solid(top, bottom, color)


## Fecha um sólido entre duas grades iguais (linhas em z, colunas de -X para +X).
func _add_solid(top: Array[PackedVector3Array], bottom: Array[PackedVector3Array], color: Color) -> void:
	var rows := top.size() - 1
	var columns := top[0].size() - 1
	for r in rows:
		for c in columns:
			_add_quad(top[r][c], top[r][c + 1], top[r + 1][c + 1], top[r + 1][c], color)
			_add_quad(bottom[r][c], bottom[r + 1][c], bottom[r + 1][c + 1], bottom[r][c + 1], color)
		_add_quad(top[r][0], top[r + 1][0], bottom[r + 1][0], bottom[r][0], color)
		_add_quad(top[r][columns], bottom[r][columns], bottom[r + 1][columns], top[r + 1][columns], color)
	for c in columns:
		_add_quad(top[0][c], bottom[0][c], bottom[0][c + 1], top[0][c + 1], color)
		_add_quad(top[rows][c], top[rows][c + 1], bottom[rows][c + 1], bottom[rows][c], color)


## Quadrilátero de face chapada, com os cantos no sentido horário visto de fora.
func _add_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	var normal := (c - a).cross(b - a).normalized()
	var first := _vertices.size()
	for vertex: Vector3 in [a, b, c, d]:
		_vertices.append(vertex)
		_normals.append(normal)
		_colors.append(color)
	for index: int in [0, 1, 2, 0, 2, 3]:
		_indices.append(first + index)


func _add_box(size: Vector3, at: Vector3, color: Color, rotation: Basis = Basis.IDENTITY) -> void:
	var box := BoxMesh.new()
	box.size = size
	_add_part(box, Transform3D(rotation, at), color)


## Junta a peça (já com a cor) nas listas que viram a única superfície da malha.
func _add_part(shape: Mesh, at: Transform3D, color: Color) -> void:
	var arrays := shape.surface_get_arrays(0)
	var shape_vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var shape_normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var shape_indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var first := _vertices.size()
	for index in shape_vertices.size():
		_vertices.append(at * shape_vertices[index])
		_normals.append((at.basis * shape_normals[index]).normalized())
		_colors.append(color)
	for index in shape_indices:
		_indices.append(first + index)


## Uma superfície só, com a cor de cada peça nos vértices: um desenho a menos por peça.
func _commit() -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _indices
	add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.9
	surface_set_material(0, material)
