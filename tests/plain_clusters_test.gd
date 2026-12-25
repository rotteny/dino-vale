extends SceneTree
## Montes de recursos (bloco 252): nas áreas abertas quase tudo tem vizinho perto, há chão livre
## entre os montes, as garantias de 60 m continuam, o centro fica livre, o mundo salvo antes dos
## montes não muda de lugar e o renascido cai perto de um monte.
## godot --headless --fixed-fps 60 --path <worktree> -s tests/plain_clusters_test.gd
## (use APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados.)

const ErrorCounter = preload("res://tests/error_counter.gd")

const NEIGHBOR: float = 8.0
const NEAR_RADIUS: float = 60.0
const CONTAINERS: Array[String] = ["Trees", "Rocks", "Grass"]

var _checks: int = 0
var _fails: int = 0
var _errors := ErrorCounter.new()
var _world: Node3D
var _layout: MapLayout


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
	print("ok: " if ok else "FALHA: ", what)


func _initialize() -> void:
	OS.add_logger(_errors)
	create_timer(600.0).timeout.connect(quit.bind(1))
	_run()


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _open_world(fresh: bool) -> void:
	change_scene_to_file("res://scenes/ui/main_menu.tscn")
	for i in 20:
		await process_frame
	current_scene.get_node("%TestWorldCheck").button_pressed = false
	if fresh:
		SaveGame.start_new()
	current_scene.get_node("%AloneButton").pressed.emit()
	await _frames(30)
	_world = current_scene as Node3D


func _close_world() -> void:
	root.get_node("Network").leave()
	for i in 20:
		await process_frame


## Fontes e itens de madeira e pedra no chão, por nome.
func _places() -> Dictionary:
	var places := {}
	for container in CONTAINERS:
		for node: Node3D in _world.get_node(container).get_children():
			places[container + "/" + node.name] = Vector2(node.position.x, node.position.z)
	for pickup: Pickup in _world.get_node("Pickups").get_children():
		if pickup.item.id == &"wood" or pickup.item.id == &"stone":
			places["Pickups/" + String(pickup.slot)] = Vector2(pickup.position.x, pickup.position.z)
	return places


func _is_open(here: Vector2) -> bool:
	return _layout.zones.all(func(zone: ZoneData) -> bool:
		return zone.clumped or here.distance_to(zone.center) > zone.radius)


## [fração com vizinho a menos de NEIGHBOR, fração do chão aberto a mais de 10 m de tudo].
func _measure(places: Dictionary) -> Vector2:
	var points: Array = places.values()
	var open := points.filter(_is_open)
	var together := 0
	for here: Vector2 in open:
		var near := points.filter(func(other: Vector2) -> bool: return here.distance_to(other) < NEIGHBOR)
		together += 1 if near.size() > 1 else 0
	var limit := _layout.half_size - WorldScatter.EDGE_MARGIN
	var samples := 0
	var empty := 0
	for x in range(-int(limit), int(limit), 6):
		for z in range(-int(limit), int(limit), 6):
			var here := Vector2(x, z)
			if not _is_open(here):
				continue
			samples += 1
			empty += 1 if points.all(func(other: Vector2) -> bool: return here.distance_to(other) > 10.0) else 0
	return Vector2(float(together) / open.size(), float(empty) / samples)


func _count_near(places: Dictionary, prefix: String, here: Vector2) -> int:
	var found := 0
	for key: String in places:
		if key.begins_with(prefix) and here.distance_to(places[key]) <= NEAR_RADIUS:
			found += 1
	return found


func _run() -> void:
	await process_frame
	_layout = MapLayout.load_default()
	await _open_world(true)
	var clumped := _places()
	var measured := _measure(clumped)

	print("-- montes")
	print("  %d itens; %.0f%% com vizinho a %.0f m; %.0f%% do chão aberto a mais de 10 m de tudo" % [
			clumped.size(), measured.x * 100.0, NEIGHBOR, measured.y * 100.0])
	_check(measured.x >= 0.9, "a maioria tem vizinho a menos de 8 m")
	_check(measured.y >= 0.4, "há espaço aberto entre os montes")
	var clumps: ResourceClumps = _world.get("_clumps")
	var centers := clumps.get_centers()
	var closest := INF
	var smallest := 999
	var largest := 0
	for index in centers.size():
		for other in range(index + 1, centers.size()):
			closest = minf(closest, centers[index].distance_to(centers[other]))
		var size := clumped.values().filter(func(spot: Vector2) -> bool:
			return centers[index].distance_to(spot) <= ResourceClumps.RADIUS + 0.1).size()
		smallest = mini(smallest, size)
		largest = maxi(largest, size)
	print("  %d montes, centros a %.0f m ou mais, de %d a %d itens" % [centers.size(), closest, smallest, largest])
	_check(closest >= ResourceClumps.MIN_GAP, "montes separados por dezenas de metros")
	_check(smallest >= 3, "todo monte tem 3 itens ou mais")
	var plain := _layout.get_zone(&"z2_planicie")
	var mixed := {}
	for key: String in clumped:
		if plain.center.distance_to(clumped[key]) <= plain.radius:
			mixed[key.get_slice("/", 0)] = int(mixed.get(key.get_slice("/", 0), 0)) + 1
	_check(mixed.size() >= 3, "a Planície tem montes misturados %s" % mixed)

	print("-- garantias de %.0f m" % NEAR_RADIUS)
	var limit := _layout.half_size - WorldScatter.EDGE_MARGIN
	# Pedra em todo ponto andável; madeira e grama onde se começa ou renasce (lugar aleatório
	# a até `random_respawn_radius` do início).
	var respawn_reach: float = _world.get("random_respawn_radius")
	var poor: Array[Vector2] = []
	for x in range(-int(limit), int(limit), 8):
		for z in range(-int(limit), int(limit), 8):
			var here := Vector2(x, z)
			if _layout.slope_at(x, z) > 20.0 or _layout.height_at(x, z) > 8.0:
				continue
			if _count_near(clumped, "Pickups/Stone", here) < 2 or (here.length() <= respawn_reach \
					and (_count_near(clumped, "Pickups/Branch", here) < 1 or _count_near(clumped, "Grass/", here) < 1)):
				poor.append(here)
	_check(poor.is_empty(), "2 pedras de todo ponto andável; madeira e grama onde se renasce (faltam %d: %s)" % [
			poor.size(), poor.slice(0, 4)])
	var spawn := (_world.get_node("SpawnPoint") as Node3D).position
	var start := Vector2(spawn.x, spawn.z)
	var closest_item := INF
	for spot: Vector2 in clumped.values():
		closest_item = minf(closest_item, start.distance_to(spot))
	_check(closest_item >= 8.0, "o meio do início fica livre para construir (%.1f m)" % closest_item)
	_check(_count_near(clumped, "Trees/", start) > 0 and _count_near(clumped, "Rocks/", start) > 0,
			"árvore e rocha perto do início")

	print("-- renascer perto de um monte")
	var returns: PickupReturns = _world.get("pickup_returns")
	returns.rng.seed = 252
	var by_clump := 0
	var found := 0
	for slot: StringName in returns.get_slots().keys().slice(0, 60):
		var home: Vector3 = returns.get_slots()[slot]["position"]
		var spot := returns.pick_spot(home, home)
		if not spot.is_finite():
			continue
		found += 1
		by_clump += 1 if returns.call("_is_by_clump", spot) else 0
	_check(found > 40 and by_clump >= found * 0.8, "%d de %d lugares novos perto de um monte" % [by_clump, found])

	print("-- mundo salvo antes dos montes")
	_close_world()
	var path := OS.get_environment("DINO_VALE_SAVE")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	_check(int(data.get("scatter", 0)) == ResourceClumps.CLUMPED, "o save anota a disposição")
	await _open_world(false)
	_check(_places() == clumped, "carregar o mundo novo repete os montes")
	_close_world()
	data.erase("scatter")
	data["pickups"] = []
	data.erase("pickup_returns")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	await _open_world(false)
	var tree := _world.get_node("Trees/Tree1") as Node3D
	_check(tree.position.is_equal_approx(Vector3(-6.0, 0.0, -14.0)) and _world.get("_clumps") == null,
			"save antigo: a árvore da cena fica onde sempre esteve")

	print("-- quem entra num mundo antigo desfaz os montes")
	_close_world()
	await _open_world(true)
	var scale_before := (_world.get_node("Trees/Tree1/Visual") as Node3D).scale
	_check(not _world.get_node("Trees/Tree1").position.is_equal_approx(Vector3(-6.0, 0.0, -14.0)), "mundo novo move a árvore")
	_world.call("_set_scatter_version", ResourceClumps.EVEN)
	_check(_world.get_node("Trees/Tree1").position.is_equal_approx(Vector3(-6.0, 0.0, -14.0))
			and (_world.get_node("Trees/Tree1/Visual") as Node3D).scale.is_equal_approx(scale_before),
			"volta ao lugar antigo com o mesmo tamanho")

	_close_world()
	_check(_errors.count == 0, "sem erros de script (%d)" % _errors.count)
	print("FINAL plain_clusters checks=%d fails=%d" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)
