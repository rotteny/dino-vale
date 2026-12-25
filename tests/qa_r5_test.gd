extends SceneTree
## Achados do QA rodada 5 (bloco 258): flecha no Parassauro depois de fugir, ovo que não some
## calado, [E] que não vai para o que está nas costas, aviso de peso, contador da missão na
## bancada, comer um por clique e "comedouro" em toda a interface.
## godot --headless --fixed-fps 60 --path <worktree> -s tests/qa_r5_test.gd
## (use APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados.)

const ErrorCounter = preload("res://tests/error_counter.gd")

const BASE := Vector3(30.0, 0.0, 30.0)

var _checks: int = 0
var _fails: int = 0
var _errors := ErrorCounter.new()
var _world: Node3D
var _player: Player
var _logs: Array = []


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
	await _test_arrow_after_flee()
	await _test_egg_news()
	await _test_behind()
	await _test_weight()
	await _test_bench_counter()
	_test_eat()
	_test_texts()
	root.get_node("Network").leave()
	await _frames(5)
	print("RESULT checks=%d fails=%d errors=%d" % [_checks, _fails, _errors.count])
	quit(1 if _fails > 0 or _errors.count > 0 else 0)


## N1: Parassauro nível 3 leva a 1ª flecha, foge, se acalma e é atingido de novo, de várias direções.
func _test_arrow_after_flee() -> void:
	_give(&"bow", 1)
	_give(&"arrow_sleep", 5)
	_give(&"arrow", 10)
	_player.hotbar.equipped_id = &"bow"
	_player.place_at(BASE + Vector3.UP * 0.1)
	var dino := _world.call("spawn_dino_by_id", &"parasaurolophus", 3,
			Transform3D(Basis.IDENTITY, BASE + Vector3(0.0, 0.3, -10.0))) as Dino
	await _frames(30)
	var full := dino.health.get_health()
	await _shoot_at(dino, &"arrow_sleep")
	_check(dino.health.get_health() < full, "1ª flecha de sono acerta o Parassauro nv 3")
	var start := dino.global_position
	await _frames(60 * 40)
	_check(dino.global_position.distance_to(start) > 5.0, "ele fugiu")
	# De volta ao chão limpo, no estado em que a fuga o deixou.
	dino.global_position = BASE + Vector3(0.0, 0.0, -10.0)
	await _frames(5)
	dino.set_physics_process(false)
	for angle: float in [0.0, PI * 0.5, PI]:
		for distance: float in [8.0, 14.0]:
			var spot := dino.global_position + Vector3(sin(angle), 0.0, cos(angle)) * distance
			_player.place_at(Vector3(spot.x, dino.global_position.y + 0.1, spot.z))
			await _frames(40)
			dino.health.set_health(dino.health.max_health)
			await _shoot_at(dino, &"arrow")
			_check(dino.health.get_health() < dino.health.max_health,
					"depois de fugir, flecha acerta a %.0f m, ângulo %.0f" % [distance, rad_to_deg(angle)])
	dino.free()
	await _frames(2)


func _shoot_at(dino: Dino, ammo: StringName) -> void:
	for i in 3:
		_aim(dino.global_position + Vector3.UP * 1.8)
		await _frames(2)
	_player.hotbar.select_ammo(Catalog.get_item(ammo))
	_player.stamina.set_fraction(1.0)
	_player.bow_shooter._cooldown_left = 0.0
	_player.bow_shooter._server_cooldown_left = 0.0
	_player.bow_shooter.shoot()
	await _frames(60)


## N5: o ovo avisa o dono antes de estragar, ao estragar e ao chocar.
func _test_egg_news() -> void:
	_player.place_at(BASE + Vector3.UP * 0.1)
	_logs.clear()
	var egg := _new_egg(BASE + Vector3(3.0, 0.0, 0.0))
	await _frames(2)
	for i in 80:
		egg.tick(1.0)
	_check(_logs.count("LOG_EGG_WARN_COLD") == 1, "frio: avisa uma vez com 75 de integridade %s" % [_logs])
	for i in 250:
		if is_instance_valid(egg) and not egg.is_queued_for_deletion():
			egg.tick(1.0)
	_check(_logs.count("LOG_EGG_WARN_COLD") == 2, "frio: avisa de novo com 30")
	_check(_logs.count("LOG_EGG_LOST_COLD") == 1, "avisa que estragou de frio %s" % [_logs])
	await _frames(2)
	_logs.clear()
	egg = _new_egg(BASE + Vector3(3.0, 0.0, 0.0))
	egg.incubation = egg.hatch_seconds - 0.5
	var fire := HeatSource.new()
	egg.add_child(fire)
	await _frames(2)
	egg.tick(1.0)
	_check(_logs == ["LOG_EGG_HATCHED"], "avisa que chocou %s" % [_logs])
	await _frames(5)
	var text := ItemText.describe(Catalog.find_egg_item(&"parasaurolophus"), _player.inventory, _player.equipment)
	_check("60" in text and "160" in text and not "marcada" in text, "o ovo diz a faixa: %s" % text)


func _new_egg(at: Vector3) -> FertileEgg:
	_world.call("_on_egg_laid", {"species": "parasaurolophus", "owner": _player.player_name, "position": at})
	var eggs := _world.get_node("Eggs")
	var egg := eggs.get_child(eggs.get_child_count() - 1) as FertileEgg
	egg.set_physics_process(false)
	return egg


## N3: baú nas costas não ganha o [E] com o dodô à frente fora do alcance.
func _test_behind() -> void:
	_player.place_at(BASE + Vector3.UP * 0.1)
	await _frames(10)
	var forward := _player.get_look_direction()
	var chest := (load("res://scenes/mundo/storage_chest.tscn") as PackedScene).instantiate() as Node3D
	_world.add_child(chest)
	chest.global_position = _player.global_position - forward * 1.4
	await _frames(10)
	_check(_player.interactor.get_target() == null, "baú atrás não ganha o [E]")
	chest.global_position = _player.global_position + forward * 1.4
	await _frames(10)
	_check(_player.interactor.get_target() == chest, "baú à frente ganha o [E]")
	chest.free()
	await _frames(3)


## N6: aviso de peso a partir de 80% e de 100%.
func _test_weight() -> void:
	var label: WeightLabel = current_scene.find_children("*", "WeightLabel", true, false)[0]
	var stone := Catalog.get_item(&"stone")
	var capacity := _player.inventory.max_weight
	_empty_bag()
	label.refresh()
	_check(not label.visible, "leve: sem aviso")
	_player.inventory.add_item(stone, ceili(capacity * 0.8 / stone.weight))
	await _frames(2)
	_check(label.visible and label.text == tr("HUD_HEAVY"), "80%%: %s" % label.text)
	_player.inventory.add_item(stone, ceili(capacity * 0.2 / stone.weight) + 1)
	await _frames(2)
	_check(label.visible and label.text == tr("HUD_OVERLOADED"), "100%%: %s" % label.text)
	_empty_bag()
	await _frames(2)
	_check(not label.visible, "esvaziou: o aviso some")


## r4 N13: em receita de bancada o contador só conta o que está na bancada.
func _test_bench_counter() -> void:
	_empty_bag()
	var hint := get_first_node_in_group(FirstStepsHint.GROUP) as FirstStepsHint
	var recipe := Catalog.find_recipe_for(Catalog.get_item(&"axe"))
	var step := FirstStep.new()
	step.chain.assign([recipe])
	step.chain_text_keys.assign(["STEP_AXE"])
	step.text_key = "STEP_AXE"
	for item: ItemData in recipe.ingredients:
		_player.inventory.add_item(item, recipe.ingredients[item])
	hint.set("_shown", step)
	hint.set("_done_left", 0.0)
	hint.call("_refresh_text")
	var text: String = (hint.get("_counter") as Label).text
	var first := recipe.ingredients.keys()[0] as ItemData
	var need: int = recipe.ingredients[first]
	_check("%s 0/%d" % [tr(first.name_key), need] in text and "na mochila" in text, "só na mochila: %s" % text)
	_empty_bag()


## r4 N10: três pedidos seguidos comem três frutas.
func _test_eat() -> void:
	_empty_bag()
	var berry := Catalog.get_item(&"red_berry")
	_player.inventory.add_item(berry, 3)
	_player.needs.hunger = 20.0
	_player.needs.thirst = 20.0
	for i in 3:
		_player.needs.request_use(berry)
	_check(_player.inventory.get_amount(berry) == 0, "3 cliques, 3 frutas (sobrou %d)" % _player.inventory.get_amount(berry))


func _test_texts() -> void:
	var file := FileAccess.open("res://data/traducoes/texts.csv", FileAccess.READ)
	_check(not "cocho" in file.get_as_text().to_lower(), "a interface só diz comedouro")


func _empty_bag() -> void:
	var items := _player.inventory.get_items()
	for item: ItemData in items:
		_player.inventory.spend({item: items[item]})


func _aim(point: Vector3) -> void:
	var rig := _player.get_node("CameraRig") as CameraRig
	var arm := rig.get_node("SpringArm3D") as SpringArm3D
	for i in 6:
		var to := point - rig.get_camera_position()
		var forward := rig.get_forward()
		rig.rotation.y += wrapf(atan2(-to.x, -to.z) - atan2(-forward.x, -forward.z), -PI, PI)
		arm.rotation.x += atan2(to.y, Vector2(to.x, to.z).length()) - atan2(forward.y, Vector2(forward.x, forward.z).length())
		rig.force_update_transform()
		arm.force_update_transform()


func _give(id: StringName, amount: int) -> void:
	_player.inventory.add_item(Catalog.get_item(id), amount)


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
	_world = current_scene as Node3D
	for node: Node in _world.get_node("Dinos").get_children():
		node.free()
	for node: Node in _world.get_node("Trees").get_children():
		node.free()
	_player = get_first_node_in_group(&"players") as Player
	_player.activity.connect(func(_kind: StringName, key: String, _arg: String) -> void: _logs.append(key))
	await _frames(3)
