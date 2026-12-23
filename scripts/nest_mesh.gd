class_name NestMesh
extends RefCounted
## O visual do ninho, por código: um leito de palha, gravetos trançados em volta e o ovo
## no meio, na cor da espécie. Sem asset de fora. Os gravetos usam gerador com semente, para
## o ninho ser igual em todo computador.

const STRAW: Color = Color(0.72, 0.6, 0.32)
const TWIG: Color = Color(0.36, 0.25, 0.15)
const RADIUS: float = 0.75
const TWIGS: int = 26

## Um material por cor, para todos os ninhos: apagar um ninho não mexe nos materiais dos outros.
static var _materials: Dictionary[Color, StandardMaterial3D] = {}


static func build(parent: Node3D, egg_color: Color) -> void:
	var bed := CylinderMesh.new()
	bed.top_radius = RADIUS * 0.85
	bed.bottom_radius = RADIUS
	bed.height = 0.1
	bed.radial_segments = 10
	bed.rings = 0
	_add(parent, bed, STRAW, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, 0.0)))
	var rim := TorusMesh.new()
	rim.inner_radius = RADIUS * 0.62
	rim.outer_radius = RADIUS
	rim.rings = 12
	rim.ring_segments = 6
	_add(parent, rim, STRAW.darkened(0.15), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.16, 0.0)))
	var rng := RandomNumberGenerator.new()
	rng.seed = 131
	var twig := BoxMesh.new()
	twig.size = Vector3(0.55, 0.05, 0.05)
	for index in TWIGS:
		var angle := TAU * index / TWIGS + rng.randf_range(-0.1, 0.1)
		var out := Vector3(cos(angle), 0.0, sin(angle))
		# Deitado na borda, quase de lado para o centro, um pouco torto.
		var basis := Basis(Vector3.UP, -angle + PI * 0.5 + rng.randf_range(-0.45, 0.45)) \
				* Basis(Vector3.BACK, rng.randf_range(-0.3, 0.3))
		var at := out * RADIUS * rng.randf_range(0.78, 0.98) + Vector3.UP * rng.randf_range(0.14, 0.27)
		_add(parent, twig, TWIG.lightened(rng.randf_range(0.0, 0.2)), Transform3D(basis, at))
	var egg := SphereMesh.new()
	egg.radius = 0.22
	egg.height = 0.5
	egg.radial_segments = 12
	egg.rings = 6
	_add(parent, egg, egg_color, Transform3D(Basis(Vector3.BACK, 0.35), Vector3(0.0, 0.34, 0.0)))


static func _add(parent: Node3D, mesh: Mesh, color: Color, at: Transform3D) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _get_material(color)
	node.transform = at
	parent.add_child(node)


static func _get_material(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 1.0
		_materials[color] = material
	return _materials[color]
