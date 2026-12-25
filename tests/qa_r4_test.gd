extends SceneTree
## Achados do QA rodada 4 (bloco 255): torpor do Parassauro, barra de torpor de longe, [E] só no dino
## mirado, aviso de fome do domado, pilão só com a entrada, aviso "vai acordar" e ordem da bancada.
## godot --headless --fixed-fps 60 --path <worktree> -s tests/qa_r4_test.gd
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

	await _test_parasaur_torpor()
	await _test_aim_dino()
	await _test_hunger_warnings()
	await _test_mortar_input()
	await _test_wake_warning()
	await _test_bench_order()

	root.get_node("Network").leave()
	for i in 20:
		await process_frame
	_check(_errors.count == 0, "sem erros de script (%d)" % _errors.count)
	print("FINAL qa_r4 checks=%d fails=%d" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)


## Flechas de sono no Parassauro, com a perseguição entre um acerto e outro (ele foge).
func _test_parasaur_torpor() -> void:
	var arrow := Catalog.find_item(&"arrow_sleep")
	for spacing: float in [3.0, 25.0, 40.0]:
		for level: int in [1, 4, 6]:
			await _home()
			var dino := await _spawn(&"parasaurolophus", level, Vector3(0.0, 0.0, -20.0))
			dino.set_physics_process(false)
			var hits := 0
			while not dino.taming.is_asleep() and hits < 30:
				dino.receive_torpor(arrow.ammo_torpor, _player)
				hits += 1
				if not dino.taming.is_asleep():
					await _frames(roundi(spacing * 60.0))
			_check(dino.taming.is_asleep() and hits >= 3 and hits <= 5,
					"Parassauro nv %d, acerto a cada %.0f s: desmaia com %d acertos (%d flechas a 40%% de pontaria)" % [level, spacing, hits, ceili(hits / 0.4)])
			dino.free()
	await _home()
	var far := await _spawn(&"parasaurolophus", 2, _forward() * 25.0)
	far.set_physics_process(false)
	var plate := far.get_node("Nameplate") as Nameplate
	await _frames(3)
	_check(not plate.is_torpor_bar_visible() and plate.scale.x < 0.1, "a 25 m sem torpor não há placa")
	far.receive_torpor(arrow.ammo_torpor, _player)
	await _frames(3)
	_check(plate.is_torpor_bar_visible() and plate.scale.x >= 1.0, "com torpor, placa e barra a 25 m")
	far.free()


## Colher o arbusto com o dodô colado: o dodô só ganha o [E] se for a coisa mirada.
func _test_aim_dino() -> void:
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
	var bush := _place("res://scenes/mundo/bush.tscn", forward * 1.4) as Bush
	var taken: Array[float] = []
	for angle: float in [0.0, 30.0, -30.0, 60.0, 90.0, 180.0]:
		dodo.global_position = _player.global_position + forward.rotated(Vector3.UP, deg_to_rad(angle)) * 0.8
		await _frames(5)
		if _target() != bush:
			taken.append(angle)
	_check(taken.is_empty(), "mirando o arbusto, o [E] é dele com o dodô colado em qualquer lado %s" % [taken])
	bush.free()
	for order: Dino.State in [Dino.State.FOLLOW, Dino.State.STAY, Dino.State.WANDER]:
		dodo.set("_state", order)
		dodo.global_position = _player.global_position + forward.rotated(Vector3.UP, deg_to_rad(75.0)) * 0.8
		await _frames(5)
		_check(_target() != mine, "arbusto colhido, dodô de lado (estado %d): o [E] não abre a tela (%s)" % [order, _target_name()])
		_look_at(dodo.global_position)
		await _frames(5)
		_check(_target() == mine, "mirando o dodô (estado %d): abre a tela" % order)
		_look_at(_player.global_position + forward)
	dodo.free()
	await _frames(3)


func _test_hunger_warnings() -> void:
	await _home()
	var dino := await _spawn(&"dodo", 4, _forward() * 6.0)
	dino.set_physics_process(false)
	dino.taming.adopt(_player.player_name)
	var logs: Array[String] = []
	var log_it := func(_kind: StringName, key: String, _arg: String) -> void: logs.append(key)
	_player.activity.connect(log_it)
	var capacity := dino.get_food_capacity()
	for value: float in [0.5, 0.24, 0.1, 0.0, 0.0]:
		dino.food = capacity * value
		dino._feed_check_left = 0.0
		dino._process_hunger(0.001)
		await _frames(1)
	_check(logs == ["LOG_DINO_HUNGRY", "LOG_DINO_STARVING"], "avisa a 25%% e a 0%%, uma vez cada %s" % [logs])
	var center := func() -> bool:
		return root.find_children("*", "Label", true, false).any(func(label: Label) -> bool:
			return label.text.contains("perdendo vida") and label.is_visible_in_tree() and label.get_parent() != null)
	var previous := TranslationServer.get_locale()
	TranslationServer.set_locale("pt_BR")
	dino.food = capacity
	dino._feed_check_left = 0.0
	dino._process_hunger(0.001)
	dino.food = 0.0
	dino._feed_check_left = 0.0
	dino._process_hunger(0.001)
	await _frames(3)
	_check(logs.count("LOG_DINO_STARVING") == 2 and center.call(), "depois de comer, avisa de novo e aparece na tela")
	TranslationServer.set_locale(previous)
	_player.activity.disconnect(log_it)
	dino.free()


func _test_mortar_input() -> void:
	await _home()
	var mortar := _place("res://scenes/mundo/mortar.tscn", _forward() * 1.5) as Mortar
	await _frames(3)
	var recipe := mortar.find_recipe("narcotic")
	for item: ItemData in recipe.ingredients:
		_player.inventory.add_item(item, 3)
	_check(mortar.lots_for(recipe, _player) == 0 and mortar.start(_player, recipe) == "NOTICE_MISSING_ITEMS",
			"com o material só na mochila o pilão não mói")
	_check(recipe.ingredients.keys().all(func(item: ItemData) -> bool: return _player.inventory.get_amount(item) == 3),
			"a mochila não é tocada")
	mortar.interact(_player)
	for item: ItemData in recipe.ingredients:
		mortar.request_move.rpc_id(1, String(item.id), 1, true)
	await _frames(3)
	_check(mortar.start(_player, recipe) == "" and mortar.input.is_empty(), "com o material na entrada, mói")
	for item: ItemData in recipe.ingredients:
		_check(_player.inventory.get_amount(item) == 2, "%s: só o que foi posto saiu da mochila" % item.id)
		_player.inventory.spend({item: 2})
	mortar.free()


## O aviso "vai acordar" vem com 10 s de sono restante (tempo de jogo).
func _test_wake_warning() -> void:
	await _home()
	var dino := await _spawn(&"dodo", 6, _forward() * 1.4)
	dino.taming.add_torpor(100000.0)
	_look_at(dino.global_position)
	while dino.taming.get_asleep_seconds_left() > 14.0:
		await _frames(30)
	var panel := root.find_children("*", "TamingPanel", true, false)[0] as TamingPanel
	var frames := 0
	var warned := -1
	while dino.taming.is_asleep() and frames < 60 * 30:
		if warned < 0 and panel.is_wake_warning_visible():
			warned = frames
		await _frames(1)
		frames += 1
	# Cada volta de _frames(1) anda um quadro de física (1/60 s).
	var lead := (frames - warned) / 60.0
	_check(warned >= 0 and absf(lead - 10.0) < 1.0, "o painel avisa %.1f s antes de acordar" % lead)
	dino.free()


func _test_bench_order() -> void:
	await _home()
	var bench := _place("res://scenes/mundo/rustic_workbench.tscn", _forward() * 1.5) as CraftingStation
	await _frames(3)
	var panel := root.find_children("*", "BenchPanel", true, false)[0] as BenchPanel
	var steps := _player.first_steps
	steps._done.clear()
	for step: FirstStep in steps.get_config().steps:
		if step.id == &"axe":
			break
		steps._done[step.id] = true
	steps.changed.emit()
	panel.open_for_bench(bench)
	await _frames(5)
	var shown: Array[RecipeData] = []
	var marked := false
	for row in panel.find_children("*", "RecipeRow", true, false):
		shown.append((row as RecipeRow).recipe)
	var expected: Array[RecipeData] = []
	for recipe in Catalog.get_recipes():
		if recipe.requires_station == bench.station_id:
			expected.append(recipe)
	var pinned: RecipeData = (root.find_children("*", "FirstStepsHint", true, false)[0] as FirstStepsHint).get_pinned_recipe()
	_check(pinned != null and pinned.result_item.id == &"axe" and expected.find(pinned) > 0, "a missão marca o machado")
	_check(shown == expected, "a bancada mostra a ordem de progressão mesmo com o passo marcado (%d)" % shown.size())
	panel.close()
	bench.free()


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


func _target() -> Interactable:
	return _player.interactor.get_target()


func _place(scene: String, offset: Vector3) -> Node3D:
	var node := (load(scene) as PackedScene).instantiate() as Node3D
	_world.add_child(node)
	node.global_position = _player.global_position + offset
	return node


func _target_name() -> String:
	return _target().get_prompt() if _target() != null else "nada"


