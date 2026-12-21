class_name ToolMesh
extends ArrayMesh
## Malha simples de ferramenta, montada no código com caixas: cabo marrom e
## cabeça cinza. O cabo fica na vertical, de y = -0,35 a 0,35, e a cabeça no topo.
## "axe" tem a lâmina de lado; "pickaxe", a ponta atravessada.

## "axe" ou "pickaxe". Trocar remonta a malha.
@export var shape: StringName = &"axe":
	set(value):
		shape = value
		_build()


func _init() -> void:
	_build()


func _build() -> void:
	clear_surfaces()
	var handle_box := BoxMesh.new()
	handle_box.size = Vector3(0.06, 0.7, 0.06)
	_add_part(handle_box, Transform3D.IDENTITY, Color(0.45, 0.3, 0.17))
	var head_box := BoxMesh.new()
	var head_at := Transform3D.IDENTITY
	if shape == &"pickaxe":
		head_box.size = Vector3(0.5, 0.07, 0.07)
		head_at.origin = Vector3(0.0, 0.32, 0.0)
	else:
		head_box.size = Vector3(0.22, 0.2, 0.05)
		head_at.origin = Vector3(0.12, 0.25, 0.0)
	_add_part(head_box, head_at, Color(0.62, 0.62, 0.66))


func _add_part(box: BoxMesh, at: Transform3D, color: Color) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	builder.set_material(material)
	builder.append_from(box, 0, at)
	builder.commit(self)
