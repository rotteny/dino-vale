extends SceneTree
## Ração na bolsa e filhote que come da própria bolsa (bloco 228): a ração da dieta entra na
## bolsa e é comida na ordem do cocho; o filhote nasce com os 4 espaços, o peso cresce com o
## tamanho (mínimo 3 kg), ele cresce até adulto comendo da bolsa sem perder vida, perde sem
## comida, ainda come na mão e do Parasauro, a tela do dino abre a bolsa e o save a guarda.
## godot --headless --fixed-fps 60 --path <worktree> -s tests/baby_bag_test.gd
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
	await _ration(&"triceratops", &"ration_herbivore", &"ration_carnivore")
	await _ration(&"deinonychus", &"ration_carnivore", &"ration_herbivore")
	var species_count := 0
	for file in DirAccess.get_files_at("res://data/especies"):
		if file.ends_with(".tres"):
			species_count += 1
			await _grows((load("res://data/especies/" + file) as DinoSpecies).id)
	_check(species_count == 13, "13 espécies conferidas (%d)" % species_count)
	await _starves()
	await _real_physics()
	await _capacity()
	await _hand_and_para()
	await _screen()
	await _save()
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


func _clear() -> void:
	for node: Node in _world.get_node("Dinos").get_children():
		node.free()
	_inventory.load_save_data({})


## Um dino domado do jogador, parado ao lado dele; `newborn` o põe recém-nascido.
func _make(id: StringName, newborn: bool, side: float = 2.5) -> Dino:
	var at := _player.global_position + Vector3(side, 0.3, 0.0)
	var dino := _world.call("spawn_dino_by_id", id, 1, Transform3D(Basis.IDENTITY, at)) as Dino
	await _frames(3)
	dino.set_physics_process(false)
	dino.taming.adopt(_player.player_name)
	dino.food = dino.species.max_food
	if newborn:
		dino.growth_age = 0.0
		dino._refresh_growth_body()
	_player.global_position = dino.global_position + Vector3(2.0, 0.0, 0.0)
	await _frames(1)
	return dino


## Segundos de fome, crescimento e estrago, sem esperar quadros. Devolve a menor vida vista.
func _live(dino: Dino, seconds: int) -> float:
	var lowest := dino.health.get_health()
	for i in seconds:
		dino.bag.tick(1.0)
		dino._process_hunger(1.0)
		dino._process_growth(1.0)
		lowest = minf(lowest, dino.health.get_health())
	return lowest


func _ration(id: StringName, own_id: StringName, other_id: StringName) -> void:
	_clear()
	var dino: Dino = await _make(id, false)
	var own := Catalog.get_item(own_id)
	var food: ItemData = dino.species.diet_foods[0]
	_inventory.add_item(own, 3)
	_inventory.add_item(Catalog.get_item(other_id), 1)
	dino.bag.request_open()
	dino.bag.request_move(String(own_id), 3, true)
	dino.bag.request_move(String(other_id), 1, true)
	dino.bag.request_close()
	_check(dino.bag.get_amount(own) == 3 and dino.bag.get_amount(Catalog.get_item(other_id)) == 0,
			"%s: a bolsa aceita a ração da dieta e recusa a outra" % id)
	dino.bag.add(food, 1)
	dino.food = 0.0
	dino._process_hunger(Dino.FEED_CHECK_SECONDS)
	_check(dino.bag.get_amount(food) == 0 and dino.bag.get_amount(own) == 3,
			"%s: a comida da dieta vem antes da ração, como no cocho" % id)
	dino.food = 0.0
	dino._process_hunger(Dino.FEED_CHECK_SECONDS)
	_check(dino.bag.get_amount(own) == 2 and is_equal_approx(dino.food, own.food_value),
			"%s: só com ração, come a ração (%.0f de comida)" % [id, dino.food])
	dino.food = dino.species.max_food - 1.0
	dino._process_hunger(Dino.FEED_CHECK_SECONDS)
	_check(dino.bag.get_amount(own) == 2, "%s: sem fome não gasta ração" % id)


## Recém-nascido, com um tipo de comida na bolsa, até adulto; o dono só repõe quando ela acaba
## (desde o bloco 232 quem cresce gasta mais, e a bolsinha do Comp não leva tudo de uma vez).
func _grows(id: StringName) -> void:
	_clear()
	var dino: Dino = await _make(id, true)
	var food: ItemData = dino.species.diet_foods[0]
	var stored := dino.bag.add(food, 1000)
	var capacity := dino.bag.get_capacity()
	dino.food = 5.0
	var health := dino.health.get_health()
	var lowest := health
	var refills := 0
	for i in int(Dino.ADULT_SECONDS) + 60:
		if dino.bag.get_amount(food) == 0 and not dino.is_adult():
			dino.bag.add(food, 1000)
			refills += 1
		lowest = minf(lowest, _live(dino, 1))
	_check(dino.bag.get_total_slots() == 4 and dino.is_adult() and lowest >= health and dino.food > 0.0,
			"%s: nasce com %d espaços e %.1f kg, leva %d x %s e vira adulto sem perder vida (%.0f de %.0f, %d reposições)"
			% [id, dino.bag.get_total_slots(), capacity, stored, food.id, lowest, health, refills])


func _starves() -> void:
	_clear()
	var dino: Dino = await _make(&"dodo", true)
	dino.food = 5.0
	var health := dino.health.get_health()
	_live(dino, int(Dino.ADULT_SECONDS))
	_check(dino.food <= 0.0 and dino.health.get_health() < health,
			"filhote sem comida perde vida (%.1f de %.1f)" % [dino.health.get_health(), health])


## Pela física de verdade (sem chamar as funções de fome).
func _real_physics() -> void:
	_clear()
	var dino: Dino = await _make(&"triceratops", true)
	var food := Catalog.get_item(&"red_berry")
	dino.bag.add(food, 3)
	dino.food = 2.0
	dino.set_physics_process(true)
	await _frames(150)
	# Cabem 20 no recém-nascido: come duas frutas (2 + 8 + 8) e guarda a terceira.
	_check(dino.bag.get_amount(food) == 1 and dino.food > 15.0,
			"filhote com a própria física come da bolsa sozinho (comida %.0f, sobram %d)" % [dino.food, dino.bag.get_amount(food)])


func _capacity() -> void:
	_clear()
	var dino: Dino = await _make(&"triceratops", true)
	var full := DinoStats.get_bag_capacity(dino.species, dino.genes)
	_check(is_equal_approx(dino.bag.get_capacity(), full * Dino.BABY_SCALE),
			"filhote de Trike: %.1f kg de %.0f" % [dino.bag.get_capacity(), full])
	dino.growth_age = Dino.ADULT_SECONDS * 0.5
	dino._refresh_growth_body()
	_check(is_equal_approx(dino.bag.get_capacity(), full * dino.get_growth_scale()) and dino.bag.get_capacity() > full * 0.6,
			"jovem carrega mais: %.1f kg" % dino.bag.get_capacity())
	dino.growth_age = Dino.ADULT_SECONDS
	dino._refresh_growth_body()
	_check(is_equal_approx(dino.bag.get_capacity(), full), "adulto carrega tudo")
	var small: Dino = await _make(&"compsognathus", true, -2.5)
	_check(is_equal_approx(small.bag.get_capacity(), DinoBag.MIN_YOUNG_CAPACITY),
			"filhote pequeno fica no mínimo: %.1f kg" % small.bag.get_capacity())


func _hand_and_para() -> void:
	_clear()
	var baby: Dino = await _make(&"triceratops", true)
	var food: ItemData = baby.species.diet_foods[0]
	baby.food = 10.0
	_inventory.add_item(food, 1)
	_check(baby.request_hand_feed(_player) == "" and baby.food > 10.0 and _inventory.get_amount(food) == 0,
			"a mão ainda alimenta o filhote (comida %.0f)" % baby.food)
	var para: Dino = await _make(&"parasaurolophus", false, -2.5)
	para.global_position = baby.global_position + Vector3(2.0, 0.0, 0.0)
	var carer := para.find_children("*", "Caretaker", true, false)[0] as Caretaker
	carer.set_physics_process(false)
	para.bag.add(food, 1)
	baby.food = 4.0
	var xp := para.genes.xp
	carer.feed_tick()
	_check(para.bag.get_amount(food) == 0 and baby.food > 4.0 and para.genes.xp > xp,
			"o Parasauro ainda alimenta e ganha XP (xp %d -> %d)" % [xp, para.genes.xp])


func _screen() -> void:
	_clear()
	var dino: Dino = await _make(&"triceratops", true)
	var berry := Catalog.get_item(&"red_berry")
	_inventory.add_item(berry, 5)
	var screen := root.find_children("*", "DinoScreen", true, false)[0] as DinoScreen
	_check(screen.open_for(dino), "abre a tela do filhote")
	await _frames(10)
	var panel := screen.get_bag_panel()
	_check(panel.visible and "0/4" in panel.get_weight_text(), "a tela mostra a bolsa do filhote: %s" % panel.get_weight_text())
	dino.bag.request_move(String(berry.id), 5, true)
	await _frames(5)
	_check(dino.bag.get_amount(berry) == 5 and "1/4" in panel.get_weight_text(),
			"a troca põe as frutas na bolsa: %s" % panel.get_weight_text())
	screen.close()
	await _frames(3)


func _save() -> void:
	_clear()
	var dino: Dino = await _make(&"dodo", true)
	var berry := Catalog.get_item(&"red_berry")
	var ration := Catalog.get_item(&"ration_herbivore")
	dino.bag.add(berry, 10)
	dino.bag.add(ration, 2)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(dino.get_save_data()))
	_clear()
	var loaded: Dino = await _make(&"dodo", false)
	loaded.load_save_data(saved)
	_check(loaded.get_growth_stage() == Dino.GrowthStage.BABY and loaded.bag.get_amount(berry) == 10
			and loaded.bag.get_amount(ration) == 2 and loaded.bag.get_total_slots() == 4,
			"save do filhote: volta filhote com %d frutas e %d rações" % [loaded.bag.get_amount(berry), loaded.bag.get_amount(ration)])
