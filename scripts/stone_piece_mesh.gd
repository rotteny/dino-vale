class_name StonePieceMesh
extends WoodPieceMesh
## Malhas das peças de construção de pedra, montadas no código: blocos em fiadas desencontradas
## com juntas escuras, no estilo da fundação (lajes em cima de um corpo de blocos).
##
## Herda de WoodPieceMesh só para reaproveitar as partes (`Part`), os ajustes (`depth`, escada) e as
## medidas: cada peça de pedra ocupa o mesmo volume da de madeira, então colisão e encaixe são os
## mesmos. Só a geometria muda.

const SLABS: Array[Color] = [
	Color(0.27, 0.26, 0.24), Color(0.22, 0.21, 0.20), Color(0.31, 0.30, 0.27),
]
const BLOCK: Color = Color(0.16, 0.16, 0.15)
const MORTAR: Color = Color(0.07, 0.07, 0.07)
## Lajes por lado.
const SLAB_COUNT: int = 3
const COURSE: float = 0.3
## Comprimento aproximado de um bloco.
const BLOCK_LENGTH: float = 0.6
## Folga da junta entre dois blocos.
const JOINT: float = 0.025


## A malha certa para o material (`Structure.tier`), ainda sem parte escolhida.
static func create(material_tier: int) -> WoodPieceMesh:
	return StonePieceMesh.new() if material_tier >= StructureRules.TIER_STONE else WoodPieceMesh.new()


## Fiadas de blocos entre x0 e x1, de y0 a y1, centradas em `z`, com `thickness` de espessura. O
## miolo escuro, um pouco mais fino, aparece como argamassa nas juntas.
func _courses(x0: float, x1: float, y0: float, y1: float, thickness: float, z: float = 0.0) -> void:
	_box(Vector3((x0 + x1) / 2.0, (y0 + y1) / 2.0, z), Vector3(x1 - x0, y1 - y0, thickness - 0.04), MORTAR)
	var rows := maxi(1, roundi((y1 - y0) / COURSE))
	var height := (y1 - y0) / rows
	var count := maxi(1, roundi((x1 - x0) / BLOCK_LENGTH))
	var length := (x1 - x0) / count
	for row in rows:
		var y := y0 + height * (row + 0.5)
		# Fiadas ímpares começam com meio bloco, para as juntas não se alinharem.
		var shift := length / 2.0 if row % 2 == 1 else 0.0
		for i in count + 1:
			var from := maxf(x0 + length * i - shift, x0)
			var to := minf(x0 + length * (i + 1) - shift, x1)
			if to - from <= JOINT:
				continue
			_box(Vector3((from + to) / 2.0, y, z), Vector3(to - from - JOINT, height - JOINT, thickness), SLABS[(i + row) % 3])


## Pilar de blocos empilhados (cantos das paredes, esteios, coluna).
func _pillar(x: float, y0: float, y1: float, width: float, thickness: float) -> void:
	_box(Vector3(x, (y0 + y1) / 2.0, 0.0), Vector3(width - 0.04, y1 - y0, thickness - 0.04), MORTAR)
	var rows := maxi(1, roundi((y1 - y0) / COURSE))
	var height := (y1 - y0) / rows
	for row in rows:
		var color := BLOCK if row % 2 == 0 else SLABS[1]
		_box(Vector3(x, y0 + height * (row + 0.5), 0.0), Vector3(width, height - JOINT, thickness), color)


func _build_floor() -> void:
	var body := maxf(depth - 0.06, 0.2)
	var bottom := 0.04 - body
	_box(Vector3(0.0, 0.04 - body / 2.0, 0.0), Vector3(SIDE - 0.04, body, SIDE - 0.04), MORTAR)
	# Fiadas de blocos em volta, de cima para baixo, com uma junta entre elas.
	var top := 0.03
	var row := 0
	while top > bottom + 0.05:
		var height := minf(COURSE, top - bottom)
		var shift := 0.02 * (row % 2)
		_box(Vector3(0.0, top - height / 2.0, 0.0), Vector3(SIDE + 0.03 + shift, maxf(height - 0.03, 0.02), SIDE + 0.03 + shift), BLOCK)
		top -= COURSE
		row += 1
	_slabs(0.07)


func _slabs(y: float) -> void:
	var step := SIDE / SLAB_COUNT
	for i in SLAB_COUNT:
		for j in SLAB_COUNT:
			var x := -SIDE / 2.0 + step * (i + 0.5)
			var z := -SIDE / 2.0 + step * (j + 0.5)
			_box(Vector3(x, y, z), Vector3(step - 0.02, 0.06, step - 0.02), SLABS[(i + 2 * j) % 3])


func _build_wall() -> void:
	for x in [-1.0, 1.0]:
		_pillar(x, 0.0, HEIGHT, POST, POST)
	_courses(-0.9, 0.9, 0.0, 2.3, 0.17)
	_box(Vector3(0.0, 2.35, 0.0), Vector3(1.8, 0.1, 0.19), BLOCK)


func _build_door_frame() -> void:
	for x in [-1.0, 1.0]:
		_pillar(x, 0.0, HEIGHT, POST, POST)
	_courses(-0.9, -0.6, 0.0, 2.0, 0.17)
	_courses(0.6, 0.9, 0.0, 2.0, 0.17)
	# A verga inteiriça e a fiada de cima.
	_box(Vector3(0.0, 2.1, 0.0), Vector3(1.8, 0.2, 0.19), BLOCK)
	_courses(-0.9, 0.9, 2.2, 2.4, 0.17)


func _build_door_leaf() -> void:
	# A folha parte da dobradiça (x = 0) e vai até x = 1,2: lajes finas presas por travas de madeira.
	_courses(0.0, 1.2, 0.0, 1.95, 0.07)
	for y in [0.35, 1.55]:
		for side in [-1.0, 1.0]:
			_box(Vector3(0.6, y, 0.05 * side), Vector3(1.1, 0.12, 0.03), BEAM)
	_box(Vector3(1.04, 0.95, 0.07), Vector3(0.05, 0.16, 0.05), BEAM)


func _build_roof() -> void:
	# Duas vigas de pedra por baixo e as lajes por cima (topo na mesma altura do teto de madeira).
	for x in [-0.55, 0.55]:
		_box(Vector3(x, HEIGHT - 0.04, 0.0), Vector3(0.22, 0.12, SIDE), BLOCK)
	_box(Vector3(0.0, HEIGHT + 0.045, 0.0), Vector3(SIDE - 0.02, 0.05, SIDE - 0.02), MORTAR)
	_slabs(HEIGHT + 0.075)


func _build_fence() -> void:
	# Mureta: pilaretes nas pontas (iguais nos vizinhos), blocos e um capeamento. O corpo desce
	# `depth` abaixo da cota, para cobrir o desnível do terreno sem fresta.
	for x in [-1.0, 1.0]:
		_pillar(x, -depth, FENCE_HEIGHT, 0.2, 0.17)
	_courses(-0.9, 0.9, -depth, FENCE_HEIGHT - 0.14, 0.13)
	_box(Vector3(0.0, FENCE_HEIGHT - 0.09, 0.0), Vector3(1.8, 0.1, 0.15), BLOCK)


func _build_gate_frame(clear_height: float = GATE_CLEAR_HEIGHT, post_x: float = 1.9) -> void:
	var height := clear_height + 0.2
	for x in [-post_x, post_x]:
		_pillar(x, -depth, height, 0.2, 0.24)
		_box(Vector3(x, 0.45, 0.0), Vector3(0.28, 0.5, 0.3), BLOCK)
	_courses(-post_x - 0.1, post_x + 0.1, clear_height, height, 0.24)
	# Mísulas sob a verga.
	for x in [-1.0, 1.0]:
		_box(Vector3(x * (post_x - 0.25), clear_height - 0.1, 0.0), Vector3(0.3, 0.2, 0.2), BLOCK)


func _build_gate_leaf(top: float = GATE_LEAF_HEIGHT, length: float = 1.8) -> void:
	# Lajes presas por travas de madeira. A folha parte da dobradiça (x = 0) e desce `depth`.
	_courses(0.0, length, -depth, top - 0.05, 0.08)
	var rails: Array[float] = [0.4, top - 0.4]
	if top > 3.0:
		rails.append(top / 2.0)
	for y in rails:
		for side in [-1.0, 1.0]:
			_box(Vector3(length / 2.0, y, 0.055 * side), Vector3(length - 0.1, 0.14, 0.03), BEAM)


func _build_column() -> void:
	_pillar(0.0, 0.0, COLUMN_HEIGHT, COLUMN_SIZE, COLUMN_SIZE)
	for y in [0.1, COLUMN_HEIGHT - 0.1]:
		_box(Vector3(0.0, y, 0.0), Vector3(COLUMN_SIZE + 0.1, 0.2, COLUMN_SIZE + 0.1), BLOCK)


## A origem é o centro da célula do pé; a escada sobe no sentido -Z e alarga no sentido +X.
func _build_stairs() -> void:
	var width := SIDE * width_cells
	var length := SIDE * run_cells
	var mouth := SIDE / 2.0
	var center_x := (width - SIDE) / 2.0
	var steps := maxi(2, ceili(rise / 0.22))
	var tread := length / steps
	for i in steps:
		# Cada degrau é um bloco maciço até a altura dele, rente à rampa da colisão.
		var height := rise * (i + 1.0) / steps
		var z := mouth - tread * (i + 0.5)
		_box(Vector3(center_x, (height - 0.06) / 2.0, z), Vector3(width - 0.24, maxf(height - 0.06, 0.02), tread), MORTAR)
		_box(Vector3(center_x, height - 0.03, z), Vector3(width - 0.2, 0.06, tread - 0.015), SLABS[i % 3])
		for x in [-SIDE / 2.0 + 0.06, -SIDE / 2.0 + width - 0.06]:
			_box(Vector3(x, height / 2.0, z), Vector3(0.12, height, tread - 0.01), BLOCK)
