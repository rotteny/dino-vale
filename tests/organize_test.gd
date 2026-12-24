extends SceneTree
## Organizar o inventário (bloco 225b): regra (juntar, pilha máxima, estrago, critérios, ovos,
## excedente), mochila (vestido não se mexe), baú, botão nas telas e escolha salva.
## godot --headless --fixed-fps 60 --path <worktree> -s tests/organize_test.gd
## (use APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados.)

const ErrorCounter = preload("res://tests/error_counter.gd")

const BASE := Vector3(30.0, 0.0, 30.0)

var _checks: int = 0
var _fails: int = 0
var _errors := ErrorCounter.new()
var _world: Node3D
var _player: Player


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
	print("ok: " if ok else "FALHA: ", what)


func _initialize() -> void:
	OS.add_logger(_errors)
	_run()


func _run() -> void:
	await _open_world(true)
	_rules()
	await _bag()
	await _screens()
	_close_world()
	await _frames(1)
	print("RESULT checks=%d fails=%d errors=%d" % [_checks, _fails, _errors.count])
	quit(1 if _fails > 0 or _errors.count > 0 else 0)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame


func _open_world(fresh: bool) -> void:
	change_scene_to_file("res://scenes/ui/main_menu.tscn")
	for i in 20:
		await process_frame
	root.size = Vector2i(1152, 648)
	current_scene.get_node("%TestWorldCheck").button_pressed = fresh
	current_scene.get_node("%AloneButton").pressed.emit()
	await _frames(30)
	# A tela de carregamento cobre o jogo e engoliria o mouse dos testes.
	for i in 600:
		if root.get_node_or_null("LoadingScreen") == null or not (root.get_node("LoadingScreen/Root") as Control).is_visible_in_tree():
			break
		await process_frame
	_world = current_scene as Node3D
	for node: Node in _world.get_node("Dinos").get_children():
		node.free()
	_player = get_first_node_in_group(&"players") as Player
	await _frames(3)


func _close_world() -> void:
	root.get_node("Network").leave()
	for i in 20:
		await process_frame


func _item(id: StringName) -> ItemData:
	return Catalog.get_item(id)


## As pilhas como "id xN", na ordem dos lugares ("-" = lugar vazio).
func _list(stacks: ItemStacks) -> Array:
	var shown: Array = []
	for index in stacks.size():
		var stack := stacks.stack_at(index)
		shown.append("-" if stack.is_empty() else "%s x%d" % [(stack["item"] as ItemData).id, stack["amount"]])
	return shown


## Os ids na grade da mochila, na ordem, sem casas vazias.
func _ids(slots: Array) -> Array:
	return slots.filter(func(s: InventorySlot) -> bool: return s.item != null).map(
			func(s: InventorySlot) -> String: return String(s.item.id))


func _rules() -> void:
	print("-- regra")
	var wood := _item(&"wood")
	var stone := _item(&"stone")
	var meat := _item(&"meat")
	var berry := _item(&"red_berry")
	var axe := _item(&"axe")
	var full := wood.max_stack

	var stacks := ItemStacks.new(30)
	stacks.load_data([
		{"id": "wood", "n": full - 10}, {}, {"id": "stone", "n": 3}, {"id": "wood", "n": 25},
		{}, {"id": "axe", "n": 1}, {"id": "red_berry", "n": 2},
	])
	_check(stacks.organize(ItemSort.Mode.NAME, "pt_BR"), "organizar muda a ordem")
	var names := {}
	for index in stacks.size():
		var item: ItemData = stacks.stack_at(index)["item"]
		names[item] = ItemSort.sort_name(item, "pt_BR")
	var shown: Array = []
	for index in stacks.size():
		shown.append(names[stacks.stack_at(index)["item"]])
	var sorted := shown.duplicate()
	sorted.sort()
	_check(shown == sorted and stacks.used() == stacks.size(), "nome: em ordem e sem buracos %s" % [shown])
	_check(stacks.get_amount(wood) == full + 15 and _list(stacks).has("wood x%d" % full) and _list(stacks).has("wood x15"),
			"junta até a pilha máxima, o resto em outra: %s" % [_list(stacks)])
	_check(not stacks.organize(ItemSort.Mode.NAME, "pt_BR"), "organizar de novo não muda nada")
	_check(ItemSort.sort_name(wood, "pt_BR") != ItemSort.sort_name(wood, "en"), "o nome segue o idioma pedido")

	stacks.organize(ItemSort.Mode.WEIGHT, "pt_BR")
	var weights: Array = []
	for index in stacks.size():
		var stack := stacks.stack_at(index)
		weights.append((stack["item"] as ItemData).weight * int(stack["amount"]))
	var heavy_first := weights.duplicate()
	heavy_first.sort()
	heavy_first.reverse()
	_check(weights == heavy_first and weights[0] > weights[-1], "peso: a pilha mais pesada primeiro %s" % [weights])

	stacks.organize(ItemSort.Mode.KIND, "pt_BR")
	var kinds: Array = []
	for index in stacks.size():
		kinds.append(ItemSort.KIND_ORDER.find((stacks.stack_at(index)["item"] as ItemData).get_kind()))
	var by_kind := kinds.duplicate()
	by_kind.sort()
	_check(kinds == by_kind and stacks.stack_at(stacks.size() - 1)["item"] == axe,
			"tipo: recursos, comida e depois ferramentas %s" % [_list(stacks)])

	var food := ItemStacks.new(30)
	food.load_data([
		{"id": "meat", "n": meat.max_stack, "left": SpoilRules.full_left(meat) * 0.9}, {"id": "meat", "n": 4, "left": SpoilRules.full_left(meat) * 0.5},
		{"id": "meat", "n": 6, "left": SpoilRules.full_left(meat) * 0.2},
	])
	food.organize(ItemSort.Mode.NAME, "pt_BR")
	_check(_list(food) == ["meat x%d" % meat.max_stack, "meat x10"], "carne junta: %s" % [_list(food)])
	_check(is_equal_approx(food.stack_at(1)["left"], SpoilRules.full_left(meat) * 0.2)
			and is_equal_approx(food.stack_at(0)["left"], SpoilRules.full_left(meat) * 0.9),
			"o que se juntou fica com o menor relógio; a pilha cheia guarda o dela")

	var egg_item := Catalog.find_egg_item(&"dodo")
	var mixed := ItemStacks.new(30)
	mixed.add(wood, 5)
	var first := {"species": "dodo", "age": 1.0}
	var second := {"species": "dodo", "age": 2.0}
	mixed.add_egg(egg_item, first)
	mixed.add_egg(egg_item, second)
	mixed.organize(ItemSort.Mode.KIND, "pt_BR")
	_check(mixed.get_eggs().size() == 2 and mixed.used() == 3 and mixed.stack_at(0)["item"] == wood,
			"ovos não se juntam, guardam o estado e vão por último")

	var over := ItemStacks.new(2)
	over.append(stone, 3)
	over.append(berry, 2)
	over.append(axe, 1)
	over.organize(ItemSort.Mode.KIND, "pt_BR")
	_check(over.size() == 3 and over.stack_at(2)["item"] == axe, "o excedente fica no fim: %s" % [_list(over)])

	_check(not ItemSort.is_valid_request(3, "pt_BR") and not ItemSort.is_valid_request(-1, "pt_BR")
			and not ItemSort.is_valid_request(0, "x".repeat(40)), "pedido fora da faixa é recusado")


func _bag() -> void:
	print("-- mochila")
	var inventory := _player.inventory
	inventory.load_save_data({})
	inventory.add_item(_item(&"wood"), 5)
	inventory.add_item(_item(&"axe"), 1)
	inventory.add_item(_item(&"stone"), 90)
	inventory.add_item(_item(&"red_berry"), 1)
	var worn: Array[ItemData] = [_item(&"axe")]
	inventory.set_worn(worn)
	var weight := inventory.get_weight()
	inventory.request_organize(ItemSort.Mode.WEIGHT)
	await _frames(2)
	_check(inventory.get_slot_stack(0).get("item") == _item(&"stone"), "pedido ao host: a mais pesada no primeiro lugar")
	_check(inventory.get_amount(_item(&"axe")) == 1 and is_equal_approx(inventory.get_weight(), weight)
			and inventory.is_worn_slot(Inventory.SLOTS), "o que está na mão fica onde está")


func _screens() -> void:
	print("-- telas")
	var hud := current_scene.get_node("PlayerHud")
	var tab := hud.find_children("*", "InventoryPanel", true, false)[0] as InventoryPanel
	var inventory := _player.inventory
	UiSettings.set_sort_mode(ItemSort.Mode.NAME)
	inventory.load_save_data({})
	inventory.add_item(_item(&"stone"), 2)
	inventory.add_item(_item(&"wood"), 90)
	tab.set_open(true)
	await _frames(2)
	var bar := tab.get_organize_bar()
	_check(bar.is_visible_in_tree() and bar.get_button().get_global_rect().has_area(), "Tab: botão Organizar à vista")
	bar.get_choice().select(ItemSort.Mode.WEIGHT)
	bar.get_choice().item_selected.emit(ItemSort.Mode.WEIGHT)
	await _frames(2)
	_check(_ids(tab.get_slots()) == ["wood", "stone"], "Tab: escolher Peso já organiza %s" % [_ids(tab.get_slots())])
	_check(UiSettings.get_sort_mode() == ItemSort.Mode.WEIGHT, "a escolha fica nas configurações")
	tab.set_open(false)

	var kit := _item(&"kit_storage_chest")
	_world.call("_on_structure_built", kit.placed_scene, BASE, 0.0, 0.0, {}, _player)
	var chest := _world.get_node("Structures").get_child(-1) as StorageChest
	chest.load_save_data({"slots": [{"id": "stone", "n": 2}, {"id": "wood", "n": 90}]})
	_player.place_at(BASE + Vector3(0.0, 0.1, 1.8))
	await _frames(3)
	chest.interact(_player)
	await _frames(3)
	var panel := get_first_node_in_group(StorageBox.PANEL_GROUP) as StoragePanel
	var view := panel.get_view()
	var mine := view.get_organize_bar(false)
	var theirs := view.get_organize_bar(true)
	_check(panel.visible and mine.is_visible_in_tree() and theirs.is_visible_in_tree(), "baú: botão nos dois lados")
	_check(theirs.get_mode() == ItemSort.Mode.WEIGHT, "a outra tela mostra a escolha salva")
	var rect := panel.get_global_transform() * Rect2(Vector2.ZERO, panel.size)
	_check(rect.position.x >= 0.0 and rect.end.x <= 1152.0 and rect.end.y <= 648.0, "baú: cabe na janela %s" % [rect])
	_check(chest.get_slot_stack(0)["item"] == _item(&"stone"), "baú começa com a pedra primeiro")
	theirs.get_button().pressed.emit()
	await _frames(3)
	_check(chest.get_slot_stack(0)["item"] == _item(&"wood") and _ids(view.get_grid(true).get_slots()) == ["wood", "stone"],
			"baú: organizar pelo botão, por peso")
	mine.get_button().pressed.emit()
	await _frames(3)
	_check(_ids(view.get_grid(false).get_slots()) == ["wood", "stone"], "baú: o botão da mochila organiza a mochila")
	panel.close()
	await _frames(2)
	chest.load_save_data({"slots": [{"id": "stone", "n": 2}, {"id": "wood", "n": 90}]})
	chest.request_organize.rpc_id(1, ItemSort.Mode.WEIGHT, "pt_BR")
	await _frames(2)
	_check(chest.get_slot_stack(0)["item"] == _item(&"stone"), "fechado o baú, o pedido é recusado")

	var bench_kit := _item(&"kit_rustic_workbench")
	var at := BASE + Vector3(12.0, 0.0, 0.0)
	_world.call("_on_structure_built", bench_kit.placed_scene, at, 0.0, 0.0, {}, _player)
	_player.place_at(at + Vector3(0.0, 0.1, 1.8))
	await _frames(3)
	var bench := hud.find_children("*", "BenchPanel", true, false)[0] as BenchPanel
	var station := _world.get_node("Structures").get_child(-1) as CraftingStation
	station.storage.interact(_player)
	await _frames(3)
	_check(bench.visible and bench.get_view().get_organize_bar(false).is_visible_in_tree()
			and bench.get_view().get_organize_bar(true).is_visible_in_tree(), "bancada: botão na mochila e na bancada")
	rect = bench.get_global_transform() * Rect2(Vector2.ZERO, bench.size)
	_check(rect.position.y >= 0.0 and rect.end.y <= 648.0 - 90.0, "bancada: cabe na janela %s" % [rect])
	bench.close()
