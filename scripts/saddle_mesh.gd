class_name SaddleMesh
extends ArrayMesh
## Malha da sela, montada no código só com caixas e um cilindro (como ToolMesh).
##
## A origem fica no meio do assento, na altura do topo da manta; a frente é -Z.
## A mesma malha serve de item no chão, de ícone e de sela nas costas do dino:
## manta vermelha com franja clara pendurada dos dois lados, assento e arção de
## couro, cintas de corda e um rolo de palha atrás.
## É uma superfície só, com a cor de cada peça nos vértices (poucas chamadas de desenho).

const BLANKET: Color = Color(0.56, 0.2, 0.15)
const TRIM: Color = Color(0.86, 0.76, 0.54)
const LEATHER: Color = Color(0.4, 0.25, 0.14)
const ROPE: Color = Color(0.74, 0.6, 0.38)
const THATCH: Color = Color(0.82, 0.7, 0.4)
const IRON: Color = Color(0.66, 0.7, 0.76)
## Quanto as abas da manta abrem para fora, em radianos, acompanhando a barriga.
const FLAP_ANGLE: float = 0.3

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
	_commit()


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
