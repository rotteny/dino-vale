extends SceneTree
## Spawn dos selvagens: três mundos novos, sementes fixas, perigo por zona e save antigo.
## Roda sem janela, com o save isolado:
##   DINO_VALE_SAVE=<temp>/s.json godot --headless --path . -s tests/spawn_check.gd

const WORLDS: int = 3

var _fails: int = 0


func _initialize() -> void:
	_run()


func _check(ok: bool, text: String) -> void:
	if not ok:
		_fails += 1
	print("ok   " if ok else "FAIL ", text)


func _run() -> void:
	await process_frame
	var save_path := OS.get_environment("DINO_VALE_SAVE")
	if save_path.is_empty():
		_check(false, "defina DINO_VALE_SAVE: o teste apaga o save")
		quit(1)
		return
	_check_map()
	var quadrants: Dictionary = {}
	for index in WORLDS:
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(save_path)
		var world := await _open_world()
		print("--- mundo %d ---" % (index + 1))
		_check_world(world, quadrants)
		if index == WORLDS - 1:
			await _check_after_three_seconds()
			_check_seeded(world)
			_check_refusal(world)
			await _check_old_save(world)
		await _close_world()
	for key: String in quadrants:
		print("quadrantes ocupados em %d mundos, %s: %d" % [WORLDS, key, quadrants[key].size()])
	_check(quadrants["z0_clareira"].size() >= 3 and quadrants["z5_floresta"].size() >= 2, "bandos pela zona toda")
	print("FINAL fails=", _fails)
	quit(1 if _fails > 0 else 0)


func _open_world() -> Node:
	change_scene_to_file("res://scenes/ui/main_menu.tscn")
	for i in 20:
		await process_frame
	current_scene.get_node("%TestWorldCheck").button_pressed = false
	current_scene.get_node("%AloneButton").pressed.emit()
	while get_nodes_in_group("players").is_empty():
		await process_frame
	await physics_frame
	return current_scene


func _close_world() -> void:
	root.get_node("Network").leave()
	for i in 20:
		await process_frame


func _wild() -> Array:
	return get_nodes_in_group("beings").filter(func(node: Node) -> bool:
		return node is Dino and not node.is_queued_for_deletion() and not node.taming.is_tamed() \
				and not node.health.is_dead())


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _check_map() -> void:
	var layout := MapLayout.load_default()
	for zone in layout.zones:
		for entry in zone.spawns:
			var species := Catalog.get_species(entry.species_id)
			_check(WildPopulation.is_allowed(zone, species), "%s (perigo %d) cabe em %s (máx %d), níveis %d-%d" % [
					species.id, species.danger, zone.id, zone.max_danger, entry.level_min, entry.level_max])
			if zone.id == &"z0_clareira":
				_check(entry.level_max <= 8, "teto de nível da clareira: %s" % species.id)


func _check_world(world: Node, quadrants: Dictionary) -> void:
	var population: WildPopulation = world.population
	var start: Vector3 = world.get_node("SpawnPoint").position
	var player: Node3D = get_first_node_in_group("players")
	var nearest_any := INF
	var nearest_predator := INF
	var nearest_player := INF
	var z0_level := 0
	var levels_ok := true
	for dino: Dino in _wild():
		var distance := _flat(dino.global_position, start)
		nearest_any = minf(nearest_any, distance)
		nearest_player = minf(nearest_player, _flat(dino.global_position, player.global_position))
		if dino.species.diet == &"carnivore":
			nearest_predator = minf(nearest_predator, distance)
		var zone := population.layout.get_zone(dino.herd.zone_id)
		var entry := zone.get_spawn(dino.species.id)
		var level := dino.genes.get_level()
		levels_ok = levels_ok and level >= entry.level_min and level <= entry.level_max
		if zone.id == &"z0_clareira":
			z0_level = maxi(z0_level, level)
	print("selvagens: %d" % _wild().size())
	_check(nearest_any >= 40.0, "mais perto do ponto de início: %.1f m (>= 40)" % nearest_any)
	_check(nearest_player >= 40.0, "mais perto do jogador: %.1f m (>= 40)" % nearest_player)
	_check(nearest_predator >= 50.0, "carnívoro ou Comp mais perto: %.1f m (>= 50)" % nearest_predator)
	_check(levels_ok and z0_level <= 8, "níveis na faixa; maior na clareira: %d" % z0_level)
	_check(world.pending_respawns.is_empty(), "nenhum bando adiado: %d" % world.pending_respawns.size())
	for zone in population.layout.zones:
		var anchors: Array = []
		for entry in zone.spawns:
			var target := population.get_herd_target(zone, entry)
			var found := population.count_herds(zone, entry.species_id)
			_check(found == target, "%s %s: %d bandos (mapa %d)" % [zone.id, entry.species_id, found, target])
		for herd: Herd in population.herds.values():
			if herd.zone_id == zone.id and not herd.is_empty():
				var spot := herd.get_members()[0].global_position
				anchors.append([herd.species_id, spot])
				var key := String(zone.id)
				if not quadrants.has(key):
					quadrants[key] = {}
				quadrants[key][Vector2i(int(spot.x > zone.center.x), int(spot.z > zone.center.y))] = true
		var same := INF
		var other := INF
		for i in anchors.size():
			for j in range(i + 1, anchors.size()):
				var gap := _flat(anchors[i][1], anchors[j][1])
				if anchors[i][0] == anchors[j][0]:
					same = minf(same, gap)
				else:
					other = minf(other, gap)
		var spacing := population.get_herd_spacing(zone)
		if same < INF:
			_check(same >= spacing * 0.5, "%s mesma espécie: %.1f m (pedido %.1f)" % [zone.id, same, spacing])
		if other < INF:
			_check(other >= spacing * 0.25, "%s outras espécies: %.1f m (pedido %.1f)" % [zone.id, other, spacing * 0.5])


func _check_after_three_seconds() -> void:
	for i in 180:
		await physics_frame
	var player: Node3D = get_first_node_in_group("players")
	var nearest := INF
	var attacking := 0
	for dino: Dino in _wild():
		nearest = minf(nearest, _flat(dino.global_position, player.global_position))
		attacking += int(dino.get_state() in [Dino.State.ATTACK, Dino.State.CHASE]
				and _flat(dino.global_position, player.global_position) < 20.0)
	_check(nearest >= 25.0 and attacking == 0, "3 s depois: mais perto %.1f m, atacando o jogador %d" % [nearest, attacking])


## Semeia de novo o mesmo mundo com semente fixa: igual com a mesma, diferente com outra.
func _reseed(world: Node, seed_value: int) -> Array:
	var population: WildPopulation = world.population
	for dino: Node in get_nodes_in_group("beings"):
		if dino is Dino:
			dino.free()
	world.pending_respawns.clear()
	population.herds.clear()
	population.herd_targets.clear()
	population.rng.seed = seed_value
	population.seed_zones(self, world.pending_respawns)
	return _wild().map(func(dino: Dino) -> Vector3: return dino.global_position.snappedf(0.1))


func _check_seeded(world: Node) -> void:
	var first := _reseed(world, 11)
	var again := _reseed(world, 11)
	var other := _reseed(world, 12)
	_check(first == again, "mesma semente, mesmos lugares (%d)" % first.size())
	_check(first != other, "outra semente, outros lugares")


func _check_refusal(world: Node) -> void:
	var population: WildPopulation = world.population
	var zone := population.layout.get_zone(&"z0_clareira")
	var entry := ZoneSpawn.new()
	entry.species_id = &"tyrannosaurus"
	_check(population.spawn_herd(self, zone, entry) == null, "Rex recusado na clareira")


## Save antigo: Nychus selvagem na clareira continua lá, sem duplicar o resto.
func _check_old_save(world: Node) -> void:
	var population: WildPopulation = world.population
	var spot: Vector3 = population.layout.ground_point(30.0, -45.0) + Vector3.UP * 0.2
	var nychus := world.call("spawn_dino_by_id", &"deinonychus", 5, Transform3D(Basis(), spot)) as Dino
	var herd := population.create_loose_herd(&"deinonychus")
	herd.zone_id = &"z0_clareira"
	nychus.join_herd(herd)
	var before := _wild().size()
	await _close_world()
	await _open_world()
	_check(_wild().size() == before, "reabrir não duplica: %d antes, %d depois" % [before, _wild().size()])
	var kept := _wild().filter(func(dino: Dino) -> bool:
		return dino.species.id == &"deinonychus" and _flat(dino.global_position, spot) < 10.0)
	_check(kept.size() == 1, "Nychus antigo da clareira continua no lugar")
	var reopened: WildPopulation = current_scene.get("population")
	var zone := reopened.zone_for_vacancy(&"deinonychus", Vector3.ZERO)
	_check(zone.id != &"z0_clareira", "vaga dele reabre fora da clareira: %s" % zone.id)
