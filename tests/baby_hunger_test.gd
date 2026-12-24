extends SceneTree
## Fome do filhote (bloco 232): o teto da barriga cresce com a idade (20% ao nascer, 100% no
## adulto) e o gasto é maior (3x ao nascer, 1x no adulto); sem comida o recém-nascido morre em
## ~20 min (bloco 234), com comida na bolsa (mesmo só carne ou só ração) ou com um Parasauro
## cuidador com comida sobrevive, o adulto não muda, e o teto vale na mão, no save, no cliente e
## na tela.
## godot --headless --fixed-fps 60 --path <worktree> -s tests/baby_hunger_test.gd
## (use APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados.)

const ErrorCounter = preload("res://tests/error_counter.gd")

var _checks: int = 0
var _fails: int = 0
var _errors := ErrorCounter.new()
var _world: Node3D
var _player: Player
var _inventory: Inventory
## Quando o recém-nascido sozinho e sem comida morreu, em segundos.
var _alone_died_at: int = -1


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
	await _capacity_by_age()
	await _newborn_dies_without_food()
	await _newborn_with_empty_carer()
	await _newborn_with_one_food()
	await _newborn_with_carer()
	await _adult_unchanged()
	await _hand()
	await _save_and_net()
	await _screen()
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


func _set_age(dino: Dino, age: float) -> void:
	dino.growth_age = age
	dino._refresh_growth_body()


func _capacity_by_age() -> void:
	_clear()
	var dino: Dino = await _make(&"triceratops", true)
	var full := dino.species.max_food
	_check(is_equal_approx(dino.get_food_capacity(), full * 0.2) and is_equal_approx(dino.get_hunger_mult(), 3.0),
			"recém-nascido: cabe %.0f de %.0f e gasta %.1fx" % [dino.get_food_capacity(), full, dino.get_hunger_mult()])
	var last_capacity := 0.0
	var last_mult := 10.0
	var steady := true
	for step in 7:
		_set_age(dino, Dino.ADULT_SECONDS * step / 6.0)
		steady = steady and dino.get_food_capacity() > last_capacity and dino.get_hunger_mult() < last_mult
		last_capacity = dino.get_food_capacity()
		last_mult = dino.get_hunger_mult()
	_check(steady and is_equal_approx(last_capacity, full) and is_equal_approx(last_mult, 1.0),
			"o teto só sobe e o gasto só cai, até %.0f e %.1fx no adulto" % [last_capacity, last_mult])
	var born := _world.call("spawn_dino_by_id", &"dodo", 1, Transform3D(Basis.IDENTITY, _player.global_position)) as Dino
	born.set_physics_process(false)
	born.birth_data = {"owner": _player.player_name}
	_set_age(born, 0.0)
	born._adopt_newborn()
	_check(is_equal_approx(born.food, born.species.max_food * 0.2), "nasce com a barriga no teto: %.0f" % born.food)


func _newborn_dies_without_food() -> void:
	_clear()
	var dino: Dino = await _make(&"dodo", true)
	dino.food = dino.get_food_capacity()
	_check(is_equal_approx(dino.get_starve_per_minute(), 0.05), "recém-nascido perde 5% por minuto de barriga vazia")
	var empty_at := -1
	var died_at := -1
	for i in int(Dino.ADULT_SECONDS):
		_live(dino, 1)
		if empty_at < 0 and dino.food <= 0.0:
			empty_at = i + 1
		if dino.health.is_dead():
			died_at = i + 1
			break
	_alone_died_at = died_at
	var starving := (died_at - empty_at) / 60.0
	_check(died_at > 0 and starving > 18.0 and starving < 23.0 and not dino.is_adult(),
			"sem comida morre: barriga vazia aos %d s, morre aos %d s (%.1f min de fome)" % [empty_at, died_at, starving])


## Parasauro ao lado sem comida em lugar nenhum: não ajuda, o filhote morre como o sozinho.
func _newborn_with_empty_carer() -> void:
	_clear()
	var baby: Dino = await _make(&"dodo", true)
	var carer_dino: Dino = await _make(&"parasaurolophus", false, -2.5)
	carer_dino.global_position = baby.global_position + Vector3(3.0, 0.0, 0.0)
	var carer := carer_dino.find_children("*", "Caretaker", true, false)[0] as Caretaker
	carer.set_physics_process(false)
	baby.food = baby.get_food_capacity()
	var xp := carer_dino.genes.xp
	var died_at := -1
	var helped := false
	for i in int(Dino.ADULT_SECONDS):
		carer._physics_process(1.0)
		_live(baby, 1)
		helped = helped or carer.holds(baby) or baby.is_cared or baby.get_care_multiplier() > 1.0
		if baby.health.is_dead():
			died_at = i + 1
			break
	_check(not helped and carer_dino.genes.xp == xp,
			"Parasauro sem comida: nunca há bônus, \"+\" nem XP")
	_check(died_at > 0 and absi(died_at - _alone_died_at) <= 1 and not baby.is_adult(),
			"morre como sozinho: aos %d s (sozinho: %d s)" % [died_at, _alone_died_at])
	await _empty_carer_does_not_block()


## O cuidador vazio não toma o lugar do que tem comida, e a barriga vazia corta o bônus.
func _empty_carer_does_not_block() -> void:
	_clear()
	var baby: Dino = await _make(&"triceratops", true)
	var carers: Array[Caretaker] = []
	for side: float in [-2.5, -4.0]:
		var para: Dino = await _make(&"parasaurolophus", false, side)
		para.global_position = baby.global_position + Vector3(-side, 0.0, 0.0)
		carers.append(para.find_children("*", "Caretaker", true, false)[0] as Caretaker)
		carers.back().set_physics_process(false)
	carers[0].tick()
	carers[1].dino.bag.add(baby.species.diet_foods[0], 5)
	carers[1].tick()
	baby.food = baby.get_food_capacity()
	_check(not carers[0].holds(baby) and carers[1].holds(baby) and baby.get_care_multiplier() > 1.0,
			"o Parasauro com comida cuida, mesmo com um vazio por perto")
	baby.food = 0.0
	_check(is_equal_approx(baby.get_care_multiplier(), 1.0), "de barriga vazia não há bônus")


## Sem comida na própria bolsa, o Parasauro ao lado (com comida na dele) mantém o filhote.
func _newborn_with_carer() -> void:
	_clear()
	var baby: Dino = await _make(&"triceratops", true)
	var carer_dino: Dino = await _make(&"parasaurolophus", false, -2.5)
	carer_dino.global_position = baby.global_position + Vector3(3.0, 0.0, 0.0)
	var carer := carer_dino.find_children("*", "Caretaker", true, false)[0] as Caretaker
	carer.set_physics_process(false)
	var food: ItemData = baby.species.diet_foods[0]
	var stored := carer_dino.bag.add(food, 1000)
	baby.food = baby.get_food_capacity()
	var health := baby.health.get_health()
	var lowest := health
	var age := baby.growth_age
	var grown := 0.0
	for i in 1500:
		carer._physics_process(1.0)
		carer_dino.bag.tick(1.0)
		lowest = minf(lowest, _live(baby, 1))
		if i == 599:
			grown = baby.growth_age - age
	_check(grown > 600.0 * 1.4, "com comida o cuidado acelera o crescimento: idade %.0f s em 600 s" % grown)
	_check(stored > 0 and not baby.health.is_dead() and lowest >= health and carer_dino.bag.get_amount(food) < stored,
			"com o Parasauro e comida: 25 min sem perder vida (deu %d %s)" % [stored - carer_dino.bag.get_amount(food), food.id])


## Só um tipo de comida na bolsa, do nascimento ao adulto, sem perder vida.
func _newborn_with_one_food() -> void:
	for case: Array in [[&"deinonychus", &"meat"], [&"triceratops", &"ration_herbivore"], [&"dodo", &"red_berry"]]:
		_clear()
		var dino: Dino = await _make(case[0], true)
		var item := Catalog.get_item(case[1])
		var stored := dino.bag.add(item, 1000)
		dino.food = dino.get_food_capacity()
		var health := dino.health.get_health()
		var lowest := health
		var over := false
		for i in int(Dino.ADULT_SECONDS) + 60:
			lowest = minf(lowest, _live(dino, 1))
			over = over or dino.food > dino.get_food_capacity() + 0.001
		_check(dino.is_adult() and lowest >= health and not over,
				"%s só com %s: vira adulto sem perder vida nem passar do teto (levou %d, sobra %d)"
				% [case[0], case[1], stored, dino.bag.get_amount(item)])


func _adult_unchanged() -> void:
	_clear()
	var dino: Dino = await _make(&"triceratops", false)
	var full := dino.species.max_food
	_live(dino, 240)
	_check(is_equal_approx(dino.get_food_capacity(), full) and is_equal_approx(dino.get_hunger_mult(), 1.0)
			and absf(full - dino.food - full / dino.species.food_seconds * 240.0) < 0.01,
			"adulto igual a antes: cabe %.0f e gastou %.1f em 4 min" % [dino.get_food_capacity(), full - dino.food])
	var meat := Catalog.get_item(&"meat")
	dino.food = full - meat.food_value + 1.0
	var refused := not BagMeal.fits(dino, meat)
	dino.food = full - meat.food_value
	_check(refused and BagMeal.fits(dino, meat), "adulto só come o que cabe inteiro")
	dino.food = 0.0
	var health := dino.health.get_health()
	for i in 60:
		dino._process_hunger(1.0)
		dino.food = 0.0
	var lost := (health - dino.health.get_health()) / dino.health.max_health
	_check(is_equal_approx(dino.get_starve_per_minute(), dino.species.starve_per_minute) and absf(lost - 0.01) < 0.0005,
			"adulto faminto perde %.1f%% por minuto, como antes" % (lost * 100.0))


func _hand() -> void:
	_clear()
	var baby: Dino = await _make(&"triceratops", true)
	var food: ItemData = baby.species.diet_foods[0]
	_inventory.add_item(food, 2)
	baby.food = baby.get_food_capacity()
	_check(baby.request_hand_feed(_player) == "NOTICE_FEED_FULL" and _inventory.get_amount(food) == 2,
			"no teto a mão recusa (barriga cheia)")
	baby.food = 2.0
	_check(baby.request_hand_feed(_player) == "" and is_equal_approx(baby.food, baby.get_food_capacity()),
			"a mão enche só até o teto: %.0f" % baby.food)


func _save_and_net() -> void:
	_clear()
	var dino: Dino = await _make(&"dodo", true)
	dino.food = 13.0
	var saved: Dictionary = JSON.parse_string(JSON.stringify(dino.get_save_data()))
	_clear()
	var loaded: Dino = await _make(&"dodo", false)
	loaded.load_save_data(saved)
	_check(is_equal_approx(loaded.food, 13.0) and is_equal_approx(loaded.get_food_capacity(), loaded.species.max_food * 0.2),
			"save: volta com %.0f de %.0f" % [loaded.food, loaded.get_food_capacity()])
	saved["food"] = 100.0
	loaded.load_save_data(saved)
	_check(is_equal_approx(loaded.food, loaded.get_food_capacity()), "save antigo de barriga cheia cai no teto: %.0f" % loaded.food)
	loaded.net_growth = 90
	_check(is_equal_approx(loaded.get_food_capacity(), loaded.species.max_food * 0.6),
			"o cliente tira o teto da idade que vem pela rede: %.0f" % loaded.get_food_capacity())


func _screen() -> void:
	_clear()
	var dino: Dino = await _make(&"triceratops", true)
	dino.food = 15.0
	var card := root.find_children("*", "DinoCard", true, false)[0] as DinoCard
	card.bind_dino(dino)
	var interaction := dino.find_children("*", "DinoInteraction", true, false)[0] as DinoInteraction
	var line: String = interaction._get_food_line()
	_check("15%" in line and "20%" in line, "o aviso mostra o teto: %s" % line)
	var texts := card.get_food_bar().find_children("*", "Label", true, false)
	_check(texts.size() == 1 and (texts[0] as Label).text == "15/20", "o cartão mostra 15/20")
	_set_age(dino, Dino.ADULT_SECONDS)
	dino.food = 80.0
	card.refresh()
	line = interaction._get_food_line()
	_check("80%" in line and not "100%" in line and (texts[0] as Label).text == "80", "adulto como antes: %s" % line)
	card.bind_dino(null)
