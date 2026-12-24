extends SceneTree
## Selas de combate e de carga (bloco 218): espaços da bolsa (4, 8, 48), troca só com a bolsa
## vazia, armadura da carga menor, +15/25/35% de peso, redução de peso por espécie, save antigo
## com excedente, pedidos forjados e a tela do dino.
## godot --headless --fixed-fps 60 --path <worktree> -s tests/saddle_bag_test.gd
## (use APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados.)

const ErrorCounter = preload("res://tests/error_counter.gd")
const COMBAT := ItemData.SaddleKind.COMBAT
const CARGO := ItemData.SaddleKind.CARGO
const RIDEABLE: Array[StringName] = [&"triceratops", &"stegosaurus", &"ankylosaurus",
		&"parasaurolophus", &"carnotaurus", &"deinonychus"]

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
	_data()
	await _slots()
	await _swap()
	await _armor_and_weight()
	await _species_reduction()
	await _old_saves()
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


func _item(id: StringName) -> ItemData:
	return Catalog.get_item(id)


## Um dino domado do jogador, parado ao lado dele.
func _make(id: StringName) -> Dino:
	for node: Node in _world.get_node("Dinos").get_children():
		node.free()
	_inventory.load_save_data({})
	var at := _player.global_position + Vector3(2.5, 0.3, 0.0)
	var dino := _world.call("spawn_dino_by_id", id, 1, Transform3D(Basis.IDENTITY, at)) as Dino
	await _frames(3)
	dino.set_physics_process(false)
	dino.bag.set_physics_process(false) if dino.bag != null else null
	dino.taming.adopt(_player.player_name)
	_player.global_position = dino.global_position + Vector3(2.0, 0.0, 0.0)
	await _frames(1)
	return dino


func _wear(dino: Dino, kind: ItemData.SaddleKind, level: int) -> void:
	dino.saddle_kind = kind
	dino.saddle_level = level


func _saddle(dino: Dino, kind: ItemData.SaddleKind, level: int = 1) -> ItemData:
	return dino.species.saddle.get_item(level, kind)


func _data() -> void:
	var levels := [15, 18, 20]
	var wrong: Array = []
	for id: StringName in RIDEABLE:
		var saddle := Catalog.get_species(id).saddle
		for level in range(1, 4):
			var item := saddle.get_item(level, CARGO)
			var recipe := Catalog.find_recipe_for(item) if item != null else null
			if item == null or item.saddle_level != level or item.saddle_kind != CARGO or recipe == null \
					or recipe.required_level != levels[level - 1] or recipe.requires_station != &"smith_table" \
					or not recipe.ingredients.has(_item(&"iron_ingot")) or not recipe.ingredients.has(_item(&"wood")) \
					or not (recipe.ingredients.has(_item(&"hide")) or recipe.ingredients.has(_item(&"tanned_hide"))) \
					or not ResourceLoader.exists("res://assets/ui/icons/items/%s.png" % item.id):
				wrong.append("%s %d" % [id, level])
	_check(wrong.is_empty(), "6 espécies com 3 selas de carga: item, ícone e receita de madeira, couro e lingote %s" % [wrong])


func _slots() -> void:
	for id: StringName in RIDEABLE:
		var dino: Dino = await _make(id)
		var base := dino.bag.get_total_slots()
		_wear(dino, COMBAT, 1)
		var combat := dino.bag.get_total_slots()
		_wear(dino, CARGO, 1)
		var cargo := dino.bag.get_total_slots()
		_wear(dino, CARGO, 3)
		_check([base, combat, cargo, dino.bag.get_total_slots()] == [4, 8, 48, 48], "%s: 4/8/48/48 espaços (%s)" % [id, [base, combat, cargo]])
	for id: StringName in [&"compsognathus", &"citipati", &"doedicurus"]:
		var dino: Dino = await _make(id)
		_check(dino.bag != null and dino.bag.get_total_slots() == 4, "%s: não montável, 4 espaços" % id)
	_check(Catalog.get_species(&"dodo").bag_slots_base == 4, "dodô: 4 na ficha (sem bolsa)")
	# O limite é por espaço, além do peso: a capacidade sobe só para o teste.
	var trike: Dino = await _make(&"triceratops")
	var weight := trike.species.bag_capacity
	trike.species.bag_capacity = 90000.0
	var thatch := _item(&"thatch")
	_check(trike.bag.add(thatch, 2000) == 4 * thatch.max_stack and trike.bag.get_used_slots() == 4, "sem sela: enche em 4 pilhas")
	_check(trike.bag.add(_item(&"wood"), 1) == 0, "sem espaço, não entra outro item")
	_wear(trike, COMBAT, 1)
	trike.bag.add(thatch, 2000)
	_check(trike.bag.get_used_slots() == 8 and trike.bag.get_amount(thatch) == 8 * thatch.max_stack, "combate: 8 pilhas")
	_wear(trike, CARGO, 1)
	trike.bag.add(thatch, 100000)
	_check(trike.bag.get_used_slots() == 48, "carga: 48 pilhas")
	trike.species.bag_capacity = weight
	# Carne velha demais entra podre: o espaço que conta é o do item podre.
	var carno: Dino = await _make(&"carnotaurus")
	var meat := _item(&"meat")
	var age := meat.spoil_epoch_seconds * 1000.0
	carno.species.bag_capacity = 90000.0
	carno.bag.add(meat, 4 * meat.max_stack - 1)
	_check(carno.bag.get_room_for(meat) == 1 and carno.bag.get_room_for_aged(meat, age) == 0
			and carno.bag.add_aged(meat, 1, age) == 0, "4 pilhas cheias de carne: a podre não tem espaço")
	carno.species.bag_capacity = 320.0


func _swap() -> void:
	var dino: Dino = await _make(&"triceratops")
	var combat := _saddle(dino, COMBAT)
	var cargo := _saddle(dino, CARGO)
	var thatch := _item(&"thatch")
	_inventory.add_item(combat, 1)
	_inventory.add_item(cargo, 1)
	_check(dino.request_saddle(_player) == "NOTICE_SADDLE_ON" and dino.saddle_kind == COMBAT and dino.saddle_level == 1,
			"J sem sela põe a de combate")
	dino.bag.add(thatch, 1)
	_check(dino.request_saddle_item(_player, cargo.id) == "NOTICE_SADDLE_BAG_NOT_EMPTY", "troca recusada com item na bolsa")
	_check(dino.request_saddle_item(_player, &"") == "NOTICE_SADDLE_BAG_NOT_EMPTY", "tirar recusado com item na bolsa")
	_check(dino.request_saddle(_player) == "NOTICE_SADDLE_BAG_NOT_EMPTY", "J também recusa")
	_check(dino.saddle_kind == COMBAT and dino.saddle_level == 1 and _inventory.get_amount(cargo) == 1
			and _inventory.get_amount(combat) == 0 and dino.bag.get_amount(thatch) == 1, "nada se moveu")
	dino.bag.remove(thatch, 1)
	# Mochila cheia: a sela antiga ocupa o lugar da nova.
	_inventory.add_item(_item(&"axe"), 29)
	_check(_inventory.get_used_slots() == 30, "mochila com 30/30")
	_check(dino.request_saddle_item(_player, cargo.id) == "NOTICE_SADDLE_ON" and dino.saddle_kind == CARGO,
			"bolsa vazia: troca para a de carga")
	_check(_inventory.get_amount(combat) == 1 and _inventory.get_amount(cargo) == 0 and _inventory.get_used_slots() == 30,
			"a tirada volta à mochila, no mesmo passo")
	_check(dino.request_saddle_item(_player, &"") == "NOTICE_SADDLE_FULL" and dino.saddle_level == 1,
			"tirar sem lugar na mochila é recusado")
	# Pedidos forjados.
	_inventory.load_save_data({})
	_inventory.add_item(_item(&"saddle_cargo_stegosaurus"), 1)
	_check(dino.request_saddle_item(_player, &"saddle_cargo_stegosaurus") == "NOTICE_SADDLE_WRONG_SPECIES", "sela de outra espécie")
	_check(dino.request_saddle_item(_player, &"saddle_cargo_triceratops_3") == "NOTICE_SADDLE_NONE", "sela que o jogador não tem")
	_check(dino.request_saddle_item(_player, &"nada") == "NOTICE_SADDLE_WRONG_SPECIES"
			and dino.request_saddle_item(_player, &"wood") == "NOTICE_SADDLE_WRONG_SPECIES", "id que não é sela")
	_check(dino.saddle_kind == CARGO and dino.saddle_level == 1, "a sela não mudou")
	var far := _player.global_position
	_player.global_position = dino.global_position + Vector3(40, 0, 0)
	_check(dino.request_saddle_item(_player, &"") == "NOTICE_SADDLE_TOO_FAR", "longe é recusado")
	_player.global_position = far
	_check(dino.request_saddle_item(_player, &"") == "NOTICE_SADDLE_OFF" and dino.bag.get_total_slots() == 4, "tirar volta a 4")


func _armor_and_weight() -> void:
	var dino: Dino = await _make(&"ankylosaurus")
	var base := dino.bag.get_capacity()
	var bonus := [0.15, 0.25, 0.35]
	for level in range(1, 4):
		_wear(dino, COMBAT, level)
		var combat := dino.get_saddle_reduction()
		var combat_taken := dino.health.saddle_multiplier
		_check(is_equal_approx(dino.bag.get_capacity(), base), "combate %d: peso da espécie" % level)
		_wear(dino, CARGO, level)
		var cargo := dino.get_saddle_reduction()
		_check(cargo > 0.0 and is_equal_approx(cargo, combat / 3.0) and dino.health.saddle_multiplier > combat_taken,
				"carga %d: armadura %.1f%% contra %.1f%%" % [level, cargo * 100.0, combat * 100.0])
		_check(is_equal_approx(dino.bag.get_capacity(), base * (1.0 + bonus[level - 1])),
				"carga %d: %.0f kg = +%d%%" % [level, dino.bag.get_capacity(), roundi(bonus[level - 1] * 100.0)])


func _species_reduction() -> void:
	var anky: Dino = await _make(&"ankylosaurus")
	var ore := _item(&"ore")
	var ingot := _item(&"iron_ingot")
	anky.bag.add(ore, 10)
	_check(is_equal_approx(anky.bag.get_weight(), ore.weight * 10 * 0.5), "Anky: minério pesa a metade (%.1f kg)" % anky.bag.get_weight())
	_check(is_equal_approx(anky.bag.get_unit_weight(ingot), ingot.weight), "Anky: lingote pesa inteiro")
	_check(is_equal_approx(anky.bag.get_unit_weight(_item(&"stone")), _item(&"stone").weight), "Anky: pedra inteira")
	var doedi: Dino = await _make(&"doedicurus")
	_check(is_equal_approx(doedi.bag.get_unit_weight(_item(&"stone")), _item(&"stone").weight * 0.5), "Doedicurus: pedra pela metade")
	var trike: Dino = await _make(&"triceratops")
	_check(is_equal_approx(trike.bag.get_unit_weight(ore), ore.weight), "Trike: sem redução")


func _old_saves() -> void:
	var dino: Dino = await _make(&"triceratops")
	var thatch := _item(&"thatch")
	var fruit: ItemData = dino.species.get_carry_items().filter(func(item: ItemData) -> bool: return item.is_fruit)[0]
	var other: ItemData = dino.species.get_carry_items().filter(
			func(item: ItemData) -> bool: return item != thatch and item != fruit)[0]
	_wear(dino, CARGO, 1)
	dino.bag.add(thatch, 1)
	var data := dino.get_save_data()
	_check(data["saddle_kind"] == "cargo", "o save guarda o tipo pelo nome")
	_wear(dino, COMBAT, 1)
	dino.load_save_data(JSON.parse_string(JSON.stringify(data)))
	_check(dino.saddle_kind == CARGO and dino.saddle_level == 1, "carrega a sela de carga")
	data.erase("saddle_kind")
	dino.load_save_data(JSON.parse_string(JSON.stringify(data)))
	_check(dino.saddle_kind == COMBAT and dino.saddle_level == 1 and dino.bag.get_total_slots() == 8,
			"save antigo com sela: combate do mesmo nível")
	# Sem sela e 6 pilhas (de 6 lugares, a bolsa sem limite de antes): tudo fica, como excedente.
	var stacks: Array = []
	for i in 6:
		stacks.append({"id": String(thatch.id if i < 5 else other.id), "n": 10, "left": 0.0})
	data["saddle_level"] = 0
	data["bag"] = {String(thatch.id): 50, String(other.id): 10}
	data["bag_spoil"] = {"stacks": stacks}
	dino.load_save_data(JSON.parse_string(JSON.stringify(data)))
	_check(dino.bag.get_used_slots() == 6 and dino.bag.get_amount(thatch) == 50 and dino.bag.get_amount(other) == 10,
			"save antigo: 6 pilhas em 4 espaços, nada apagado (%d)" % dino.bag.get_used_slots())
	_check(dino.bag.get_room_for(fruit) == 0, "excedente não abre espaço novo")
	_check(dino.bag.get_room_for(thatch) > 0, "completa a pilha parcial dos 4 primeiros")
	dino.bag.remove(thatch, 50)
	_check(dino.bag.get_used_slots() == 1 and dino.bag.get_room_for(fruit) > 0, "esvaziado, volta ao normal")
	# Sela de carga levada do corpo: a carga acima do peso base não some no save.
	dino.bag.remove(other, 10)
	_wear(dino, CARGO, 3)
	var wood := thatch
	dino.bag.add(wood, 100000)
	var kept := dino.bag.get_amount(wood)
	_check(dino.bag.get_weight() > dino.species.bag_capacity * 1.2, "carga acima do peso sem sela (%.0f kg)" % dino.bag.get_weight())
	dino.saddle_level = 0
	dino.load_save_data(JSON.parse_string(JSON.stringify(dino.get_save_data())))
	_check(dino.bag.get_amount(wood) == kept, "sem a sela, o save não corta a carga (%d de %d)" % [dino.bag.get_amount(wood), kept])


func _screen() -> void:
	var dino: Dino = await _make(&"triceratops")
	var cargo := _saddle(dino, CARGO)
	_inventory.add_item(_saddle(dino, COMBAT), 1)
	dino.request_saddle(_player)
	_inventory.add_item(cargo, 1)
	var screen := root.find_children("*", "DinoScreen", true, false)[0] as DinoScreen
	_check(screen.open_for(dino), "abre a tela do dino")
	await _frames(10)
	var button := screen.get_saddle_button(cargo.id)
	_check(button != null and screen.get_saddle_button(&"") != null, "botões: usar a de carga e tirar")
	_check("8" in screen.get_saddle_text(), "linha da sela mostra 8 espaços: %s" % screen.get_saddle_text())
	_check("0/8" in screen.get_bag_panel().get_weight_text(), "carga mostra 0/8: %s" % screen.get_bag_panel().get_weight_text())
	dino.bag.add(_item(&"thatch"), 1)
	button.pressed.emit()
	await _frames(5)
	_check(screen.get_notice_text() == tr("NOTICE_SADDLE_BAG_NOT_EMPTY") and dino.saddle_kind == COMBAT,
			"aviso de esvaziar a bolsa: %s" % screen.get_notice_text())
	dino.bag.remove(_item(&"thatch"), 1)
	screen.get_saddle_button(cargo.id).pressed.emit()
	await _frames(5)
	_check(dino.saddle_kind == CARGO, "o botão troca a sela")
	_check("48" in screen.get_saddle_text() and "0/48" in screen.get_bag_panel().get_weight_text(),
			"tela atualiza: %s / %s" % [screen.get_saddle_text(), screen.get_bag_panel().get_weight_text()])
	screen.close()
