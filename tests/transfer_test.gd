extends SceneTree
## Tela de dois lados (bloco 195): abre no dino, comedouro, geladeira, baú e armário; arrasta a
## pilha, divide (Shift, Ctrl, botão direito), recusa o que não cabe; baú e armário com save e
## destruição. O arrasto usa eventos de mouse de verdade.
## godot --headless --fixed-fps 60 --path <worktree> -s tests/transfer_test.gd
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
	await _storage_targets()
	await _drag_and_split()
	await _refusals()
	await _pad()
	await _dino_target()
	await _save_and_destroy()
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


func _have(id: StringName) -> int:
	return _player.inventory.get_amount(_item(id))


func _clear_inventory() -> void:
	_player.inventory.load_save_data({})


func _place(kit_id: StringName, at: Vector3) -> Node3D:
	var kit := _item(kit_id)
	_world.call("_on_structure_built", kit.placed_scene, at, 0.0, 0.0, {}, _player)
	var structures := _world.get_node("Structures")
	return structures.get_child(structures.get_child_count() - 1) as Node3D


func _panel() -> StoragePanel:
	return get_first_node_in_group(StorageBox.PANEL_GROUP) as StoragePanel


## Fecha o que estiver aberto, põe o jogador ao lado da caixa e aperta E nela.
func _open(box: StorageBox) -> StoragePanel:
	var panel := _panel()
	panel.close()
	_player.place_at(box.global_position + Vector3(0.0, 0.1, 1.8))
	await _frames(3)
	box.interact(_player)
	await _frames(3)
	return panel


func _slot(view: TransferView, other: bool, id: StringName) -> InventorySlot:
	return view.get_grid(other).get_slot_for(_item(id))


func _center(control: Control) -> Vector2:
	return control.get_global_transform_with_canvas() * (control.size / 2.0)


func _mouse(at: Vector2, button: MouseButton, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.global_position = at
	event.button_index = button
	event.pressed = pressed
	root.push_input(event, true)


func _motion(at: Vector2, from: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	event.relative = at - from
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(event, true)


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


## Arrasta de um slot até outro com o mouse; `modifier` fica apertado ao soltar.
func _drag(from: InventorySlot, to: InventorySlot, modifier: Key = KEY_NONE) -> void:
	await _frames(2)
	var start := _center(from)
	var end := _center(to)
	_mouse(start, MOUSE_BUTTON_LEFT, true)
	_motion(start + Vector2(20, 0), start)
	_motion(end, start + Vector2(20, 0))
	if modifier != KEY_NONE:
		_key(modifier, true)
	_mouse(end, MOUSE_BUTTON_LEFT, false)
	if modifier != KEY_NONE:
		_key(modifier, false)
	await _frames(3)


func _storage_targets() -> void:
	print("-- abre cada alvo")
	var targets := {
		&"kit_feeder": ["FEEDER", 8], &"kit_fridge": ["FRIDGE", 12],
		&"kit_storage_chest": ["CHEST", 16], &"kit_wardrobe": ["WARDROBE", 32],
	}
	var index := 0
	for kit: StringName in targets:
		var box := _place(kit, BASE + Vector3(8.0 * index, 0.0, 0.0)) as StorageBox
		index += 1
		await _frames(2)
		_clear_inventory()
		_player.inventory.add_item(_item(&"red_berry"), 7)
		_player.inventory.add_item(_item(&"wood"), 3)
		var panel := await _open(box)
		var view := panel.get_view()
		_check(panel.visible and panel.get_box() == box and box.get_text_prefix() == targets[kit][0], "%s abre a tela" % kit)
		_check(view.get_grid(false).get_slot_for(_item(&"red_berry")) != null, "%s: jogador à esquerda" % kit)
		_check(box.get_slot_count() == targets[kit][1] and view.get_grid(true).get_slots().size() >= targets[kit][1],
				"%s: %d lugares" % [kit, targets[kit][1]])
		var wood_shown := view.get_grid(false).get_slot_for(_item(&"wood")) != null
		_check(wood_shown == box.can_store(_item(&"wood")), "%s: só mostra o que aceita" % kit)
		_check(_center(view.get_grid(false)).x < _center(view.get_grid(true)).x, "%s: alvo à direita" % kit)
		_check(Durability.of(box) != null, "%s tem vida" % kit)
		panel.close()
		_check(not panel.visible and not _player.is_ui_busy(), "%s: fecha e solta o jogador" % kit)


func _chest() -> StorageChest:
	for node: Node in _world.get_node("Structures").get_children():
		if node is StorageChest and (node as StorageChest).text_prefix == "CHEST":
			return node
	return null


func _drag_and_split() -> void:
	print("-- arrastar e dividir")
	var box := _chest()
	_clear_inventory()
	_player.inventory.add_item(_item(&"wood"), 40)
	var panel := await _open(box)
	var view := panel.get_view()
	await _drag(_slot(view, false, &"wood"), view.get_grid(true).get_slots()[0])
	_check(box.get_amount(_item(&"wood")) == 40 and _have(&"wood") == 0, "arrastar leva a pilha toda (%d/%d)" % [box.get_amount(_item(&"wood")), _have(&"wood")])
	await _drag(_slot(view, true, &"wood"), view.get_grid(false).get_slots()[0], KEY_SHIFT)
	_check(box.get_amount(_item(&"wood")) == 20 and _have(&"wood") == 20, "Shift+arrastar leva a metade (%d/%d)" % [box.get_amount(_item(&"wood")), _have(&"wood")])
	await _drag(_slot(view, false, &"wood"), view.get_grid(true).get_slots()[1], KEY_CTRL)
	_check(view.is_choosing() and box.get_amount(_item(&"wood")) == 20, "Ctrl+arrastar abre a escolha, sem mover")
	view.get_slider().value = 7
	view.get_confirm_button().pressed.emit()
	await _frames(3)
	_check(box.get_amount(_item(&"wood")) == 27 and _have(&"wood") == 13 and not view.is_choosing(), "move a quantidade escolhida (%d)" % box.get_amount(_item(&"wood")))
	var slot := _slot(view, true, &"wood")
	_mouse(_center(slot), MOUSE_BUTTON_RIGHT, true)
	_mouse(_center(slot), MOUSE_BUTTON_RIGHT, false)
	await _frames(2)
	_check(view.is_choosing() and int(view.get_slider().max_value) == 27, "botão direito abre a escolha")
	var cancel := InputEventAction.new()
	cancel.action = &"ui_cancel"
	cancel.pressed = true
	root.push_input(cancel)
	await _frames(2)
	_check(not view.is_choosing() and panel.visible, "Esc fecha a escolha e a tela fica")
	view.get_grid(false).get_slot_for(_item(&"wood")).pressed.emit()
	view.get_half_button().pressed.emit()
	await _frames(3)
	_check(_have(&"wood") == 6, "botão da metade (sobram %d)" % _have(&"wood"))
	_check(TransferView.half_of(1) == 1 and TransferView.half_of(5) == 3, "metade arredonda para cima")
	_player.inventory.add_item(_item(&"wood"), 394)
	await _frames(2)
	# A mochila tem 2 pilhas: cada duplo clique leva uma.
	for i in 2:
		view.get_grid(false).get_slot_for(_item(&"wood")).activated.emit(_item(&"wood"))
		await _frames(3)
	await _frames(3)
	var amounts: Array = []
	for each in view.get_grid(true).get_slots():
		if each.item == _item(&"wood"):
			amounts.append(each.amount)
	_check(amounts == [200, 200, 34], "o baú parte na pilha do item %s" % [amounts])
	await _drag(view.get_grid(true).get_slots()[0], view.get_grid(false).get_slots()[0])
	_check(_have(&"wood") == 200 and box.get_amount(_item(&"wood")) == 234, "tirar uma pilha tira só ela")
	# Arrastar dentro do baú divide e junta; a mochila não muda.
	await _drag(view.get_grid(true).get_slots()[1], view.get_grid(true).get_slots()[5], KEY_SHIFT)
	_check(box.get_slot_stack(5).get("amount") == 100 and box.get_used_slots() == 3,
			"arrastar no baú divide a pilha (%d lugares)" % box.get_used_slots())
	await _drag(view.get_grid(true).get_slots()[5], view.get_grid(true).get_slots()[1])
	_check(box.get_slot_stack(1).get("amount") == 200 and box.get_used_slots() == 2 and _have(&"wood") == 200, "e junta de volta")
	panel.close()


func _refusals() -> void:
	print("-- recusa o que não cabe")
	var box := _chest()
	# 15 machados e uma pilha de madeira quase cheia: 16 lugares.
	box.stock = {"axe": 15, "wood": 190}
	_clear_inventory()
	_player.inventory.add_item(_item(&"wood"), 100)
	_player.inventory.add_item(_item(&"stone"), 5)
	_player.inventory.add_item(_item(&"fiber"), 5)
	var panel := await _open(box)
	_check(box.get_used_slots() == 16, "16 lugares cheios")
	box.request_move.rpc_id(1, "stone", 5, true)
	_check(box.get_amount(_item(&"stone")) == 0 and _have(&"stone") == 5, "item novo não entra sem lugar")
	_check(panel.get_notice_text() == tr("NOTICE_CHEST_FULL"), "aviso de cheio: %s" % panel.get_notice_text())
	box.request_move.rpc_id(1, "wood", 100, true)
	_check(box.get_amount(_item(&"wood")) == 200 and _have(&"wood") == 90, "só completa a pilha aberta (%d)" % box.get_amount(_item(&"wood")))
	for bad: int in [0, -3, StorageBox.MAX_REQUEST_AMOUNT + 1]:
		box.request_move.rpc_id(1, "wood", bad, false)
	box.request_move.rpc_id(1, "nada", 1, false)
	box.request_move.rpc_id(1, "egg_dodo_fertile", 1, true)
	_check(box.get_amount(_item(&"wood")) == 200 and box.stock.size() == 2, "pedidos fora da faixa são descartados")
	panel.close()
	box.request_move.rpc_id(1, "wood", 10, false)
	_check(box.get_amount(_item(&"wood")) == 200, "sem a caixa aberta o host recusa")
	await _open(box)
	_player.place_at(box.global_position + Vector3(0.0, 0.1, 30.0))
	box.request_move.rpc_id(1, "wood", 10, false)
	_check(box.get_amount(_item(&"wood")) == 200, "longe o host recusa")
	await _frames(3)
	_check(not panel.visible, "longe a tela fecha")
	_clear_inventory()
	box.stock = {"wood": 800}
	await _open(box)
	box.request_move.rpc_id(1, "wood", 800, false)
	_check(_have(&"wood") == 800, "tira acima da Carga")
	_check(_player.inventory.get_load_band() == CarryRules.Band.OVERLOADED, "e fica sobrecarregado")
	panel.close()
	_clear_inventory()


func _pad_press(button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		root.push_input(event)
	await _frames(3)


func _pad() -> void:
	print("-- controle")
	var box := _chest()
	box.stock = {"wood": 10}
	_clear_inventory()
	_player.inventory.add_item(_item(&"stone"), 6)
	var panel := await _open(box)
	var view := panel.get_view()
	_check(root.gui_get_focus_owner() == view.get_grid(false).get_slots()[0], "abre com o foco no primeiro item")
	await _pad_press(JOY_BUTTON_X)
	_check(panel.visible and _have(&"stone") == 5 and box.get_amount(_item(&"stone")) == 1, "X move 1 e não fecha")
	await _pad_press(JOY_BUTTON_Y)
	_check(_have(&"stone") == 0 and box.get_amount(_item(&"stone")) == 6, "Y move a pilha")
	var right := view.get_grid(true).get_slots()[0]
	view.get_grid(false).get_slots()[3].grab_focus()
	await _pad_press(JOY_BUTTON_DPAD_RIGHT)
	_check(root.gui_get_focus_owner() == right, "o direcional passa de uma grade para a outra")
	panel.close()


func _dino_target() -> void:
	print("-- dino")
	var dino := load("res://scenes/dinos/dino.tscn").instantiate() as Dino
	dino.species = load("res://data/especies/triceratops.tres")
	dino.wild_level = 1
	dino.position = BASE + Vector3(0.0, 0.05, 20.0)
	_world.get_node("Dinos").add_child(dino)
	dino.set_physics_process(false)
	dino.taming.set("_owner_name", _player.player_name)
	dino.taming.set("_is_tamed", true)
	_clear_inventory()
	var cargo: ItemData = dino.species.get_carry_items()[0]
	_player.inventory.add_item(cargo, 12)
	_player.place_at(dino.global_position + Vector3(0.0, 0.1, 2.0))
	await _frames(3)
	var screen := root.find_children("*", "DinoScreen", true, false)[0] as DinoScreen
	dino.bag.request_move.rpc_id(1, String(cargo.id), 1, true)
	_check(dino.bag.get_amount(cargo) == 0, "bolsa fechada: o host recusa")
	_check(screen.open_for(dino), "a tela do dino abre")
	await _frames(3)
	var bag_panel := screen.get_bag_panel()
	var view := bag_panel.get_view()
	_check(screen.visible and bag_panel.visible, "com a carga à vista")
	await _drag(view.get_grid(false).get_slot_for(cargo), view.get_grid(true).get_slots()[0], KEY_SHIFT)
	_check(dino.bag.get_amount(cargo) == 6 and _player.inventory.get_amount(cargo) == 6, "Shift leva a metade ao dino (%d)" % dino.bag.get_amount(cargo))
	await _drag(view.get_grid(true).get_slot_for(cargo), view.get_grid(false).get_slots()[0])
	_check(dino.bag.get_amount(cargo) == 0 and _player.inventory.get_amount(cargo) == 12, "arrastar traz a pilha de volta")
	screen.close()
	dino.free()


func _save_and_destroy() -> void:
	print("-- save e destruição")
	var box := _chest()
	var wardrobe: StorageChest = null
	for node: Node in _world.get_node("Structures").get_children():
		if node is StorageChest and (node as StorageChest).text_prefix == "WARDROBE":
			wardrobe = node
	box.stock = {"wood": 120, "meat": 5}
	wardrobe.stock = {"stone": 70}
	var at := box.global_position
	var wardrobe_at := wardrobe.global_position
	_close_world()
	await _frames(1)
	await _open_world(false)
	box = null
	wardrobe = null
	for node: Node in _world.get_node("Structures").get_children():
		if node is StorageChest and (node as Node3D).global_position.distance_to(at) < 0.5:
			box = node
		if node is StorageChest and (node as Node3D).global_position.distance_to(wardrobe_at) < 0.5:
			wardrobe = node
	_check(box != null and box.stock == {"wood": 120, "meat": 5}, "baú volta do save")
	_check(wardrobe != null and wardrobe.stock == {"stone": 70} and wardrobe.slots == 32, "armário volta do save")
	if box == null or wardrobe == null:
		return
	wardrobe.load_save_data({"stock": {"stone": 5000, "egg_dodo_fertile": 3, "nada": 1}})
	_check(wardrobe.stock == {"stone": 5000} and wardrobe.get_used_slots() == 50,
			"save antigo acima dos lugares vira excedente; ovo e id estranho caem %s" % [wardrobe.stock])
	wardrobe.load_save_data({"stock": {"wood": 1600, "food_rotten": 4}})
	_check(int(wardrobe.stock.get("food_rotten", 0)) == 4, "o estragado que passou dos lugares não some")
	Durability.of(box).apply_damage(10000.0)
	await _frames(3)
	var bags: Array = []
	for node: Node in get_nodes_in_group(LootBag.GROUP):
		if (node as LootBag).debris_id == &"kit_storage_chest":
			bags.append(node)
	_check(not is_instance_valid(box) or not box.is_inside_tree(), "baú destruído some")
	_check(bags.size() == 1 and (bags[0] as LootBag).get_pack()["items"] == {"wood": 120, "meat": 5}, "sacolinha com o conteúdo")
	for id: StringName in [&"kit_storage_chest", &"kit_wardrobe"]:
		var kit := _item(id)
		_check(Catalog.get_recipes().any(func(r: RecipeData) -> bool: return r.result_item == kit), "%s tem receita" % id)
