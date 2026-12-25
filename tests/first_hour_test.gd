extends SceneTree
## Primeira hora (bloco 242, playtest de QA): aviso de sede, árvore sem machado, galho e grama
## fora da clareira e o aviso dos Deinonychus antes do bote.
## godot --headless --fixed-fps 60 --path <worktree> -s tests/first_hour_test.gd
## (use APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados.)

const ErrorCounter = preload("res://tests/error_counter.gd")

## Bosque de laranjeiras onde o QA ficou preso.
const GROVE := Vector2(155.0, 130.0)
const NEAR_RADIUS: float = 60.0
const STONES_NEEDED: int = 2
## Acima desta altura é alto de montanha.
const WALKING_HEIGHT: float = 20.0
## A serra é quase toda encosta: o chão plano mais perto dela fica mais longe.
const SERRA_RADIUS: float = 90.0
## Bancada (8) + machado (3); piso (8) + bancada (6).
const WOOD_NEEDED: int = 11
const THATCH_NEEDED: int = 14
## Chão plano da clareira para a briga.
const ARENA := Vector3(30.0, 0.0, 30.0)

var _checks: int = 0
var _fails: int = 0
var _errors := ErrorCounter.new()
var _world: Node3D
var _player: Player


func _initialize() -> void:
	OS.add_logger(_errors)
	create_timer(600.0).timeout.connect(quit.bind(1))
	_run()


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
	print("ok: " if ok else "FALHA: ", what)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _run() -> void:
	await process_frame
	change_scene_to_file("res://scenes/ui/main_menu.tscn")
	for i in 20:
		await process_frame
	current_scene.get_node("%TestWorldCheck").button_pressed = false
	current_scene.get_node("%AloneButton").pressed.emit()
	await _frames(60)
	_world = current_scene as Node3D
	_player = Player.get_local(self)
	_test_supplies()
	_test_stones()
	_test_thirst()
	for node: Node in _world.get_node("Dinos").get_children():
		node.free()
	await _test_wrong_tool()
	await _test_raptors()
	root.get_node("Network").leave()
	for i in 20:
		await process_frame
	_check(_errors.count == 0, "sem erros de script (%d)" % _errors.count)
	print("FINAL first_hour checks=%d fails=%d" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)


## [madeira em galho, palha em tufo] a menos de NEAR_RADIUS de um ponto.
func _supplies_near(here: Vector2, radius: float = NEAR_RADIUS) -> Vector2i:
	var wood := 0
	var thatch := 0
	for pickup: Pickup in _world.get_node("Pickups").get_children():
		if pickup.item.id == &"wood" and here.distance_to(Vector2(pickup.position.x, pickup.position.z)) <= radius:
			wood += pickup.amount
	for tuft: ResourceNode in _world.get_node("Grass").get_children():
		if here.distance_to(Vector2(tuft.position.x, tuft.position.z)) <= radius:
			thatch += tuft.max_reserve
	return Vector2i(wood, thatch)


func _test_supplies() -> void:
	print("-- madeira e grama pelo mapa")
	var grove := _supplies_near(GROVE)
	_check(grove.x >= WOOD_NEEDED and grove.y >= THATCH_NEEDED,
			"bosque (155,130): %d madeiras e %d palhas a %.0f m" % [grove.x, grove.y, NEAR_RADIUS])
	var layout := MapLayout.load_default()
	for zone in layout.zones:
		if zone.keep_clear:
			continue
		var found := _supplies_near(zone.center, SERRA_RADIUS if zone.id == &"z6_serra" else NEAR_RADIUS)
		_check(found.x >= WOOD_NEEDED and found.y >= THATCH_NEEDED,
				"zona %s: %d madeiras, %d palhas" % [zone.id, found.x, found.y])
	var clearing := _supplies_near(Vector2.ZERO)
	_check(clearing.x >= WOOD_NEEDED and clearing.y >= THATCH_NEEDED, "clareira: %d madeiras, %d palhas" % [clearing.x, clearing.y])
	print("  total: %d itens no chão, %d tufos" % [
			_world.get_node("Pickups").get_child_count(), _world.get_node("Grass").get_child_count()])


## De qualquer chão plano do mapa (e do início) há 2 pedras soltas a até NEAR_RADIUS.
func _test_stones() -> void:
	print("-- pedras soltas")
	var layout := MapLayout.load_default()
	var stones: Array[Vector2] = []
	for pickup: Pickup in _world.get_node("Pickups").get_children():
		if pickup.item.id == &"stone":
			stones.append(Vector2(pickup.position.x, pickup.position.z))
	var near := func(here: Vector2) -> int:
		return stones.filter(func(spot: Vector2) -> bool: return here.distance_to(spot) <= NEAR_RADIUS).size()
	var limit := layout.half_size - WorldScatter.EDGE_MARGIN
	var samples := 0
	var poor := 0
	var worst := 999
	var x := -limit
	while x <= limit:
		var z := -limit
		while z <= limit:
			# Só o terreno baixo e andável: encosta e alto de montanha não são lugar de renascer nem de fugir.
			if layout.slope_at(x, z) > 20.0 or layout.height_at(x, z) > WALKING_HEIGHT:
				z += 5.0
				continue
			var found: int = near.call(Vector2(x, z))
			samples += 1
			worst = mini(worst, found)
			poor += 1 if found < STONES_NEEDED else 0
			z += 5.0
		x += 5.0
	print("  %d pedras no chão; pior ponto da grade: %d a %.0f m (%d pontos)" % [stones.size(), worst, NEAR_RADIUS, samples])
	_check(poor == 0, "todo ponto do mapa tem %d pedras a %.0f m (%d sem)" % [STONES_NEEDED, NEAR_RADIUS, poor])
	_check(near.call(Vector2.ZERO) >= STONES_NEEDED and near.call(Vector2(-20.0, 120.0)) >= STONES_NEEDED,
			"início: %d; ponto do QA (-20,120): %d" % [near.call(Vector2.ZERO), near.call(Vector2(-20.0, 120.0))])


func _test_thirst() -> void:
	print("-- sede")
	var needs := _player.needs
	var keep_thirst := needs.thirst
	var keep_hunger := needs.hunger
	needs.thirst = 100.0
	needs.hunger = 100.0
	var seconds := 0
	while needs.thirst > 20.0 and seconds < 36000:
		needs.tick(1.0)
		needs.hunger = 100.0
		seconds += 1
	print("  sede de 100%% a 20%%: %.1f min de jogo; do início (%.0f%%) a 20%%: %.1f min" % [
			seconds / 60.0, needs.get_config().thirst_start, seconds / 60.0 * (needs.get_config().thirst_start - 20.0) / 80.0])
	_check(seconds >= 8 * 60, "sede leva 8 min ou mais até 20%% (%d s)" % seconds)
	needs.thirst = keep_thirst
	needs.hunger = keep_hunger
	for key: String in ["STEP_EAT", "NOTICE_THIRSTY"]:
		var text := TranslationServer.get_translation_object("pt_BR").get_message(key)
		_check(String(text).contains("laranja") and String(text).to_lower().contains("frut"), "%s fala de fruta e laranja" % key)


func _test_wrong_tool() -> void:
	print("-- árvore sem machado")
	for group: StringName in [&"trees", &"rocks", Bush.BUSHES_GROUP]:
		for node: Node in get_nodes_in_group(group):
			node.free()
	_player.global_position = ARENA + Vector3.UP * 0.1
	await _frames(20)
	var at := _player.global_position + _player.get_facing() * 1.3
	at.y = 0.0
	var tree := (load("res://scenes/mundo/tree.tscn") as PackedScene).instantiate() as ResourceNode
	tree.position = at
	_world.add_child(tree)
	await _frames(3)
	var seen: Array[String] = []
	_player.melee_attack.notice.connect(func(key: String) -> void: seen.append(key))
	await _swing()
	await _swing()
	_check(seen == ["NOTICE_NO_WOOD_HANDS"], "mão: um aviso só em dois golpes (%s)" % [seen])
	for entry: Array in [[&"pickaxe", "NOTICE_NO_WOOD_PICKAXE"], [&"axe", ""]]:
		var tool := Catalog.find_item(entry[0])
		_player.inventory.add_item(tool, 1)
		_player.hotbar.equip_tool(tool)
		await _frames(300)
		seen.clear()
		await _swing()
		var expected: Array[String] = []
		if not (entry[1] as String).is_empty():
			expected.append(entry[1] as String)
		_check(seen == expected, "%s: aviso %s" % [entry[0], seen])
	var shown := _world.get_node("PlayerHud")
	_check(_player.melee_attack.notice.is_connected(Callable(shown, "_show_notice")), "o HUD mostra o aviso")
	tree.free()


func _swing() -> void:
	_player.stamina.set_fraction(1.0)
	_player.melee_attack.attack()
	await _frames(70)


## Devolve [segundos até o primeiro golpe, segundos do primeiro golpe até a morte (-1 = vivo),
## se passou pelo aviso].
func _fight(level: int) -> Array:
	for node: Node in _world.get_node("Dinos").get_children():
		node.free()
	_player.global_position = ARENA + Vector3.UP * 0.1
	_player.velocity = Vector3.ZERO
	_player.health.reset(_player.health.max_health)
	_player.end_spawn_protection()
	await _frames(10)
	var dinos: Array[Dino] = []
	for i in 3:
		var at := ARENA + Vector3(-4.0 + 4.0 * i, 0.1, -11.0)
		dinos.append(_world.call("spawn_dino_by_id", &"deinonychus", level, Transform3D(Basis(Vector3.UP, PI), at)))
	var first_hit := -1
	var warned := false
	var frame := 0
	var full := _player.health.max_health
	while frame < 60 * 30:
		await physics_frame
		frame += 1
		for dino in dinos:
			if dino.get_state() == Dino.State.WARN:
				warned = true
		if first_hit < 0 and _player.health.get_fraction() < 0.999:
			first_hit = frame
		if _player.is_dead():
			break
	var died := _player.is_dead()
	print("  vida %.0f, primeiro golpe em %.2f s, morte %s" % [full, first_hit / 60.0,
			"%.2f s depois" % ((frame - first_hit) / 60.0) if died else "não aconteceu"])
	if died:
		_world.call("_respawn_player", _player)
		await _frames(10)
	return [first_hit / 60.0, (frame - first_hit) / 60.0 if died else -1.0, warned]


func _test_raptors() -> void:
	print("-- Deinonychus")
	var species := Catalog.get_species(&"deinonychus")
	var warn := species.hunt_warn_seconds
	var mult := species.player_damage_multiplier
	species.hunt_warn_seconds = 0.0
	species.player_damage_multiplier = 1.0
	print("  antes (sem aviso, dano cheio):")
	await _fight(1)
	species.hunt_warn_seconds = warn
	species.player_damage_multiplier = mult
	print("  agora:")
	var result := await _fight(1)
	_check(result[2], "o Deinonychus rosna (estado de aviso) antes de partir")
	_check(warn >= 1.5 and warn <= 2.0 and result[0] >= warn, "primeiro golpe só depois do aviso (%.2f s)" % result[0])
	_check(result[1] < 0.0 or result[1] >= 5.0, "3 Deinonychus levam 5 s ou mais para matar (%.2f s)" % result[1])
