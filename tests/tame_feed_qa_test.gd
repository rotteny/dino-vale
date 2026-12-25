extends SceneTree
## Achados do QA sobre doma e fome do domado (bloco 243): o domado come da própria bolsa (todas
## as espécies, seguindo, parado e defensor) e avisa o dono quando está com fome sem comida; o [E]
## num selvagem alimenta com um aperto e o aviso mostra sexo e nível de quem está na mira, com
## prioridade sobre o ovo no chão; o dino pequeno seguidor não bloqueia o dono.
## godot --headless --fixed-fps 60 --path <worktree> -s tests/tame_feed_qa_test.gd
## (use APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados.)

const ErrorCounter = preload("res://tests/error_counter.gd")

var _checks: int = 0
var _fails: int = 0
var _errors := ErrorCounter.new()
var _world: Node3D
var _player: Player
var _inventory: Inventory


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
	print("ok: " if ok else "FALHA: ", what)


func _initialize() -> void:
	OS.add_logger(_errors)
	_run()


func _run() -> void:
	await _open_world()
	await _real_dodo_eats_from_bag()
	await _every_species_eats()
	await _press_feeds()
	await _hungry_warning()
	await _prompt_and_egg()
	await _follower_does_not_block()
	root.get_node("Network").leave()
	await _frames(20)
	print("RESULT checks=%d fails=%d errors=%d" % [_checks, _fails, _errors.count])
	quit(1 if _fails > 0 or _errors.count > 0 else 0)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame


func _open_world() -> void:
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
	_clear()
	_player = get_first_node_in_group(&"players") as Player
	_inventory = _player.inventory
	_inventory.set_physics_process(false)
	await _frames(3)


func _clear() -> void:
	for node: Node in _world.get_node("Dinos").get_children():
		node.free()


## Tira itens do chão e recursos perto do jogador, que disputariam o [E].
func _clear_pickups() -> void:
	for area: Area3D in _player.interactor.get_overlapping_areas():
		if area is Interactable and not area is DinoInteraction:
			area.free()


func _spawn(id: StringName, offset: Vector3, level: int = 1) -> Dino:
	var at := _player.global_position + offset
	return _world.call("spawn_dino_by_id", id, level, Transform3D(Basis.IDENTITY, at)) as Dino


func _press(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await _frames(2)
	event = InputEventAction.new()
	event.action = action
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await _frames(2)


## O caso do QA pelo caminho de verdade: doma pelo [E], bolsa pelo pedido, dino seguindo.
func _real_dodo_eats_from_bag() -> void:
	_clear()
	_inventory.load_save_data({})
	var berry := Catalog.find_item(&"red_berry")
	_inventory.add_item(berry, 10)
	var dino := _spawn(&"dodo", Vector3(1.5, 0.3, 0.0))
	dino.taming.add_torpor(100000.0)  # bloco 245: dodô só doma desmaiado
	await _frames(20)
	for i in 3:
		_player.global_position = dino.global_position + Vector3(1.2, 0.0, 0.0)
		await _frames(3)
		dino.taming.feed(_player)
		dino.taming._digestion_left = 0.0
	_check(dino.taming.is_tamed() and dino.is_adult(), "dodô domado adulto")
	_player.global_position = dino.global_position + Vector3(2.0, 0.0, 0.0)
	dino.food = 100.0
	await _frames(3)
	dino.bag.request_open()
	dino.bag.request_move("red_berry", 1, true)
	_check(dino.bag.get_amount(berry) == 1, "a Vermelhona vai para a bolsa")
	await _frames(90)
	_check(dino.bag.get_amount(berry) == 1, "barriga cheia: não desperdiça")
	dino.food = 42.0
	await _frames(90)
	_check(dino.bag.get_amount(berry) == 0 and dino.food > 49.0,
			"a 42%% come da bolsa (%.1f, bolsa %d)" % [dino.food, dino.bag.get_amount(berry)])
	dino.bag.request_close()


func _every_species_eats() -> void:
	for file in DirAccess.get_files_at("res://data/especies"):
		if not file.ends_with(".tres"):
			continue
		var species := load("res://data/especies/" + file) as DinoSpecies
		_clear()
		var dino := _spawn(species.id, Vector3(4.0, 0.5, 0.0))
		await _frames(3)
		dino.taming.adopt(_player.player_name)
		var food := species.diet_foods[0]
		for mode: Array in [[Dino.State.FOLLOW, Defender.Mode.PASSIVE], [Dino.State.STAY, Defender.Mode.PASSIVE],
				[Dino.State.FOLLOW, Defender.Mode.DEFENDER]]:
			dino.set_owner_order(mode[0])
			dino.behavior = mode[1]
			dino.bag.add(food, 1)
			dino.food = dino.get_food_capacity() * 0.42
			await _frames(90)
			_check(dino.bag.get_amount(food) == 0,
					"%s ordem %d modo %d: come da bolsa (%.1f)" % [species.id, mode[0], mode[1], dino.food])
			dino.bag.remove(food, 1)


## Um aperto de [E] alimenta o selvagem: não é preciso segurar.
func _press_feeds() -> void:
	_clear()
	_inventory.load_save_data({})
	var berry := Catalog.find_item(&"red_berry")
	_inventory.add_item(berry, 5)
	var dino := _spawn(&"dodo", Vector3(1.5, 0.3, 0.0), 6)
	dino.taming.add_torpor(100000.0)  # bloco 245: dodô só doma desmaiado
	await _frames(3)
	dino.set_physics_process(false)
	_player.global_position = dino.global_position + Vector3(1.0, 0.0, 0.0)
	await _frames(3)
	_clear_pickups()
	await _frames(3)
	await _press(&"interact")
	_check(_inventory.get_amount(berry) == 4 and dino.taming.is_digesting(), "um aperto de [E] alimenta")


func _follower_does_not_block() -> void:
	var rig := _player.get("_camera_rig") as CameraRig
	var home := Vector3(0.0, _player.global_position.y, 0.0)
	var worst := INF
	for count: int in [0, 1, 3]:
		for side: float in [0.0, 0.3, 0.55]:
			_clear()
			_player.global_position = home
			_player.velocity = Vector3.ZERO
			await _frames(10)
			var start := _player.global_position
			var forward := rig.get_forward()
			forward.y = 0.0
			forward = forward.normalized()
			for i in count:
				var dino := _spawn(&"dodo", forward * (0.75 + 0.7 * i) + forward.cross(Vector3.UP) * side)
				dino.taming.adopt(_player.player_name)
				dino.set_owner_order(Dino.State.FOLLOW)
			await _frames(3)
			Input.action_press(&"move_forward")
			await _frames(90)
			Input.action_release(&"move_forward")
			await _frames(5)
			var walked := (_player.global_position - start).dot(forward)
			print("%d dodôs, lado %.2f: andou %.2f m" % [count, side, walked])
			if count > 0:
				worst = minf(worst, walked)
	_check(worst > 3.0, "com dodôs colados na frente o dono anda (pior caso %.2f m)" % worst)


## Fome sem comida: o dono é avisado uma vez, e o aviso aparece no prompt e na tela do dino.
func _hungry_warning() -> void:
	_clear()
	_inventory.load_save_data({})
	var dino := _spawn(&"dodo", Vector3(1.5, 0.3, 0.0))
	await _frames(3)
	dino.set_physics_process(false)
	dino.taming.adopt(_player.player_name)
	var logs: Array[String] = []
	var log_it := func(_kind: StringName, key: String, _arg: String) -> void: logs.append(key)
	_player.activity.connect(log_it)
	dino.food = 20.0
	dino._process_hunger(1.0)
	dino._process_hunger(1.0)
	_check(dino.is_hungry and logs.count("LOG_DINO_HUNGRY") == 1, "com fome e bolsa vazia avisa uma vez (%s)" % [logs])
	_check(tr("PROMPT_HUNGRY") in dino.get_node("Interaction").get_prompt(), "o prompt do dono diz que há fome")
	_player.global_position = dino.global_position + Vector3(2.0, 0.0, 0.0)
	await _frames(3)
	var screen := root.find_children("*", "DinoScreen", true, false)[0] as DinoScreen
	screen.open_for(dino)
	await _frames(10)
	var shown := func() -> bool:
		return screen.find_children("*", "Label", true, false).any(func(label: Label) -> bool:
			return label.text == "PROMPT_HUNGRY" and label.is_visible_in_tree())
	_check(shown.call(), "a tela do dino mostra o aviso de fome")
	dino.bag.add(Catalog.find_item(&"red_berry"), 1)
	dino._feed_check_left = 0.0
	dino._process_hunger(0.1)
	await _frames(70)
	_check(not dino.is_hungry, "com comida o aviso apaga (%.1f)" % dino.food)
	screen.close()
	_player.activity.disconnect(log_it)


## O prompt mostra sexo e nível; com comida na mão, o selvagem na mira ganha do ovo no chão, e o
## ovo continua pego quando a câmera está virada para ele.
func _prompt_and_egg() -> void:
	_clear()
	_inventory.load_save_data({})
	_clear_pickups()
	var rig := _player.get("_camera_rig") as CameraRig
	var forward := rig.get_forward()
	forward.y = 0.0
	forward = forward.normalized()
	var side := forward.cross(Vector3.UP)
	var dino := _spawn(&"dodo", forward * 1.4, 6)
	dino.taming.add_torpor(100000.0)  # bloco 245: dodô só doma desmaiado
	await _frames(3)
	dino.set_physics_process(false)
	var interaction := dino.get_node("Interaction") as DinoInteraction
	var mark := "♀" if dino.genes.sex == DinoGenes.Sex.FEMALE else "♂"
	_check("%s %s nv 6" % [tr("SPECIES_DODO"), mark] in interaction.get_prompt(), "sexo e nível no prompt: " + interaction.get_prompt())
	_check(not "[E]" in interaction.get_prompt(), "sem a comida, o prompt não pede o [E]: " + interaction.get_prompt())
	var berry := Catalog.find_item(&"red_berry")
	_inventory.add_item(berry, 5)
	_check("[E]" in interaction.get_prompt(), "com a comida, pede o [E]: " + interaction.get_prompt())
	var egg := (load("res://scenes/mundo/pickup.tscn") as PackedScene).instantiate() as Pickup
	egg.item = dino.species.ground_egg
	_world.add_child(egg)
	egg.global_position = _player.global_position + side * 0.8
	await _frames(5)
	_check(_player.interactor.get_target() == interaction,
			"ovo mais perto, câmera no dodô: alimenta (%s)" % _target_text())
	egg.global_position = _player.global_position + forward * 0.8
	dino.global_position = _player.global_position + side * 1.4
	await _frames(5)
	_check(_player.interactor.get_target() == egg, "câmera no ovo: pega o ovo (%s)" % _target_text())
	_inventory.load_save_data({})
	egg.global_position = _player.global_position + side * 0.8
	dino.global_position = _player.global_position + forward * 1.4
	await _frames(5)
	_check(_player.interactor.get_target() == egg, "sem comida, vale o mais perto (%s)" % _target_text())
	egg.free()


func _target_text() -> String:
	var target := _player.interactor.get_target()
	return target.get_prompt() if target != null else "nada"
