extends SceneTree
## Porrete (bloco 245): receita na mochila, pouco dano (real) e torpor, dodô desmaia em poucos
## golpes, grande quase não sente, dodô acordado não doma comendo e desmaiado doma.
## godot --headless --fixed-fps 60 --path <worktree> -s tests/club_test.gd
## (use APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados.)

const ErrorCounter = preload("res://tests/error_counter.gd")

## Canto plano e livre do mapa de teste.
const BASE := Vector3(30.0, 0.0, 30.0)
const MAX_HITS: int = 40

var _checks: int = 0
var _fails: int = 0
var _errors := ErrorCounter.new()
var _world: Node3D
var _player: Player
var _club: ItemData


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
	current_scene.get_node("%TestWorldCheck").button_pressed = true
	current_scene.get_node("%AloneButton").pressed.emit()
	await _frames(30)
	_world = current_scene as Node3D
	for node: Node in _world.get_node("Dinos").get_children():
		node.free()
	for group: StringName in [&"trees", &"rocks", &"ore_veins", Bush.BUSHES_GROUP]:
		for node: Node in get_nodes_in_group(group):
			node.free()
	_player = get_first_node_in_group(&"players") as Player
	_player.global_position = BASE + Vector3.UP * 0.1
	await _frames(20)
	_club = Catalog.find_item(&"club")

	await _test_recipe()
	await _test_one_hit()
	await _test_dodo_levels()
	await _test_weak_dodo_dies()
	await _test_big_dinos()
	await _test_taming(1)
	await _test_taming(30)
	await _test_hold()

	root.get_node("Network").leave()
	for i in 20:
		await process_frame
	_check(_errors.count == 0, "sem erros de script (%d)" % _errors.count)
	print("FINAL club checks=%d fails=%d" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)


func _spawn(id: StringName, level: int) -> Dino:
	var at := Transform3D(Basis(), BASE + Vector3(0.0, 0.1, 12.0))
	var dino := _world.spawn_dino_by_id(id, level, at) as Dino
	await _frames(10)
	return dino


## Um golpe pelo caminho do jogo, com o dino posto na frente e sem esperar a recarga.
func _hit(dino: Dino) -> void:
	_player.stamina.set_fraction(1.0)
	_player.global_position = BASE + Vector3.UP * 0.1
	var at := _player.global_position + _player.get_facing() * (0.9 + dino.species.body_radius)
	dino.global_position = at
	await _frames(1)
	dino.global_position = at
	_player.melee_attack._cooldown_left = 0.0
	_player.melee_attack._server_cooldown_left = 0.0
	_player.melee_attack.attack()


## Golpes até desmaiar ou morrer.
func _beat(dino: Dino) -> int:
	var hits := 0
	while hits < MAX_HITS and not dino.health.is_dead() and not dino.taming.is_asleep():
		await _hit(dino)
		hits += 1
	return hits


func _test_recipe() -> void:
	var recipe := Catalog.find_recipe_for(_club)
	var wood := Catalog.find_item(&"wood")
	var fiber := Catalog.find_item(&"fiber")
	_check(recipe != null and recipe.requires_station == &"" and recipe.ingredients.size() == 2
			and recipe.ingredients[wood] == 3 and recipe.ingredients[fiber] == 2, "receita: 3 madeira + 2 fibra, sem bancada")
	_check(_club.max_stack == 1 and _club.is_tool() and _club.tool_yields.is_empty(), "não empilha, não coleta")
	_check(tr(_club.name_key) != _club.name_key and ItemIcons.get_art(_club) != null, "nome traduzido e ícone")
	_check(_club.tool_damage == 5.0 and _club.tool_stamina == 4.0, "dano 5 (metade do soco), Vigor 4")
	_player.inventory.add_item(wood, 3)
	_player.inventory.add_item(fiber, 2)
	_player.crafter.craft(recipe)
	await _frames(3)
	_check(_player.inventory.get_amount(_club) == 1, "fabricado na mochila")
	_player.hotbar.equip_tool(_club)
	await _frames(3)
	_check(_player.hotbar.get_equipped_tool() == _club, "equipado")


func _test_one_hit() -> void:
	var dino := await _spawn(&"dodo", 1)
	var health := dino.health.get_health()
	await _hit(dino)
	_check(absf(health - dino.health.get_health() - 5.0) < 0.2, "dano do golpe: %.2f" % (health - dino.health.get_health()))
	_check(absf(_player.stamina.get_fraction() - 1.0 + 4.0 / _player.stamina.max_stamina) < 0.005, "gasta 4 de Vigor")
	_check(absf(dino.taming.get_torpor_fraction() - 8.0 / 15.0) < 0.01, "torpor 8 de 15: %.2f" % dino.taming.get_torpor_fraction())
	var punched := false
	for sound: AudioStreamPlayer3D in _player._hit_effects.get_active_sounds():
		for variant in HitSounds.VARIANTS:
			punched = punched or sound.stream == HitSounds.get_stream(HitSounds.PUNCH, HitSounds.size_for_species(&"dodo"), variant)
	_check(punched, "som de golpe abafado na carne")
	dino.free()


func _test_dodo_levels() -> void:
	var total := 0
	var all_ok := true
	var levels: Array[int] = [1, 5, 10, 15, 20, 25, 30]
	for level in levels:
		var dino := await _spawn(&"dodo", level)
		var hits := await _beat(dino)
		total += hits
		print("  dodô nível %d: %d golpes, vida %.0f%%" % [level, hits, dino.health.get_fraction() * 100.0])
		all_ok = all_ok and dino.taming.is_asleep() and not dino.health.is_dead() and hits >= 2 and hits <= 6
		if level == 15:
			_check(hits >= 4 and hits <= 6, "nível médio desmaia em %d golpes" % hits)
		dino.free()
	_check(all_ok, "dodô de vida cheia desmaia sem morrer do nível 1 ao 30 (média %.1f golpes)" % (float(total) / levels.size()))


func _test_weak_dodo_dies() -> void:
	var dino := await _spawn(&"dodo", 15)
	dino.health.take_damage(dino.health.get_health() - 8.0, null)
	var hits := await _beat(dino)
	_check(dino.health.is_dead() and not dino.taming.is_asleep() and hits == 2, "vida baixa: morre em %d golpes, sem desmaiar" % hits)
	dino.free()


func _test_big_dinos() -> void:
	for id: StringName in [&"parasaurolophus", &"triceratops", &"tyrannosaurus"]:
		var dino := await _spawn(id, 1)
		for i in 10:
			await _hit(dino)
		_check(dino.health.get_fraction() < 1.0 and not dino.taming.is_asleep() and dino.taming.get_torpor_fraction() < 0.02,
				"%s: 10 golpes, torpor %.2f%%" % [id, dino.taming.get_torpor_fraction() * 100.0])
		dino.free()
		_player.health.heal(1000.0)


func _test_taming(level: int) -> void:
	var berry := Catalog.find_item(&"red_berry")
	_player.inventory.add_item(berry, 20)
	var dino := await _spawn(&"dodo", level)
	var had := _player.inventory.get_amount(berry)
	_check(not dino.species.passive_taming and not dino.taming.can_take_food() and not dino.taming.feed(_player)
			and _player.inventory.get_amount(berry) == had and dino._interaction.collision_layer == 0,
			"nível %d acordado: não come nem oferece [E]" % level)
	await _beat(dino)
	_check(dino.taming.is_asleep() and dino.taming.can_take_food(), "desmaiado pode comer")
	if level == 1:
		var effectiveness := dino.taming.get_effectiveness()
		await _hit(dino)
		_check(not dino.health.is_dead() and absf(effectiveness - dino.taming.get_effectiveness() - 0.15) < 0.001,
				"golpe no desmaiado tira 15% de eficiência")
	var meals := 0
	var frames := 0
	while not dino.taming.is_tamed() and dino.taming.is_asleep() and frames < 3600:
		meals += 1 if dino.taming.feed(_player) else 0
		await _frames(1)
		frames += 1
	_check(dino.taming.is_tamed() and dino.taming.is_owned_by(_player),
			"nível %d desmaiado doma: %d frutas em %.0f s, um só nocaute" % [level, meals, frames / 60.0])
	dino.free()


## Segurar o botão repete o golpe (bloco 231).
func _test_hold() -> void:
	var count := [0]
	var on_swung := func() -> void: count[0] += 1
	_player.stamina.set_fraction(1.0)
	_player.melee_attack.swung.connect(on_swung)
	var event := InputEventAction.new()
	event.action = &"attack"
	event.pressed = true
	Input.parse_input_event(event)
	await _frames(150)
	event = InputEventAction.new()
	event.action = &"attack"
	Input.parse_input_event(event)
	var held: int = count[0]
	await _frames(90)
	_player.melee_attack.swung.disconnect(on_swung)
	_check(held >= 4 and count[0] == held, "segurando repete (%d golpes) e para ao soltar" % held)
