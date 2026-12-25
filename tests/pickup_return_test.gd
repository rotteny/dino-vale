extends SceneTree
## Volta da madeira, pedra e erva do mapa (bloco 174): espera de 20 a 40 min de jogo, lugar novo
## no anel de 8 a 25 m em volta da origem, longe de piso e jogador, total nunca passa, save/load e save antigo.
## godot --headless --fixed-fps 60 --path <worktree> -s tests/pickup_return_test.gd
## (use APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados.)

const ErrorCounter = preload("res://tests/error_counter.gd")

const FLOOR_SCENE: String = "res://scenes/mundo/thatch_floor.tscn"
## Onde o jogador espera, fora do alcance dos itens.
const FAR := Vector2(130.0, 130.0)

var _checks: int = 0
var _fails: int = 0
var _errors := ErrorCounter.new()
var _world: Node3D
var _returns: PickupReturns
var _player: Player
var _bag: Dictionary


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
	print("ok: " if ok else "FALHA: ", what)


func _initialize() -> void:
	OS.add_logger(_errors)
	_run()


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _open_world(fresh: bool) -> void:
	change_scene_to_file("res://scenes/ui/main_menu.tscn")
	for i in 20:
		await process_frame
	current_scene.get_node("%TestWorldCheck").button_pressed = fresh
	current_scene.get_node("%AloneButton").pressed.emit()
	await _frames(30)
	_world = current_scene as Node3D
	_returns = _world.get("pickup_returns") as PickupReturns
	_returns.rng.seed = 174
	for node: Node in _world.get_node("Dinos").get_children():
		node.free()
	_player = get_first_node_in_group(&"players") as Player
	_bag = _player.inventory.get_save_data()
	_move_player(FAR)
	await _frames(3)


func _close_world() -> void:
	root.get_node("Network").leave()
	for i in 20:
		await process_frame


func _move_player(at: Vector2) -> void:
	_player.global_position = _returns.layout.ground_point(at.x, at.y) + Vector3.UP * 0.2
	_player.velocity = Vector3.ZERO


func _world_pickups() -> Array[Pickup]:
	var found: Array[Pickup] = []
	for node: Node in _world.get_node("Pickups").get_children():
		var pickup := node as Pickup
		if pickup != null and not pickup.is_queued_for_deletion() and not pickup.slot.is_empty():
			found.append(pickup)
	return found


## Unidades no chão por item, contando tudo (com e sem vaga) de madeira, pedra e erva.
func _totals() -> Dictionary:
	var totals := {}
	for node: Node in _world.get_node("Pickups").get_children():
		var pickup := node as Pickup
		if pickup != null and not pickup.is_queued_for_deletion():
			totals[pickup.item.id] = int(totals.get(pickup.item.id, 0)) + pickup.amount
	return totals


func _collect(pickup: Pickup) -> void:
	_player.inventory.load_save_data(_bag)
	pickup.interact(_player)


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Conferência por fora das regras: chão natural e plano logo abaixo do ponto.
func _is_good_ground(at: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 30.0, at + Vector3.DOWN * 2.0,
			GroundProbe.SOLID_MASK | 8 | 64)
	var hit := _world.get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and (hit.collider.collision_layer & GroundProbe.NOT_NATURAL_MASK) == 0 \
			and hit.normal.y >= GroundProbe.MIN_NORMAL_Y and absf(hit.position.y - at.y) < 0.2


func _is_over_floor(at: Vector3) -> bool:
	for node: Node in _world.get_node("Structures").get_children():
		var piece := node as Structure
		var reach := StructureRules.CELL / 2.0 + PickupReturns.FOUNDATION_MARGIN
		if piece != null and piece.is_foundation() and absf(piece.global_position.x - at.x) <= reach \
				and absf(piece.global_position.z - at.z) <= reach:
			return true
	return false


func _run() -> void:
	await process_frame
	await _open_world(true)
	var original := _totals()
	# As 44 do mapa e os galhos espalhados fora da clareira (bloco 242).
	var total := _returns.get_slots().size()
	var supplies := _returns.get_slots().keys().filter(func(slot: StringName) -> bool: return String(slot).begins_with("BranchW")).size()
	var stones := _returns.get_slots().keys().filter(func(slot: StringName) -> bool: return String(slot).begins_with("StoneW")).size()
	_check(total - supplies - stones == 44 and supplies > 0 and stones > 0,
			"44 vagas do mapa, %d galhos e %d pedras espalhados" % [supplies, stones])
	_check(_world_pickups().size() == total and _returns.get_pending().is_empty(), "todas no chão no início")
	_check(original == {&"wood": 36 + supplies * 4, &"stone": 18 + stones, &"herb": 16}, "totais originais %s" % original)

	print("-- coletar agenda")
	var old := {}
	for pickup in _world_pickups():
		old[pickup.slot] = pickup.global_position
		_collect(pickup)
	await _frames(2)
	_check(_returns.get_pending().size() == total and _world_pickups().is_empty(), "todas pendentes (%d)" % _returns.get_pending().size())
	var waits: Array[float] = []
	for slot: StringName in _returns.get_pending():
		waits.append(float(_returns.get_pending()[slot]["left"]))
	if not waits.is_empty():
		print("  esperas: %.0f a %.0f s" % [waits.min(), waits.max()])
		_check(waits.min() >= 1199.0 and waits.max() <= 2400.0 and waits.max() - waits.min() > 600.0, "esperas entre 20 e 40 min, variadas")

	print("-- save e load no meio da espera")
	_returns.tick(600.0)
	var before: Dictionary = {}
	for slot: StringName in _returns.get_pending():
		before[slot] = float(_returns.get_pending()[slot]["left"])
	_close_world()
	await _frames(1)
	for i in 20:
		await process_frame
	await _open_world(false)
	_check(_returns.get_pending().size() == total and _world_pickups().is_empty(), "pendências sobrevivem ao load (%d)" % _returns.get_pending().size())
	var kept := true
	for slot: StringName in before:
		kept = kept and _returns.get_pending().has(slot) and absf(float(_returns.get_pending()[slot]["left"]) - before[slot]) < 3.0
	_check(kept, "tempo restante igual depois do load")

	print("-- volta")
	var elapsed := 600.0
	# Os 3 s de folga são os quadros que o jogo andou sozinho.
	while elapsed < 1195.0:
		_returns.tick(1.0)
		elapsed += 1.0
	_check(_world_pickups().is_empty(), "nada volta antes de 20 min")
	var back := {}
	while elapsed < 2402.0:
		_returns.tick(1.0)
		elapsed += 1.0
		for pickup in _world_pickups():
			if not back.has(pickup.slot):
				back[pickup.slot] = elapsed
	for k: StringName in _returns.get_pending():
		print("  dbg ", k, _returns.get_pending()[k]["position"])
	_check(back.size() == total, "tudo de volta em até 40 min (%d)" % back.size())
	var low := INF
	var high := 0.0
	var ground := true
	var away := true
	for pickup in _world_pickups():
		var distance := _flat(pickup.global_position, old[pickup.slot])
		low = minf(low, distance)
		high = maxf(high, distance)
		ground = ground and _is_good_ground(pickup.global_position)
		away = away and _flat(pickup.global_position, _player.global_position) >= 20.0
	print("  distância à origem: %.1f a %.1f m" % [low, high])
	_check(low >= 7.99 and high <= 25.01, "lugar novo entre 8 e 25 m da origem")
	_check(ground, "chão plano e livre")
	_check(away, "20 m ou mais do jogador")
	_check(_totals() == original, "totais iguais aos originais %s" % _totals())
	_returns.tick(10000.0)
	_check(_totals() == original and _world_pickups().size() == total, "mais tempo não cria itens")

	print("-- várias voltas seguidas")
	var origin_low := INF
	var origin_high := 0.0
	var step_low := INF
	var all_back := true
	for cycle in 8:
		var last := {}
		for pickup in _world_pickups():
			last[pickup.slot] = pickup.global_position
			_collect(pickup)
		await _frames(2)
		_returns.tick(PickupReturns.MAX_WAIT_SECONDS)
		for retry in 5:
			_returns.tick(PickupReturns.RETRY_SECONDS)
		all_back = all_back and _world_pickups().size() == total
		for pickup in _world_pickups():
			var home: Vector3 = _returns.get_slots()[pickup.slot]["position"]
			origin_low = minf(origin_low, _flat(pickup.global_position, home))
			origin_high = maxf(origin_high, _flat(pickup.global_position, home))
			step_low = minf(step_low, _flat(pickup.global_position, last[pickup.slot]))
	print("  8 voltas: origem %.1f a %.1f m, menor passo %.1f m" % [origin_low, origin_high, step_low])
	_check(all_back and _totals() == original, "8 voltas sem perder nem sobrar item")
	_check(origin_low >= 7.99 and origin_high <= 25.01, "depois de várias voltas continua entre 8 e 25 m da origem")
	_check(step_low >= PickupReturns.MIN_STEP - 0.01, "nunca a menos de 3 m do último lugar")

	print("-- jogador perto")
	_move_player(Vector2.ZERO)
	await _frames(3)
	var near_ok := true
	var near_found := 0
	for i in 300:
		var spot := _returns.pick_spot(Vector3.ZERO, Vector3.ZERO)
		if spot.is_finite():
			near_found += 1
			near_ok = near_ok and _flat(spot, _player.global_position) >= 20.0
	_check(near_ok and near_found > 0, "com jogador no meio do anel, só a 20 m ou mais (%d lugares)" % near_found)
	_move_player(FAR)
	await _frames(3)

	print("-- fundação")
	var center := Vector3(0.0, 0.0, 0.0)
	for x in range(0, 14):
		for z in range(-13, 14):
			var at := _returns.layout.ground_point(x * StructureRules.CELL, z * StructureRules.CELL)
			(_world.get_node("StructureSpawner") as MultiplayerSpawner).spawn({"scene": FLOOR_SCENE, "position": at, "yaw": 0.0})
	await _frames(5)
	var floors_ok := true
	var found := 0
	for i in 400:
		var spot := _returns.pick_spot(center, center)
		if spot.is_finite():
			found += 1
			floors_ok = floors_ok and not _is_over_floor(spot) and _flat(spot, center) >= 7.99 and _flat(spot, center) <= 25.01
	_check(found > 100 and floors_ok, "nunca sobre nem perto de piso (%d lugares)" % found)
	var probe := _returns.layout.ground_point(2.0 * StructureRules.CELL, 6.0 * StructureRules.CELL)
	_check(not _returns.check_spot(probe.x, probe.z).is_finite(), "ponto em cima do piso é recusado")

	print("-- sem lugar, tenta depois")
	var crowd := Node3D.new()
	_world.add_child(crowd)
	if _world_pickups().is_empty():
		_check(false, "sem itens no chão: interrompido")
		print("FINAL checks=%d fails=%d" % [_checks, _fails])
		quit(1)
		return
	var victim := _world_pickups()[0]
	var slot := victim.slot
	var home: Vector3 = _returns.get_slots()[slot]["position"]
	for i in 8:
		var fake := Node3D.new()
		crowd.add_child(fake)
		fake.global_position = home + Vector3(16.0, 0.0, 0.0).rotated(Vector3.UP, i * TAU / 8.0)
	_collect(victim)
	await _frames(2)
	var real_players := _returns.players
	_returns.players = crowd
	_returns.tick(PickupReturns.MAX_WAIT_SECONDS)
	_check(_returns.get_pending().has(slot) and is_equal_approx(float(_returns.get_pending()[slot]["left"]), PickupReturns.RETRY_SECONDS),
			"sem lugar válido a vaga espera e não se perde")
	_returns.players = real_players
	_returns.tick(PickupReturns.RETRY_SECONDS)
	_check(_returns.is_taken(slot), "volta na tentativa seguinte")

	print("-- item largado")
	var drop: Pickup = _world.call("spawn_pickup", Catalog.get_item(&"wood"), 3,
			Transform3D(Basis.IDENTITY, _returns.layout.ground_point(60.0, 60.0)))
	_collect(drop)
	await _frames(2)
	_check(_returns.get_pending().is_empty(), "item largado não agenda volta")

	print("-- save antigo")
	var gone: Array[StringName] = []
	_close_world()
	await _open_world(true)
	for pickup in _world_pickups().slice(0, 5):
		gone.append(pickup.slot)
		_collect(pickup)
	await _frames(2)
	_close_world()
	var path := OS.get_environment("DINO_VALE_SAVE")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	data.erase("pickup_returns")
	for entry: Dictionary in data["pickups"]:
		entry.erase("slot")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	await _open_world(false)
	var pending := _returns.get_pending()
	_check(pending.size() == 5 and gone.all(func(name: StringName) -> bool: return pending.has(name)),
			"save antigo: os 5 coletados ficam pendentes (%d)" % pending.size())
	_check(_world_pickups().size() == total - 5, "save antigo: os outros reconhecidos, sem duplicar (%d)" % _world_pickups().size())
	_check(pending.values().all(func(e: Dictionary) -> bool: return e["left"] > 1190.0 and e["left"] <= 2400.0), "com sorteio novo")
	_returns.tick(2400.0)
	_check(_totals() == original, "save antigo: totais voltam ao original, sem passar %s" % _totals())

	print("-- save de antes dos galhos espalhados")
	_close_world()
	data = JSON.parse_string(FileAccess.get_file_as_string(path))
	data["pickups"] = (data["pickups"] as Array).filter(func(entry: Dictionary) -> bool:
		var name := String(entry.get("slot", ""))
		return not name.begins_with("BranchW") and not name.begins_with("StoneW"))
	data["pickup_returns"] = (data["pickup_returns"] as Array).filter(func(entry: Dictionary) -> bool:
		return not String(entry["slot"]).begins_with("BranchW") and not String(entry["slot"]).begins_with("StoneW"))
	file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	await _open_world(false)
	_check(_totals() == original, "galhos e pedras novos já no chão no save antigo %s" % _totals())

	_close_world()
	_check(_errors.count == 0, "sem erros de script (%d)" % _errors.count)
	print("FINAL checks=%d fails=%d" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)
