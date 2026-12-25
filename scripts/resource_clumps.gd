class_name ResourceClumps
extends RefCounted
## Junta os recursos das áreas abertas em pequenos montes (bosquetes) com chão livre entre eles
## (bloco 252). Não cria nem apaga nós: só muda de lugar o que o WorldScatter e a cena já puseram,
## então os nomes (save e rede) são os mesmos das duas disposições. Determinístico.
## Zona que não marca `clumped` (floresta, mata, vale, serra) fica como estava.

## Disposição gravada no save: mundo antigo não anota e fica na primeira.
const EVEN: int = 1
const CLUMPED: int = 2

## Um monte por célula do mapa, em metros, com folga mínima entre os centros.
const CELL: float = 36.0
const MIN_GAP: float = 24.0
const RADIUS: float = 5.5
const MAX_ITEMS: int = 8
## Pedras soltas em cada monte (as da cena primeiro, depois novas).
const STONES: int = 2
## Montes garantidos em volta do início, e a folga para construir no meio.
const START_CLUMPS: int = 4
const START_RING: float = 19.0
const START_CLEAR: float = 14.0
## Folga entre árvore/rocha e outra, entre elas e o resto, e entre as coisas pequenas.
const SOLID_GAP: float = 3.2
const SMALL_TO_SOLID_GAP: float = 2.2
const SMALL_GAP: float = 1.4
const CENTER_SLOPE: float = 10.0
const SMALL_SLOPE: float = 12.0
const STONE_SLOPE: float = 13.5
const TRIES: int = 40

var _layout: MapLayout
var _scatter: WorldScatter
var _rng := RandomNumberGenerator.new()
var _centers: Array[Vector2] = []
## O que já está em cada monte: Vector3(x, z, 1 se árvore/rocha).
var _items: Array[Array] = []
## Obstáculos que não se movem: Vector3(x, z, folga).
var _blocked: Array[Vector3] = []
## [nó, posição original] de quem mudou de lugar.
var _moved: Array[Array] = []


func _init(layout: MapLayout, scatter: WorldScatter) -> void:
	_layout = layout
	_scatter = scatter
	_rng.seed = layout.seed + 8


## Os centros dos montes (vazio antes de `gather`).
func get_centers() -> Array[Vector2]:
	return _centers


func block(x: float, z: float, clearance: float) -> void:
	_blocked.append(Vector3(x, z, clearance))


## Junta `trees`, `rocks` e `grass` e os itens `branches` e `stones` (dados de itens iniciais, com
## "transform") nos montes. Devolve os lugares das pedras soltas novas que os montes pedem.
func gather(trees: Node3D, rocks: Node3D, grass: Node3D, branches: Array[Dictionary],
		stones: Array[Dictionary], start: Vector2) -> Array[Vector3]:
	_make_centers(start)
	# Árvore e rocha primeiro: precisam de mais folga.
	_move_nodes(trees, true, WorldScatter.MAX_RESOURCE_SLOPE, 0)
	_move_nodes(rocks, true, WorldScatter.MAX_RESOURCE_SLOPE, _centers.size() / 2)
	var extra: Array[Vector3] = []
	var next := 0
	for index in _centers.size():
		for amount in STONES:
			var spot := _spot_in(index, STONE_SLOPE, true)
			if not spot.is_finite():
				continue
			_items[index].append(Vector3(spot.x, spot.y, 0.0))
			var point := _layout.ground_point(spot.x, spot.y)
			if next < stones.size():
				_move_entry(stones[next], point)
				next += 1
			else:
				extra.append(point)
	_move_nodes(grass, false, SMALL_SLOPE, 0)
	var turn := 0
	for entry in branches:
		var here: Vector3 = (entry["transform"] as Transform3D).origin
		if not _is_open(Vector2(here.x, here.z), 0.0):
			continue
		var found := _find_spot(turn, SMALL_SLOPE, true)
		turn += 1
		if found.is_finite():
			_move_entry(entry, _layout.ground_point(found.x, found.y))
	return extra


## Volta os nós para a disposição antiga (quem entra num mundo salvo antes dos montes).
func restore() -> void:
	for moved in _moved:
		(moved[0] as Node3D).position = moved[1]
	_moved.clear()


func _move_entry(entry: Dictionary, point: Vector3) -> void:
	var at: Transform3D = entry["transform"]
	entry["transform"] = Transform3D(at.basis, point)


func _move_nodes(container: Node3D, solid: bool, max_slope: float, first: int) -> void:
	var turn := first
	for node: Node3D in container.get_children():
		if not _is_open(Vector2(node.position.x, node.position.z), 0.0):
			continue
		var spot := _find_spot(turn, max_slope, false, solid)
		turn += 1
		if not spot.is_finite():
			continue
		# O tamanho sorteado vem do lugar original: igual nas duas disposições.
		node.set_meta(RandomSize.SEED_META, node.position)
		_moved.append([node, node.position])
		node.position = _layout.ground_point(spot.x, spot.y)


## Um lugar no monte da vez `turn`, ou num dos seguintes se ele estiver cheio.
func _find_spot(turn: int, max_slope: float, returns: bool, solid: bool = false) -> Vector2:
	for offset in _centers.size():
		var index := (turn + offset) % _centers.size()
		var spot := _spot_in(index, max_slope, returns, solid)
		if spot.is_finite():
			_items[index].append(Vector3(spot.x, spot.y, 1.0 if solid else 0.0))
			return spot
	return Vector2(INF, INF)


func _spot_in(index: int, max_slope: float, returns: bool, solid: bool = false) -> Vector2:
	if _items[index].size() >= MAX_ITEMS:
		return Vector2(INF, INF)
	for attempt in TRIES:
		var here := _centers[index] + Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * RADIUS
		if _fits(here, _items[index], max_slope, solid) and (not returns or _has_return_ground(here)):
			return here
	return Vector2(INF, INF)


func _fits(here: Vector2, items: Array, max_slope: float, solid: bool) -> bool:
	if _layout.slope_at(here.x, here.y) > max_slope or not _scatter.is_good_ground(here.x, here.y, true):
		return false
	if not _is_open(here, 0.0):
		return false
	for item: Vector3 in items:
		var other_solid := item.z > 0.0
		var gap := SMALL_GAP
		if solid and other_solid:
			gap = SOLID_GAP
		elif solid or other_solid:
			gap = SMALL_TO_SOLID_GAP
		if here.distance_to(Vector2(item.x, item.y)) < gap:
			return false
	for other in _blocked:
		if here.distance_to(Vector2(other.x, other.y)) < other.z:
			return false
	return true


## Fora das zonas que não entram nos montes (com `margin`) e dentro do mapa.
func _is_open(here: Vector2, margin: float) -> bool:
	var limit := _layout.half_size - WorldScatter.EDGE_MARGIN
	if absf(here.x) > limit or absf(here.y) > limit:
		return false
	for zone in _layout.zones:
		if not zone.clumped and here.distance_to(zone.center) <= zone.radius + margin:
			return false
	return true


## O item solto volta num anel em volta (PickupReturns): só vale lugar com chão plano nele.
func _has_return_ground(spot: Vector2) -> bool:
	var open := 0
	for side in 8:
		var at := spot + Vector2.from_angle(side * TAU / 8.0) * WorldScatter.STONE_RETURN_RING
		open += 1 if _layout.slope_at(at.x, at.y) <= STONE_SLOPE else 0
	return open >= WorldScatter.STONE_RETURN_OPEN


func _make_centers(start: Vector2) -> void:
	_centers.clear()
	_items.clear()
	var turn := _rng.randf() * TAU
	for index in START_CLUMPS:
		for attempt in TRIES:
			var angle := turn + index * TAU / START_CLUMPS + _rng.randf_range(-0.4, 0.4)
			var here := start + Vector2.from_angle(angle) * _rng.randf_range(START_RING, START_RING + 5.0)
			if _is_center(here, start):
				_add_center(here)
				break
	var limit := _layout.half_size - WorldScatter.EDGE_MARGIN - RADIUS
	var cells := ceili(limit * 2.0 / CELL)
	var size := limit * 2.0 / cells
	for row in cells:
		for column in cells:
			var middle := Vector2(-limit + size * (column + 0.5), -limit + size * (row + 0.5))
			for attempt in TRIES:
				var here := middle + Vector2(_rng.randf_range(-0.4, 0.4), _rng.randf_range(-0.4, 0.4)) * size
				if _is_center(here, start):
					_add_center(here)
					break


func _add_center(here: Vector2) -> void:
	_centers.append(here)
	_items.append([])


func _is_center(here: Vector2, start: Vector2) -> bool:
	if here.distance_to(start) < START_CLEAR or not _is_open(here, RADIUS):
		return false
	for other in _centers:
		if here.distance_to(other) < MIN_GAP:
			return false
	# Chão plano e livre também em volta, senão o monte sai pela metade.
	for side: Vector2 in [Vector2.ZERO, Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var at := here + side * RADIUS * 0.6
		if not _fits(at, [], CENTER_SLOPE, false):
			return false
	return true
