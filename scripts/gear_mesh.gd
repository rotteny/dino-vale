class_name GearMesh
extends ArrayMesh
## Malha simples de roupa e escudo, montada no código com formas básicas. Serve para o
## ícone da mochila e para o item no chão; no corpo do boneco a roupa é a própria Peasant
## com cor (veja PlayerAvatar), e só o escudo usa esta malha.
##
## "shirt", "pants", "boots" ou "shield". Trocar remonta a malha.

@export var shape: StringName = &"shirt":
	set(value):
		shape = value
		_build()
## Cor principal da peça.
@export var color: Color = Color(0.82, 0.74, 0.45):
	set(value):
		color = value
		_build()

const WOOD: Color = Color(0.45, 0.3, 0.17)
const WOOD_LIGHT: Color = Color(0.58, 0.4, 0.22)
const BAND: Color = Color(0.3, 0.2, 0.12)


func _init() -> void:
	_build()


func _build() -> void:
	clear_surfaces()
	match shape:
		&"pants":
			_build_pants()
		&"boots":
			_build_boots()
		&"shield":
			_build_shield()
		_:
			_build_shirt()


## Camisa: tronco e duas mangas curtas.
func _build_shirt() -> void:
	_add_box(Vector3(0.5, 0.55, 0.26), Vector3(0.0, 0.0, 0.0), color)
	for side: float in [1.0, -1.0]:
		_add_box(Vector3(0.2, 0.22, 0.24), Vector3(side * 0.36, 0.17, 0.0), color.darkened(0.08))
	_add_box(Vector3(0.18, 0.05, 0.27), Vector3(0.0, 0.29, 0.0), color.darkened(0.25))


## Calça: cós e duas pernas.
func _build_pants() -> void:
	_add_box(Vector3(0.5, 0.12, 0.26), Vector3(0.0, 0.3, 0.0), color.darkened(0.2))
	for side: float in [1.0, -1.0]:
		_add_box(Vector3(0.22, 0.6, 0.24), Vector3(side * 0.13, -0.06, 0.0), color)


## Botas: duas botas com cano.
func _build_boots() -> void:
	for side: float in [1.0, -1.0]:
		_add_box(Vector3(0.2, 0.2, 0.2), Vector3(side * 0.14, 0.1, 0.0), color)
		_add_box(Vector3(0.2, 0.1, 0.34), Vector3(side * 0.14, -0.05, 0.07), color.darkened(0.2))


## Escudo de madeira: disco de tábuas com um botão no centro e a alça atrás.
## O disco fica de frente para +Z, com o centro em (0, 0, 0).
func _build_shield() -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = 0.34
	disc.bottom_radius = 0.34
	disc.height = 0.06
	disc.radial_segments = 20
	disc.rings = 1
	_add_mesh(disc, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3.ZERO), WOOD_LIGHT)
	for offset: float in [-0.17, 0.0, 0.17]:
		_add_box(Vector3(0.03, 0.66 if offset == 0.0 else 0.58, 0.08), Vector3(offset, 0.0, 0.0), WOOD)
	var boss := SphereMesh.new()
	boss.radius = 0.09
	boss.height = 0.18
	_add_mesh(boss, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.04)), Color(0.55, 0.55, 0.58))
	_add_box(Vector3(0.05, 0.22, 0.05), Vector3(0.0, 0.0, -0.07), BAND)


func _add_box(size: Vector3, at: Vector3, tint: Color) -> void:
	var box := BoxMesh.new()
	box.size = size
	_add_mesh(box, Transform3D(Basis.IDENTITY, at), tint)


func _add_mesh(source: Mesh, at: Transform3D, tint: Color) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	builder.set_material(material)
	builder.append_from(source, 0, at)
	builder.commit(self)
