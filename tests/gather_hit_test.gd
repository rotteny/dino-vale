extends SceneTree
## Coleta por golpe (bloco 224): 1 madeira e 1 pedra por golpe de ferramenta no ritmo do
## ataque (ferro: 2), carcaça a cada golpe com a maioria do tipo da ferramenta e arbusto
## arrancado pelo golpe de dino. Bloco 231: Vigor por golpe (4, reforçada 3, ferro 2,5),
## botão seguro repete o golpe e a madeira pesa a metade na bolsa do Stego.
## godot --headless --fixed-fps 60 --path <worktree> -s tests/gather_hit_test.gd
## (use APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados.)

const ErrorCounter = preload("res://tests/error_counter.gd")

## Canto plano e livre do mapa de teste.
const BASE := Vector3(30.0, 0.0, 30.0)

var _checks: int = 0
var _fails: int = 0
var _errors := ErrorCounter.new()
var _world: Node3D
var _player: Player


func _initialize() -> void:
	OS.add_logger(_errors)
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
	# Só o que o teste põe: nada de dino, árvore ou rocha do mapa no caminho do golpe.
	for node: Node in _world.get_node("Dinos").get_children():
		node.free()
	for group: StringName in [&"trees", &"rocks", &"ore_veins", Bush.BUSHES_GROUP]:
		for node: Node in get_nodes_in_group(group):
			node.free()
	_player = get_first_node_in_group(&"players") as Player
	_player.global_position = BASE + Vector3.UP * 0.1
	await _frames(20)

	var text := ItemText.describe(_item(&"axe"), _player.inventory, _player.equipment)
	_check(text.contains("1 ") and not text.contains("{") and not text.contains("INV_TOOL"), "texto do machado: %s" % text)
	await _test_trees()
	await _test_rocks()
	await _test_carcass()
	await _test_dino_bush()
	await _test_dino_tree()
	await _test_vigor()
	await _test_hold()
	await _test_grass()

	root.get_node("Network").leave()
	for i in 20:
		await process_frame
	_check(_errors.count == 0, "sem erros de script (%d)" % _errors.count)
	print("FINAL gather_hit checks=%d fails=%d" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)


func _item(id: StringName) -> ItemData:
	return Catalog.find_item(id)


func _have(id: StringName) -> int:
	return _player.inventory.get_amount(_item(id))


func _empty_pockets() -> void:
	for id: StringName in [&"wood", &"stone", &"meat", &"hide", &"fiber", &"thatch"]:
		if _have(id) > 0:
			_player.inventory.spend({_item(id): _have(id)} as Dictionary[ItemData, int])


func _equip(id: StringName) -> ItemData:
	var tool := _item(id)
	_player.inventory.add_item(tool, 1)
	_player.hotbar.equip_tool(tool)
	return tool


func _spawn(path: String, at: Vector3) -> Node3D:
	var node := (load(path) as PackedScene).instantiate() as Node3D
	node.position = at
	_world.add_child(node)
	return node


func _in_front(distance: float) -> Vector3:
	var at := _player.global_position + _player.get_facing() * distance
	at.y = 0.0
	return at


## Um golpe pelo caminho do jogo (Vigor e recarga) e a espera exata da recarga da ferramenta.
func _swing(tool: ItemData) -> void:
	_player.melee_attack.attack()
	await _frames(ceili(tool.tool_cooldown * Engine.physics_ticks_per_second) + 1)


func _rest() -> void:
	_player.stamina.set_fraction(1.0)


func _test_trees() -> void:
	print("-- árvore")
	for entry: Array in [[&"axe", 1], [&"axe_hardened", 1], [&"axe_iron", 2]]:
		var tool := _equip(entry[0])
		var per: int = entry[1]
		var tree := _spawn("res://scenes/mundo/tree.tscn", _in_front(1.3)) as ResourceNode
		await _frames(3)
		_empty_pockets()
		_rest()
		var gains: Array[int] = []
		var units: int = tree.max_reserve / tree.get_cost(_item(&"wood"))
		for i in units / per:
			var before := _have(&"wood")
			await _swing(tool)
			gains.append(_have(&"wood") - before)
		_check(gains.all(func(g: int) -> bool: return g == per), "%s: %d golpes, %d madeira em cada %s" % [tool.id, gains.size(), per, gains])
		_check(_have(&"wood") == units and not tree.is_harvestable(), "%s: a árvore acaba com as mesmas %d madeiras" % [tool.id, units])
		tree.free()
	_player.hotbar.unequip_tool()
	_check(_player.hotbar.get_equipped_tool() == null, "mão livre")
	var trunk := _spawn("res://scenes/mundo/tree.tscn", _in_front(1.3)) as ResourceNode
	await _frames(3)
	_empty_pockets()
	_rest()
	for i in 3:
		_player.melee_attack.attack()
		await _frames(40)
	_check(_have(&"wood") == 0 and trunk.reserve == trunk.max_reserve, "mão sem ferramenta não tira madeira")
	trunk.free()
	await _frames(60)


func _test_rocks() -> void:
	print("-- rocha")
	for entry: Array in [[&"pickaxe", 1], [&"pickaxe_hardened", 1], [&"pickaxe_iron", 2]]:
		var tool := _equip(entry[0])
		var per: int = entry[1]
		var rock := _spawn("res://scenes/mundo/rock.tscn", _in_front(1.5)) as ResourceNode
		await _frames(3)
		_empty_pockets()
		_rest()
		var gains: Array[int] = []
		var units := rock.max_reserve
		for i in units / per:
			var before := _have(&"stone")
			await _swing(tool)
			gains.append(_have(&"stone") - before)
		_check(gains.all(func(g: int) -> bool: return g == per), "%s: %d pedra por golpe %s" % [tool.id, per, gains])
		_check(_have(&"stone") == units and not rock.is_harvestable(), "%s: a rocha acaba com as mesmas %d pedras" % [tool.id, units])
		rock.free()


func _corpse() -> Dino:
	var dino := load("res://scenes/dinos/dino.tscn").instantiate() as Dino
	dino.species = load("res://data/especies/parasaurolophus.tres")
	dino.wild_level = 1
	# Longe o bastante para o corpo deitado não ficar debaixo do jogador.
	dino.position = _in_front(3.0)
	_world.get_node("Dinos").add_child(dino)
	dino.health.take_damage(100000.0, null)
	return dino


func _test_carcass() -> void:
	print("-- carcaça")
	for entry: Array in [[&"axe", &"hide", &"meat", 2, 1], [&"axe_iron", &"hide", &"meat", 4, 2],
			[&"pickaxe", &"meat", &"hide", 2, 1], [&"pickaxe_iron", &"meat", &"hide", 4, 2]]:
		var tool := _equip(entry[0])
		var main: StringName = entry[1]
		var other: StringName = entry[2]
		var body := _corpse()
		await _frames(30)
		_empty_pockets()
		_rest()
		var meat := body.carcass.meat_left
		var hide := body.carcass.hide_left
		await _swing(tool)
		var full_main := mini(entry[3], meat if main == &"meat" else hide)
		_check(_have(main) == full_main and _have(other) == mini(entry[4], full_main) and _have(main) > _have(other),
				"%s: 1º golpe %d %s e %d %s" % [tool.id, _have(main), main, _have(other), other])
		var swings := 1
		while is_instance_valid(body) and not body.is_queued_for_deletion() and body.carcass.has_stock() and swings < 8:
			var before := _have(&"meat") + _have(&"hide")
			await _swing(tool)
			swings += 1
			_check(_have(&"meat") + _have(&"hide") > before, "%s: o golpe %d também recolhe" % [tool.id, swings])
		_check(_have(&"meat") == meat and _have(&"hide") == hide,
				"%s: corpo inteiro em %d golpes (%d carne, %d couro)" % [tool.id, swings, _have(&"meat"), _have(&"hide")])
		if is_instance_valid(body):
			body.free()
		await _frames(2)


func _tamed(species: String, at: Vector3) -> Dino:
	var dino := load("res://scenes/dinos/dino.tscn").instantiate() as Dino
	dino.species = load("res://data/especies/%s.tres" % species)
	dino.wild_level = 1
	dino.position = at
	_world.get_node("Dinos").add_child(dino)
	dino.taming.set("_owner_name", _player.player_name)
	return dino


func _test_dino_bush() -> void:
	print("-- arbusto golpeado por dino")
	var trike := _tamed("triceratops", BASE + Vector3(15.0, 0.05, 0.0))
	var bush := (load("res://scenes/mundo/bush.tscn") as PackedScene).instantiate() as Bush
	bush.position = BASE + Vector3(15.0, 0.0, -trike.species.attack_range * 0.8)
	_world.add_child(bush)
	await _frames(5)
	trike.set_physics_process(false)
	trike.start_ride()
	var fruit := bush.fruit_item
	var expected := bush.fruit_left * 5
	trike.call("_strike_area")
	_check(trike.bag.get_amount(fruit) == expected, "frutas na bolsa: %d de %d" % [trike.bag.get_amount(fruit), expected])
	_check(bush.is_harvested() and not bush.visible and bush.collision_layer == 0 and bush.fiber_left == 0,
			"arbusto removido, fibra inclusive")
	trike.free()
	await _frames(3)
	bush.call("_physics_process", bush.regrow_seconds + 1.0)
	_check(bush.visible and bush.fruit_left == bush.max_fruit and bush.fiber_left == bush.max_fiber, "arbusto renasce cheio")
	bush.free()


## Vigor gasto num golpe dado agora (lido antes de qualquer regeneração).
func _spent_by_swing() -> float:
	_rest()
	var before := _player.stamina.get_stamina()
	_player.melee_attack.attack()
	return before - _player.stamina.get_stamina()


func _test_vigor() -> void:
	print("-- Vigor por golpe")
	_player.hotbar.unequip_tool()
	await _frames(60)
	var bare := _spent_by_swing()
	_check(is_equal_approx(bare, 4.0), "soco gasta 4, como o machado comum (%.1f)" % bare)
	for entry: Array in [[&"axe", 4.0, "4"], [&"pickaxe", 4.0, "4"], [&"axe_hardened", 3.0, "3"],
			[&"pickaxe_hardened", 3.0, "3"], [&"axe_iron", 2.5, "2.5"], [&"pickaxe_iron", 2.5, "2.5"]]:
		await _frames(60)
		var tool := _equip(entry[0])
		var spent := _spent_by_swing()
		_check(is_equal_approx(spent, entry[1]), "%s: %.1f de Vigor por golpe" % [tool.id, spent])
		var text := ItemText.describe(tool, _player.inventory, _player.equipment)
		_check(text.contains(" %s " % entry[2]), "%s: texto mostra %s: %s" % [tool.id, entry[2], text])
	await _frames(60)


## Aperta ou solta o botão de golpe pelo mesmo caminho de um clique no mundo.
func _button(pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = &"attack"
	event.pressed = pressed
	Input.parse_input_event(event)


## Quadros em que houve golpe durante `count` quadros.
func _swing_frames(count: int) -> Array[int]:
	var at: Array[int] = []
	var frame := [0]
	var on_swung := func() -> void: at.append(frame[0])
	_player.melee_attack.swung.connect(on_swung)
	for i in count:
		frame[0] = i
		await physics_frame
	_player.melee_attack.swung.disconnect(on_swung)
	return at


func _test_hold() -> void:
	print("-- botão seguro")
	var axe := _equip(&"axe")
	var pickaxe := _equip(&"pickaxe")
	for entry: Array in [[axe, "machado"], [pickaxe, "picareta"], [null, "mão"]]:
		if entry[0] != null:
			_player.hotbar.equip_tool(entry[0])
		else:
			_player.hotbar.unequip_tool()
		var cooldown: float = entry[0].tool_cooldown if entry[0] != null else _player.melee_attack.cooldown
		await _frames(60)
		_rest()
		var count := [0]
		var on_swung := func() -> void: count[0] += 1
		_player.melee_attack.swung.connect(on_swung)
		_button(true)
		var at := await _swing_frames(200)
		_player.melee_attack.swung.disconnect(on_swung)
		var gaps: Array[int] = []
		for i in range(1, at.size()):
			gaps.append(at[i] - at[i - 1])
		var expected := ceili(cooldown * Engine.physics_ticks_per_second)
		_check(count[0] >= 4 and gaps.all(func(g: int) -> bool: return absi(g - expected) <= 1),
				"%s: segurando saem %d golpes no ritmo da recarga (%d quadros): %s" % [entry[1], count[0], expected, gaps])
		_button(false)
		var after := await _swing_frames(120)
		_check(after.is_empty(), "%s: soltou, parou %s" % [entry[1], after])

	_player.hotbar.equip_tool(axe)
	await _frames(60)
	_rest()
	_button(true)
	await _frames(10)
	_player.set_menu_open(true)
	var open := await _swing_frames(120)
	_player.set_menu_open(false)
	var closed := await _swing_frames(120)
	_check(open.is_empty() and closed.is_empty(), "interface aberta para e não retoma: %s %s" % [open, closed])
	_button(false)
	_player.set_menu_open(true)
	_button(true)
	var clicked := await _swing_frames(60)
	_player.set_menu_open(false)
	clicked.append_array(await _swing_frames(60))
	_check(clicked.is_empty(), "clique com a interface aberta não começa a repetir: %s" % [clicked])
	_button(false)

	await _frames(60)
	_rest()
	_button(true)
	await _frames(10)
	_player.hotbar.equip_tool(pickaxe)
	var swapped := await _swing_frames(120)
	_check(swapped.is_empty(), "trocar o item da mão para: %s" % [swapped])
	_button(false)

	await _frames(60)
	_player.stamina.set_fraction(0.06)
	_button(true)
	var tired := await _swing_frames(120)
	_rest()
	var rested := await _swing_frames(120)
	_check(tired.size() == 1 and rested.is_empty(), "sem Vigor para e não retoma sozinho: %s %s" % [tired, rested])
	_button(false)

	_equip(&"bow")
	_player.inventory.add_item(_item(&"arrow"), 5)
	await _frames(90)
	_rest()
	_button(true)
	await _frames(200)
	_check(_have(&"arrow") == 4, "arco: segurando sai só uma flecha (restam %d)" % _have(&"arrow"))
	_button(false)

	_player.hotbar.unequip_tool()
	var trike := _tamed("triceratops", _player.global_position + Vector3(3.0, 0.0, 0.0))
	await _frames(10)
	_player.rider.mount(trike)
	await _frames(30)
	var strikes := [0, false]
	var watch := func() -> void:
		var striking: bool = trike.get("_is_striking")
		if striking and not strikes[1]:
			strikes[0] += 1
		strikes[1] = striking
	physics_frame.connect(watch)
	_button(true)
	await _frames(360)
	_check(_player.rider.is_mounted() and strikes[0] >= 3, "montado: segurando o dino golpeia de novo (%d golpes)" % strikes[0])
	_button(false)
	await _frames(120)
	var total: int = strikes[0]
	await _frames(240)
	_check(strikes[0] == total, "montado: soltou, o dino para")
	physics_frame.disconnect(watch)
	_player.rider.dismount()
	await _frames(5)
	trike.free()


func _test_dino_tree() -> void:
	print("-- árvore golpeada por dino")
	var stego := _tamed("stegosaurus", BASE + Vector3(-15.0, 0.05, 0.0))
	await _frames(3)
	stego.set_physics_process(false)
	stego.start_ride()
	var tree := (load("res://scenes/mundo/tree.tscn") as PackedScene).instantiate() as ResourceNode
	# A cauda acerta atrás do Stego.
	tree.position = stego.position + Vector3(0.0, -0.05, stego.species.attack_range * 0.8)
	_world.add_child(tree)
	await _frames(3)
	var wood := _item(&"wood")
	_check(is_equal_approx(stego.bag.get_unit_weight(wood), wood.weight * 0.5),
			"madeira pesa a metade na bolsa do Stego (%.2f de %.2f)" % [stego.bag.get_unit_weight(wood), wood.weight])
	_check(tree.max_reserve / tree.get_cost(wood) * 5 == 60, "árvore continua rendendo 60 ao dino")
	stego.call("_strike_area")
	var got := stego.bag.get_amount(wood)
	var spent := (tree.max_reserve - tree.reserve) / tree.get_cost(wood)
	_check(got > 0 and got == spent * 5, "cada unidade da árvore rende 5 ao dino: %d madeiras, %d unidades" % [got, spent])
	tree.free()
	stego.free()


## Bloco 250: na grama alta, cada golpe (mão ou ferramenta) dá 1 palha, no ritmo do golpe.
func _test_grass() -> void:
	print("-- grama")
	for node: Node in get_nodes_in_group(&"grass"):
		node.free()
	_empty_pockets()
	_rest()
	_player.hotbar.unequip_tool()
	_player.global_position = BASE + Vector3.UP * 0.1
	await _frames(20)
	var tuft := _spawn("res://scenes/mundo/grass.tscn", _in_front(1.2)) as ResourceNode
	await _frames(5)
	var melee := _player.melee_attack
	var hands_frames := ceili(melee.cooldown * Engine.physics_ticks_per_second) + 1
	melee.attack()
	await _frames(2)
	_check(_have(&"thatch") == 1, "soco na grama: 1 palha (%d)" % _have(&"thatch"))
	melee.attack()
	await _frames(2)
	_check(_have(&"thatch") == 1, "na recarga do golpe não vem outra")
	await _frames(hands_frames)
	melee.attack()
	await _frames(hands_frames)
	_check(_have(&"thatch") == 2, "um golpe depois da recarga: 2 palhas (%d)" % _have(&"thatch"))
	var axe := _equip(&"axe")
	await _swing(axe)
	_check(_have(&"thatch") == 3, "machado na grama: 1 palha (%d)" % _have(&"thatch"))
	tuft.picker.interact(_player)
	_check(_have(&"thatch") == 4 and not tuft.is_harvestable(), "o [E] segue valendo e o tufo acaba")
	await _swing(axe)
	_check(_have(&"thatch") == 4, "tufo acabado não dá palha")
	tuft.free()

	_empty_pockets()
	_rest()
	tuft = _spawn("res://scenes/mundo/grass.tscn", _in_front(1.2)) as ResourceNode
	await _frames(5)
	Input.action_press(&"attack")
	melee.press()
	await _frames(ceili(axe.tool_cooldown * 3.0 * Engine.physics_ticks_per_second))
	Input.action_release(&"attack")
	await _frames(40)
	_check(_have(&"thatch") >= 3 and _have(&"thatch") <= 4, "segurando o botão repete (%d)" % _have(&"thatch"))
	tuft.free()
