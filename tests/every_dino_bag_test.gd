extends SceneTree
## Todo dino tem bolsa (bloco 222): para cada espécie de data/especies, o domado tem espaços,
## o dono põe a comida da dieta pelo pedido da bolsa e o dino come dela com fome. O dodô com
## comida na bolsa não perde vida de fome, e a tela do dino (E) mostra a bolsa do dodô e do
## Therizino.
## godot --headless --fixed-fps 60 --path <worktree> -s tests/every_dino_bag_test.gd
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
	var species_count := 0
	for file in DirAccess.get_files_at("res://data/especies"):
		if file.ends_with(".tres"):
			species_count += 1
			await _species((load("res://data/especies/" + file) as DinoSpecies).id)
	_check(species_count == 13, "13 espécies conferidas (%d)" % species_count)
	await _dodo_survives()
	for id: StringName in [&"dodo", &"therizinosaurus"]:
		await _screen(id)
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
	for node: Node in _world.get_node("Dinos").get_children():
		node.free()
	_player = get_first_node_in_group(&"players") as Player
	_inventory = _player.inventory
	_inventory.set_physics_process(false)
	await _frames(3)


## Um dino adulto domado do jogador, parado ao lado dele.
func _make(id: StringName) -> Dino:
	for node: Node in _world.get_node("Dinos").get_children():
		node.free()
	_inventory.load_save_data({})
	var at := _player.global_position + Vector3(2.5, 0.3, 0.0)
	var dino := _world.call("spawn_dino_by_id", id, 1, Transform3D(Basis.IDENTITY, at)) as Dino
	await _frames(3)
	dino.set_physics_process(false)
	dino.taming.adopt(_player.player_name)
	_player.global_position = dino.global_position + Vector3(2.0, 0.0, 0.0)
	await _frames(1)
	return dino


func _species(id: StringName) -> void:
	var dino: Dino = await _make(id)
	if dino.bag == null:
		_check(false, "%s: sem bolsa" % id)
		return
	_check(dino.bag.get_total_slots() >= 4 and dino.bag.get_capacity() > 0.0,
			"%s: %d espaços, %.0f kg" % [id, dino.bag.get_total_slots(), dino.bag.get_capacity()])
	dino.bag.request_open()
	var refused: Array = []
	var not_eaten: Array = []
	for food: ItemData in dino.species.diet_foods:
		_inventory.load_save_data({})
		_inventory.add_item(food, 1)
		dino.bag.request_move(String(food.id), 1, true)
		if dino.bag.get_amount(food) != 1:
			refused.append(food.id)
			continue
		dino.food = 0.0
		dino._process_hunger(Dino.FEED_CHECK_SECONDS)
		if dino.bag.get_amount(food) != 0 or dino.food <= 0.0:
			not_eaten.append(food.id)
			dino.bag.remove(food, 1)
	dino.bag.request_close()
	_check(refused.is_empty(), "%s: o dono põe a dieta toda na bolsa (recusados %s)" % [id, refused])
	_check(not_eaten.is_empty(), "%s: com fome, come da bolsa (não comidos %s)" % [id, not_eaten])


## Uma hora de jogo com o dodô andando pela própria física: barriga quase vazia e frutas na bolsa.
func _dodo_survives() -> void:
	var dino: Dino = await _make(&"dodo")
	var berry := Catalog.get_item(&"red_berry")
	_check(dino.bag.add(berry, 30) == 30, "dodô: leva 30 frutas")
	dino.food = 0.5
	var health: float = dino.health.get_health()
	for i in 3600:
		dino._process_hunger(1.0)
	_check(dino.food > 0.0 and dino.health.get_health() >= health,
			"dodô: 1 h com comida na bolsa sem perder vida (comida %.0f, vida %.1f de %.1f)"
			% [dino.food, dino.health.get_health(), health])
	_check(dino.bag.get_amount(berry) < 30, "dodô: gastou %d frutas" % (30 - dino.bag.get_amount(berry)))
	# Sem comida a fome volta a tirar vida: prova que a conta acima não passou à toa.
	dino.bag.remove(berry, 30)
	dino.food = 0.0
	dino._process_hunger(60.0)
	_check(dino.health.get_health() < health, "dodô: sem comida perde vida")


func _screen(id: StringName) -> void:
	var dino: Dino = await _make(id)
	var berry := Catalog.get_item(&"red_berry")
	_inventory.add_item(berry, 5)
	var screen := root.find_children("*", "DinoScreen", true, false)[0] as DinoScreen
	_check(screen.open_for(dino), "%s: abre a tela do dino" % id)
	await _frames(10)
	var panel := screen.get_bag_panel()
	_check(panel.visible and "0/4" in panel.get_weight_text(), "%s: a tela mostra a bolsa: %s" % [id, panel.get_weight_text()])
	dino.bag.request_move(String(berry.id), 5, true)
	await _frames(5)
	_check(dino.bag.get_amount(berry) == 5 and "1/4" in panel.get_weight_text(),
			"%s: a troca põe as frutas na bolsa: %s" % [id, panel.get_weight_text()])
	screen.close()
