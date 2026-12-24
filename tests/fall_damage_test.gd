extends SceneTree
## Dano de queda (bloco 171): jogador e dino montado sofrem, dino sem cavaleiro não; carências e
## o aviso de cliente.
## godot --headless --fixed-fps 60 --path <worktree> -s tests/fall_damage_test.gd
## (use APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados.)

class ErrorCounter extends Logger:
	var count: int = 0
	func _log_error(_f: String, _fn: String, _l: int, _c: String, rationale: String, _e: bool, _t: int, _s: Array) -> void:
		count += 1
		print("  ERRO CAPTURADO: ", rationale, " | ", _c, " ", _f, ":", _l, " ", _fn, " ", _s)

## Topo da plataforma de teste, bem acima do relevo, para a altura da queda ser exata.
const FLOOR_Y: float = 200.0
## Folga na fração de dano: o passo de física erra a altura em uns poucos décimos de metro.
const TOLERANCE: float = 0.045
## Onde os dinos caem, ao lado do jogador.
const AWAY := Vector3(12.0, 0.0, 0.0)

var _checks: int = 0
var _fails: int = 0
var _errors := ErrorCounter.new()
var _layout: MapLayout
var _spot: Vector3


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


func _open_world() -> Player:
	change_scene_to_file("res://scenes/ui/main_menu.tscn")
	for i in 20:
		await process_frame
	current_scene.get_node("%TestWorldCheck").button_pressed = true
	current_scene.get_node("%AloneButton").pressed.emit()
	await _frames(30)
	_layout = MapLayout.load_default()
	_spot = _layout.ground_point(20.0, -20.0)
	_spot.y = FLOOR_Y
	for node: Node in current_scene.get_node("Dinos").get_children():
		node.free()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80.0, 1.0, 80.0)
	shape.shape = box
	floor_body.add_child(shape)
	current_scene.add_child(floor_body)
	floor_body.global_position = _spot + Vector3.DOWN * 0.5
	return get_first_node_in_group(&"players") as Player


## Solta o corpo a `height` metros da plataforma e espera o pouso.
func _drop(body: CharacterBody3D, height: float, offset: Vector3 = Vector3.ZERO) -> void:
	body.global_position = _spot + offset + Vector3.UP * height
	body.velocity = Vector3.ZERO
	await _frames(2)
	var landed := false
	for i in 600:
		await physics_frame
		# Parado, o dino só confere o chão de tempos em tempos: "no chão" pode ser o de antes.
		if body.is_on_floor() and body.global_position.y < FLOOR_Y + 2.0:
			landed = true
			break
	await _frames(3)
	# Um dino morto na queda vira corpo, que também fica na plataforma.
	_check(landed, "pousou de %.0f m" % height)


## Põe o jogador na plataforma, vivo, cheio e sem carência nem proteção.
func _ready_player(player: Player) -> void:
	if player.rider.is_mounted():
		player.rider.dismount()
	if player.is_dead():
		player.revive_at(_spot + Vector3.UP * 0.1)
	else:
		player.global_position = _spot + Vector3.UP * 0.1
		player.velocity = Vector3.ZERO
	await _frames(120)
	player.end_spawn_protection()
	player.health.reset(player.health.max_health)


func _expect(health: Health, before: float, fraction: float, what: String) -> void:
	var lost := (before - health.get_health()) / health.max_health
	var ok := absf(lost - fraction) <= TOLERANCE if fraction > 0.0 else lost <= 0.0001
	_check(ok, "%s: perdeu %.1f%% (esperado %.0f%%)" % [what, lost * 100.0, fraction * 100.0])


func _spawn(id: StringName, owner_name: String) -> Dino:
	var at := Transform3D(Basis(), _spot + AWAY + Vector3.UP * 0.1)
	var dino := current_scene.spawn_dino_by_id(id, 10, at) as Dino
	if not owner_name.is_empty():
		dino.taming.adopt(owner_name)
		dino.saddle_level = 1
		# Sem fome durante o teste: só a queda mexe na vida.
		dino.food = dino.species.max_food
		dino._order = Dino.State.STAY
		dino._enter(Dino.State.STAY)
	return dino


func _run() -> void:
	await process_frame
	var player := await _open_world()
	await _test_player(player)
	await _test_loose_dinos(player)
	await _test_mounted(player)
	await _test_air_dismount(player)
	# Carregando o mundo: a proteção ao nascer é tirada para medir só a carência.
	root.get_node("Network").leave()
	for i in 20:
		await process_frame
	player = await _open_world()
	player.end_spawn_protection()
	var before := player.health.get_health()
	await _drop(player, 8.0)
	_expect(player.health, before, 0.0, "jogador logo após carregar")
	var fresh := _spawn(&"deinonychus", player.player_name)
	player.rider.mount(fresh)
	before = fresh.health.get_health()
	await _drop(fresh, 7.0, AWAY)
	_expect(fresh.health, before, 0.0, "Nychus montado logo após nascer")
	_check(_errors.count == 0, "sem erros em runtime (%d)" % _errors.count)
	print("FINAL checks=%d fails=%d" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)


func _test_player(player: Player) -> void:
	var health := player.health
	await _ready_player(player)
	var before := health.get_health()
	await _drop(player, 3.0)
	_expect(health, before, 0.0, "jogador cai 3 m")

	await _ready_player(player)
	before = health.get_health()
	await _drop(player, 8.0)
	_expect(health, before, 0.4, "jogador cai 8 m")
	var numbers := player._hit_effects.get_active_numbers()
	_check(not numbers.is_empty() and numbers[0].modulate.r > 0.9, "número vermelho na queda")

	# Roupa, sela, casal e vínculo não reduzem queda.
	await _ready_player(player)
	health.armor_multiplier = 0.5
	health.saddle_multiplier = 0.5
	health.pair_multiplier = 0.5
	health.bond_multiplier = 0.5
	before = health.get_health()
	await _drop(player, 8.0)
	_expect(health, before, 0.4, "8 m com todas as reduções de golpe")
	health.armor_multiplier = 1.0
	health.saddle_multiplier = 1.0
	health.pair_multiplier = 1.0
	health.bond_multiplier = 1.0

	await _ready_player(player)
	health.set_health(health.max_health * 0.2)
	await _drop(player, 8.0)
	_check(player.is_dead(), "com 20%% de vida, 8 m mata (vida %.1f)" % health.get_health())

	await _ready_player(player)
	await _drop(player, 20.0)
	_check(player.is_dead(), "20 m mata com vida cheia")

	await _ready_player(player)
	player.start_spawn_protection()
	before = health.get_health()
	await _drop(player, 8.0)
	_expect(health, before, 0.0, "com proteção ao nascer")

	await _ready_player(player)
	before = health.get_health()
	player.move_to(_spot + Vector3.UP * 8.0)
	await _frames(100)
	_check(player.is_on_floor(), "teleportado pousou")
	_expect(health, before, 0.0, "logo após teleporte")

	await _ready_player(player)
	before = health.get_health()
	for bad: float in [NAN, INF, -50.0, 0.0]:
		player._report_fall(bad)
	_expect(health, before, 0.0, "velocidade inválida do cliente")


## Quem desmonta no ar não escapa: o dino pousa como montado e o jogador, a pé.
func _test_air_dismount(player: Player) -> void:
	for height: float in [9.0, 10.0]:
		await _ready_player(player)
		var dino := _spawn(&"deinonychus", player.player_name)
		await _frames(120)
		player.rider.mount(dino)
		await _frames(10)
		var seat := dino.get_seat_position().y - dino.global_position.y
		var before := player.health.get_health()
		var dino_before := dino.health.get_health()
		dino.global_position = _spot + AWAY + Vector3.UP * height
		dino.velocity = Vector3.ZERO
		for i in 300:
			await physics_frame
			if dino.global_position.y < FLOOR_Y + 3.0:
				break
		player.rider.dismount()
		_check(not player.rider.is_mounted() and player.global_position.y > FLOOR_Y + 2.0, "desmontou no ar, sem teleporte")
		await _frames(150)
		var what := "desmonta no ar numa queda de %.0f m" % height
		_expect(dino.health, dino_before, FallRules.get_dino_fraction(height, dino.species), what + ", dino")
		var lost := (before - player.health.get_health()) / player.health.max_health
		var low := FallRules.get_player_fraction(height)
		var high := FallRules.get_player_fraction(height + seat + 0.5)
		_check(lost >= low - TOLERANCE and lost <= high + 0.001, "%s, jogador a pé: perdeu %.0f%% (entre %.0f e %.0f)" % [what, lost * 100.0, low * 100.0, high * 100.0])
		dino.free()


func _test_loose_dinos(player: Player) -> void:
	await _ready_player(player)
	for id: StringName in [&"deinonychus", &"brontosaurus"]:
		for owner_name: String in ["", player.player_name]:
			var dino := _spawn(id, owner_name)
			await _frames(120)
			var before := dino.health.get_health()
			await _drop(dino, 20.0, AWAY)
			_expect(dino.health, before, 0.0, "%s %s sem cavaleiro cai 20 m"
					% [id, "selvagem" if owner_name.is_empty() else "domado"])
			dino.free()


func _test_mounted(player: Player) -> void:
	# Espécie, altura, fração do dino e do cavaleiro (1.0 ou mais: morre).
	for case: Array in [
			[&"deinonychus", 3.0, 0.0, 0.0], [&"deinonychus", 9.0, 0.4, 0.25],
			[&"deinonychus", 20.0, 1.28, 0.8], [&"brontosaurus", 9.0, 0.0, 0.25],
			[&"brontosaurus", 20.0, 0.8, 0.8], [&"brontosaurus", 25.0, 1.2, 1.05]]:
		await _ready_player(player)
		var dino := _spawn(case[0], player.player_name)
		await _frames(120)
		player.rider.mount(dino)
		await _frames(10)
		var before := player.health.get_health()
		var dino_before := dino.health.get_health()
		var what := "%s montado cai %.0f m" % [case[0], case[1]]
		await _drop(dino, case[1], AWAY)
		if case[2] >= 1.0:
			_check(dino.health.is_dead() and not player.rider.is_mounted(), what + ": dino morre e o cavaleiro desce")
		else:
			_expect(dino.health, dino_before, case[2], what)
		if case[3] >= 1.0:
			_check(player.is_dead(), what + ": cavaleiro morre")
		else:
			_expect(player.health, before, case[3], what + ", cavaleiro")
		if player.rider.is_mounted():
			player.rider.dismount()
		dino.free()
