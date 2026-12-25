class_name WorldScatter
extends RefCounted
## Espalha árvores, rochas e arbustos pelas zonas do mapa. Determinístico: a semente do
## MapLayout e os nomes fixos fazem todo computador criar os mesmos nós, e é pelo nome que
## o save e a rede acham cada fonte. Só quem chama põe os nós na cena.

const TREE_SCENE: PackedScene = preload("res://scenes/mundo/tree.tscn")
const ROCK_SCENE: PackedScene = preload("res://scenes/mundo/rock.tscn")
const BUSH_SCENE: PackedScene = preload("res://scenes/mundo/bush.tscn")
const BERRIES: Array[String] = ["", "res://data/itens/red_berry.tres", "res://data/itens/yellow_berry.tres"]
## Distância mínima entre dois pontos do mesmo tipo, em metros.
const TREE_SPACING: float = 6.0
const ROCK_SPACING: float = 5.0
const BUSH_SPACING: float = 4.0
## Folga entre um recurso e o fim do mapa, e entre o resto do mapa e a clareira inicial.
const EDGE_MARGIN: float = 14.0
const CLEARING_MARGIN: float = 4.0
const MAX_TRIES: int = 30
## Inclinação máxima, em graus, para nascer árvore, rocha ou arbusto.
const MAX_RESOURCE_SLOPE: float = 35.0
const MAX_MOVE_TRIES: int = 300
## Árvore e arbusto não nascem nesta fração da base do vulcão (terra queimada).
const VOLCANO_BARE: float = 0.75
## Pedregulhos: folga entre um e outro (um Bronto, de 4,8 m, passa), folga de um recurso,
## inclinação máxima e distância da borda do mapa.
const BOULDER_SCENE: PackedScene = preload("res://scenes/mundo/boulder.tscn")
const BOULDER_GAP: float = 6.5
const BOULDER_RESOURCE_GAP: float = 2.5
const MAX_BOULDER_SLOPE: float = 40.0
const BOULDER_EDGE: float = 8.0
## Meia largura da malha do pedregulho com escala 1, em metros.
const BOULDER_HALF_WIDTH: float = 0.85
const FLOWER_SCENE: PackedScene = preload("res://scenes/mundo/flower.tscn")
## Folga de uma flor para outra e para árvore e rocha, e a inclinação máxima.
const FLOWER_SPACING: float = 2.5
const FLOWER_RESOURCE_GAP: float = 2.0
const FLOWER_MAX_SLOPE: float = 25.0
## Na clareira as flores ficam à vista do início: neste anel em volta do centro.
const CLEARING_ZONE: StringName = &"z0_clareira"
const CLEARING_RING := Vector2(7.0, 30.0)
## Cantos que a flor evita (x, z, raio): o chão irregular do mapa de teste.
const FLOWER_AVOID: Array[Vector3] = [Vector3(-30.0, -30.0, 15.0)]

const ORANGE_TREE_SCENE: PackedScene = preload("res://scenes/mundo/orange_tree.tscn")
const ORANGE_ZONE: StringName = &"z5_floresta"
const ORANGE_TREES: int = 6
const ORANGE_GAP: float = 2.5

## Galhos soltos e grama alta fora da clareira, para ninguém ficar sem como fazer a bancada: um
## monte por célula do mapa, com a célula em metros. A clareira já vem com os dela na cena.
const GRASS_SCENE: PackedScene = preload("res://scenes/mundo/grass.tscn")
const SUPPLY_CELL: float = 65.0
const SUPPLY_BRANCHES: int = 3
const SUPPLY_TUFTS: int = 4
const SUPPLY_SPREAD: float = 8.0
const SUPPLY_MAX_SLOPE: float = 12.0
const SUPPLY_GAP: float = 2.0
## Distância até a qual um monte já serve uma zona.
const SUPPLY_ZONE_REACH: float = 40.0

## Pedras soltas: onde houver menos de STONE_NEEDED a até STONE_REACH (folga abaixo dos 60 m
## prometidos) de um ponto da grade, entra um par perto dele.
const STONE_STEP: float = 20.0
const STONE_REACH: float = 42.0
const STONE_NEEDED: int = 2
## Raios em volta do ponto onde procurar chão: perto primeiro.
const STONE_SPREADS: Array[float] = [6.0, 14.0, 22.0]
## A pedra coletada volta num anel em volta (PickupReturns): só vale lugar com chão plano nele.
const STONE_RETURN_RING: float = 15.0
const STONE_RETURN_OPEN: int = 3
## Pedra é pequena: aceita um pouco mais de inclinação (até onde o item ainda volta) e a borda da
## planície livre, senão o lado oeste dela fica sem.
const STONE_MAX_SLOPE: float = 13.5

## Veios de minério: no pé das montanhas. A faixa é a fração do raio da montanha.
const ORE_SCENE: PackedScene = preload("res://scenes/mundo/ore_deposit.tscn")
const ORE_VEINS: int = 12
const ORE_BAND := Vector2(0.75, 1.0)
const ORE_MAX_SLOPE: float = 30.0
const ORE_GAP: float = 14.0
const ORE_RESOURCE_GAP: float = 3.0

var _layout: MapLayout
var _rng := RandomNumberGenerator.new()
var _taken: Array[Vector2] = []
var _counter: int = 0
## [nó, zona, espaçamento] de cada recurso criado, para a segunda passada.
var _made: Array[Array] = []
## Centro (x, z) e meia largura (w) de cada pedregulho posto.
var _boulders: Array[Vector3] = []


func _init(layout: MapLayout) -> void:
	_layout = layout
	_rng.seed = layout.seed


## Cria os nós nos três grupos. Devolve quantos de cada: {"trees", "rocks", "bushes"}.
func scatter_into(trees: Node3D, rocks: Node3D, bushes: Node3D) -> Dictionary:
	_taken.clear()
	_made.clear()
	_counter = 0
	var made := {"trees": 0, "rocks": 0, "bushes": 0}
	var rest := Vector3(_layout.rest_trees, _layout.rest_rocks, _layout.rest_bushes)
	for zone in _layout.zones:
		made["trees"] += _place(trees, TREE_SCENE, "TreeZ", zone.trees, zone, TREE_SPACING)
		made["rocks"] += _place(rocks, ROCK_SCENE, "RockZ", zone.rocks, zone, ROCK_SPACING)
		made["bushes"] += _place(bushes, BUSH_SCENE, "BushZ", zone.bushes, zone, BUSH_SPACING)
	made["trees"] += _place(trees, TREE_SCENE, "TreeR", int(rest.x), null, TREE_SPACING)
	made["rocks"] += _place(rocks, ROCK_SCENE, "RockR", int(rest.y), null, ROCK_SPACING)
	made["bushes"] += _place(bushes, BUSH_SCENE, "BushR", int(rest.z), null, BUSH_SPACING)
	_move_off_bad_ground()
	return made


## `zone` nulo = o resto do mapa. Devolve quantos nós entraram.
func _place(container: Node3D, scene: PackedScene, prefix: String, amount: int, zone: ZoneData, spacing: float) -> int:
	var placed := 0
	for index in amount:
		var point := _find_point(zone, spacing)
		if not point.is_finite():
			continue
		_taken.append(Vector2(point.x, point.z))
		var node := scene.instantiate() as Node3D
		node.name = "%s%d" % [prefix, _counter]
		_counter += 1
		node.position = point
		node.rotation.y = _rng.randf() * TAU
		if node is Bush:
			_pick_berry(node as Bush)
		container.add_child(node)
		_made.append([node, zone, spacing])
		placed += 1
	return placed


func _pick_berry(bush: Bush) -> void:
	var path := BERRIES[_rng.randi() % BERRIES.size()]
	if not path.is_empty():
		bush.fruit_item = load(path) as ItemData


## Um ponto livre: dentro da zona, ou no resto do mapa. Vetor não finito se não achou.
func _find_point(zone: ZoneData, spacing: float) -> Vector3:
	for attempt in MAX_TRIES:
		var x: float
		var z: float
		if zone != null:
			var angle := _rng.randf() * TAU
			var distance := sqrt(_rng.randf()) * zone.radius * 0.95
			x = zone.center.x + cos(angle) * distance
			z = zone.center.y + sin(angle) * distance
		else:
			var limit := _layout.half_size - EDGE_MARGIN
			x = _rng.randf_range(-limit, limit)
			z = _rng.randf_range(-limit, limit)
		if not _is_allowed(x, z, zone, spacing):
			continue
		return _layout.ground_point(x, z)
	return Vector3(INF, INF, INF)


func _is_allowed(x: float, z: float, zone: ZoneData, spacing: float) -> bool:
	if absf(x) > _layout.half_size - EDGE_MARGIN or absf(z) > _layout.half_size - EDGE_MARGIN:
		return false
	var here := Vector2(x, z)
	for other in _layout.zones:
		if other.keep_clear and here.distance_to(other.center) <= other.radius:
			return false
		# O resto do mapa não invade nenhuma zona nem a clareira inicial.
		if zone == null and here.distance_to(other.center) <= other.radius + CLEARING_MARGIN:
			return false
	for point in _taken:
		if point.distance_squared_to(here) < spacing * spacing:
			return false
	return true


## Segunda passada: tira da encosta íngreme (e árvore e arbusto do vulcão) o que o sorteio
## pôs lá. Usa outro gerador e não muda o nome de ninguém, então o resto continua onde estava
## e o save antigo acha cada fonte.
func _move_off_bad_ground() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _layout.seed + 1
	var legacy_rng := _rng
	_rng = rng
	for entry in _made:
		var node := entry[0] as Node3D
		var tall := not node.is_in_group("rocks")
		if is_good_ground(node.position.x, node.position.z, tall):
			continue
		for attempt in MAX_MOVE_TRIES:
			var point := _find_point(entry[1] as ZoneData, entry[2] as float)
			if point.is_finite() and is_good_ground(point.x, point.z, tall):
				node.position = point
				_taken.append(Vector2(point.x, point.z))
				break
	_rng = legacy_rng


## Serve para um recurso? `tall` é árvore ou arbusto.
func is_good_ground(x: float, z: float, tall: bool) -> bool:
	if _layout.slope_at(x, z) > MAX_RESOURCE_SLOPE:
		return false
	var relief := _layout.relief
	var here := Vector2(x, z)
	return not tall or here.distance_to(relief.volcano_center) > relief.volcano_reach(here) * VOLCANO_BARE


## Espalha os pedregulhos (cenário sólido, sem recurso). Chamar depois de `scatter_into`, para
## não cair em cima de árvore ou rocha. Devolve quantos entraram.
func scatter_boulders(container: Node3D) -> int:
	var relief := _layout.relief
	var rng := RandomNumberGenerator.new()
	rng.seed = _layout.seed + 2
	_boulders.clear()
	# [quantos, centro, raio de dentro, raio de fora, escala mínima, escala máxima, escuro]
	var groups: Array[Array] = [
		[relief.boulders_volcano, relief.volcano_center, relief.crater_radius + 8.0, relief.volcano_ramp_radius * 0.85, 2.2, 5.5, true],
		[relief.boulders_serra, relief.serra_center, 0.0, relief.serra_radius, 2.0, 5.0, false],
		[relief.boulders_elsewhere, Vector2.ZERO, 0.0, _layout.half_size * 1.4, 1.8, 3.8, false],
	]
	var count := 0
	for group in groups:
		var placed := 0
		for attempt in int(group[0]) * MAX_TRIES:
			if placed >= int(group[0]):
				break
			var angle := rng.randf() * TAU
			var inner: float = group[2]
			var outer: float = group[3]
			var distance := sqrt(lerpf(inner * inner, outer * outer, rng.randf()))
			var point := (group[1] as Vector2) + Vector2.from_angle(angle) * distance
			var size := rng.randf_range(group[4], group[5])
			var half := size * BOULDER_HALF_WIDTH
			if not _boulder_fits(point, half):
				continue
			var boulder := BOULDER_SCENE.instantiate() as Boulder
			boulder.name = "Boulder%d" % count
			boulder.variant = rng.randi() % Boulder.MESHES.size()
			boulder.size = size
			boulder.dark = group[6]
			boulder.position = Vector3(point.x, _lowest_ground(point, half) - 0.1 * size, point.y)
			boulder.rotation.y = rng.randf() * TAU
			container.add_child(boulder)
			_boulders.append(Vector3(point.x, point.y, half))
			placed += 1
			count += 1
	return count


func _boulder_fits(point: Vector2, half: float) -> bool:
	var limit := _layout.half_size - BOULDER_EDGE
	if absf(point.x) > limit or absf(point.y) > limit:
		return false
	var relief := _layout.relief
	# Nada de pedregulho na área plana central nem onde se construiu no mapa antigo.
	if point.length() - half < relief.protected_radius:
		return false
	if point.distance_to(relief.volcano_center) < relief.crater_radius + 8.0:
		return false
	# Zona com dinos (ou de pasto) fica livre: selvagem nenhum nasce dentro de uma pedra.
	for zone in _layout.zones:
		var reserved := zone.keep_clear or zone.scene_seeded \
				or zone.spawns.any(func(entry: ZoneSpawn) -> bool: return entry.reserves_ground)
		if reserved and point.distance_to(zone.center) < zone.radius + half:
			return false
	for other in _boulders:
		if point.distance_to(Vector2(other.x, other.y)) < half + other.z + BOULDER_GAP:
			return false
	for taken in _taken:
		if point.distance_to(taken) < half + BOULDER_RESOURCE_GAP:
			return false
	return _layout.slope_at(point.x, point.y) <= MAX_BOULDER_SLOPE


## O ponto mais baixo do chão debaixo da pedra, para ela não ficar no ar na encosta.
func _lowest_ground(point: Vector2, half: float) -> float:
	var lowest := _layout.height_at(point.x, point.y)
	for offset: Vector2 in [Vector2(half, 0), Vector2(-half, 0), Vector2(0, half), Vector2(0, -half)]:
		lowest = minf(lowest, _layout.height_at(point.x + offset.x * 0.7, point.y + offset.y * 0.7))
	return lowest


## As laranjeiras silvestres: poucas e só na floresta. Gerador próprio, então nada mais muda de
## lugar. `solid_containers` são as fontes já postas, que elas evitam. Devolve quantas entraram.
func scatter_orange_trees(container: Node3D, solid_containers: Array) -> int:
	var zone := _layout.get_zone(ORANGE_ZONE)
	if zone == null:
		push_warning("Zona das laranjeiras desconhecida: %s" % ORANGE_ZONE)
		return 0
	var rng := RandomNumberGenerator.new()
	rng.seed = _layout.seed + 4
	var solids: Array[Vector2] = []
	for group: Node in solid_containers:
		for node: Node in group.get_children():
			var spot := (node as Node3D).position
			solids.append(Vector2(spot.x, spot.z))
	var count := 0
	for attempt in ORANGE_TREES * MAX_TRIES * 4:
		if count >= ORANGE_TREES:
			break
		var here := zone.center + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * zone.radius * 0.95
		if not _orange_fits(here, solids):
			continue
		var tree := ORANGE_TREE_SCENE.instantiate() as OrangeTree
		tree.name = "OrangeTree%d" % count
		tree.position = _layout.ground_point(here.x, here.y)
		tree.rotation.y = rng.randf() * TAU
		container.add_child(tree)
		solids.append(here)
		count += 1
	return count


func _orange_fits(here: Vector2, solids: Array[Vector2]) -> bool:
	if not is_good_ground(here.x, here.y, true):
		return false
	for solid in solids:
		if here.distance_to(solid) < ORANGE_GAP:
			return false
	for boulder in _boulders:
		if here.distance_to(Vector2(boulder.x, boulder.y)) < boulder.z + ORANGE_GAP:
			return false
	return true


## Os montes de galho e grama alta. A grama entra em `grass`; os galhos são itens no chão, que só
## o host cria, então volta a lista de lugares deles. Gerador próprio e chamado por último: não
## muda o lugar de nada que já existia. `solid_containers` são as fontes já postas.
func scatter_supplies(grass: Node3D, solid_containers: Array) -> Array[Vector3]:
	var rng := RandomNumberGenerator.new()
	rng.seed = _layout.seed + 6
	var solids: Array[Vector2] = []
	for group: Node in solid_containers:
		for node: Node in group.get_children():
			var spot := (node as Node3D).position
			solids.append(Vector2(spot.x, spot.z))
	var branches: Array[Vector3] = []
	var limit := _layout.half_size - EDGE_MARGIN
	var cells := ceili(limit * 2.0 / SUPPLY_CELL)
	var size := limit * 2.0 / cells
	var tufts := 0
	for row in cells:
		for column in cells:
			var middle := Vector2(-limit + size * (column + 0.5), -limit + size * (row + 0.5))
			var center := _supply_center(rng, middle, size * 0.6, MAX_TRIES * 2, solids)
			if center.is_finite():
				tufts = _supply_pile(rng, center, grass, tufts, solids, branches)
	# Zona com pouco galho por perto (serra íngreme) ganha um monte dentro dela.
	for zone in _layout.zones:
		if zone.keep_clear or zone.scene_seeded \
				or _count_near(branches, zone.center, SUPPLY_ZONE_REACH) >= SUPPLY_BRANCHES:
			continue
		var center := _supply_center(rng, zone.center, zone.radius * 3.0, MAX_TRIES * 20, solids)
		if center.is_finite():
			tufts = _supply_pile(rng, center, grass, tufts, solids, branches)
	return branches


## Um monte em volta de `center`: os galhos entram em `branches` e os tufos em `grass`, a partir
## do número `tufts`. Devolve o número do próximo tufo.
func _supply_pile(rng: RandomNumberGenerator, center: Vector2, grass: Node3D, tufts: int,
		solids: Array[Vector2], branches: Array[Vector3]) -> int:
	var made := 0
	for attempt in MAX_TRIES * (SUPPLY_BRANCHES + SUPPLY_TUFTS):
		if made >= SUPPLY_BRANCHES + SUPPLY_TUFTS:
			break
		var here := center + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * SUPPLY_SPREAD
		if not _supply_fits(here, solids):
			continue
		solids.append(here)
		if made < SUPPLY_BRANCHES:
			branches.append(_layout.ground_point(here.x, here.y))
		else:
			var tuft := GRASS_SCENE.instantiate() as Node3D
			tuft.name = "GrassW%d" % tufts
			tuft.position = _layout.ground_point(here.x, here.y)
			tuft.rotation.y = rng.randf() * TAU
			grass.add_child(tuft)
			tufts += 1
		made += 1
	return tufts


## O meio de um monte num quadrado de lado `size` em volta de `middle`, ou vetor não finito
## (clareira, planície livre, sem chão bom).
func _supply_center(rng: RandomNumberGenerator, middle: Vector2, size: float, tries: int,
		solids: Array[Vector2]) -> Vector2:
	var clearing := _layout.get_zone(CLEARING_ZONE)
	for attempt in tries:
		var here := middle + Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5)) * size
		if clearing != null and here.distance_to(clearing.center) < clearing.radius * 0.6:
			continue
		# Chão bom também em volta, senão o monte sai pela metade.
		if [Vector2.ZERO, Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN].all(
				func(side: Vector2) -> bool: return _supply_fits(here + side * SUPPLY_SPREAD * 0.6, solids)):
			return here
	return Vector2(INF, INF)


func _count_near(points: Array[Vector3], here: Vector2, reach: float) -> int:
	return points.filter(func(point: Vector3) -> bool: return here.distance_to(Vector2(point.x, point.z)) <= reach).size()


func _supply_fits(here: Vector2, solids: Array[Vector2], max_slope: float = SUPPLY_MAX_SLOPE,
		avoid_clear: bool = true) -> bool:
	var limit := _layout.half_size - EDGE_MARGIN
	if absf(here.x) > limit or absf(here.y) > limit:
		return false
	if _layout.slope_at(here.x, here.y) > max_slope or not is_good_ground(here.x, here.y, true):
		return false
	for zone in _layout.zones:
		if avoid_clear and zone.keep_clear and here.distance_to(zone.center) <= zone.radius:
			return false
	for solid in solids:
		if here.distance_to(solid) < SUPPLY_GAP:
			return false
	for boulder in _boulders:
		if here.distance_to(Vector2(boulder.x, boulder.y)) < boulder.z + SUPPLY_GAP:
			return false
	return true


## Lugares das pedras soltas que faltam para todo canto ter ao menos STONE_NEEDED por perto
## (`existing` são as que o mapa já tem, na clareira). Gerador próprio e chamado por último: não
## muda o lugar de nada. `solid_containers` são as fontes e a grama já postas; `taken`, os galhos.
func scatter_stones(existing: Array[Vector3], taken: Array[Vector3], solid_containers: Array) -> Array[Vector3]:
	var rng := RandomNumberGenerator.new()
	rng.seed = _layout.seed + 7
	var solids: Array[Vector2] = []
	for group: Node in solid_containers:
		for node: Node in group.get_children():
			var spot := (node as Node3D).position
			solids.append(Vector2(spot.x, spot.z))
	for point: Vector3 in taken + existing:
		solids.append(Vector2(point.x, point.z))
	var all: Array[Vector3] = existing.duplicate()
	var made: Array[Vector3] = []
	var limit := _layout.half_size - EDGE_MARGIN
	var steps := ceili(limit * 2.0 / STONE_STEP)
	for row in steps + 1:
		for column in steps + 1:
			var here := Vector2(-limit, -limit) + Vector2(column, row) * (limit * 2.0 / steps)
			var missing := STONE_NEEDED - _count_near(all, here, STONE_REACH)
			for spread in STONE_SPREADS:
				for attempt in MAX_TRIES:
					if missing <= 0:
						break
					var spot := here + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * spread
					if not _supply_fits(spot, solids, STONE_MAX_SLOPE, false) or not _has_return_ground(spot, solids):
						continue
					solids.append(spot)
					var point := _layout.ground_point(spot.x, spot.y)
					all.append(point)
					made.append(point)
					missing -= 1
	return made


func _has_return_ground(spot: Vector2, solids: Array[Vector2]) -> bool:
	var open := 0
	for side in 8:
		open += 1 if _supply_fits(spot + Vector2.from_angle(side * TAU / 8.0) * STONE_RETURN_RING,
				solids, STONE_MAX_SLOPE, false) else 0
	return open >= STONE_RETURN_OPEN


## Os veios de minério, no pé das montanhas, um por montanha em rodízio. Gerador próprio e
## chamado por último: os veios desviam do que já existe e nada desvia deles, então árvores,
## rochas, arbustos, pedregulhos, flores e laranjeiras ficam onde os saves antigos os deixaram.
## `solid_containers` são as fontes já postas. Devolve quantos entraram.
func scatter_ores(container: Node3D, solid_containers: Array) -> int:
	var mountains := _layout.relief.mountains
	if mountains.is_empty():
		return 0
	var rng := RandomNumberGenerator.new()
	rng.seed = _layout.seed + 5
	var solids: Array[Vector2] = []
	for group: Node in solid_containers:
		for node: Node in group.get_children():
			var spot := (node as Node3D).position
			solids.append(Vector2(spot.x, spot.z))
	var placed: Array[Vector2] = []
	for attempt in ORE_VEINS * MAX_TRIES * 20:
		if placed.size() >= ORE_VEINS:
			break
		# Muitas tentativas seguidas numa montanha sem lugar não travam as outras.
		var mountain := mountains[(placed.size() + attempt / (MAX_TRIES * 4)) % mountains.size()]
		var reach := mountain.z * rng.randf_range(ORE_BAND.x, ORE_BAND.y)
		var here := Vector2(mountain.x, mountain.y) + Vector2.from_angle(rng.randf() * TAU) * reach
		if not _ore_fits(here, solids, placed):
			continue
		var vein := ORE_SCENE.instantiate() as ResourceNode
		vein.name = "OreVein%d" % placed.size()
		vein.position = _layout.ground_point(here.x, here.y)
		vein.rotation.y = rng.randf() * TAU
		container.add_child(vein)
		placed.append(here)
	return placed.size()


func _ore_fits(here: Vector2, solids: Array[Vector2], placed: Array[Vector2]) -> bool:
	var limit := _layout.half_size - EDGE_MARGIN
	if absf(here.x) > limit or absf(here.y) > limit or here.length() < _layout.relief.protected_radius:
		return false
	if _layout.slope_at(here.x, here.y) > ORE_MAX_SLOPE or not is_good_ground(here.x, here.y, true):
		return false
	for zone in _layout.zones:
		if (zone.keep_clear or zone.scene_seeded) and here.distance_to(zone.center) <= zone.radius:
			return false
	for other in placed:
		if here.distance_to(other) < ORE_GAP:
			return false
	for solid in solids:
		if here.distance_to(solid) < ORE_RESOURCE_GAP:
			return false
	for boulder in _boulders:
		if here.distance_to(Vector2(boulder.x, boulder.y)) < boulder.z + ORE_RESOURCE_GAP:
			return false
	return true


## Espalha as flores (coletável sem colisão). Usa gerador próprio, então não muda o lugar de
## nenhuma outra fonte. Chamar depois de `scatter_boulders`. `solid_containers` são os grupos de
## árvores e rochas (as da cena também), que a flor evita. Devolve quantas entraram.
func scatter_flowers(container: Node3D, config: GardenConfig, solid_containers: Array) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = _layout.seed + 3
	var solids: Array[Vector2] = []
	for group: Node in solid_containers:
		for node: Node in group.get_children():
			var spot := (node as Node3D).position
			solids.append(Vector2(spot.x, spot.z))
	var placed: Array[Vector2] = []
	var legacy_rng := _rng
	var legacy_taken := _taken.duplicate()
	_rng = rng
	_taken.clear()
	for kind: String in ["red", "yellow", "lilac"]:
		var spawns: Dictionary = config.flower_spawns.get(kind, {})
		for zone_id: String in spawns:
			var zone := _layout.get_zone(StringName(zone_id)) if zone_id != "rest" else null
			if zone == null and zone_id != "rest":
				push_warning("Zona de flores desconhecida: %s" % zone_id)
				continue
			var wanted := int(spawns[zone_id])
			for attempt in wanted * MAX_TRIES:
				if wanted <= 0:
					break
				var point := _flower_point(zone)
				if not point.is_finite() or not _flower_fits(Vector2(point.x, point.z), solids, placed):
					continue
				var flower := FLOWER_SCENE.instantiate() as Flower
				flower.name = "Flower%d" % placed.size()
				flower.kind = StringName(kind)
				flower.position = point
				flower.rotation.y = rng.randf() * TAU
				container.add_child(flower)
				placed.append(Vector2(point.x, point.z))
				wanted -= 1
	_rng = legacy_rng
	_taken = legacy_taken
	return placed.size()


func _flower_point(zone: ZoneData) -> Vector3:
	if zone != null and zone.id == CLEARING_ZONE:
		var point := zone.center + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(CLEARING_RING.x, CLEARING_RING.y)
		return _layout.ground_point(point.x, point.y)
	return _find_point(zone, FLOWER_SPACING)


func _flower_fits(here: Vector2, solids: Array[Vector2], placed: Array[Vector2]) -> bool:
	if _layout.slope_at(here.x, here.y) > FLOWER_MAX_SLOPE:
		return false
	for spot in FLOWER_AVOID:
		if here.distance_to(Vector2(spot.x, spot.y)) < spot.z:
			return false
	for other in placed:
		if here.distance_to(other) < FLOWER_SPACING:
			return false
	for solid in solids:
		if here.distance_to(solid) < FLOWER_RESOURCE_GAP:
			return false
	for boulder in _boulders:
		if here.distance_to(Vector2(boulder.x, boulder.y)) < boulder.z + 1.0:
			return false
	return true
