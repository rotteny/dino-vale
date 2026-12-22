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

var _layout: MapLayout
var _rng := RandomNumberGenerator.new()
var _taken: Array[Vector2] = []
var _counter: int = 0


func _init(layout: MapLayout) -> void:
	_layout = layout
	_rng.seed = layout.seed


## Cria os nós nos três grupos. Devolve quantos de cada: {"trees", "rocks", "bushes"}.
func scatter_into(trees: Node3D, rocks: Node3D, bushes: Node3D) -> Dictionary:
	_taken.clear()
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
