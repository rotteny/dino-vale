extends SceneTree
## Inventário próprio das bancadas (bloco 230): consumo da bancada antes da mochila, produto na
## mochila, na bancada ou no chão (bloco 241), save/load, quebra que derruba e o kit instalado.
## godot --headless --fixed-fps 60 --path <worktree> -s tests/bench_storage_test.gd
## (use APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados.)

const ErrorCounter = preload("res://tests/error_counter.gd")

const BASE := Vector3(30.0, 0.0, 30.0)

var _checks: int = 0
var _fails: int = 0
var _errors := ErrorCounter.new()
var _world: Node3D
var _player: Player
var _panel: BenchPanel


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
	_player.progress.level = 100
	var bench := _place(&"kit_rustic_workbench", BASE)
	await _order(bench)
	await _outputs(bench)
	await _refusals(bench)
	await _install(bench)
	await _save_load()
	await _break()
	root.get_node("Network").leave()
	await _frames(20)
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
	for i in 600:
		if root.get_node_or_null("LoadingScreen") == null or not (root.get_node("LoadingScreen/Root") as Control).is_visible_in_tree():
			break
		await process_frame
	_world = current_scene as Node3D
	for node: Node in _world.get_node("Dinos").get_children():
		node.free()
	_player = get_first_node_in_group(&"players") as Player
	_panel = current_scene.get_node("PlayerHud").find_children("*", "BenchPanel", true, false)[0] as BenchPanel
	await _frames(3)


func _item(id: StringName) -> ItemData:
	return Catalog.get_item(id)


func _have(item: ItemData) -> int:
	return _player.inventory.get_amount(item)


func _recipe(station: StringName, test: Callable) -> RecipeData:
	for recipe: RecipeData in Catalog.get_recipes():
		if recipe.requires_station == station and test.call(recipe):
			return recipe
	return null


func _place(kit_id: StringName, at: Vector3) -> CraftingStation:
	_world.call("_on_structure_built", _item(kit_id).placed_scene, at, 0.0, 0.0, {}, _player)
	return _world.get_node("Structures").get_child(-1) as CraftingStation


func _open(bench: CraftingStation) -> void:
	_panel.close()
	_player.place_at(bench.global_position + Vector3(0.0, 0.1, 1.8))
	await _frames(3)
	(bench.find_children("*", "StationInteraction", true, false)[0] as StationInteraction).interact(_player)
	await _frames(3)


func _reset(bench: CraftingStation) -> void:
	_player.inventory.load_save_data({})
	bench.storage.stock = {}


func _craft(recipe: RecipeData) -> void:
	_panel.get_row(recipe).craft_button.pressed.emit()
	await _frames(3)


func _plain_recipe() -> RecipeData:
	return _recipe(&"rustic_workbench", func(r: RecipeData) -> bool: return not r.result_item.is_kit())


func _order(bench: CraftingStation) -> void:
	print("-- consumo")
	await _open(bench)
	_check(_panel.visible and _panel.get_station() == bench, "[E] abre a tela desta bancada")
	_check(bench.storage.get_slot_count() == 16, "16 lugares")
	var recipe := _plain_recipe()
	var item: ItemData = recipe.ingredients.keys()[0]
	var cost: int = recipe.ingredients[item]
	_reset(bench)
	for ingredient: ItemData in recipe.ingredients:
		bench.storage.deposit(ingredient, recipe.ingredients[ingredient])
	_player.inventory.add_item(item, 5)
	await _frames(2)
	_check(not _panel.get_row(recipe).craft_button.disabled, "conta o que está na bancada")
	await _craft(recipe)
	_check(_have(item) == 5 and bench.storage.get_amount(item) == 0, "gasta a bancada antes da mochila")
	_check(_have(recipe.result_item) == recipe.result_amount and bench.storage.get_amount(recipe.result_item) == 0,
			"produto vai para a mochila")
	_reset(bench)
	for ingredient: ItemData in recipe.ingredients:
		_player.inventory.add_item(ingredient, recipe.ingredients[ingredient])
	_player.inventory.take_portions(item, 1)
	bench.storage.deposit(item, 1)
	await _frames(2)
	await _craft(recipe)
	_check(_have(item) == 0 and bench.storage.get_amount(item) == 0
			and _have(recipe.result_item) == recipe.result_amount, "completa com a mochila")
	# Menu do Tab (sem bancada aberta) usa só a mochila.
	_panel.close()
	_reset(bench)
	for ingredient: ItemData in recipe.ingredients:
		bench.storage.deposit(ingredient, recipe.ingredients[ingredient])
		_player.inventory.add_item(ingredient, recipe.ingredients[ingredient])
	_player.crafter.craft(recipe)
	await _frames(3)
	_check(bench.storage.get_amount(item) == cost and _have(recipe.result_item) == recipe.result_amount,
			"menu do Tab usa só a mochila")


func _outputs(bench: CraftingStation) -> void:
	print("-- saída")
	await _open(bench)
	var recipe := _plain_recipe()
	var filler := _item(&"stone")
	if recipe.ingredients.has(filler) or recipe.result_item == filler:
		filler = _item(&"wood")
	var notices: Array[Vector2i] = []
	var record := func(_item_out: ItemData, in_bench: int, dropped_out: int) -> void: notices.append(Vector2i(in_bench, dropped_out))
	_player.crafter.crafted_elsewhere.connect(record)
	# Mochila sem peso: fica na bancada.
	_reset(bench)
	for ingredient: ItemData in recipe.ingredients:
		bench.storage.deposit(ingredient, recipe.ingredients[ingredient])
	_player.inventory.add_item(filler, 1)
	var limit := _player.inventory.max_weight
	var overweight := _player.inventory.allow_overweight
	_player.inventory.allow_overweight = false
	_player.inventory.max_weight = _player.inventory.get_weight()
	await _craft(recipe)
	_check(_have(recipe.result_item) == 0 and bench.storage.get_amount(recipe.result_item) == recipe.result_amount,
			"mochila sem lugar, fica na bancada")
	_check(notices == [Vector2i(recipe.result_amount, 0)], "avisa que ficou na bancada: %s" % [notices])
	_check(_panel.get_rows("input").size() > 0, "grade da bancada mostra o produto")
	_check((current_scene.get_node("PlayerHud").get("_notice_label") as Label).text
			== tr("NOTICE_CRAFT_IN_BENCH").format({"item": tr(recipe.result_item.name_key)}), "texto do aviso")
	_player.inventory.max_weight = limit
	_player.inventory.allow_overweight = overweight
	notices.clear()
	# Mochila também sem peso e bancada cheia (sobra 1 de cada ingrediente): cai no chão.
	_reset(bench)
	for ingredient: ItemData in recipe.ingredients:
		bench.storage.deposit(ingredient, recipe.ingredients[ingredient] + 1)
	bench.storage.deposit(filler, filler.max_stack * 16)
	_player.inventory.add_item(filler, 100000)
	var heavy := _player.inventory.max_weight
	_player.inventory.allow_overweight = false
	_player.inventory.max_weight = _player.inventory.get_weight()
	var before := _on_floor(recipe.result_item)
	await _craft(recipe)
	var dropped := _on_floor(recipe.result_item) - before
	_check(_have(recipe.result_item) == 0 and dropped == recipe.result_amount,
			"sem lugar nem peso, cai no chão (%d)" % dropped)
	_check(notices == [Vector2i(0, recipe.result_amount)], "avisa que caiu: %s" % [notices])
	_player.crafter.crafted_elsewhere.disconnect(record)
	_player.inventory.max_weight = heavy
	_player.inventory.allow_overweight = overweight


func _on_floor(item: ItemData) -> int:
	var total := 0
	for pickup: Pickup in _world.get_node("Pickups").get_children():
		if pickup.item == item:
			total += pickup.amount
	return total


func _refusals(bench: CraftingStation) -> void:
	print("-- recusas")
	await _open(bench)
	var recipe := _plain_recipe()
	var index := Catalog.get_recipes().find(recipe)
	_reset(bench)
	for ingredient: ItemData in recipe.ingredients:
		bench.storage.deposit(ingredient, recipe.ingredients[ingredient])
	var total := bench.storage.get_total()
	for forged: String in ["/root/nada", String(_player.get_path()), "x".repeat(500)]:
		_player.crafter._request_craft.rpc_id(1, index, forged)
	var other := _place(&"kit_smith_table", BASE + Vector3(3.0, 0.0, 0.0))
	await _frames(2)
	_player.crafter._request_craft.rpc_id(1, index, String(other.get_path()))
	await _frames(2)
	_check(bench.storage.get_total() == total and _have(recipe.result_item) == 0, "pedido forjado não gasta nada")
	_player.place_at(bench.global_position + Vector3(0.0, 0.1, 20.0))
	await _frames(3)
	_player.crafter._request_craft.rpc_id(1, index, String(bench.get_path()))
	await _frames(2)
	_check(bench.storage.get_total() == total and not _panel.visible, "longe: não fabrica e a tela fecha")
	bench.storage.request_move.rpc_id(1, String((recipe.ingredients.keys()[0] as ItemData).id), 1, false)
	_check(bench.storage.get_total() == total, "fechada a tela, não se move nada")


func _install(bench: CraftingStation) -> void:
	print("-- instalar")
	await _open(bench)
	var recipe := _recipe(&"rustic_workbench", func(r: RecipeData) -> bool: return r.result_item.is_kit())
	_reset(bench)
	for ingredient: ItemData in recipe.ingredients:
		bench.storage.deposit(ingredient, recipe.ingredients[ingredient])
	await _craft(recipe)
	var row := _panel.get_row(recipe)
	_check(_have(recipe.result_item) == 1 and row.install_button.visible and row.install_button.text == "Instalar",
			"um botão só, Instalar: %s" % row.install_button.text)
	_player.inventory.load_save_data({})
	bench.storage.deposit(recipe.result_item, 1)
	await _frames(2)
	row.install_button.pressed.emit()
	await _frames(3)
	_check(bench.storage.get_amount(recipe.result_item) == 1 and not _panel.visible
			and _player.builder.get_copies() == 1, "Instalar usa o kit que está na bancada")
	_player.builder.cancel_placement()
	var tab := current_scene.get_node("PlayerHud").find_children("*", "InventoryPanel", true, false)[0] as InventoryPanel
	_player.inventory.add_item(recipe.result_item, 2)
	tab.set_open(true)
	tab.select_item(recipe.result_item)
	await _frames(2)
	var shown := tab.find_children("*", "Button", true, false).filter(func(b: Node) -> bool:
			return (b as Button).is_visible_in_tree() and tr((b as Button).text).begins_with("Instalar"))
	_check(shown.size() == 1 and tr((shown[0] as Button).text) == "Instalar", "no Tab há um só: %d" % shown.size())
	tab.set_open(false)


func _save_load() -> void:
	print("-- save")
	var bench := _world.get_node("Structures").get_child(0) as CraftingStation
	_reset(bench)
	bench.storage.deposit(_item(&"wood"), 250)
	bench.storage.deposit(_item(&"meat"), 4)
	var stock := bench.storage.stock
	var used := bench.storage.get_used_slots()
	_world.call("save_world")
	root.get_node("Network").leave()
	await _frames(20)
	await _open_world(false)
	var loaded: CraftingStation = null
	for node: Node in _world.get_node("Structures").get_children():
		if node is CraftingStation and (node as CraftingStation).station_id == &"rustic_workbench":
			loaded = node
	_check(loaded != null and loaded.storage.stock == stock and loaded.storage.get_used_slots() == used,
			"conteúdo volta do save: %s" % [loaded.storage.stock if loaded != null else {}])
	# Save de antes do inventário (sem a chave): bancada vazia, sem erro.
	loaded.load_save_data({"durability": {}})
	_check(loaded.storage.get_total() == 0, "save antigo: bancada vazia")


func _break() -> void:
	print("-- quebra")
	var bench := _place(&"kit_carpenter_bench", BASE + Vector3(12.0, 0.0, 0.0))
	await _frames(2)
	bench.storage.deposit(_item(&"wood"), 7)
	Durability.of(bench).apply_damage(100000.0)
	await _frames(5)
	var bags := get_nodes_in_group(LootBag.GROUP).filter(
			func(b: Node) -> bool: return (b as LootBag).debris_id == &"kit_carpenter_bench")
	_check(bags.size() == 1, "quebrada vira sacolinha")
	_check(bags.size() == 1 and int((bags[0] as LootBag).get_pack()["items"].get("wood", 0)) == 7,
			"com o que estava guardado")
