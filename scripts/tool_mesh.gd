class_name ToolMesh
extends ArrayMesh
## Malha simples de ferramenta, montada no código com caixas: cabo marrom e
## cabeça cinza. O cabo fica na vertical, de y = -0,35 a 0,35, e a cabeça no topo.
## "axe" tem a lâmina de lado; "pickaxe", a ponta atravessada; "club", a cabeça grossa de madeira.

## "axe", "pickaxe", "club" (porrete) ou "bow" (arco). Trocar remonta a malha.
@export var shape: StringName = &"axe":
	set(value):
		shape = value
		_build()

## Cor da cabeça (a reforçada usa sílex escuro). Trocar remonta a malha.
@export var head_color: Color = Color(0.62, 0.62, 0.66):
	set(value):
		head_color = value
		_build()


func _init() -> void:
	_build()


func _build() -> void:
	clear_surfaces()
	if shape == &"bow":
		_build_bow()
		return
	if shape == &"club":
		_build_club()
		return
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
	_add_part(head_box, head_at, head_color)


func _add_part(box: BoxMesh, at: Transform3D, color: Color) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	builder.set_material(material)
	builder.append_from(box, 0, at)
	builder.commit(self)


## Porrete: cabo fino, cabeça grossa de madeira e uma amarra de fibra.
func _build_club() -> void:
	var handle := BoxMesh.new()
	handle.size = Vector3(0.055, 0.5, 0.055)
	_add_part(handle, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.1, 0.0)), Color(0.45, 0.3, 0.17))
	var head := BoxMesh.new()
	head.size = Vector3(0.15, 0.3, 0.15)
	_add_part(head, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.28, 0.0)), Color(0.38, 0.25, 0.14))
	var tie := BoxMesh.new()
	tie.size = Vector3(0.1, 0.06, 0.1)
	_add_part(tie, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.12, 0.0)), Color(0.55, 0.6, 0.3))


## Arco: três segmentos de madeira que se encontram, curvados para o lado da corda,
## e a corda esticada de uma ponta à outra.
func _build_bow() -> void:
	var wood := Color(0.45, 0.3, 0.17)
	var middle := BoxMesh.new()
	middle.size = Vector3(0.06, 0.34, 0.06)
	_add_part(middle, Transform3D.IDENTITY, wood)
	for direction: float in [1.0, -1.0]:
		var limb := BoxMesh.new()
		limb.size = Vector3(0.05, 0.3, 0.05)
		var at := Transform3D(Basis(Vector3(0, 0, 1), direction * 0.45), Vector3(-0.063, direction * 0.3, 0.0))
		_add_part(limb, at, wood)
	var string_box := BoxMesh.new()
	string_box.size = Vector3(0.01, 0.86, 0.01)
	_add_part(string_box, Transform3D(Basis.IDENTITY, Vector3(-0.125, 0.0, 0.0)), Color(0.85, 0.82, 0.7))
