class_name ThatchPieceMesh
extends ArrayMesh
## Malha das peças de construção de palha, montada no código: hastes de palha
## amarradas com varas de madeira, no mesmo estilo primitivo do feixe (ThatchMesh).
##
## Uma superfície só, com a cor em cada vértice. As peças vizinhas se encontram em
## varas (postes) idênticas, então as junções não brigam em profundidade (z-fighting).
## Medidas em metros, na célula de 2 m: veja StructureRules.

enum Part { FLOOR, WALL, DOOR_FRAME, DOOR_LEAF, ROOF }

const STRAW: Array[Color] = [
	Color(0.86, 0.74, 0.32), Color(0.80, 0.67, 0.28), Color(0.91, 0.80, 0.42),
]
const WOOD: Color = Color(0.40, 0.27, 0.15)
const TIE: Color = Color(0.52, 0.38, 0.22)
## Lado da célula e altura da parede (iguais aos de StructureRules, repetidos
## para o recurso não depender de outro script ao carregar).
const SIDE: float = 2.0
const HEIGHT: float = 2.4
const POST: float = 0.2

@export var part: Part = Part.FLOOR:
	set(value):
		part = value
		_build()

## Só o piso: quanto o corpo desce abaixo do topo (a base enterrada).
@export var depth: float = 0.5:
	set(value):
		depth = value
		_build()

var _st: SurfaceTool


func _build() -> void:
	clear_surfaces()
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match part:
		Part.FLOOR:
			_build_floor()
		Part.WALL:
			_build_wall()
		Part.DOOR_FRAME:
			_build_door_frame()
		Part.DOOR_LEAF:
			_build_door_leaf()
		Part.ROOF:
			_build_roof()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 1.0
	_st.set_material(material)
	_st.commit(self)
	_st = null


func _build_floor() -> void:
	# Base escondida na terra (a saia que cobre o vão) e esteira de hastes deitadas.
	var top := 0.04
	var body := maxf(depth - 0.06, 0.2)
	_box(Vector3(0.0, top - body / 2.0, 0.0), Vector3(SIDE, body, SIDE), STRAW[1])
	# Amarras de vara em volta da base e estacas nos cantos, para parecer uma base
	# de palha e não uma laje flutuando. Iguais em peças vizinhas (sem briga de profundidade).
	var band_y := -0.25
	while band_y > top - body + 0.1:
		_box(Vector3(0.0, band_y, 0.0), Vector3(SIDE + 0.05, 0.08, SIDE + 0.05), TIE)
		band_y -= 0.5
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(Vector3(sx * SIDE / 2.0, top - body / 2.0 + 0.05, sz * SIDE / 2.0), Vector3(0.18, body + 0.1, 0.18), WOOD)
	var lying := Basis(Vector3(0, 0, 1), PI / 2.0)
	for i in 20:
		var z := -0.95 + i * 0.1
		_prism(Transform3D(lying, Vector3(0.0, 0.04, z)), 0.045, SIDE, 5, STRAW[i % 3])
	for x in [-0.67, 0.0, 0.67]:
		_box(Vector3(x, 0.08, 0.0), Vector3(0.07, 0.04, SIDE), WOOD)


func _build_wall() -> void:
	_add_posts(HEIGHT)
	_add_straw_panel(-0.9, 0.9, 0.0, 2.3)
	_add_ties(-0.9, 0.9, [0.45, 1.2, 1.95])


func _build_door_frame() -> void:
	_add_posts(HEIGHT)
	# Dois painéis ao lado do vão (0,3 m cada) e a verga em cima dele.
	_add_straw_panel(0.7, 0.9, 0.0, 2.3)
	_add_straw_panel(-0.9, -0.7, 0.0, 2.3)
	_add_straw_panel(-0.6, 0.6, 2.05, 2.3)
	for x in [-0.65, 0.65]:
		_box(Vector3(x, 1.0, 0.0), Vector3(0.1, 2.0, 0.16), WOOD)
	_box(Vector3(0.0, 2.02, 0.0), Vector3(1.4, 0.1, 0.16), WOOD)
	_add_ties(0.7, 0.9, [0.6, 1.7])
	_add_ties(-0.9, -0.7, [0.6, 1.7])


func _build_door_leaf() -> void:
	# A folha parte da dobradiça (x = 0) e vai até x = 1,2.
	_box(Vector3(0.04, 0.975, 0.0), Vector3(0.08, 1.95, 0.1), WOOD)
	_box(Vector3(1.16, 0.975, 0.0), Vector3(0.08, 1.95, 0.1), WOOD)
	_add_straw_panel(0.1, 1.1, 0.0, 1.9)
	_add_ties(0.08, 1.12, [0.3, 0.97, 1.65])


func _build_roof() -> void:
	# Varas de apoio por baixo e hastes deitadas por cima.
	for x in [-0.7, 0.0, 0.7]:
		_box(Vector3(x, HEIGHT - 0.06, 0.0), Vector3(0.12, 0.12, SIDE), WOOD)
	var lying := Basis(Vector3(0, 0, 1), PI / 2.0)
	for i in 20:
		var z := -0.95 + i * 0.1
		_prism(Transform3D(lying, Vector3(0.0, HEIGHT + 0.05, z)), 0.055, SIDE, 5, STRAW[(i + 1) % 3])


## Os dois postes de madeira dos cantos: iguais nas peças vizinhas.
func _add_posts(height: float) -> void:
	for x in [-1.0, 1.0]:
		_box(Vector3(x, height / 2.0, 0.0), Vector3(POST, height, POST), WOOD)


## Hastes de palha em pé entre x0 e x1, de y0 a y1, com alturas que variam um pouco.
func _add_straw_panel(x0: float, x1: float, y0: float, y1: float) -> void:
	var count := maxi(1, roundi((x1 - x0) / 0.1))
	var step := (x1 - x0) / count
	for i in count:
		var top := y1 - 0.06 * float((i * 7) % 4) / 3.0
		var height := top - y0
		var at := Vector3(x0 + step * (i + 0.5), y0 + height / 2.0, 0.0)
		_prism(Transform3D(Basis.IDENTITY, at), 0.058, height, 5, STRAW[i % 3])


## Varas que amarram a palha, uma de cada lado.
func _add_ties(x0: float, x1: float, heights: Array) -> void:
	for y: float in heights:
		for side in [-1.0, 1.0]:
			_box(Vector3((x0 + x1) / 2.0, y, 0.077 * side), Vector3(x1 - x0, 0.07, 0.036), TIE)


func _box(center: Vector3, size: Vector3, color: Color) -> void:
	var h := size / 2.0
	var faces := [
		[Vector3.RIGHT, Vector3.UP, Vector3.BACK],
		[Vector3.LEFT, Vector3.UP, Vector3.FORWARD],
		[Vector3.UP, Vector3.BACK, Vector3.RIGHT],
		[Vector3.DOWN, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3.BACK, Vector3.UP, Vector3.LEFT],
		[Vector3.FORWARD, Vector3.UP, Vector3.RIGHT],
	]
	for face: Array in faces:
		var n: Vector3 = face[0]
		var u: Vector3 = face[1]
		var v: Vector3 = face[2]
		var c := center + n * (h * n.abs()).length()
		var du := u * (h * u.abs()).length()
		var dv := v * (h * v.abs()).length()
		var a := c - du - dv
		var b := c + du - dv
		var d := c + du + dv
		var e := c - du + dv
		_tri(a, b, d, n, color)
		_tri(a, d, e, n, color)


## Prisma de `sides` lados em volta do eixo Y local, com tampas.
func _prism(at: Transform3D, radius: float, height: float, sides: int, color: Color) -> void:
	var bottom: Array[Vector3] = []
	var top: Array[Vector3] = []
	for i in sides:
		var angle := TAU * i / sides
		var ring := Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
		bottom.append(at * (ring + Vector3(0.0, -height / 2.0, 0.0)))
		top.append(at * (ring + Vector3(0.0, height / 2.0, 0.0)))
	var up := (at.basis * Vector3.UP).normalized()
	var center_bottom := at * Vector3(0.0, -height / 2.0, 0.0)
	var center_top := at * Vector3(0.0, height / 2.0, 0.0)
	for i in sides:
		var j := (i + 1) % sides
		var mid_angle := TAU * (i + 0.5) / sides
		var n := (at.basis * Vector3(cos(mid_angle), 0.0, sin(mid_angle))).normalized()
		_tri(bottom[i], bottom[j], top[j], n, color)
		_tri(bottom[i], top[j], top[i], n, color)
		_tri(center_top, top[i], top[j], up, color)
		_tri(center_bottom, bottom[i], bottom[j], -up, color)


## Um triângulo com a normal de fora dada. A ordem dos vértices é ajustada para a
## frente ficar para fora (a Godot usa o sentido horário).
func _tri(a: Vector3, b: Vector3, c: Vector3, normal: Vector3, color: Color) -> void:
	if (b - a).cross(c - a).dot(normal) > 0.0:
		var swap := b
		b = c
		c = swap
	for point in [a, b, c]:
		_st.set_normal(normal)
		_st.set_color(color)
		_st.add_vertex(point)
