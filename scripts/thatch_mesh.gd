class_name ThatchMesh
extends ArrayMesh
## Malha do feixe de palha, montada no código com cilindros finos amarelo-palha
## deitados (sete hastes juntas) e uma amarra marrom clara no meio.
## O feixe fica ao longo do eixo X, como o galho que ele substitui no chão.

const STRAW: Color = Color(0.86, 0.74, 0.32)
const TIE: Color = Color(0.5, 0.36, 0.2)
const LENGTH: float = 0.5
const STRAW_RADIUS: float = 0.035


func _init() -> void:
	_build()


func _build() -> void:
	clear_surfaces()
	# Uma haste no centro e seis em volta, com um leve desencontro no comprimento.
	var offsets: Array[Vector2] = [Vector2.ZERO]
	for i in 6:
		offsets.append(Vector2.from_angle(TAU * i / 6.0) * STRAW_RADIUS * 2.0)
	var lying := Basis(Vector3(0, 0, 1), PI / 2.0)
	for i in offsets.size():
		var stalk := CylinderMesh.new()
		stalk.top_radius = STRAW_RADIUS
		stalk.bottom_radius = STRAW_RADIUS
		stalk.height = LENGTH - (0.04 if i % 2 == 1 else 0.0)
		stalk.radial_segments = 5
		stalk.rings = 1
		var at := Transform3D(lying, Vector3(0.0, offsets[i].x, offsets[i].y))
		_add_part(stalk, at, STRAW)
	var band := CylinderMesh.new()
	band.top_radius = STRAW_RADIUS * 3.4
	band.bottom_radius = STRAW_RADIUS * 3.4
	band.height = 0.06
	band.radial_segments = 8
	band.rings = 1
	_add_part(band, Transform3D(lying, Vector3.ZERO), TIE)


func _add_part(shape: Mesh, at: Transform3D, color: Color) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	builder.set_material(material)
	builder.append_from(shape, 0, at)
	builder.commit(self)
