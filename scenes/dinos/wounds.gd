class_name Wounds
extends Node
## Feridas na pele, que crescem com a vida perdida (ver wounds.gdshader).
##
## É por elas que o jogador percebe se um dino está mal, já que não há barra de
## vida. Os limites ficam no shader, nos campos scratch_start e gash_start.

const WOUNDS_SHADER: Shader = preload("res://scenes/dinos/wounds.gdshader")
## Todo modelo é medido como se tivesse este comprimento, para o desenho ter o
## mesmo tamanho relativo em dinos grandes e pequenos.
const PATTERN_LENGTH: float = 5.0

## Malhas já preparadas, uma por modelo, divididas entre os dinos da espécie.
static var _prepared: Dictionary[Mesh, Mesh] = {}

var _material: ShaderMaterial


func setup(model: Node3D) -> void:
	_material = ShaderMaterial.new()
	_material.shader = WOUNDS_SHADER
	for child in model.find_children("*", "MeshInstance3D", true, false):
		var part := child as MeshInstance3D
		if not _prepared.has(part.mesh):
			_prepared[part.mesh] = _with_rest_positions(part.mesh)
		part.mesh = _prepared[part.mesh]
		part.material_overlay = _material


func show_damage(health_fraction: float) -> void:
	_material.set_shader_parameter("damage", 1.0 - health_fraction)


## Copia a malha guardando em CUSTOM0 a posição original de cada vértice. O
## shader só enxerga a posição já movida pela animação.
func _with_rest_positions(source: Mesh) -> Mesh:
	var size := source.get_aabb().size
	var scale := PATTERN_LENGTH / maxf(size.x, maxf(size.y, size.z))
	var mesh := ArrayMesh.new()
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var rest := PackedFloat32Array()
		for vertex: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
			rest.append_array([vertex.x * scale, vertex.y * scale, vertex.z * scale])
		arrays[Mesh.ARRAY_CUSTOM0] = rest
		var flags := Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		# O modelo usa 8 ossos por vértice, em vez dos 4 de costume.
		flags |= (source as ArrayMesh).surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		mesh.surface_set_material(surface, source.surface_get_material(surface))
	return mesh
