extends SceneTree
## Achados do QA rodada 3 (bloco 253): doma do dodô (atordoado, torpor que segura, desmaio longo,
## aviso de que vai acordar), [E] pela mira (companheiro cede), missão do comedouro com comida,
## ovo antes do esterco e textos.
## godot --headless --fixed-fps 60 --path <worktree> -s tests/qa_r3_test.gd
## (use APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados.)

const ErrorCounter = preload("res://tests/error_counter.gd")

## Canto plano e livre do mapa de teste.
const BASE := Vector3(30.0, 0.0, 30.0)

var _checks: int = 0
var _fails: int = 0
var _errors := ErrorCounter.new()
var _world: Node3D
var _player: Player
var _rig: CameraRig
var _club: ItemData


func _initialize() -> void:
	OS.add_logger(_errors)
	create_timer(3000.0).timeout.connect(quit.bind(1))
	_run()


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
	print("ok: " if ok else "FALHA: ", what)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame


func _run() -> void:
	await process_frame
	change_scene_to_file("res://scenes/ui/main_menu.tscn")
	for i in 20:
		await process_frame
	root.size = Vector2i(1152, 648)
	current_scene.get_node("%TestWorldCheck").button_pressed = true
	current_scene.get_node("%AloneButton").pressed.emit()
	await _frames(30)
	for i in 600:
		if root.get_node_or_null("LoadingScreen") == null or not (root.get_node("LoadingScreen/Root") as Control).is_visible_in_tree():
			break
		await process_frame
	_world = current_scene as Node3D
	for node: Node in _world.get_node("Dinos").get_children():
		node.free()
	for group: StringName in [&"trees", &"rocks", &"ore_veins", Bush.BUSHES_GROUP]:
		for node: Node in get_nodes_in_group(group):
			node.free()
	_player = get_first_node_in_group(&"players") as Player
	_rig = _player.get("_camera_rig") as CameraRig
	_player.inventory.set_physics_process(false)
	_club = Catalog.find_item(&"club")
	_player.inventory.add_item(_club, 1)
	_player.hotbar.equip_tool(_club)
	await _home()

	await _test_daze()
	await _test_spaced_hits()
	await _test_sleep_length()
	await _test_fed_dodo()
	await _test_aim_target()
	await _test_egg_over_dung()
	await _test_stuck_follower()
	await _test_feeder_mission()
	_test_texts()

	root.get_node("Network").leave()
	for i in 20:
		await process_frame
	_check(_errors.count == 0, "sem erros de script (%d)" % _errors.count)
	print("FINAL qa_r3 checks=%d fails=%d" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)


func _home() -> void:
	_player.global_position = BASE + Vector3.UP * 0.1
	_player.velocity = Vector3.ZERO
	await _frames(10)


func _spawn(id: StringName, level: int, offset: Vector3) -> Dino:
	var at := Transform3D(Basis(), BASE + offset + Vector3.UP * 0.1)
	var dino := _world.spawn_dino_by_id(id, level, at) as Dino
	await _frames(5)
	return dino


func _forward() -> Vector3:
	var forward := _rig.get_forward()
	forward.y = 0.0
	return forward.normalized()


func _look_at(point: Vector3) -> void:
	var to := point - _player.global_position
	to.y = 0.0
	_rig.rotate_y(_forward().signed_angle_to(to.normalized(), Vector3.UP))


func _swing() -> void:
	_player.stamina.set_fraction(1.0)
	_player.melee_attack._cooldown_left = 0.0
	_player.melee_attack._server_cooldown_left = 0.0
	_player.melee_attack.attack()


## Jogador de teclado: anda (sem correr) até o dodô e bate, um golpe a cada `spacing` segundos.
## Devolve [golpes que pegaram, segundos gastos].
func _chase(dino: Dino, spacing: float) -> Array:
	var hits := 0
	var frames := 0
	var next := 0
	while frames < 60 * 180 and not dino.health.is_dead() and not dino.taming.is_asleep():
		_look_at(dino.global_position)
		var gap := Vector2(dino.global_position.x - _player.global_position.x, dino.global_position.z - _player.global_position.z).length()
		if gap > 1.2:
			Input.action_press(&"move_forward")
		else:
			Input.action_release(&"move_forward")
		if frames >= next and gap <= 1.7:
			var before := dino.health.get_health()
			_swing()
			await _frames(1)
			if dino.health.get_health() < before - 1.0:
				hits += 1
				next = frames + roundi(spacing * 60.0)
			else:
				next = frames + 30
		await _frames(1)
		frames += 1
	Input.action_release(&"move_forward")
	return [hits, frames / 60.0]


func _test_daze() -> void:
	await _home()
	var dino := await _spawn(&"dodo", 8, Vector3(0.0, 0.0, -8.0))
	_look_at(dino.global_position)
	dino.global_position = _player.global_position + _forward() * 1.2
	await _frames(1)
	_swing()
	await _frames(1)
	_check(dino.is_dazed() and dino.get_state() == Dino.State.FLEE, "porrete atordoa e ele foge")
	var start := dino.global_position
	await _frames(60 * 8)
	var walked := start.distance_to(dino.global_position)
	_check(walked < 10.0, "atordoado, afasta só %.1f m em 8 s (corrida normal: ~28 m)" % walked)
	await _frames(60 * 3)
	_check(not dino.is_dazed(), "o atordoamento passa")
	dino.free()


func _test_spaced_hits() -> void:
	for spacing: float in [8.0, 10.0, 12.0]:
		var failed: Array[String] = []
		var lines: Array[String] = []
		for level: int in [1, 6, 8, 15, 30]:
			await _home()
			var dino := await _spawn(&"dodo", level, Vector3(0.0, 0.0, -10.0))
			var result := await _chase(dino, spacing)
			lines.append("nv %d: %d golpes em %.0f s" % [level, result[0], result[1]])
			if not dino.taming.is_asleep() or dino.health.is_dead():
				failed.append("nv %d (vida %.0f)" % [level, dino.health.get_health()])
			dino.free()
		_check(failed.is_empty(), "golpes a cada %.0f s desmaiam vivo (%s) %s" % [spacing, ", ".join(lines), failed])
	await _home()
	var hurt := await _spawn(&"dodo", 8, Vector3(0.0, 0.0, -6.0))
	hurt.health.take_damage(hurt.health.get_health() - 8.0, null)
	await _chase(hurt, 3.0)
	_check(hurt.health.is_dead(), "com pouca vida ainda morre no porrete")
	hurt.free()


func _test_sleep_length() -> void:
	for level: int in [1, 8]:
		await _home()
		var dino := await _spawn(&"dodo", level, _forward() * 1.4)
		dino.taming.add_torpor(100000.0)
		_look_at(dino.global_position)
		var panel := root.find_children("*", "TamingPanel", true, false)[0] as TamingPanel
		var frames := 0
		var warned_at := -1.0
		var seen_panel := false
		while dino.taming.is_asleep() and frames < 60 * 300:
			if warned_at < 0.0 and dino.taming.is_waking_soon():
				warned_at = frames / 60.0
				await _frames(20)
				seen_panel = panel.is_wake_warning_visible()
				frames += 20
			await _frames(1)
			frames += 1
		var lasted := frames / 60.0
		_check(lasted >= 45.0, "dodô nv %d desmaiado dura %.0f s sem fruta" % [level, lasted])
		_check(warned_at > 0.0 and lasted - warned_at >= 8.0, "avisa %.0f s antes de acordar" % (lasted - warned_at))
		_check(seen_panel, "o painel de doma mostra que vai acordar")
		dino.free()


func _test_fed_dodo() -> void:
	var berry := Catalog.find_item(&"red_berry")
	_player.inventory.add_item(berry, 200)
	for level: int in [1, 8, 30]:
		for gap: float in [4.0, 6.0]:
			await _home()
			var dino := await _spawn(&"dodo", level, _forward() * 1.4)
			dino.taming.add_torpor(100000.0)
			# Demora até quase acordar para dar a primeira fruta.
			while dino.taming.get_asleep_seconds_left() > 2.0:
				await _frames(10)
			var meals := 0
			while dino.taming.is_asleep() and not dino.taming.is_tamed() and meals < 100:
				meals += 1 if dino.taming.feed(_player) else 0
				await _frames(roundi(gap * 60.0))
			_check(dino.taming.is_tamed(), "nv %d, fruta a cada %.0f s: domado com %d, sem acordar" % [level, gap, meals])
			dino.free()


func _find_panel_text(text: String) -> bool:
	return root.find_children("*", "Label", true, false).any(func(label: Label) -> bool:
		return label.text == text and label.is_visible_in_tree())


func _target() -> Interactable:
	return _player.interactor.get_target()


func _place(scene: String, offset: Vector3) -> Node3D:
	var node := (load(scene) as PackedScene).instantiate() as Node3D
	_world.add_child(node)
	node.global_position = _player.global_position + offset
	return node


func _test_aim_target() -> void:
	await _home()
	for area: Area3D in _player.interactor.get_overlapping_areas():
		if area is Pickup:
			area.free()
	var forward := _forward()
	var dodo := await _spawn(&"dodo", 6, Vector3.ZERO)
	dodo.taming.adopt(_player.player_name)
	dodo.set_owner_order(Dino.State.FOLLOW)
	dodo.set_physics_process(false)
	var mine := dodo.get_node("Interaction") as DinoInteraction
	var feeder := _place("res://scenes/mundo/feeder.tscn", forward * 1.5) as Feeder
	# 1 m, 50 graus ao lado: o caso do relatório.
	dodo.global_position = _player.global_position + forward.rotated(Vector3.UP, deg_to_rad(50.0))
	await _frames(5)
	_check(_target() == feeder, "mirando o comedouro com o dodô ao lado: comedouro (%s)" % _target_name())
	_look_at(dodo.global_position)
	await _frames(5)
	_check(_target() == mine, "mirando o dodô: dodô (%s)" % _target_name())
	feeder.free()
	# Na mesma linha, o objeto mirado ganha do companheiro.
	_look_at(_player.global_position + forward)
	dodo.global_position = _player.global_position - forward * 1.0
	await _frames(5)
	_check(_target() != mine, "companheiro atrás, nada na mira: o [E] não abre a tela dele (%s)" % _target_name())
	dodo.free()
	await _frames(3)


func _target_name() -> String:
	return _target().get_prompt() if _target() != null else "nada"


func _test_egg_over_dung() -> void:
	await _home()
	var forward := _forward()
	var dung := (load("res://scenes/mundo/pickup.tscn") as PackedScene).instantiate() as Pickup
	dung.item = Catalog.find_item(&"dung")
	_world.add_child(dung)
	dung.global_position = _player.global_position + forward * 0.9
	var egg := (load("res://scenes/mundo/pickup.tscn") as PackedScene).instantiate() as Pickup
	egg.item = Catalog.find_item(&"egg_dodo")
	_world.add_child(egg)
	egg.global_position = _player.global_position + forward * 1.2
	await _frames(5)
	_check(_target() == egg, "esterco em cima do ovo: o [E] pega o ovo (%s)" % _target_name())
	egg.free()
	await _frames(3)
	_check(_target() == dung, "sem ovo, o esterco (%s)" % _target_name())
	dung.free()


## Preso entre o dodô parado, a árvore (um bloco) e o comedouro, o jogador ainda sai.
func _test_stuck_follower() -> void:
	await _home()
	var forward := _forward()
	var side := forward.cross(Vector3.UP)
	var walls: Array[Node] = []
	for offset: Vector3 in [side * 1.0, -side * 1.0]:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1.0, 2.0, 1.0)
		shape.shape = box
		body.add_child(shape)
		_world.add_child(body)
		body.global_basis = Basis.looking_at(forward)
		body.global_position = _player.global_position + offset + Vector3.UP
		walls.append(body)
	var feeder := _place("res://scenes/mundo/feeder.tscn", -forward * 1.1)
	var dodo := await _spawn(&"dodo", 6, Vector3.ZERO)
	dodo.global_position = _player.global_position + forward * 0.75
	dodo.taming.adopt(_player.player_name)
	dodo.set_owner_order(Dino.State.STAY)
	await _frames(5)
	var start := _player.global_position
	Input.action_press(&"move_forward")
	await _frames(90)
	Input.action_release(&"move_forward")
	var walked := (_player.global_position - start).dot(forward)
	_check(walked > 3.0, "encurralado, anda através do dodô parado (%.1f m)" % walked)
	dodo.free()
	feeder.free()
	for wall in walls:
		wall.free()


func _test_feeder_mission() -> void:
	var steps := _player.first_steps
	var feeder_step: FirstStep
	steps._done.clear()
	for step: FirstStep in steps.get_config().steps:
		if step.id == &"feeder":
			feeder_step = step
			break
		steps._done[step.id] = true
	_check(feeder_step != null and feeder_step.fills_feeder, "passo do comedouro pede comida")
	steps._on_scene_built("res://scenes/mundo/feeder.tscn")
	_check(not steps.is_done(&"feeder"), "só instalar não conclui")
	await _home()
	var feeder := _place("res://scenes/mundo/feeder.tscn", _forward() * 1.5) as Feeder
	await _frames(3)
	var berry := Catalog.find_item(&"red_berry")
	_player.inventory.add_item(berry, 2)
	feeder.interact(_player)
	feeder.request_move.rpc_id(1, "red_berry", 2, true)
	await _frames(3)
	_check(feeder.get_amount(berry) == 2 and steps.is_done(&"feeder"), "com fruta no comedouro, conclui")
	feeder.free()


func _test_texts() -> void:
	var previous := TranslationServer.get_locale()
	TranslationServer.set_locale("pt_BR")
	_check(tr("STEP_ARROW_NARCOTIC").contains("6 min") and not tr("STEP_ARROW_NARCOTIC").contains("10 min"),
			"missão da carne com o número do detalhe")
	_check(is_equal_approx(Catalog.find_item(&"meat").spoil_epoch_seconds, 360.0), "a carne estraga 1 a cada 6 min")
	for key: String in ["NOTICE_THIRSTY", "NOTICE_VERY_THIRSTY", "NOTICE_DEHYDRATED"]:
		_check(tr(key).contains("bancada rústica"), "%s diz onde se faz o poço" % key)
	for id: StringName in [&"axe", &"club", &"bow"]:
		var text := ItemText.describe(Catalog.find_item(id), _player.inventory, _player.equipment)
		_check(text.begins_with("Clique em Equipar"), "%s: %s" % [id, text])
	var generic := tr("INV_EFFECT_RESOURCE")
	var left: Array[String] = []
	for item: ItemData in Catalog.get_items():
		if ItemText.describe(item, _player.inventory, _player.equipment) == generic:
			left.append(String(item.id))
	_check(left.is_empty(), "nenhum item diz só 'Material de criação' %s" % [left])
	print("  couro: ", ItemText.describe(Catalog.find_item(&"hide"), _player.inventory, _player.equipment))
	_check(tr("TAMING_EFFECTIVENESS_CAUSE").contains("comida"), "a tela de doma explica a eficiência")
	TranslationServer.set_locale(previous)
