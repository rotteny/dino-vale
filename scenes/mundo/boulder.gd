class_name Boulder
extends StaticBody3D
## Pedregulho de cenário: rocha grande e sólida que não se coleta, não renasce e não vai no
## save. A forma, o tamanho e a posição vêm do WorldScatter, iguais em todos os computadores.

const GROUP: StringName = &"boulders"
const MESHES: Array[Mesh] = [
	preload("res://assets/models/world/natureza/rock_medium_1.res"),
	preload("res://assets/models/world/natureza/rock_medium_2.res"),
	preload("res://assets/models/world/natureza/rock_medium_3.res"),
]
## Distância em que some: base mais um tanto por unidade de tamanho, em metros.
const VISIBLE_BASE: float = 130.0
const VISIBLE_PER_SIZE: float = 35.0
const DARK_TINT: Color = Color(0.34, 0.31, 0.3)

var variant: int = 0
var size: float = 3.0
## Rocha vulcânica (mais escura).
var dark: bool = false

static var _shapes: Dictionary = {}
static var _dark_materials: Dictionary = {}


func _ready() -> void:
	var mesh_node := $Mesh as MeshInstance3D
	var shape_node := $CollisionShape3D as CollisionShape3D
	var mesh := MESHES[variant]
	mesh_node.mesh = mesh
	mesh_node.scale = Vector3.ONE * size
	mesh_node.visibility_range_end = VISIBLE_BASE + VISIBLE_PER_SIZE * size
	if dark:
		mesh_node.material_override = _dark_material(variant)
	if not _shapes.has(variant):
		_shapes[variant] = mesh.create_convex_shape(true, true)
	shape_node.shape = _shapes[variant]
	# Escala no nó da forma (igual nos três eixos), não no corpo: a física não aceita corpo escalado.
	shape_node.scale = Vector3.ONE * size


static func _dark_material(index: int) -> Material:
	if not _dark_materials.has(index):
		var material := MESHES[index].surface_get_material(0).duplicate() as BaseMaterial3D
		material.albedo_color = DARK_TINT
		_dark_materials[index] = material
	return _dark_materials[index]
