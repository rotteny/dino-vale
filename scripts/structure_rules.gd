class_name StructureRules
extends RefCounted
## Regras do encaixe das peças de palha (piso, parede, porta e teto) numa grade de 2 m.
##
## É a ÚNICA função de validação: a prévia do cliente (Builder) e o pedido que chega ao
## host usam `check`. O host nunca confia na posição enviada: ele recalcula a célula (ou
## a borda) e o giro a partir do ponto e do ângulo, e só então confere o resto.
##
## Grade: células de 2 x 2 m, com os centros em coordenadas ímpares (as bordas ficam em
## múltiplos de 2). Uma borda é identificada por Vector3i(x, z, eixo):
##   eixo 0: a linha z = 2*z, que vai de x = 2*x até 2*x + 2 (corre ao longo de X);
##   eixo 1: a linha x = 2*x, que vai de z = 2*z até 2*z + 2 (corre ao longo de Z).

## Grupo de todas as peças da grade, posto por Structure.
const GROUP: StringName = &"thatch_pieces"
const FLOOR: StringName = &"floor"
const WALL: StringName = &"wall"
const DOOR: StringName = &"door"
const ROOF: StringName = &"roof"
## Cerca (1 borda), portão (2 bordas alinhadas) e coluna (canto da grade).
const FENCE: StringName = &"fence"
const GATE: StringName = &"gate"
## Portão gigante: 3 bordas alinhadas (6 m), para qualquer dino (Bronto, Rex).
const GATE_GIANT: StringName = &"gate_giant"
const COLUMN: StringName = &"column"
## Escada (1 célula de largura, jogador e dino pequeno) e escadaria (2 de largura, dinos grandes).
const STAIRS: StringName = &"stairs"
const STAIRS_WIDE: StringName = &"stairs_wide"
const KINDS: Array[StringName] = [&"floor", &"wall", &"door", &"roof", &"fence", &"gate", &"gate_giant", &"column", &"stairs", &"stairs_wide"]
## Material da peça (`Structure.tier`). Só se sobe de material: palha, madeira, pedra.
const TIER_THATCH: int = 0
const TIER_WOOD: int = 1
const TIER_STONE: int = 2

## Lado da célula, em metros.
const CELL: float = 2.0
## Espessura do piso acima da cota.
const FLOOR_HEIGHT: float = 0.1
const WALL_HEIGHT: float = 2.4
const WALL_THICKNESS: float = 0.2
## A fundação tem altura: o topo do primeiro piso fica `rise` acima do ponto MAIS ALTO
## do chão da célula (o jogador escolhe na roda do mouse) e o corpo desce até enterrar
## no ponto mais baixo.
const RISE_MIN: float = 0.2
const RISE_MAX: float = 1.8
const RISE_STEP: float = 0.1
const RISE_DEFAULT: float = 0.5
## Maior desnível do chão dentro da célula do primeiro piso.
const MAX_SLOPE: float = 1.0
## Quanto o corpo desce além do ponto mais baixo do chão (fica enterrado).
const BURY: float = 0.3
## O chão de um piso vizinho deve ficar entre estas distâncias abaixo do topo copiado:
## mais perto que o mínimo, o chão sobe acima do piso; mais fundo que o máximo, fica um vão.
const GROUND_BELOW_MIN: float = 0.1
const GROUND_BELOW_MAX: float = RISE_MAX + MAX_SLOPE
## Inclinação máxima da rampa da porta, em graus (o jogador sobe até 45).
const RAMP_MAX_DEGREES: float = 30.0
const RAMP_WIDTH: float = 1.4
## Cerca e portão: altura da cerca, espessura, vão livre do portão (largura e altura, medidas
## nos dinos: Parasauro 3,7 m, Stego 3,2 m, Trike 3,1 m e 2,2 m de largura) e altura da
## folha do portão fechado.
const FENCE_HEIGHT: float = 1.6
const FENCE_THICKNESS: float = 0.15
const GATE_CLEAR_WIDTH: float = 3.6
const GATE_CLEAR_HEIGHT: float = 4.2
const GATE_LEAF_HEIGHT: float = 2.4
## Portão gigante: vão de 5,6 x 7,0 m (a pegada do Bronto em pé tem 4,8 m de largura e 5 m de
## altura; o Rex tem dorso de 3,9 m e cabeça a ~5 m), folhas de 4,0 m e verga a 7,0 m.
const GATE_GIANT_CLEAR_WIDTH: float = 5.6
const GATE_GIANT_CLEAR_HEIGHT: float = 7.0
const GATE_GIANT_LEAF_HEIGHT: float = 4.0
## Espessura da verga do portão, acima do vão. O que se empilha sobre o portão começa em cima dela.
const GATE_LINTEL_HEIGHT: float = 0.2
## O menor pedaço de parede que vale a pena pôr sobre a verga.
const GATE_WALL_MIN: float = 0.1
## Desnível máximo ao longo da borda da cerca ou do portão no terreno, e quanto o corpo desce
## abaixo do ponto mais baixo (sem fresta).
const FENCE_MAX_SLOPE: float = 0.5
const FENCE_BURY: float = 0.3
## A coluna: lado e altura.
const COLUMN_SIZE: float = 0.3
const COLUMN_HEIGHT: float = 2.4
## Apoio do teto: só instala a no máximo tantas células (passos) de uma célula com parede ou
## porta; a coluna sustenta só as 4 células que toca (não propaga).
const SUPPORT_REACH: int = 1
## Andares: altura de cada um (parede 2,4 + teto 0,2). O nível 0 é o térreo; o teto de madeira
## do nível N é o piso do nível N + 1. Não há limite de andares para o jogador; `MAX_LEVEL` é só
## sanidade contra dado forjado.
const STOREY: float = 2.6
const MAX_LEVEL: int = 64
## Trava de altura dos dinos: folga à frente do corpo e altura mínima para um teto contar como
## "acima" (abaixo disso é o piso em que o dino pisa).
const HEADROOM_MARGIN: float = 0.3
const DECK_UNDERFOOT: float = 0.5
## Até onde (em células) um teto sobre o portão procura as paredes empilhadas do salão.
const HALL_SEARCH: int = 3
## Um andar acima do térreo só é escolhido se o piso dele estiver no máximo tanto acima dos pés
## do jogador (ou seja: para construir lá em cima é preciso subir).
const LEVEL_REACH: float = 1.0
## Escada: quanto sobe com 1 célula de percurso e com 2 (a escadaria usa sempre 2). A
## inclinação fica entre 17 e 42 graus (1 célula) e 24 e 35 graus (2 células).
const STAIR_SHORT_MIN: float = 0.6
const STAIR_SHORT_MAX: float = 1.8
const STAIR_LONG_MIN: float = 1.8
const STAIR_LONG_MAX: float = 2.8
## Desnível máximo do terreno na boca da escada, e a folga de cabeça acima do topo dela.
const STAIR_FOOT_SLOPE: float = 0.5
const STAIR_HEADROOM: float = 1.9
## Último `rise` escolhido na sessão (a próxima peça já nasce com ele).
static var last_rise: float = RISE_DEFAULT
## Diferença de cota considerada igual.
const LEVEL_EPSILON: float = 0.01
## Camadas de física: o piso, a parede e a porta ficam em "structure"; o teto, em "roof".
const STRUCTURE_LAYER: int = 32
const ROOF_LAYER: int = 64
## O teto de madeira também é chão (camada "deck"): jogador, dino e flecha batem nele; a câmera
## não (o corte do teto cuida dela).
const DECK_LAYER: int = 128
const WORLD_MASK: int = 1
## Quem não pode estar dentro da peça: world (rochas e corpos), player e dino.
const BODY_MASK: int = 11
## Distância, em metros, até onde o corpo achado é o do próprio jogador que pede.
const SELF_TOLERANCE: float = 0.05
## Cerca, portão e coluna ficam no terreno: árvore e pedra (camada "resource") também barram.
const OPEN_BODY_MASK: int = 27
## Folga tirada de cada lado da caixa de teste, em metros.
const SHRINK: float = 0.05

## Limite de peças da grade no mundo. 0 = sem limite (regra do autor: bases gigantes, nunca
## criar teto; quem limita é o hardware). Quem hospeda em máquina fraca pode definir um valor.
## Medido (bloco 47): 5.000 peças rendem ~59 FPS no cliente; 10.000, ~37 FPS.
static var max_pieces: int = 0


## O que `check` devolve: o ponto já encaixado e, se não cabe, a chave do motivo.
class Placement extends RefCounted:
	var kind: StringName
	## Vazio = cabe. Senão, a chave do texto da recusa (NOTICE_...).
	var reason: String = ""
	## Centro da peça na grade (y = cota, o chão onde ela se apoia).
	var position: Vector3 = Vector3.ZERO
	## Giro em radianos, sempre múltiplo de 90 graus.
	var yaw: float = 0.0
	## Célula (piso e teto) ou borda (parede e porta).
	var cell: Vector2i = Vector2i.ZERO
	var edge: Vector3i = Vector3i.ZERO
	## Só o piso: quanto o corpo desce abaixo do topo.
	var depth: float = 0.0
	## O ponto que o cliente manda ao host (o host recalcula tudo a partir dele). Só difere de
	## `position` no portão: o centro dele é um canto da grade e perderia a borda mirada (a âncora).
	## INF = usa `position`.
	var request_spot: Vector3 = Vector3.INF
	## A peça de material pior que esta instalação substitui no lugar (null = peça nova).
	## Com ela, posição, giro e profundidade são os da peça velha (a herança).
	var replaces: Structure = null
	## Andar da peça (0 = térreo). Calculado aqui; o cliente nunca o envia.
	var level: int = 0
	## Só a escada: células de percurso, quanto sobe e o andar do piso onde ela chega.
	var run: int = 1
	var rise: float = 0.0
	var landing_level: int = 0

	func is_ok() -> bool:
		return reason.is_empty()


## As peças que existem agora, indexadas pela grade.
class Index extends RefCounted:
	## Fundações, pela célula (só existem no térreo).
	var floors: Dictionary[Vector2i, Structure] = {}
	## Tetos, pela célula e andar (x, z, nível): veja `cell_key`.
	var roofs: Dictionary[Vector3i, Structure] = {}
	## Paredes e portas, pela borda e andar: veja `edge_key`.
	var edges: Dictionary[Vector4i, Structure] = {}
	## Cercas e portões, pela borda e andar (o portão aparece em todas as bordas que ocupa).
	var fences: Dictionary[Vector4i, Structure] = {}
	## Colunas, pelo canto da grade e andar (o canto (x, z) fica no ponto (2x, 2z)).
	var columns: Dictionary[Vector3i, Structure] = {}
	## Escadas: células que ocupam (no andar do pé), células onde chegam (no andar do piso de
	## chegada), bordas e cantos que não podem ser fechados.
	var stair_cells: Dictionary[Vector3i, Structure] = {}
	var landings: Dictionary[Vector3i, Array] = {}
	var stair_edges: Dictionary[Vector4i, Structure] = {}
	var stair_corners: Dictionary[Vector3i, Structure] = {}
	## O andar mais alto que já teve peça (só cresce): limita as buscas por andar.
	var top_level: int = 0
	var count: int = 0


static func cell_key(cell: Vector2i, level: int) -> Vector3i:
	return Vector3i(cell.x, cell.y, level)


static func edge_key(edge: Vector3i, level: int) -> Vector4i:
	return Vector4i(edge.x, edge.y, edge.z, level)


static func is_stairs(kind: StringName) -> bool:
	return kind == STAIRS or kind == STAIRS_WIDE


static func stair_width(kind: StringName) -> int:
	return 2 if kind == STAIRS_WIDE else 1


## Para onde a escada sobe, em células (o -Z local girado).
static func stair_forward(steps: int) -> Vector2i:
	return [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(1, 0)][steps % 4]


## Para que lado cresce a segunda célula de largura (o +X local girado).
static func stair_side(steps: int) -> Vector2i:
	return [Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 1)][steps % 4]


## As células que a escada ocupa, a partir da célula do pé.
static func stair_footprint(anchor: Vector2i, steps: int, run: int, width: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for i in run:
		for j in width:
			cells.append(anchor + stair_forward(steps) * i + stair_side(steps) * j)
	return cells


## As células onde o topo da escada encosta.
static func stair_landing_cells(anchor: Vector2i, steps: int, run: int, width: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for j in width:
		cells.append(anchor + stair_forward(steps) * run + stair_side(steps) * j)
	return cells


static func edge_between(a: Vector2i, b: Vector2i) -> Vector3i:
	if a.x == b.x:
		return Vector3i(a.x, maxi(a.y, b.y), 0)
	return Vector3i(maxi(a.x, b.x), a.y, 1)


## As bordas que uma escada não deixa fechar: as de dentro dela e a boca (no andar do pé) e a
## saída (no andar do piso de chegada). Cada uma como `edge_key`.
static func stair_blocked_edges(
	anchor: Vector2i, steps: int, run: int, width: int, level: int, landing_level: int
) -> Array[Vector4i]:
	var forward := stair_forward(steps)
	var side := stair_side(steps)
	var keys: Array[Vector4i] = []
	for j in width:
		for i in range(-1, run):
			var from := anchor + forward * i + side * j
			var to_level := landing_level if i == run - 1 else level
			keys.append(edge_key(edge_between(from, from + forward), to_level))
	for j in range(width - 1):
		for i in run:
			var cell := anchor + forward * i + side * j
			keys.append(edge_key(edge_between(cell, cell + side), level))
	return keys


## Os cantos no meio de uma escada larga (uma coluna ali taparia a passagem).
static func stair_blocked_corners(
	anchor: Vector2i, steps: int, run: int, width: int, level: int, landing_level: int
) -> Array[Vector3i]:
	var keys: Array[Vector3i] = []
	if width < 2:
		return keys
	var forward := Vector2(stair_forward(steps))
	var side := Vector2(stair_side(steps))
	for i in run + 1:
		var point := Vector2(anchor) + Vector2(0.5, 0.5) + forward * (i - 0.5) + side * 0.5
		keys.append(cell_key(Vector2i(roundi(point.x), roundi(point.y)), landing_level if i == run else level))
	return keys


static func is_grid_kind(kind: StringName) -> bool:
	return kind in KINDS


## O passo de 90 graus (0 a 3) de um giro em radianos. Parede só tem 2 (0 e 1: virada
## ou não); piso e teto não giram; a porta tem 4 (o lado da dobradiça).
static func yaw_steps(kind: StringName, yaw: float) -> int:
	if not is_finite(yaw):
		return 0
	var steps := posmod(roundi(yaw / (PI / 2.0)), 4)
	match kind:
		WALL, FENCE:
			return steps % 2
		DOOR, GATE, GATE_GIANT, STAIRS, STAIRS_WIDE:
			return steps
	return 0


static func steps_to_yaw(steps: int) -> float:
	return wrapf(steps * PI / 2.0, -PI, PI)


static func cell_of(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / CELL), floori(point.z / CELL))


static func cell_center(cell: Vector2i) -> Vector3:
	return Vector3(cell.x * CELL + CELL / 2.0, 0.0, cell.y * CELL + CELL / 2.0)


## A borda do eixo pedido mais perto do ponto.
static func edge_near(point: Vector3, axis: int) -> Vector3i:
	if axis == 0:
		return Vector3i(floori(point.x / CELL), roundi(point.z / CELL), 0)
	return Vector3i(roundi(point.x / CELL), floori(point.z / CELL), 1)


static func edge_center(edge: Vector3i) -> Vector3:
	if edge.z == 0:
		return Vector3(edge.x * CELL + CELL / 2.0, 0.0, edge.y * CELL)
	return Vector3(edge.x * CELL, 0.0, edge.y * CELL + CELL / 2.0)


## As duas células que a borda separa.
static func edge_cells(edge: Vector3i) -> Array[Vector2i]:
	if edge.z == 0:
		return [Vector2i(edge.x, edge.y - 1), Vector2i(edge.x, edge.y)]
	return [Vector2i(edge.x - 1, edge.y), Vector2i(edge.x, edge.y)]


## As quatro bordas de uma célula.
static func cell_edges(cell: Vector2i) -> Array[Vector3i]:
	return [
		Vector3i(cell.x, cell.y, 0), Vector3i(cell.x, cell.y + 1, 0),
		Vector3i(cell.x, cell.y, 1), Vector3i(cell.x + 1, cell.y, 1),
	]


static func cell_neighbors(cell: Vector2i) -> Array[Vector2i]:
	return [cell + Vector2i.RIGHT, cell + Vector2i.LEFT, cell + Vector2i.DOWN, cell + Vector2i.UP]


## O canto da grade mais perto do ponto: o canto (x, z) fica em (2x, 2z).
static func corner_near(point: Vector3) -> Vector2i:
	return Vector2i(roundi(point.x / CELL), roundi(point.z / CELL))


static func corner_point(corner: Vector2i) -> Vector3:
	return Vector3(corner.x * CELL, 0.0, corner.y * CELL)


## As 4 células que um canto toca.
static func corner_cells(corner: Vector2i) -> Array[Vector2i]:
	return [
		Vector2i(corner.x - 1, corner.y - 1), Vector2i(corner.x, corner.y - 1),
		Vector2i(corner.x - 1, corner.y), Vector2i(corner.x, corner.y),
	]


## Os 4 cantos de uma célula.
static func cell_corners(cell: Vector2i) -> Array[Vector2i]:
	return [cell, cell + Vector2i.RIGHT, cell + Vector2i.DOWN, cell + Vector2i.ONE]


## Quantas bordas o portão ocupa (0 se o tipo não é portão).
static func gate_span(kind: StringName) -> int:
	if kind == GATE:
		return 2
	if kind == GATE_GIANT:
		return 3
	return 0


## As bordas de um portão cuja borda de referência (a de menor coordenada) é `edge`.
static func gate_edges(kind: StringName, edge: Vector3i) -> Array[Vector3i]:
	var along := Vector3i(1, 0, 0) if edge.z == 0 else Vector3i(0, 1, 0)
	var result: Array[Vector3i] = []
	for i in gate_span(kind):
		result.append(edge + along * i)
	return result


## A segunda borda de um portão cuja borda de referência (a de menor coordenada) é `edge`.
static func gate_second_edge(edge: Vector3i) -> Vector3i:
	return edge + (Vector3i(1, 0, 0) if edge.z == 0 else Vector3i(0, 1, 0))


## A borda de referência de um portão a partir do ponto central dele e do eixo. O centro do
## portão médio é um canto da grade; o do gigante é o meio da borda do meio.
static func gate_edge_from_center(center: Vector3, axis: int, kind: StringName = GATE) -> Vector3i:
	if kind == GATE_GIANT:
		var middle := edge_near(center, axis)
		return middle - (Vector3i(1, 0, 0) if axis == 0 else Vector3i(0, 1, 0))
	var corner := corner_near(center)
	if axis == 0:
		return Vector3i(corner.x - 1, corner.y, 0)
	return Vector3i(corner.x, corner.y - 1, 1)


## O centro do portão dada a borda de referência.
static func gate_center(edge: Vector3i, kind: StringName = GATE) -> Vector3:
	if kind == GATE_GIANT:
		return edge_center(gate_edges(kind, edge)[1])
	if edge.z == 0:
		return Vector3((edge.x + 1) * CELL, 0.0, edge.y * CELL)
	return Vector3(edge.x * CELL, 0.0, (edge.y + 1) * CELL)


## Nome fixo da peça: igual em todos os computadores, e único por lugar da grade.
static func piece_name(kind: StringName, cell: Vector2i, edge: Vector3i, level: int = 0) -> String:
	var prefix := String(kind).capitalize().replace(" ", "")
	# O térreo fica sem sufixo (os nomes de antes dos andares).
	var suffix := "" if level <= 0 else "_L%d" % level
	if kind == WALL or kind == DOOR or kind == FENCE or gate_span(kind) > 0:
		return "%s_%d_%d_%d%s" % [prefix, edge.x, edge.y, edge.z, suffix]
	return "%s_%d_%d%s" % [prefix, cell.x, cell.y, suffix]


## Índice guardado: montado uma vez e depois mantido peça a peça (`index_add` e `index_remove`,
## chamados por Structure ao entrar e sair da árvore). Antes, cada conferência, cada porta e o
## corte de teto (a cada 0,15 s) percorriam todas as peças, e cada peça posta ou tirada
## refazia o índice inteiro (4 ms com 5.000 peças). Quem recebe o índice só lê: não altere.
static var _cached_index: Index = null
static var _index_version: int = 0
static var _cached_version: int = -1
## Muda a cada peça que entra ou sai (quem guarda uma conta sobre a grade confere por aqui).
static var revision: int = 0


## Grupo das peças que querem saber quando outra entra ou sai (as que sobrescrevem
## `on_pieces_changed`: hoje só a porta, por causa da rampa). O aviso só chama estas: antes
## chamava as 5.000 peças da base a cada peça posta.
const LISTENER_GROUP: StringName = &"piece_listeners"


## Descarta o índice guardado (o próximo `build_index` o refaz). Só para quem mexe na grade
## por fora de Structure (teste); entrar e sair da árvore já mantêm o índice.
static func invalidate_index() -> void:
	_index_version += 1
	revision += 1
	_cached_index = null


## Uma peça entrou na árvore: entra no índice guardado (se há um) sem refazê-lo.
static func index_add(piece: Structure) -> void:
	revision += 1
	if _cached_index != null:
		_register(_cached_index, piece)


## Uma peça saiu da árvore: sai do índice guardado (só se o lugar ainda é dela).
static func index_remove(piece: Structure) -> void:
	revision += 1
	if _cached_index != null:
		_unregister(_cached_index, piece)


## Monta o índice das peças vivas. `ignored` (uma peça) sai do índice: serve para
## perguntar "e se esta peça não existisse?" (esse caso nunca usa o guardado).
static func build_index(tree: SceneTree, ignored: Structure = null) -> Index:
	if ignored == null and _cached_index != null and _cached_version == _index_version:
		return _cached_index
	var index := _scan_index(tree, ignored)
	if ignored == null:
		_cached_index = index
		_cached_version = _index_version
	return index


static func _scan_index(tree: SceneTree, ignored: Structure) -> Index:
	var index := Index.new()
	for node: Node in tree.get_nodes_in_group(GROUP):
		var piece := node as Structure
		if piece == null or piece == ignored or piece.is_queued_for_deletion():
			continue
		_register(index, piece)
	return index


static func _register(index: Index, piece: Structure) -> void:
	index.count += 1
	index.top_level = maxi(index.top_level, piece.level)
	match piece.kind:
		FLOOR:
			index.floors[piece.cell] = piece
		ROOF:
			index.roofs[cell_key(piece.cell, piece.level)] = piece
		WALL, DOOR:
			index.edges[edge_key(piece.edge, piece.level)] = piece
		FENCE:
			index.fences[edge_key(piece.edge, piece.level)] = piece
		GATE, GATE_GIANT:
			for edge in gate_edges(piece.kind, piece.edge):
				index.fences[edge_key(edge, piece.level)] = piece
		COLUMN:
			index.columns[cell_key(piece.cell, piece.level)] = piece
		STAIRS, STAIRS_WIDE:
			_register_stairs(index, piece as WoodStairs)


static func _register_stairs(index: Index, stairs: WoodStairs) -> void:
	if stairs == null:
		return
	var steps := yaw_steps(stairs.kind, stairs.rotation.y)
	var width := stair_width(stairs.kind)
	for cell in stair_footprint(stairs.cell, steps, stairs.run, width):
		index.stair_cells[cell_key(cell, stairs.level)] = stairs
	for cell in stair_landing_cells(stairs.cell, steps, stairs.run, width):
		var key := cell_key(cell, stairs.landing_level)
		if not index.landings.has(key):
			index.landings[key] = []
		index.landings[key].append(stairs)
	for edge in stair_blocked_edges(stairs.cell, steps, stairs.run, width, stairs.level, stairs.landing_level):
		index.stair_edges[edge] = stairs
	for corner in stair_blocked_corners(stairs.cell, steps, stairs.run, width, stairs.level, stairs.landing_level):
		index.stair_corners[corner] = stairs


## Tira do dicionário a chave, se o lugar ainda é desta peça.
static func _erase_own(table: Dictionary, key: Variant, piece: Structure) -> void:
	if table.get(key) == piece:
		table.erase(key)


static func _unregister(index: Index, piece: Structure) -> void:
	index.count = maxi(index.count - 1, 0)
	match piece.kind:
		FLOOR:
			_erase_own(index.floors, piece.cell, piece)
		ROOF:
			_erase_own(index.roofs, cell_key(piece.cell, piece.level), piece)
		WALL, DOOR:
			_erase_own(index.edges, edge_key(piece.edge, piece.level), piece)
		FENCE:
			_erase_own(index.fences, edge_key(piece.edge, piece.level), piece)
		GATE, GATE_GIANT:
			for edge in gate_edges(piece.kind, piece.edge):
				_erase_own(index.fences, edge_key(edge, piece.level), piece)
		COLUMN:
			_erase_own(index.columns, cell_key(piece.cell, piece.level), piece)
		STAIRS, STAIRS_WIDE:
			_unregister_stairs(index, piece as WoodStairs)


static func _unregister_stairs(index: Index, stairs: WoodStairs) -> void:
	if stairs == null:
		return
	var steps := yaw_steps(stairs.kind, stairs.rotation.y)
	var width := stair_width(stairs.kind)
	for cell in stair_footprint(stairs.cell, steps, stairs.run, width):
		_erase_own(index.stair_cells, cell_key(cell, stairs.level), stairs)
	for cell in stair_landing_cells(stairs.cell, steps, stairs.run, width):
		var key := cell_key(cell, stairs.landing_level)
		if index.landings.has(key):
			index.landings[key].erase(stairs)
			if index.landings[key].is_empty():
				index.landings.erase(key)
	for edge in stair_blocked_edges(stairs.cell, steps, stairs.run, width, stairs.level, stairs.landing_level):
		_erase_own(index.stair_edges, edge, stairs)
	for corner in stair_blocked_corners(stairs.cell, steps, stairs.run, width, stairs.level, stairs.landing_level):
		_erase_own(index.stair_corners, corner, stairs)


## Confere se uma peça cabe. `context` dá o mundo físico e a árvore; `from_position` é onde
## está o jogador (a distância e a altura de referência vêm daí). Devolve sempre o ponto
## encaixado, mesmo recusado, para a prévia poder mostrar onde a peça ficaria.
static func check(
	context: Node3D, kind: StringName, spot: Vector3, yaw: float,
	from_position: Vector3, max_distance: float, rise: float = RISE_DEFAULT,
	tier: int = TIER_THATCH
) -> Placement:
	var result := Placement.new()
	result.kind = kind
	if not is_grid_kind(kind) or not spot.is_finite() or not from_position.is_finite():
		result.reason = "NOTICE_NO_SPACE"
		return result
	var index := build_index(context.get_tree())
	var steps := yaw_steps(kind, yaw)
	result.yaw = steps_to_yaw(steps)
	var spot_cell := cell_of(spot)
	var spot_edge := edge_near(spot, steps % 2)
	# O andar sai da grade e da altura dos PÉS do jogador (nunca do ponto enviado).
	result.level = _pick_level(index, kind, spot, steps, from_position.y, tier)
	var existing: Structure = null
	match kind:
		FLOOR:
			existing = index.floors.get(spot_cell)
		ROOF:
			existing = index.roofs.get(cell_key(spot_cell, result.level))
		WALL, DOOR:
			existing = index.edges.get(edge_key(spot_edge, result.level))
	if existing != null and existing.kind == kind:
		# Lugar ocupado pela mesma peça: ou é melhoria (material melhor) ou é recusa.
		_check_replacement(result, existing, tier)
	else:
		match kind:
			FLOOR:
				_check_floor(context, index, result, spot, from_position, rise)
			WALL, DOOR:
				_check_edge_piece(context, index, result, spot, steps, from_position)
			ROOF:
				_check_roof(index, result, spot, from_position)
			FENCE:
				_check_fence(context, index, result, spot, steps, from_position)
			GATE, GATE_GIANT:
				_check_gate(context, index, result, kind, spot, steps, from_position)
			COLUMN:
				_check_column(index, result, spot, from_position)
			STAIRS, STAIRS_WIDE:
				_check_stairs(context, index, result, spot, steps, from_position)
	if not result.is_ok():
		return result
	var offset := result.position - from_position
	offset.y = 0.0
	if offset.length() > max_distance:
		result.reason = "NOTICE_STRUCT_FAR"
	elif result.replaces != null:
		# A peça nova ocupa o mesmo corpo da velha: não conta no limite do mundo nem
		# há corpo "no lugar" (quem está sobre o piso ou no vão da porta continua lá).
		return result
	elif max_pieces > 0 and index.count >= max_pieces:
		result.reason = "NOTICE_STRUCT_LIMIT"
	else:
		var box := get_body_box(kind)
		if is_stairs(kind):
			box = get_stair_box(stair_width(kind), result.run, result.rise)
		elif kind == WALL and result.level > 0:
			# Sobre o portão a parede é cortada: quem está no vão não impede.
			var bottom := wall_bottom(context.get_tree(), result.edge, result.position.y)
			if bottom > box.position.y:
				box = AABB(
					Vector3(box.position.x, bottom, box.position.z),
					Vector3(box.size.x, maxf(box.end.y - bottom, SHRINK), box.size.z)
				)
		result.reason = _find_body_reason(context, kind, result.position, result.yaw, box, from_position)
		if result.is_ok() and kind == FLOOR:
			result.reason = _find_buried_reason(context, result.position, result.depth, from_position)
	return result


## O lugar já tem esta peça. Material melhor: melhora no lugar, herdando posição, giro e
## profundidade da peça velha (a roda do mouse e o giro do jogador não valem aqui).
## Igual ou pior: recusa, com o texto certo.
static func _check_replacement(result: Placement, existing: Structure, tier: int) -> void:
	result.cell = existing.cell
	result.edge = existing.edge
	result.position = existing.position
	result.yaw = existing.rotation.y
	result.level = existing.level
	if existing is ThatchFloor:
		result.depth = (existing as ThatchFloor).depth
	if tier > existing.tier:
		result.replaces = existing
	elif tier < existing.tier:
		result.reason = "NOTICE_STRUCT_NO_DOWNGRADE"
	elif tier >= TIER_STONE:
		result.reason = "NOTICE_STRUCT_ALREADY_STONE"
	elif tier >= TIER_WOOD:
		result.reason = "NOTICE_STRUCT_ALREADY_WOOD"
	else:
		result.reason = "NOTICE_STRUCT_TAKEN"


## A cota (base das peças) do piso desta célula no andar dado: a fundação no térreo, o teto de
## madeira do andar de baixo nos demais. NAN se não há piso ali.
static func _support_base(index: Index, cell: Vector2i, level: int, ignored: Structure = null) -> float:
	if level <= 0:
		var foundation: Structure = index.floors.get(cell)
		return NAN if foundation == null or foundation == ignored else foundation.base_y
	var deck: Structure = index.roofs.get(cell_key(cell, level - 1))
	if deck == null or deck == ignored or not deck.is_walkable():
		return NAN
	return deck.base_y + STOREY


## A altura da superfície em que se pisa numa peça que serve de piso.
static func surface_of(piece: Structure) -> float:
	return piece.base_y + (FLOOR_HEIGHT if piece.kind == FLOOR else STOREY)


## O andar em que a peça seria posta: o mais alto em que o lugar tem peça ou apoio e cujo piso
## o jogador alcança (`LEVEL_REACH` acima dos pés). Sem nenhum, o térreo.
static func _pick_level(
	index: Index, kind: StringName, spot: Vector3, steps: int, feet_y: float, tier: int
) -> int:
	if kind != WALL and kind != DOOR and kind != FENCE and kind != ROOF and kind != COLUMN:
		return 0
	# Sobre o portão gigante a primeira parede é a do 2º andar, mesmo sem nada no 1º.
	var highest := maxi(index.top_level + 1, gate_first_level(GATE_GIANT))
	for level in range(mini(highest, MAX_LEVEL), 0, -1):
		var base := _level_base(index, kind, spot, steps, level)
		if is_nan(base):
			continue
		# Empilhar parede e coluna (e fechar o teto do salão) se faz do chão, sem limite de altura.
		if base <= feet_y + LEVEL_REACH or _is_ground_stack(index, kind, spot, steps, level, tier, feet_y):
			return level
	return 0


## Dá para pôr esta peça neste andar sem subir mais? Parede e coluna: a pilha em que ela se apoia
## (sem teto no meio) começa no piso em que o jogador está, ou abaixo, e já é de material igual ou
## melhor (senão o clique melhora a de baixo). Teto: a célula é de um salão de paredes empilhadas
## (`_is_open_hall`) cujo piso o jogador alcança.
static func _is_ground_stack(
	index: Index, kind: StringName, spot: Vector3, steps: int, level: int, tier: int, feet_y: float
) -> bool:
	if kind == ROOF:
		var cell := cell_of(spot)
		if not _is_open_hall(index, cell, level):
			return false
		for below in range(level - 1, -1, -1):
			var deck: Structure = index.roofs.get(cell_key(cell, below))
			if deck != null:
				return deck.base_y + STOREY <= feet_y + LEVEL_REACH
		return true
	if kind != WALL and kind != COLUMN:
		return false
	var edge := edge_near(spot, steps % 2)
	var corner := corner_near(spot)
	var at := level
	var bottom: Structure = null
	while true:
		var piece := _piece_below(index, kind, edge, corner, at)
		if piece == null:
			break
		if piece.tier < tier:
			return false
		bottom = piece
		at -= 1
	return bottom != null and bottom.base_y <= feet_y + LEVEL_REACH


## A parede (ou porta) ou coluna logo abaixo, no mesmo lugar, sem teto no meio: é nela que a peça
## do andar `level` se apoia quando não há piso. `edge` vale para parede; `corner`, para coluna.
static func _piece_below(
	index: Index, kind: StringName, edge: Vector3i, corner: Vector2i, level: int
) -> Structure:
	if level <= 0:
		return null
	for cell in (corner_cells(corner) if kind == COLUMN else edge_cells(edge)):
		if index.roofs.has(cell_key(cell, level - 1)):
			return null
	if kind == COLUMN:
		return index.columns.get(cell_key(corner, level - 1))
	var under: Structure = index.edges.get(edge_key(edge, level - 1))
	if under != null:
		return under
	# Sobre um portão em fundação, a primeira parede acima da verga se apoia nele.
	var gate := _gate_under(index, edge)
	if gate != null and gate.depth <= LEVEL_EPSILON and level == gate_first_level(gate.kind):
		return gate
	return null


## O portão (no térreo) que ocupa esta borda, ou null.
static func _gate_under(index: Index, edge: Vector3i) -> WoodGate:
	return index.fences.get(edge_key(edge, 0)) as WoodGate


## A altura da face de cima da verga, contada da base do portão.
static func gate_top(kind: StringName) -> float:
	var clear := GATE_GIANT_CLEAR_HEIGHT if kind == GATE_GIANT else GATE_CLEAR_HEIGHT
	return clear + GATE_LINTEL_HEIGHT


## O primeiro andar cuja parede passa da verga (médio: 1; gigante: 2).
static func gate_first_level(kind: StringName) -> int:
	return floori((gate_top(kind) + GATE_WALL_MIN - WALL_HEIGHT) / STOREY) + 1


## Onde começa uma parede de andar de cima, contado da base dela: na saia (abaixo do pé) ou,
## sobre um portão, na face de cima da verga (a parede fica cortada e fecha a fresta).
static func wall_bottom(tree: SceneTree, edge: Vector3i, base_y: float) -> float:
	var bottom := WALL_HEIGHT - STOREY
	var gate := _gate_under(build_index(tree), edge)
	if gate != null:
		bottom = maxf(bottom, gate.base_y + gate_top(gate.kind) - base_y)
	return minf(bottom, WALL_HEIGHT - GATE_WALL_MIN)


## Porta ou cerca no andar de cima, ou parede sem nada acima da verga, taparia o vão do portão.
static func _blocks_gate(kind: StringName, base_y: float, gate_base: float, gate_kind: StringName) -> bool:
	var top := gate_base + gate_top(gate_kind)
	if kind == WALL:
		return base_y + WALL_HEIGHT < top + GATE_WALL_MIN - LEVEL_EPSILON
	return base_y < top - LEVEL_EPSILON


## A célula, neste andar, é o topo de um salão alto: sem teto logo abaixo, sem parede própria que
## tenha ficado mais baixa (aí é casa comum) e com parede ou coluna empilhada sustentando.
static func _is_open_hall(index: Index, cell: Vector2i, level: int) -> bool:
	if level <= 0:
		return false
	if index.roofs.has(cell_key(cell, level - 1)):
		return false
	for edge in cell_edges(cell):
		if index.edges.has(edge_key(edge, level - 1)) and not index.edges.has(edge_key(edge, level)):
			return false
	for corner in cell_corners(cell):
		if index.columns.has(cell_key(corner, level)) and _piece_below(index, COLUMN, Vector3i.ZERO, corner, level) != null:
			return true
	for near in _cells_within(cell, SUPPORT_REACH):
		for edge in cell_edges(near):
			if index.edges.has(edge_key(edge, level)) and _piece_below(index, WALL, edge, Vector2i.ZERO, level) != null:
				return true
	# Sobre um portão não há parede empilhada: ele conta se o salão tem pilha por perto.
	if _gate_support(index, cell, level) == null:
		return false
	for near in _cells_within(cell, HALL_SEARCH):
		for edge in cell_edges(near):
			if index.edges.has(edge_key(edge, level)) and _piece_below(index, WALL, edge, Vector2i.ZERO, level) != null:
				return true
	return false


## O portão (sobre fundação) que sustenta o teto desta célula neste andar, ou null. O portão
## sustenta os tetos que ficam ACIMA do vão dele (nunca o do térreo).
static func _gate_support(index: Index, cell: Vector2i, level: int, ignored: Structure = null) -> Structure:
	if level <= 0:
		return null
	var underside := level * STOREY + WALL_HEIGHT
	for near in _cells_within(cell, SUPPORT_REACH):
		for edge in cell_edges(near):
			var gate := index.fences.get(edge_key(edge, 0)) as WoodGate
			if gate == null or gate == ignored or gate.depth > LEVEL_EPSILON:
				continue
			var clear := GATE_GIANT_CLEAR_HEIGHT if gate.kind == GATE_GIANT else GATE_CLEAR_HEIGHT
			if underside >= clear:
				return gate
	return null


## A peça está no alto sem piso embaixo (parede ou coluna empilhada, teto de salão): quem a
## desmonta está no chão, então a altura não conta na distância.
static func is_raised(tree: SceneTree, piece: Structure) -> bool:
	if piece.level <= 0:
		return false
	var index := build_index(tree)
	match piece.kind:
		WALL, DOOR:
			return _piece_below(index, WALL, piece.edge, Vector2i.ZERO, piece.level) != null
		COLUMN:
			return _piece_below(index, COLUMN, Vector3i.ZERO, piece.cell, piece.level) != null
		ROOF:
			return _is_open_hall(index, piece.cell, piece.level)
	return false


static func _level_base(index: Index, kind: StringName, spot: Vector3, steps: int, level: int) -> float:
	var cells: Array[Vector2i] = []
	match kind:
		ROOF:
			var cell := cell_of(spot)
			var roof: Structure = index.roofs.get(cell_key(cell, level))
			if roof != null:
				return roof.base_y
			for corner in cell_corners(cell):
				var column: Structure = index.columns.get(cell_key(corner, level))
				if column != null:
					return column.base_y
			for near in _cells_within(cell, SUPPORT_REACH):
				for edge in cell_edges(near):
					var wall: Structure = index.edges.get(edge_key(edge, level))
					if wall != null:
						return wall.base_y
			var gate := _gate_support(index, cell, level)
			if gate != null:
				return gate.base_y + level * STOREY
			return NAN
		COLUMN:
			var corner := corner_near(spot)
			var column: Structure = index.columns.get(cell_key(corner, level))
			if column != null:
				return column.base_y
			var under := _piece_below(index, COLUMN, Vector3i.ZERO, corner, level)
			if under != null:
				return under.base_y + (level - under.level) * STOREY
			cells = corner_cells(corner)
		_:
			var edge := edge_near(spot, steps % 2)
			var key := edge_key(edge, level)
			var piece: Structure = index.edges.get(key)
			if piece == null:
				piece = index.fences.get(key)
			if piece != null:
				return piece.base_y
			if kind == WALL:
				var under := _piece_below(index, WALL, edge, Vector2i.ZERO, level)
				if under != null:
					return under.base_y + (level - under.level) * STOREY
			cells = edge_cells(edge)
	for cell in cells:
		var base := _support_base(index, cell, level)
		if not is_nan(base):
			return base
	return NAN


static func _check_floor(
	context: Node3D, index: Index, result: Placement, spot: Vector3, from_position: Vector3,
	rise: float
) -> void:
	var cell := cell_of(spot)
	result.cell = cell
	result.position = cell_center(cell)
	result.position.y = from_position.y
	var heights := _sample_ground(context, result.position, from_position.y)
	if heights.is_empty():
		result.reason = "NOTICE_NO_SPACE"
		return
	var high: float = heights.max()
	var low: float = heights.min()
	result.position.y = high
	if not is_finite(rise) or rise < RISE_MIN - 0.001 or rise > RISE_MAX + 0.001:
		result.reason = "NOTICE_STRUCT_HEIGHT"
		return
	rise = snappedf(clampf(rise, RISE_MIN, RISE_MAX), RISE_STEP)
	if index.floors.has(cell):
		result.reason = "NOTICE_STRUCT_TAKEN"
		return
	if index.stair_cells.has(cell_key(cell, 0)):
		result.reason = "NOTICE_STRUCT_STAIR"
		return
	var neighbor_level := NAN
	for neighbor in cell_neighbors(cell):
		if not index.floors.has(neighbor):
			continue
		var level := index.floors[neighbor].base_y
		if is_nan(neighbor_level):
			neighbor_level = level
		elif absf(level - neighbor_level) > LEVEL_EPSILON:
			result.reason = "NOTICE_STRUCT_LEVEL"
			return
	if is_nan(neighbor_level):
		# Primeiro piso: o topo sobe `rise` acima do ponto mais alto; o corpo desce até
		# enterrar no mais baixo.
		result.position.y = high + rise - FLOOR_HEIGHT
		result.depth = rise + (high - low) + BURY
		if high - low > MAX_SLOPE + 0.001:
			result.reason = "NOTICE_STRUCT_SLOPE"
		return
	# Piso com vizinho copia a cota dele; a altura pedida não vale aqui.
	result.position.y = neighbor_level
	var top := neighbor_level + FLOOR_HEIGHT
	result.depth = top - low + BURY
	if top - high < GROUND_BELOW_MIN - 0.001:
		result.reason = "NOTICE_STRUCT_GROUND_HIGH"
	elif top - low > GROUND_BELOW_MAX + 0.001:
		result.reason = "NOTICE_STRUCT_GROUND_LOW"


static func _check_edge_piece(
	context: Node3D, index: Index, result: Placement, spot: Vector3, steps: int,
	from_position: Vector3
) -> void:
	var edge := edge_near(spot, steps % 2)
	result.edge = edge
	result.position = edge_center(edge)
	var heights: Array[float] = []
	for cell in edge_cells(edge):
		var base := _support_base(index, cell, result.level)
		if not is_nan(base):
			heights.append(base)
	if heights.is_empty() and result.kind == WALL:
		# Parede sobre parede, sem piso entre elas: é assim que se levanta um salão alto.
		var under := _piece_below(index, WALL, edge, Vector2i.ZERO, result.level)
		if under != null:
			heights.append(under.base_y + (result.level - under.level) * STOREY)
	if heights.is_empty():
		result.position.y = _ground_at(context, result.position, from_position.y)
		result.reason = "NOTICE_STRUCT_NEEDS_FLOOR"
	else:
		result.position.y = heights[0]
		if heights.size() == 2 and absf(heights[1] - heights[0]) > LEVEL_EPSILON:
			result.reason = "NOTICE_STRUCT_LEVEL"
	_check_edge_free(index, result, edge)
	_check_gate_opening(index, result, edge)


## No andar de cima de um portão, nada pode descer no vão.
static func _check_gate_opening(index: Index, result: Placement, edge: Vector3i) -> void:
	var gate := _gate_under(index, edge)
	if result.level > 0 and gate != null and _blocks_gate(result.kind, result.position.y, gate.base_y, gate.kind):
		result.reason = "NOTICE_STRUCT_TAKEN"


static func _check_edge_free(index: Index, result: Placement, edge: Vector3i) -> void:
	var key := edge_key(edge, result.level)
	if index.edges.has(key) or index.fences.has(key):
		result.reason = "NOTICE_STRUCT_TAKEN"
	elif index.stair_edges.has(key):
		result.reason = "NOTICE_STRUCT_STAIR"


## O teto de qualquer material só instala com apoio: a até `SUPPORT_REACH` células de uma
## célula com parede ou porta, ou numa célula que uma coluna toca (a coluna não propaga).
## Vale para peças novas e para o desmonte; nada já instalado é revalidado.
static func _check_roof(
	index: Index, result: Placement, spot: Vector3, from_position: Vector3
) -> void:
	var cell := cell_of(spot)
	var level := result.level
	result.cell = cell
	result.position = cell_center(cell)
	result.position.y = from_position.y
	if index.roofs.has(cell_key(cell, level)):
		result.reason = "NOTICE_STRUCT_TAKEN"
		return
	if not has_roof_support(index, cell, level):
		result.reason = "NOTICE_STRUCT_ROOF_SUPPORT"
		return
	var levels: Array[float] = []
	for corner in cell_corners(cell):
		var column: Structure = index.columns.get(cell_key(corner, level))
		if column != null:
			levels.append(column.base_y)
	for near in _cells_within(cell, SUPPORT_REACH):
		for edge in cell_edges(near):
			var wall: Structure = index.edges.get(edge_key(edge, level))
			if wall != null:
				levels.append(wall.base_y)
	var gate := _gate_support(index, cell, level)
	if gate != null:
		levels.append(gate.base_y + level * STOREY)
	for neighbor in cell_neighbors(cell):
		var roof: Structure = index.roofs.get(cell_key(neighbor, level))
		if roof != null:
			levels.append(roof.base_y)
	if levels.is_empty():
		result.reason = "NOTICE_STRUCT_ROOF_SUPPORT"
		return
	result.position.y = levels[0]
	for base in levels:
		if absf(base - levels[0]) > LEVEL_EPSILON:
			result.reason = "NOTICE_STRUCT_LEVEL"
			return
	if _blocks_stairs(index, cell, levels[0] + WALL_HEIGHT):
		result.reason = "NOTICE_STRUCT_STAIR_ROOF"


## Um teto com a face de baixo nesta altura bateria na cabeça de quem sobe uma escada da célula?
static func _blocks_stairs(index: Index, cell: Vector2i, bottom: float) -> bool:
	for level in index.top_level + 1:
		var stairs: WoodStairs = index.stair_cells.get(cell_key(cell, level))
		if stairs != null and bottom > stairs.base_y + 0.2 and bottom < stairs.base_y + stairs.rise + STAIR_HEADROOM:
			return true
	return false


## As células a até `reach` passos (para os lados, sem diagonal) de `cell`, ela inclusa.
static func _cells_within(cell: Vector2i, reach: int) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for dx in range(-reach, reach + 1):
		var left := reach - absi(dx)
		for dz in range(-left, left + 1):
			found.append(cell + Vector2i(dx, dz))
	return found


## A célula tem parede ou porta numa das 4 bordas (a peça `ignored` não conta)?
static func _has_edge_support(index: Index, cell: Vector2i, level: int, ignored: Structure) -> bool:
	for edge in cell_edges(cell):
		var piece: Structure = index.edges.get(edge_key(edge, level))
		if piece != null and piece != ignored:
			return true
	return false


## O teto desta célula, neste andar, teria apoio? Coluna num dos 4 cantos, ou parede ou porta na
## própria célula ou a até `SUPPORT_REACH` passos, sempre no mesmo andar. `ignored` (uma peça) faz
## de conta que ela não existe: serve para o desmonte. Só olha a vizinhança: o custo não cresce
## com o tamanho da base.
static func has_roof_support(index: Index, cell: Vector2i, level: int = 0, ignored: Structure = null) -> bool:
	for corner in cell_corners(cell):
		var column: Structure = index.columns.get(cell_key(corner, level))
		if column != null and column != ignored:
			return true
	for near in _cells_within(cell, SUPPORT_REACH):
		if _has_edge_support(index, near, level, ignored):
			return true
	return _gate_support(index, cell, level, ignored) != null


## O corpo de um dino, andando para `forward`, passa por baixo dos tetos à frente? `height` é a
## altura dele (com o cavaleiro); `half_length` e `half_width`, a pegada. Quem já está sob um teto
## baixo pode sair; escada não é barrada. Só consulta o índice pelas células (custo pequeno).
static func has_headroom(
	tree: SceneTree, at: Vector3, forward: Vector3, half_length: float, half_width: float, height: float
) -> bool:
	var index := build_index(tree)
	if index.roofs.is_empty() or _is_under_low_roof(index, at, at.y, height):
		return true
	var front := at + forward * (half_length + HEADROOM_MARGIN)
	var side := Vector3(-forward.z, 0.0, forward.x) * half_width
	var points: Array[Vector3] = [at, at + forward * (half_length * 0.5), front, front + side, front - side]
	if not index.stair_cells.is_empty():
		for point in points:
			for level in index.top_level + 1:
				if index.stair_cells.has(cell_key(cell_of(point), level)):
					return true
	for point in points:
		if _is_under_low_roof(index, point, at.y, height):
			return false
	return true


## O ponto (os pés) já está debaixo de um teto mais baixo que `height`?
static func is_under_low_roof(tree: SceneTree, at: Vector3, height: float) -> bool:
	return _is_under_low_roof(build_index(tree), at, at.y, height)


## Há, sobre este ponto, um teto cuja face de baixo está acima dos pés mas abaixo da altura?
static func _is_under_low_roof(index: Index, point: Vector3, feet_y: float, height: float) -> bool:
	var cell := cell_of(point)
	for level in index.top_level + 1:
		var roof: Structure = index.roofs.get(cell_key(cell, level))
		if roof == null:
			continue
		var clearance := roof.base_y + WALL_HEIGHT - feet_y
		if clearance > DECK_UNDERFOOT and clearance < height:
			return true
	return false


## Cerca: 1 borda, no terreno ou sobre fundação.
static func _check_fence(
	context: Node3D, index: Index, result: Placement, spot: Vector3, steps: int,
	from_position: Vector3
) -> void:
	var edge := edge_near(spot, steps % 2)
	result.edge = edge
	result.position = edge_center(edge)
	result.position.y = from_position.y
	_check_edge_free(index, result, edge)
	if not result.is_ok():
		return
	if result.level > 0:
		# No andar de cima a cerca (guarda-corpo) assenta no teto, sem corpo enterrado.
		for cell in edge_cells(edge):
			var base := _support_base(index, cell, result.level)
			if not is_nan(base):
				result.position.y = base
				_check_gate_opening(index, result, edge)
				return
		result.reason = "NOTICE_STRUCT_NEEDS_FLOOR"
		return
	var edges: Array[Vector3i] = [edge]
	_fit_to_ground(context, index, result, edges, from_position)


## Portão (médio: 2 bordas; gigante: 3): bordas alinhadas. A borda mirada é a âncora (a ponta) e o
## giro (4 passos) escolhe para que lado crescem as outras. A peça fica no meio das bordas
## (canto da grade no médio, meio da borda do meio no gigante); `edge` é a de menor coordenada.
static func _check_gate(
	context: Node3D, index: Index, result: Placement, kind: StringName, spot: Vector3,
	steps: int, from_position: Vector3
) -> void:
	var axis := steps % 2
	var anchor := edge_near(spot, axis)
	var along := Vector3i(1, 0, 0) if axis == 0 else Vector3i(0, 1, 0)
	var span := gate_span(kind)
	var reference := anchor if steps < 2 else anchor - along * (span - 1)
	result.edge = reference
	result.position = gate_center(reference, kind)
	result.position.y = from_position.y
	result.request_spot = edge_center(anchor)
	var edges := gate_edges(kind, reference)
	for edge in edges:
		_check_edge_free(index, result, edge)
		if not result.is_ok():
			return
	_fit_to_ground(context, index, result, edges, from_position)
	if not result.is_ok():
		return
	# Parede já de pé no andar de cima é cortada pela verga; a que ficaria dentro do vão barra.
	for edge in edges:
		for level in range(1, index.top_level + 1):
			var above: Structure = index.edges.get(edge_key(edge, level))
			if above == null:
				above = index.fences.get(edge_key(edge, level))
			if above != null and _blocks_gate(above.kind, above.base_y, result.position.y, kind):
				result.reason = "NOTICE_STRUCT_TAKEN"
				return


## Põe cerca ou portão sobre o que há embaixo das bordas: sobre fundação apoia no topo dela
## (as bordas precisam concordar de cota); sem fundação, no terreno, que não pode ter mais de
## `FENCE_MAX_SLOPE` de desnível ao longo da peça. O corpo desce `FENCE_BURY` abaixo do ponto
## mais baixo (sem fresta). Cerca e portão não exigem fundação nem impedem o renascer.
static func _fit_to_ground(
	context: Node3D, index: Index, result: Placement, edges: Array[Vector3i],
	from_position: Vector3
) -> void:
	var level := NAN
	var with_floor := 0
	for edge in edges:
		var found := false
		for cell in edge_cells(edge):
			if not index.floors.has(cell):
				continue
			var floor_level: float = index.floors[cell].base_y
			if is_nan(level):
				level = floor_level
			elif absf(level - floor_level) > LEVEL_EPSILON:
				result.reason = "NOTICE_STRUCT_LEVEL"
				return
			found = true
		if found:
			with_floor += 1
	if not is_nan(level):
		result.position.y = level
		result.depth = 0.0
		if with_floor < edges.size():
			result.reason = "NOTICE_STRUCT_GATE_MIXED"
		return
	var span := float(edges.size()) * CELL
	var along := Vector3(1.0, 0.0, 0.0) if edges[0].z == 0 else Vector3(0.0, 0.0, 1.0)
	var middle := edge_center(edges[0]) + along * (float(edges.size() - 1) * CELL / 2.0)
	var high := -INF
	var low := INF
	for i in range(int(span) + 1):
		var point := middle + along * (float(i) - span / 2.0)
		var height := _ground_at(context, point, from_position.y)
		if is_nan(height):
			result.reason = "NOTICE_NO_SPACE"
			return
		high = maxf(high, height)
		low = minf(low, height)
	result.position.y = high
	result.depth = high - low + FENCE_BURY
	if high - low > FENCE_MAX_SLOPE + 0.001:
		result.reason = "NOTICE_STRUCT_FENCE_SLOPE"


## Coluna: num canto da grade, sobre o piso (fundação ou teto de madeira) de pelo menos 1 das 4
## células do canto.
static func _check_column(
	index: Index, result: Placement, spot: Vector3, from_position: Vector3
) -> void:
	var corner := corner_near(spot)
	result.cell = corner
	result.position = corner_point(corner)
	result.position.y = from_position.y
	if index.columns.has(cell_key(corner, result.level)):
		result.reason = "NOTICE_STRUCT_TAKEN"
		return
	if index.stair_corners.has(cell_key(corner, result.level)):
		result.reason = "NOTICE_STRUCT_STAIR"
		return
	var level := NAN
	for cell in corner_cells(corner):
		var base := _support_base(index, cell, result.level)
		if is_nan(base):
			continue
		if is_nan(level):
			level = base
		elif absf(level - base) > LEVEL_EPSILON:
			result.reason = "NOTICE_STRUCT_LEVEL"
			return
	if is_nan(level):
		var under := _piece_below(index, COLUMN, Vector3i.ZERO, corner, result.level)
		if under != null:
			level = under.base_y + STOREY
	if is_nan(level):
		result.reason = "NOTICE_STRUCT_NEEDS_FLOOR"
		return
	result.position.y = level


## Escada: o pé na célula mirada (terreno, fundação ou teto de madeira) e o topo encostado num
## piso mais alto, `run` células à frente (o giro dá o sentido). O host calcula a altura; o
## cliente não a envia.
static func _check_stairs(
	context: Node3D, index: Index, result: Placement, spot: Vector3, steps: int,
	from_position: Vector3
) -> void:
	var width := stair_width(result.kind)
	var anchor := cell_of(spot)
	result.cell = anchor
	result.position = cell_center(anchor)
	var runs: Array[int] = [2]
	if result.kind == STAIRS:
		runs = [1, 2]
	result.run = runs[0]
	result.rise = STAIR_SHORT_MAX if runs[0] == 1 else STOREY
	var foot_reason := "NOTICE_STRUCT_STAIR_HEIGHT"
	var found := false
	# Do andar mais alto ao térreo: o primeiro que tem pé e chegada vale.
	for level in range(mini(index.top_level + 1, MAX_LEVEL), -1, -1):
		var foot := _stair_foot(context, index, anchor, steps, width, level, from_position)
		if level == 0:
			result.position.y = from_position.y if is_nan(foot.y) else foot.y
		if is_nan(foot.y):
			if level == 0 and foot.reason != "":
				foot_reason = foot.reason
			continue
		for run in runs:
			var landing := _stair_landing(index, anchor, steps, run, width, level, foot.y)
			if landing.is_empty():
				continue
			result.level = level
			result.run = run
			result.rise = landing.top - foot.y
			result.landing_level = landing.level
			result.position.y = foot.y
			found = true
			break
		# Com o pé num andar de cima (o jogador está nele), não desce para o de baixo.
		if found or level > 0:
			break
	if not found:
		result.reason = foot_reason
		return
	result.reason = _find_stair_conflict(index, result, steps, width)


## {"y": altura do pé ou NAN, "reason": motivo quando o térreo não serve}.
static func _stair_foot(
	context: Node3D, index: Index, anchor: Vector2i, steps: int, width: int, level: int,
	from_position: Vector3
) -> Dictionary:
	var bases: Array[float] = []
	var cells := stair_footprint(anchor, steps, 1, width)
	for cell in cells:
		var base := _support_base(index, cell, level)
		if not is_nan(base):
			bases.append(base)
	var offset := FLOOR_HEIGHT if level == 0 else 0.0
	if level > 0 and (bases.size() < width or bases[0] > from_position.y + LEVEL_REACH):
		return {"y": NAN, "reason": ""}
	if not bases.is_empty():
		if bases.size() < width or (bases.size() == 2 and absf(bases[0] - bases[1]) > LEVEL_EPSILON):
			return {"y": NAN, "reason": "NOTICE_STRUCT_LEVEL"}
		return {"y": bases[0] + offset, "reason": ""}
	# Térreo sem fundação: a boca fica no terreno, no ponto mais baixo dela.
	var forward := Vector3(stair_forward(steps).x, 0.0, stair_forward(steps).y)
	var side := Vector3(stair_side(steps).x, 0.0, stair_side(steps).y)
	var mouth := cell_center(anchor) - forward * (CELL / 2.0)
	var high := -INF
	var low := INF
	for i in width * 2 + 1:
		var point := mouth + side * (float(i) - 1.0)
		var height := _ground_at(context, point, from_position.y)
		if is_nan(height):
			return {"y": NAN, "reason": "NOTICE_NO_SPACE"}
		high = maxf(high, height)
		low = minf(low, height)
	if high - low > STAIR_FOOT_SLOPE + 0.001:
		return {"y": NAN, "reason": "NOTICE_STRUCT_FENCE_SLOPE"}
	return {"y": low, "reason": ""}


## O piso em que o topo encosta: {"top", "level"} ou vazio. Todos os que existem nas células de
## chegada, na faixa de altura deste percurso, têm de concordar.
static func _stair_landing(
	index: Index, anchor: Vector2i, steps: int, run: int, width: int, level: int, foot: float
) -> Dictionary:
	var low := STAIR_SHORT_MIN if run == 1 else STAIR_LONG_MIN
	var high := STAIR_SHORT_MAX if run == 1 else STAIR_LONG_MAX
	var found := {}
	for cell in stair_landing_cells(anchor, steps, run, width):
		for landing_level in [level, level + 1]:
			var base := _support_base(index, cell, landing_level)
			if is_nan(base):
				continue
			var top := base + (FLOOR_HEIGHT if landing_level == 0 else 0.0)
			var rise := top - foot
			if rise < low - 0.001 or rise > high + 0.001:
				continue
			if found.is_empty():
				found = {"top": top, "level": landing_level}
			elif absf(found.top - top) > LEVEL_EPSILON:
				return {}
	return found


## O que impede a escada onde ela ficaria ("" se nada).
static func _find_stair_conflict(index: Index, result: Placement, steps: int, width: int) -> String:
	var foot := result.position.y
	var top := foot + result.rise
	for cell in stair_footprint(result.cell, steps, result.run, width):
		if index.stair_cells.has(cell_key(cell, result.level)):
			return "NOTICE_STRUCT_TAKEN"
		var foundation: Structure = index.floors.get(cell)
		if foundation != null and surface_of(foundation) > foot + 0.05 and surface_of(foundation) < top + STAIR_HEADROOM:
			return "NOTICE_NO_SPACE"
		for level in index.top_level + 1:
			var roof: Structure = index.roofs.get(cell_key(cell, level))
			if roof == null:
				continue
			var bottom := roof.base_y + WALL_HEIGHT
			if bottom > foot + 0.2 and bottom < top + STAIR_HEADROOM:
				return "NOTICE_STRUCT_STAIR_ROOF"
	for key in stair_blocked_edges(result.cell, steps, result.run, width, result.level, result.landing_level):
		if index.edges.has(key) or index.fences.has(key):
			return "NOTICE_STRUCT_TAKEN"
	for key in stair_blocked_corners(result.cell, steps, result.run, width, result.level, result.landing_level):
		if index.columns.has(key):
			return "NOTICE_STRUCT_TAKEN"
	return ""


## Pode desmontar esta peça sem deixar outra sem apoio? Devolve vazio ou a chave do motivo.
## Usa o índice guardado e só olha a vizinhança da peça (nada de varrer o mundo).
static func check_dismantle(tree: SceneTree, piece: Structure) -> String:
	var index := build_index(tree)
	match piece.kind:
		FLOOR:
			if _holds_something(index, piece, 0):
				return "NOTICE_STRUCT_REMOVE_ABOVE"
		ROOF:
			if piece.is_walkable() and _holds_something(index, piece, piece.level + 1):
				return "NOTICE_STRUCT_REMOVE_ABOVE"
		WALL, DOOR, COLUMN:
			if _holds_stacked(index, piece):
				return "NOTICE_STRUCT_REMOVE_WALL_ABOVE"
			if _would_orphan_roof(index, piece):
				return "NOTICE_STRUCT_REMOVE_ROOF"
		GATE, GATE_GIANT:
			if _holds_wall_over_gate(index, piece):
				return "NOTICE_STRUCT_REMOVE_WALL_ABOVE"
			if _would_orphan_roof(index, piece):
				return "NOTICE_STRUCT_REMOVE_ROOF"
	return ""


## As peças que ficariam no ar sem esta (as mesmas regras do desmonte, devolvendo quais são):
## serve à destruição, que derruba em cadeia. Só olha a vizinhança no índice.
static func get_dependents(tree: SceneTree, piece: Structure) -> Array[Structure]:
	var index := build_index(tree)
	var found: Array[Structure] = []
	match piece.kind:
		FLOOR:
			_collect_held(index, piece, 0, found)
		ROOF:
			if piece.is_walkable():
				_collect_held(index, piece, piece.level + 1, found)
		WALL, DOOR, COLUMN:
			_collect_stacked(index, piece, found)
			_collect_orphan_roofs(index, piece, found)
		GATE, GATE_GIANT:
			_collect_over_gate(index, piece, found)
			_collect_orphan_roofs(index, piece, found)
	return found


static func _collect(found: Array[Structure], other: Variant) -> void:
	if other != null and not found.has(other):
		found.append(other)


static func _collect_over_gate(index: Index, piece: Structure, found: Array[Structure]) -> void:
	var level := gate_first_level(piece.kind)
	for edge in gate_edges(piece.kind, piece.edge):
		var above: Structure = index.edges.get(edge_key(edge, level))
		if above == null:
			continue
		var held := false
		for cell in edge_cells(edge):
			held = held or not is_nan(_support_base(index, cell, level))
		if not held:
			_collect(found, above)


static func _collect_stacked(index: Index, piece: Structure, found: Array[Structure]) -> void:
	if _holds_stacked(index, piece):
		_collect(found, index.columns.get(cell_key(piece.cell, piece.level + 1)) if piece.kind == COLUMN
				else index.edges.get(edge_key(piece.edge, piece.level + 1)))


## O par de `_holds_something`, devolvendo as peças.
static func _collect_held(index: Index, piece: Structure, level: int, found: Array[Structure]) -> void:
	var cell := piece.cell
	for edge in cell_edges(cell):
		var cells := edge_cells(edge)
		var other := cells[1] if cells[0] == cell else cells[0]
		if not is_nan(_support_base(index, other, level, piece)):
			continue
		var key := edge_key(edge, level)
		_collect(found, index.edges.get(key))
		var barrier: Structure = index.fences.get(key)
		if barrier != null and (level > 0 or absf(barrier.base_y - piece.base_y) <= LEVEL_EPSILON):
			_collect(found, barrier)
	for corner in cell_corners(cell):
		var column: Structure = index.columns.get(cell_key(corner, level))
		if column == null:
			continue
		var held := false
		for near in corner_cells(corner):
			held = held or not is_nan(_support_base(index, near, level, piece))
		if not held:
			_collect(found, column)
	var key := cell_key(cell, level)
	for stairs: Structure in index.landings.get(key, []):
		_collect(found, stairs)
	var stairs_on: WoodStairs = index.stair_cells.get(key)
	if stairs_on != null and absf(stairs_on.base_y - surface_of(piece)) <= 0.05:
		_collect(found, stairs_on)


## O par de `_would_orphan_roof`, devolvendo os tetos.
static func _collect_orphan_roofs(index: Index, piece: Structure, found: Array[Structure]) -> void:
	var touched: Array[Vector2i] = []
	var levels: Array = [piece.level]
	if piece.kind == COLUMN:
		touched = corner_cells(piece.cell)
	elif gate_span(piece.kind) > 0:
		for edge in gate_edges(piece.kind, piece.edge):
			touched.append_array(edge_cells(edge))
		levels = range(1, index.top_level + 1)
	else:
		touched = edge_cells(piece.edge)
	for level: int in levels:
		for cell in touched:
			for near in _cells_within(cell, SUPPORT_REACH):
				var roof: Structure = index.roofs.get(cell_key(near, level))
				if roof != null and has_roof_support(index, near, level) and not has_roof_support(index, near, level, piece):
					_collect(found, roof)


## Há parede sobre a verga deste portão que ficaria no ar (sem piso no andar dela)?
static func _holds_wall_over_gate(index: Index, piece: Structure) -> bool:
	var level := gate_first_level(piece.kind)
	for edge in gate_edges(piece.kind, piece.edge):
		if not index.edges.has(edge_key(edge, level)):
			continue
		var held := false
		for cell in edge_cells(edge):
			held = held or not is_nan(_support_base(index, cell, level))
		if not held:
			return true
	return false


## Há parede ou coluna empilhada em cima desta que ficaria no ar (sem piso no andar dela)?
static func _holds_stacked(index: Index, piece: Structure) -> bool:
	var level := piece.level + 1
	var is_column := piece.kind == COLUMN
	var above: Structure = (
		index.columns.get(cell_key(piece.cell, level)) if is_column
		else index.edges.get(edge_key(piece.edge, level))
	)
	if above == null:
		return false
	for cell in (corner_cells(piece.cell) if is_column else edge_cells(piece.edge)):
		if not is_nan(_support_base(index, cell, level)):
			return false
	return true


## Alguma peça do andar `level` depende deste piso (fundação ou teto)? Parede, porta, cerca e
## portão só contam se a outra célula da borda não tem piso na mesma cota; coluna, se nenhuma das
## outras 3 do canto tem; escada, se pisa nele ou chega nele.
static func _holds_something(index: Index, piece: Structure, level: int) -> bool:
	var cell := piece.cell
	for edge in cell_edges(cell):
		var cells := edge_cells(edge)
		var other := cells[1] if cells[0] == cell else cells[0]
		if not is_nan(_support_base(index, other, level, piece)):
			continue
		var key := edge_key(edge, level)
		if index.edges.has(key):
			return true
		var barrier: Structure = index.fences.get(key)
		if barrier != null and (level > 0 or absf(barrier.base_y - piece.base_y) <= LEVEL_EPSILON):
			return true
	for corner in cell_corners(cell):
		if not index.columns.has(cell_key(corner, level)):
			continue
		var held := false
		for near in corner_cells(corner):
			held = held or not is_nan(_support_base(index, near, level, piece))
		if not held:
			return true
	var key := cell_key(cell, level)
	if index.landings.has(key):
		return true
	var stairs: WoodStairs = index.stair_cells.get(key)
	return stairs != null and absf(stairs.base_y - surface_of(piece)) <= 0.05


## Tirar esta parede, porta ou coluna deixaria sem apoio um teto que hoje tem?
## (Teto antigo que já estava sem apoio não é revalidado.)
static func _would_orphan_roof(index: Index, piece: Structure) -> bool:
	var seen: Dictionary[Vector2i, bool] = {}
	var touched: Array[Vector2i] = []
	var levels: Array = [piece.level]
	if piece.kind == COLUMN:
		touched = corner_cells(piece.cell)
	elif gate_span(piece.kind) > 0:
		for edge in gate_edges(piece.kind, piece.edge):
			touched.append_array(edge_cells(edge))
		# O portão fica no térreo e sustenta tetos de andares acima.
		levels = range(1, index.top_level + 1)
	else:
		touched = edge_cells(piece.edge)
	for level: int in levels:
		seen.clear()
		for cell in touched:
			for near in _cells_within(cell, SUPPORT_REACH):
				if seen.has(near) or not index.roofs.has(cell_key(near, level)):
					continue
				seen[near] = true
				if has_roof_support(index, near, level) and not has_roof_support(index, near, level, piece):
					return true
	return false


## As construções soltas (saco de dormir, bancada, comedouro...) apoiadas na fundação ou no
## teto que serve de piso. Quando ele some, elas quebram junto (veja TestWorld.break_items_on).
static func get_items_on(tree: SceneTree, floor_piece: Structure) -> Array[Node3D]:
	var found: Array[Node3D] = []
	if not floor_piece.is_walkable():
		return found
	var half := CELL / 2.0
	# A fundação conta a partir da cota; o teto, a partir da face de cima.
	var from := 0.0 if floor_piece.is_foundation() else STOREY
	for node: Node in tree.get_nodes_in_group(Bush.STRUCTURES_GROUP):
		var other := node as Node3D
		if other == null or other is Structure or other.is_queued_for_deletion():
			continue
		var offset := other.global_position - floor_piece.global_position
		var height := offset.y - from
		if absf(offset.x) <= half and absf(offset.z) <= half and height > -0.2 and height < 1.0:
			found.append(other)
	return found


## Raios para baixo nos quatro cantos e no centro da célula: as alturas do terreno.
## Vazio se algum não acha chão.
static func _sample_ground(context: Node3D, center: Vector3, reference_y: float) -> Array[float]:
	var heights: Array[float] = []
	var half := CELL / 2.0
	for offset in [Vector2.ZERO, Vector2(-half, -half), Vector2(half, -half), Vector2(-half, half), Vector2(half, half)]:
		var height := _ground_at(context, center + Vector3(offset.x, 0.0, offset.y), reference_y)
		if is_nan(height):
			return []
		heights.append(height)
	return heights


## Altura do terreno num ponto (NAN sem chão). O raio sai um pouco acima do jogador.
static func _ground_at(context: Node3D, point: Vector3, reference_y: float) -> float:
	var query := PhysicsRayQueryParameters3D.create(
		Vector3(point.x, reference_y + 2.0, point.z), Vector3(point.x, reference_y - 6.0, point.z), WORLD_MASK
	)
	var hit := context.get_world_3d().direct_space_state.intersect_ray(query)
	return NAN if hit.is_empty() else float(hit.position.y)


## A caixa onde a peça ficará, em coordenadas locais da peça (já com a folga).
static func get_body_box(kind: StringName) -> AABB:
	var s := SHRINK
	match kind:
		FLOOR:
			return AABB(Vector3(-CELL / 2.0 + s, FLOOR_HEIGHT / 2.0, -CELL / 2.0 + s), Vector3(CELL - 2.0 * s, 0.5, CELL - 2.0 * s))
		ROOF:
			return AABB(Vector3(-CELL / 2.0 + s, WALL_HEIGHT - 0.1, -CELL / 2.0 + s), Vector3(CELL - 2.0 * s, 0.5, CELL - 2.0 * s))
		FENCE:
			return AABB(
				Vector3(-CELL / 2.0 + s, 0.15, -FENCE_THICKNESS / 2.0 + s),
				Vector3(CELL - 2.0 * s, FENCE_HEIGHT - 0.15 - s, FENCE_THICKNESS - 2.0 * s)
			)
		GATE:
			# Todo o vão: ninguém pode estar na linha das folhas ao instalar.
			return AABB(
				Vector3(-CELL + s, 0.15, -0.25),
				Vector3(2.0 * CELL - 2.0 * s, GATE_LEAF_HEIGHT - 0.15 - s, 0.5)
			)
		GATE_GIANT:
			return AABB(
				Vector3(-1.5 * CELL + s, 0.15, -0.25),
				Vector3(3.0 * CELL - 2.0 * s, GATE_GIANT_LEAF_HEIGHT - 0.15 - s, 0.5)
			)
		COLUMN:
			return AABB(
				Vector3(-COLUMN_SIZE / 2.0 + s, 0.15, -COLUMN_SIZE / 2.0 + s),
				Vector3(COLUMN_SIZE - 2.0 * s, COLUMN_HEIGHT - 0.15 - s, COLUMN_SIZE - 2.0 * s)
			)
	# Parede e porta: o corpo da peça, sem o chão. (A escada usa `get_stair_box`.)
	return AABB(
		Vector3(-CELL / 2.0 + s, FLOOR_HEIGHT + s, -WALL_THICKNESS / 2.0 + s),
		Vector3(CELL - 2.0 * s, WALL_HEIGHT - FLOOR_HEIGHT - 2.0 * s, WALL_THICKNESS - 2.0 * s)
	)


## A caixa que a escada ocupa, local à peça (a origem é o centro da célula do pé).
static func get_stair_box(width: int, run: int, rise: float) -> AABB:
	var s := 0.1
	var bottom := 0.35
	return AABB(
		Vector3(-CELL / 2.0 + s, bottom, CELL / 2.0 - CELL * run + s),
		Vector3(CELL * width - 2.0 * s, maxf(rise - bottom, 0.5), CELL * run - 2.0 * s)
	)


## A parte enterrada do corpo do piso: jogador, dino, árvore e pedra dentro dela
## barram a instalação. O terreno (só a camada "world") não conta.
const BURIED_MASK: int = 26


static func _find_buried_reason(context: Node3D, at: Vector3, depth: float, from_position: Vector3) -> String:
	var bottom := FLOOR_HEIGHT - depth + BURY
	var height := 0.05 - bottom
	if height <= 0.05:
		return ""
	var shape := BoxShape3D.new()
	shape.size = Vector3(CELL - 2.0 * SHRINK, height, CELL - 2.0 * SHRINK)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, at + Vector3(0.0, bottom + height / 2.0, 0.0))
	query.collision_mask = BURIED_MASK
	var hits := context.get_world_3d().direct_space_state.intersect_shape(query, 8)
	return _reason_for_hits(hits, from_position)


## O motivo da recusa pelo que está no lugar: outro ser, só o próprio jogador, ou coisa.
static func _reason_for_hits(hits: Array[Dictionary], from_position: Vector3) -> String:
	var is_self := false
	for hit in hits:
		var collider: Object = hit.collider
		# Quem pede é o jogador que está em `from_position`.
		if collider is Player and (collider as Player).global_position.distance_to(from_position) < SELF_TOLERANCE:
			is_self = true
		elif collider is Player or collider is Dino:
			return "NOTICE_STRUCT_BODY"
	if is_self:
		return "NOTICE_STRUCT_SELF"
	return "NOTICE_NO_SPACE" if not hits.is_empty() else ""


## "" se não há ninguém nem nada dentro da caixa da peça; senão o motivo.
static func _find_body_reason(
	context: Node3D, kind: StringName, at: Vector3, yaw: float, box: AABB, from_position: Vector3
) -> String:
	var shape := BoxShape3D.new()
	shape.size = box.size
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis(Vector3.UP, yaw), at + Basis(Vector3.UP, yaw) * box.get_center())
	query.collision_mask = OPEN_BODY_MASK if kind in [FENCE, GATE, GATE_GIANT, COLUMN, STAIRS, STAIRS_WIDE] else BODY_MASK
	return _reason_for_hits(context.get_world_3d().direct_space_state.intersect_shape(query, 8), from_position)
