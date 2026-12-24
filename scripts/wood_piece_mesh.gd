class_name WoodPieceMesh
extends PieceMeshBase
## Malha das peças de construção de madeira, montada no código: tábuas serradas
## em pé (parede), deitadas (piso e teto), travadas por vigas escuras. Sem textura:
## a cor fica em cada vértice, igual à palha, mas com tábuas retas e vãos finos
## entre elas, para não ser confundida com as hastes de palha.
##
## As peças vizinhas se encontram em vigas (postes) idênticas, então as junções não
## brigam em profundidade (z-fighting). Medidas em metros, na célula de 2 m.
## StonePieceMesh herda daqui e troca a geometria de cada parte.

enum Part {
	FLOOR, WALL, DOOR_FRAME, DOOR_LEAF, ROOF, BED, FENCE, GATE_FRAME, GATE_LEAF, COLUMN,
	GATE_GIANT_FRAME, GATE_GIANT_LEAF, STAIRS,
}

const PLANKS: Array[Color] = [
	Color(0.50, 0.33, 0.18), Color(0.44, 0.29, 0.16), Color(0.56, 0.38, 0.22),
]
## Vigas e travessas: mais escuras que as tábuas.
const BEAM: Color = Color(0.25, 0.16, 0.09)
## O que se vê no vão entre tábuas.
const GAP: Color = Color(0.15, 0.09, 0.05)
## Lado da célula e altura da parede (iguais aos de StructureRules, repetidos
## para o recurso não depender de outro script ao carregar).
const SIDE: float = 2.0
const HEIGHT: float = 2.4
const POST: float = 0.2
## Largura de cada tábua (a parede de 1,8 m entre os postes leva 9).
const PLANK_WIDTH: float = 0.2
## Espessura da tábua na parede (a peça tem 0,2 m; a tábua deixa uma folga).
const WALL_PLANK_DEPTH: float = 0.15
## Cerca, portão e coluna (iguais aos de StructureRules, repetidos pelo mesmo motivo).
const FENCE_HEIGHT: float = 1.6
const GATE_CLEAR_HEIGHT: float = 4.2
const GATE_LEAF_HEIGHT: float = 2.4
## Portão gigante: vão de 7,0 m e folhas de 4,0 m.
const GATE_GIANT_CLEAR_HEIGHT: float = 7.0
const GATE_GIANT_LEAF_HEIGHT: float = 4.0
const COLUMN_SIZE: float = 0.3
const COLUMN_HEIGHT: float = 2.4

@export var part: Part = Part.FLOOR:
	set(value):
		part = value
		_build()

## Só o piso: quanto o corpo desce abaixo do topo (a base enterrada).
@export var depth: float = 0.5:
	set(value):
		depth = value
		_build()


## Só a escada: largura em células, percurso em células e quanto sobe.
@export var width_cells: int = 1:
	set(value):
		width_cells = value
		_build()
@export var run_cells: int = 1:
	set(value):
		run_cells = value
		_build()
@export var rise: float = 1.8:
	set(value):
		rise = value
		_build()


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
		Part.BED:
			_build_bed()
		Part.FENCE:
			_build_fence()
		Part.GATE_FRAME:
			_build_gate_frame()
		Part.GATE_LEAF:
			_build_gate_leaf()
		Part.COLUMN:
			_build_column()
		Part.STAIRS:
			_build_stairs()
		Part.GATE_GIANT_FRAME:
			_build_gate_frame(GATE_GIANT_CLEAR_HEIGHT, 2.9)
		Part.GATE_GIANT_LEAF:
			_build_gate_leaf(GATE_GIANT_LEAF_HEIGHT, 2.8)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.9
	_st.set_material(material)
	_st.commit(self)
	_st = null


func _build_floor() -> void:
	# Convés de tábuas deitadas (topo em 0,1 m, a altura da colisão) sobre um casco
	# escuro enterrado, com vigas em volta e esteios nos cantos.
	var body := maxf(depth - 0.06, 0.2)
	var bottom := 0.04 - body
	_box(Vector3(0.0, 0.04 - body / 2.0, 0.0), Vector3(SIDE, body, SIDE), GAP)
	var band_y := -0.25
	while band_y > bottom + 0.1:
		_box(Vector3(0.0, band_y, 0.0), Vector3(SIDE + 0.05, 0.1, SIDE + 0.05), BEAM)
		band_y -= 0.5
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(Vector3(sx * SIDE / 2.0, 0.04 - body / 2.0 + 0.05, sz * SIDE / 2.0), Vector3(0.2, body + 0.1, 0.2), BEAM)
	# Viga do topo, rente ao convés.
	_box(Vector3(0.0, 0.0, 0.0), Vector3(SIDE + 0.05, 0.1, SIDE + 0.05), BEAM)
	var count := roundi(SIDE / PLANK_WIDTH)
	for i in count:
		var z := -SIDE / 2.0 + PLANK_WIDTH * (i + 0.5)
		_box(Vector3(0.0, 0.07, z), Vector3(SIDE, 0.06, PLANK_WIDTH - 0.015), PLANKS[i % 3])


func _build_bed() -> void:
	# Cama de casal: estrado de tábuas sobre quatro pés, colchão de palha, dois
	# travesseiros e cabeceira alta no lado -Z (a origem fica no chão, no centro).
	var mattress := Color(0.74, 0.64, 0.38)
	var pillow := Color(0.86, 0.82, 0.7)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(Vector3(sx * 0.72, 0.15, sz * 0.92), Vector3(0.12, 0.3, 0.12), BEAM)
	_box(Vector3(0.0, 0.32, 0.0), Vector3(1.6, 0.06, 2.0), PLANKS[0])
	_box(Vector3(-0.79, 0.34, 0.0), Vector3(0.06, 0.12, 2.0), BEAM)
	_box(Vector3(0.79, 0.34, 0.0), Vector3(0.06, 0.12, 2.0), BEAM)
	_box(Vector3(0.0, 0.34, 0.99), Vector3(1.6, 0.12, 0.06), BEAM)
	_box(Vector3(0.0, 0.34, -0.99), Vector3(1.6, 0.12, 0.06), BEAM)
	_box(Vector3(0.0, 0.62, -1.0), Vector3(1.6, 0.6, 0.08), PLANKS[1])
	_box(Vector3(0.0, 0.41, 0.0), Vector3(1.46, 0.12, 1.86), mattress)
	for sx in [-1.0, 1.0]:
		_box(Vector3(sx * 0.36, 0.52, -0.7), Vector3(0.58, 0.1, 0.4), pillow)


func _build_wall() -> void:
	_add_posts(HEIGHT)
	_add_planks(-0.9, 0.9, 0.0, 2.3)
	_add_frame_beams(-0.9, 0.9, 2.3, [0.45, 1.85])


func _build_door_frame() -> void:
	_add_posts(HEIGHT)
	# Uma tábua de cada lado do vão (entre o poste e a ombreira) e a verga em cima dele.
	_add_planks(0.7, 0.9, 0.0, 2.3)
	_add_planks(-0.9, -0.7, 0.0, 2.3)
	_add_planks(-0.6, 0.6, 2.05, 2.3)
	for x in [-0.65, 0.65]:
		_box(Vector3(x, 1.0, 0.0), Vector3(0.1, 2.0, 0.17), BEAM)
	_box(Vector3(0.0, 2.02, 0.0), Vector3(1.4, 0.1, 0.17), BEAM)
	_box(Vector3(0.0, 2.35, 0.0), Vector3(1.8, 0.1, 0.19), BEAM)


func _build_door_leaf() -> void:
	# A folha parte da dobradiça (x = 0) e vai até x = 1,2.
	_box(Vector3(0.04, 0.975, 0.0), Vector3(0.08, 1.95, 0.1), BEAM)
	_box(Vector3(1.16, 0.975, 0.0), Vector3(0.08, 1.95, 0.1), BEAM)
	for i in 5:
		var x := 0.1 + 0.2 * i + 0.1
		_box(Vector3(x, 0.95, 0.0), Vector3(0.185, 1.9, 0.07), PLANKS[(i + 1) % 3])
	for y in [0.35, 1.55]:
		for side in [-1.0, 1.0]:
			_box(Vector3(0.6, y, 0.055 * side), Vector3(1.1, 0.12, 0.03), BEAM)
	_box(Vector3(1.04, 0.95, 0.07), Vector3(0.05, 0.16, 0.05), BEAM)

func _build_fence() -> void:
	# Postes nas pontas (iguais nos vizinhos), duas travessas e estacas em pé. O corpo
	# desce `depth` abaixo da cota, para cobrir o desnível do terreno sem fresta.
	var top := FENCE_HEIGHT
	for x in [-1.0, 1.0]:
		_box(Vector3(x, (top - depth) / 2.0, 0.0), Vector3(0.16, top + depth, 0.16), BEAM)
	for y in [0.4, 1.1]:
		_box(Vector3(0.0, y, 0.0), Vector3(1.84, 0.1, 0.15), BEAM)
	var count := 8
	var step := 1.8 / count
	for i in count:
		var x := -0.9 + step * (i + 0.5)
		var height := top - 0.1 + depth
		_box(Vector3(x, (top - 0.1 - depth) / 2.0, 0.0), Vector3(step - 0.03, height, 0.07), PLANKS[i % 3])


func _build_gate_frame(clear_height: float = GATE_CLEAR_HEIGHT, post_x: float = 1.9) -> void:
	# Dois esteios altos e a verga na altura do vão livre (4,2 m no médio, 7,0 m no gigante),
	# com mãos-francesas.
	var height := clear_height + 0.2
	var post_size := 0.2
	for x in [-post_x, post_x]:
		_box(Vector3(x, (height - depth) / 2.0, 0.0), Vector3(post_size, height + depth, 0.24), BEAM)
		_box(Vector3(x, 0.45, 0.0), Vector3(post_size + 0.06, 0.5, 0.3), PLANKS[0])
	_box(Vector3(0.0, clear_height + 0.1, 0.0), Vector3((post_x + 0.1) * 2.0, 0.2, 0.24), BEAM)
	for x in [-1.0, 1.0]:
		_box(Vector3(x * (post_x - 0.35), clear_height - 0.25, 0.0), Vector3(0.5, 0.12, 0.14), BEAM)


func _build_gate_leaf(top: float = GATE_LEAF_HEIGHT, length: float = 1.8) -> void:
	# A folha parte da dobradiça (x = 0) e vai até x = `length`. O corpo desce `depth`.
	for x in [0.05, length - 0.05]:
		_box(Vector3(x, (top - depth) / 2.0, 0.0), Vector3(0.1, top + depth, 0.12), BEAM)
	var rails: Array[float] = [0.4, top - 0.4]
	if top > 3.0:
		rails.append(top / 2.0)
	for y in rails:
		_box(Vector3(length / 2.0, y, 0.0), Vector3(length - 0.1, 0.12, 0.14), BEAM)
	var count := roundi((length - 0.2) / 0.2)
	var step := (length - 0.2) / count
	for i in count:
		var x := 0.1 + step * (i + 0.5)
		_box(Vector3(x, (top - 0.05 - depth) / 2.0, 0.0), Vector3(step - 0.02, top - 0.05 + depth, 0.07), PLANKS[i % 3])


func _build_column() -> void:
	# Fuste de madeira com base e capitel mais largos, e duas cintas escuras.
	var size := COLUMN_SIZE
	_box(Vector3(0.0, COLUMN_HEIGHT / 2.0, 0.0), Vector3(size, COLUMN_HEIGHT, size), PLANKS[1])
	_box(Vector3(0.0, 0.1, 0.0), Vector3(size + 0.1, 0.2, size + 0.1), BEAM)
	_box(Vector3(0.0, COLUMN_HEIGHT - 0.1, 0.0), Vector3(size + 0.1, 0.2, size + 0.1), BEAM)
	for y in [0.8, 1.6]:
		_box(Vector3(0.0, y, 0.0), Vector3(size + 0.04, 0.08, size + 0.04), BEAM)



## A origem é o centro da célula do pé; a escada sobe no sentido -Z e alarga no sentido +X.
func _build_stairs() -> void:
	var width := SIDE * width_cells
	var length := SIDE * run_cells
	var mouth := SIDE / 2.0
	var center_x := (width - SIDE) / 2.0
	var steps := maxi(2, ceili(rise / 0.22))
	var tread := length / steps
	for i in steps:
		# Cada degrau é um bloco do chão até a altura dele, rente à rampa da colisão.
		var height := rise * (i + 1.0) / steps
		var z := mouth - tread * (i + 0.5)
		_box(Vector3(center_x, (height - 0.06) / 2.0, z), Vector3(width - 0.24, maxf(height - 0.06, 0.02), tread), GAP)
		_box(Vector3(center_x, height - 0.03, z), Vector3(width - 0.2, 0.06, tread - 0.015), PLANKS[i % 3])
		# Banzos: as duas vigas dos lados acompanham os degraus.
		for x in [-SIDE / 2.0 + 0.06, -SIDE / 2.0 + width - 0.06]:
			_box(Vector3(x, height / 2.0, z), Vector3(0.12, height, tread), BEAM)


func _build_roof() -> void:
	# Vigas por baixo e tábuas deitadas por cima (sentido contrário ao do piso).
	for x in [-0.7, 0.0, 0.7]:
		_box(Vector3(x, HEIGHT - 0.06, 0.0), Vector3(0.14, 0.12, SIDE), BEAM)
	var count := roundi(SIDE / PLANK_WIDTH)
	for i in count:
		var x := -SIDE / 2.0 + PLANK_WIDTH * (i + 0.5)
		_box(Vector3(x, HEIGHT + 0.07, 0.0), Vector3(PLANK_WIDTH - 0.015, 0.07, SIDE), PLANKS[(i + 1) % 3])


## Os dois postes de madeira dos cantos: iguais nas peças vizinhas.
func _add_posts(height: float) -> void:
	for x in [-1.0, 1.0]:
		_box(Vector3(x, height / 2.0, 0.0), Vector3(POST, height, POST), BEAM)


## Tábuas em pé entre x0 e x1, de y0 a y1, com um vão fino entre elas.
func _add_planks(x0: float, x1: float, y0: float, y1: float) -> void:
	var count := maxi(1, roundi((x1 - x0) / PLANK_WIDTH))
	var step := (x1 - x0) / count
	for i in count:
		var height := y1 - y0
		_box(Vector3(x0 + step * (i + 0.5), y0 + height / 2.0, 0.0), Vector3(step - 0.015, height, WALL_PLANK_DEPTH), PLANKS[i % 3])


## Travessas que prendem as tábuas, uma de cada lado, e a viga do topo.
func _add_frame_beams(x0: float, x1: float, top_y: float, heights: Array) -> void:
	_box(Vector3((x0 + x1) / 2.0, top_y + 0.05, 0.0), Vector3(x1 - x0, 0.1, 0.19), BEAM)
	for y: float in heights:
		for side in [-1.0, 1.0]:
			_box(Vector3((x0 + x1) / 2.0, y, 0.09 * side), Vector3(x1 - x0, 0.12, 0.04), BEAM)
