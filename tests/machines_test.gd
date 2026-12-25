extends SceneTree
## Tela de dois lados nas máquinas, bancadas e canteiro (bloco 199): [E] abre, arrasta e divide,
## atalhos de tudo, receita escolhida na panela e no pilão, recusas do host, save antigo e novo,
## destruição e estrago do que fica na entrada. Combustível único e carvão da queima (bloco 220).
## godot --headless --fixed-fps 60 --path <worktree> -s tests/machines_test.gd
## (use APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados.)

const ErrorCounter = preload("res://tests/error_counter.gd")

const BASE := Vector3(30.0, 0.0, 30.0)

var _checks: int = 0
var _fails: int = 0
var _errors := ErrorCounter.new()
var _world: Node3D
var _player: Player
var _spots: int = 0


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
	await _campfire()
	await _forge()
	await _sawmill()
	await _composter()
	await _henhouse()
	await _pot()
	_fuel()
	await _mortar()
	await _benches()
	await _garden()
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
	await _frames(3)


func _item(id: StringName) -> ItemData:
	return Catalog.get_item(id)


func _have(id: StringName) -> int:
	return _player.inventory.get_amount(_item(id))


func _bag(amounts: Dictionary) -> void:
	_player.inventory.load_save_data({})
	for id: StringName in amounts:
		_player.inventory.add_item(_item(id), amounts[id])


func _place(kit_id: StringName) -> Node3D:
	var at := BASE + Vector3(9.0 * (_spots % 4), 0.0, 9.0 * (_spots / 4))
	_spots += 1
	_world.call("_on_structure_built", _item(kit_id).placed_scene, at, 0.0, 0.0, {}, _player)
	var structures := _world.get_node("Structures")
	return structures.get_child(structures.get_child_count() - 1) as Node3D


func _panel() -> MachinePanel:
	return get_first_node_in_group(Machine.PANEL_GROUP) as MachinePanel


func _hud_panel(type: String) -> ScreenPanel:
	return current_scene.get_node("PlayerHud").find_children("*", type, true, false)[0] as ScreenPanel


func _stand(at: Vector3) -> void:
	_player.place_at(at + Vector3(0.0, 0.1, 1.8))
	await _frames(3)


## Fecha o que houver, põe o jogador ao lado e aperta E (pelo mesmo caminho do jogo, no host).
func _open(machine: Machine) -> MachinePanel:
	var panel := _panel()
	panel.close()
	await _stand(machine.global_position)
	machine.interact(_player)
	await _frames(3)
	return panel


func _center(control: Control) -> Vector2:
	return control.get_global_transform_with_canvas() * (control.size / 2.0)


func _mouse(at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.global_position = at
	event.button_index = MOUSE_BUTTON_LEFT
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
	if from == null or to == null:
		_check(false, "slot para arrastar existe")
		return
	var start := _center(from)
	var end := _center(to)
	_mouse(start, true)
	_motion(start + Vector2(20, 0), start)
	_motion(end, start + Vector2(20, 0))
	if modifier != KEY_NONE:
		_key(modifier, true)
	_mouse(end, false)
	if modifier != KEY_NONE:
		_key(modifier, false)
	await _frames(3)


func _you(panel: ScreenPanel, id: StringName) -> InventorySlot:
	return panel.get_view().get_grid(false).get_slot_for(_item(id))


func _input_slot(panel: ScreenPanel) -> InventorySlot:
	return panel.get_view().get_grid(true).get_slots()[0]


func _output(panel: ScreenPanel, id: StringName) -> InventorySlot:
	return panel.get_view().get_output_grid().get_slot_for(_item(id))


## O que toda máquina precisa: abre, cabe na janela, recusa fechada, longe e fora da faixa.
func _common(machine: Machine, id: StringName, what: String) -> void:
	_bag({id: 10})
	var panel := await _open(machine)
	_check(panel.visible and panel.get_machine() == machine and _player.is_ui_busy(), "%s: [E] abre a tela" % what)
	await _frames(2)
	var rect := panel.get_global_transform() * Rect2(Vector2.ZERO, panel.size)
	_check(rect.position.y >= 0.0 and rect.end.y <= 648.0 - 90.0 and rect.position.x >= 0.0 and rect.end.x <= 1152.0,
			"%s: cabe na janela %s (escala %.2f)" % [what, rect, panel.scale.x])
	if not machine.has_input_grid():
		panel.close()
		return
	for bad: int in [0, -1, Machine.MAX_REQUEST_AMOUNT + 1]:
		machine.request_move.rpc_id(1, String(id), bad, true)
	machine.request_move.rpc_id(1, "nada", 1, true)
	_check(_have(id) == 10, "%s: pedido fora da faixa é descartado" % what)
	panel.close()
	_check(not _player.is_ui_busy(), "%s: fechar solta o jogador" % what)
	machine.request_move.rpc_id(1, String(id), 1, true)
	machine.request_all.rpc_id(1, false)
	_check(_have(id) == 10, "%s: fechada, o host recusa" % what)
	await _open(machine)
	_player.place_at(machine.global_position + Vector3(0.0, 0.1, 30.0))
	machine.request_move.rpc_id(1, String(id), 1, true)
	_check(_have(id) == 10, "%s: longe, o host recusa" % what)
	await _frames(3)
	_check(not panel.visible, "%s: longe a tela fecha" % what)


func _campfire() -> void:
	print("-- fogueira")
	var fire := _place(&"kit_campfire") as Campfire
	await _common(fire, &"meat", "fogueira")
	fire.load_save_data({"seconds_left": 0.0})
	_bag({&"meat": 8, &"wood": 6, &"potato": 3})
	var panel := await _open(fire)
	_check(_you(panel, &"meat") != null and _you(panel, &"wood") != null, "mochila mostra combustível e comida")
	await _drag(_you(panel, &"meat"), _input_slot(panel), KEY_SHIFT)
	_check(int(fire.queue.get("meat", 0)) == 4 and _have(&"meat") == 4, "Shift+arrastar põe metade na fila (%s)" % fire.queue)
	await _drag(_you(panel, &"wood"), _input_slot(panel))
	_check(fire.get_seconds_left() > 0.0 and _have(&"wood") < 6, "arrastar madeira alimenta o fogo (%.0f s)" % fire.get_seconds_left())
	fire.tick(fire.cook_seconds * 2.0 + 0.1)
	await _frames(2)
	_check(panel.get_rows("output").has("%s x2" % tr("ITEM_MEAT_COOKED")), "assado aparece na saída %s" % [panel.get_rows("output")])
	await _drag(_output(panel, &"meat_cooked"), panel.get_view().get_grid(false).get_slots()[5])
	_check(_have(&"meat_cooked") == 2 and not fire.output.has("meat_cooked"), "arrastar da saída para a mochila")
	_check(_you(panel, &"meat_cooked") == null, "o que não se assa não aparece na mochila")
	fire.request_move.rpc_id(1, "meat_cooked", 1, true)
	_check(_have(&"meat_cooked") == 2 and not fire.queue.has("meat_cooked"), "o host recusa o que não se assa")
	fire.tick(fire.cook_seconds + 0.1)
	await _frames(2)
	panel.get_take_all_button().pressed.emit()
	await _frames(2)
	_check(fire.get_output_total() == 0 and _have(&"meat_cooked") == 3, "Pegar tudo (%d)" % _have(&"meat_cooked"))
	_check(panel.get_rows("input") == PackedStringArray(["%s x%d" % [tr("ITEM_MEAT"), fire.get_queue_total()]]), "fila na entrada %s" % [panel.get_rows("input")])
	panel.close()


func _forge() -> void:
	print("-- forja")
	var forge := _place(&"kit_forge") as Forge
	await _common(forge, &"ore", "forja")
	_bag({&"ore": 10, &"charcoal": 5, &"wood": 8})
	var panel := await _open(forge)
	await _drag(_you(panel, &"ore"), _input_slot(panel))
	_check(forge.ore == 10 and forge.coal == 0 and _have(&"charcoal") == 5 and not forge.can_store(_item(&"charcoal")),
			"arrasta o minério; o carvão nem aparece (%d/%d)" % [forge.ore, forge.coal])
	forge.request_move.rpc_id(1, "charcoal", 5, true)
	_check(forge.coal == 0 and forge.fuel_seconds == 0.0 and _have(&"charcoal") == 5, "o host recusa carvão como combustível")
	forge.tick(forge.smelt_seconds * 2.0)
	_check(forge.ingots == 0 and forge.ore == 10 and panel.get_state_text() == tr("FIRE_NO_FUEL"), "sem combustível não funde")
	await _drag(_you(panel, &"wood"), _input_slot(panel))
	_check(forge.wood == 0 and forge.fuel_seconds > 250.0 and _have(&"wood") == 3, "madeira vira fogo, até o teto (%.0f)" % forge.fuel_seconds)
	await _frames(2)
	var fuel_bar := tr("CAMPFIRE_FUEL").format({"time": Campfire.format_time(forge.fuel_seconds)})
	_check(forge.get_bars()[0][0] == fuel_bar, "o painel mostra o tempo do fogo (%s)" % fuel_bar)
	forge.tick(forge.smelt_seconds * 2.0 + 0.1)
	await _frames(2)
	_check(forge.ingots == 2 and _output(panel, &"iron_ingot") != null, "lingotes na saída")
	await _drag(_output(panel, &"iron_ingot"), panel.get_view().get_grid(false).get_slots()[6])
	_check(_have(&"iron_ingot") == 2 and forge.ingots == 0, "arrastar o lingote")
	panel.close()
	_forge_rules(forge)


## Combustível e conta do fundir, sem a tela.
func _forge_rules(forge: Forge) -> void:
	forge.set_physics_process(false)
	forge.load_save_data({})
	_bag({&"thatch": 2, &"wood": 2, &"plank": 2, &"match": 2, &"charcoal": 2})
	for entry: Array in [[&"thatch", 30.0], [&"wood", 60.0], [&"plank", 60.0], [&"match", 90.0]]:
		forge.load_save_data({})
		var reason := forge.apply_move(_player, _item(entry[0]), 1, true)
		_check(reason == "" and forge.fuel_seconds == entry[1] and _have(entry[0]) == 1,
				"%s dá %.0f s (%.0f)" % [entry[0], entry[1], forge.fuel_seconds])
		forge.tick(entry[1] - 0.5)
		var lit := forge.is_lit() and (forge.get_node("HeatSource") as HeatSource).active
		forge.tick(0.5)
		_check(lit and not forge.is_lit() and not (forge.get_node("HeatSource") as HeatSource).active,
				"%s: acesa e quente até o fim, depois apaga" % entry[0])
	forge.load_save_data({})
	forge.apply_move(_player, _item(&"charcoal"), 2, true)
	_check(forge.coal == 0 and forge.fuel_seconds == 0.0 and _have(&"charcoal") == 2, "carvão não entra")
	forge.load_save_data({"ore": 5, "fuel": 30.0})
	forge.tick(forge.smelt_seconds)
	_check(forge.ingots == 1 and forge.ore == 3 and forge.coal == 0, "2 minérios dão 1 lingote sem carvão")
	forge.tick(forge.smelt_seconds * 3.0)
	_check(forge.ingots == 1 and not forge.is_lit() and absf(forge.progress - 10.0) < 0.001 and not forge.is_working(),
			"apagou no meio: para de fundir e guarda o ponto (%.1f)" % forge.progress)
	forge.apply_move(_player, _item(&"thatch"), 1, true)
	forge.tick(10.0)
	_check(forge.ingots == 2 and forge.ore == 1, "reacesa, termina o lote")
	var data: Dictionary = JSON.parse_string(JSON.stringify(forge.get_save_data()))
	forge.load_save_data({})
	forge.load_save_data(data)
	_check(forge.fuel_seconds == 20.0 and forge.ingots == 2, "save novo guarda o fogo (%.0f)" % forge.fuel_seconds)
	forge.load_save_data({"fuel": 1.0e9})
	_check(forge.fuel_seconds == forge.max_fuel_seconds, "fogo forjado cortado no teto")
	forge.load_save_data({"fuel": "muito"})
	_check(forge.fuel_seconds == 0.0, "fogo inválido vira 0")
	# Save de antes: o carvão era o combustível.
	_bag({})
	forge.load_save_data({"mode": "SMELT", "ore": 4, "wood": 0, "coal": 7, "ingots": 1, "progress": 5.0})
	var out: Array = forge.get_output_stacks()
	_check(forge.coal == 7 and not forge.is_lit() and out.size() == 2 and out[0][0] == _item(&"charcoal") and out[0][1] == 7,
			"save antigo: o carvão está na saída e a forja apagada")
	_check(forge.get_drop_contents().get("charcoal") == 7, "quebrando, o carvão cai")
	forge.apply_move(_player, _item(&"charcoal"), 7, false)
	_check(forge.coal == 0 and _have(&"charcoal") == 7, "o carvão antigo volta para a mochila")
	# Save de quem estava carvoejando: a madeira da entrada vira item na saída.
	_bag({})
	forge.load_save_data({"mode": "CHARCOAL", "ore": 4, "wood": 8, "coal": 2, "ingots": 0, "progress": 5.0})
	out = forge.get_output_stacks()
	_check(forge.wood == 8 and forge.progress == 0.0 and not forge.is_lit() and out.any(func(s: Array) -> bool: return s[0] == _item(&"wood") and s[1] == 8)
			and forge.get_input_stacks() == [[_item(&"ore"), 4]], "save carvoejando: madeira na saída, apagada %s" % [out])
	forge.apply_move(_player, _item(&"wood"), 8, false)
	_check(forge.wood == 0 and _have(&"wood") == 8 and forge.coal == 2, "a madeira devolvida vai para a mochila")


func _sawmill() -> void:
	print("-- serraria")
	var saw := _place(&"kit_sawmill") as Sawmill
	await _common(saw, &"wood", "serraria")
	_bag({&"wood": 60})
	var panel := await _open(saw)
	await _drag(_you(panel, &"wood"), _input_slot(panel))
	_check(saw.wood == saw.input_capacity and _have(&"wood") == 60 - saw.input_capacity, "só entra o que cabe (%d)" % saw.wood)
	saw.tick(saw.seconds_per_plank * 3.0 + 0.1)
	await _frames(2)
	panel.get_take_all_button().pressed.emit()
	await _frames(2)
	_check(saw.planks == 0 and _have(&"plank") == 3, "Pegar tudo leva as tábuas")
	await _drag(panel.get_view().get_grid(true).get_slots()[0], panel.get_view().get_grid(false).get_slots()[6])
	_check(saw.wood == 0, "a madeira da entrada volta (%d)" % saw.wood)
	panel.close()
	saw.load_save_data({"wood": 7, "planks": 2, "progress": 1.0})
	_check(saw.wood == 7 and saw.planks == 2, "save de antes carrega")


func _composter() -> void:
	print("-- composteira")
	var box := _place(&"kit_composter") as Composter
	await _common(box, &"dung", "composteira")
	box.load_save_data({"dung": 0, "scraps": 0, "ready": 3, "progress": 0.0})
	_bag({&"dung": 6, &"food_rotten": 3, &"wood": 1})
	var panel := await _open(box)
	_check(panel.get_put_all_button().visible and _you(panel, &"wood") == null, "tem Depositar tudo e só mostra o que aceita")
	panel.get_put_all_button().pressed.emit()
	await _frames(2)
	_check(box.dung == 6 and box.scraps == 3 and _have(&"dung") == 0, "Depositar tudo (%d/%d)" % [box.dung, box.scraps])
	panel.get_take_all_button().pressed.emit()
	await _frames(2)
	_check(_have(&"fertilizer") == 3 and box.ready_amount == 0 and box.dung == 6, "Pegar tudo só tira o adubo")
	await _drag(panel.get_view().get_grid(true).get_slot_for(_item(&"dung")), panel.get_view().get_grid(false).get_slots()[7])
	_check(_have(&"dung") == 6 and box.dung == 0, "o esterco pode sair de volta")
	panel.close()


func _henhouse() -> void:
	print("-- galinheiro")
	var coop := _place(&"kit_henhouse") as WorkStation
	await _common(coop, &"egg_dodo", "galinheiro")
	coop.load_save_data({"stored": 9})
	_bag({})
	var panel := await _open(coop)
	_check(not panel.get_view().get_grid(true).is_visible_in_tree() and _output(panel, &"egg_dodo") != null, "só a grade de saída")
	coop.request_move.rpc_id(1, "egg_dodo", 1, true)
	await _drag(_output(panel, &"egg_dodo"), panel.get_view().get_grid(false).get_slots()[0], KEY_SHIFT)
	_check(coop.stored == 4 and _have(&"egg_dodo") == 5, "Shift+arrastar leva metade dos ovos (%d)" % coop.stored)
	panel.get_take_all_button().pressed.emit()
	await _frames(2)
	_check(coop.stored == 0 and _have(&"egg_dodo") == 9, "Pegar tudo")
	panel.close()


func _pot() -> void:
	print("-- panela")
	var pot := _place(&"kit_cooking_pot") as CookingPot
	await _common(pot, &"potato", "panela")
	# Cobre a ração herbívora de fruta e o ensopado: sai o prato escolhido, não o primeiro.
	_bag({&"egg_dodo": 2, &"red_berry": 2, &"fiber": 2, &"potato": 4, &"turnip": 4, &"wood": 5, &"canteen": 1})
	_player.needs.canteen_sips = 0
	var panel := await _open(pot)
	await _drag(_you(panel, &"potato"), _input_slot(panel))
	_check(int(pot.input.get("potato", 0)) == 4 and _have(&"potato") == 0, "batata fica na panela")
	var stew := panel.get_recipe_button("stew")
	_check(stew != null and panel.get_recipe_button("ration_herbivore") != null and stew.disabled, "lista de receitas")
	await _drag(_you(panel, &"wood"), _input_slot(panel))
	_check(pot.fuel_seconds > 290.0 and _have(&"wood") == 0 and not pot.input.has("wood"), "madeira arrastada vira fogo (%.0f)" % pot.fuel_seconds)
	_check(pot.start(_player, pot.find_recipe("stew")) == "NOTICE_MISSING_ITEMS", "sem água não faz ensopado")
	_player.needs.canteen_sips = 3
	var sips := 3
	await _frames(3)
	_check(stew.disabled and pot.start(_player, pot.find_recipe("stew")) == "NOTICE_MISSING_ITEMS" and _have(&"turnip") == 4,
			"com o nabo só na mochila não cozinha")
	await _drag(_you(panel, &"turnip"), _input_slot(panel))
	await _frames(3)
	_check(not stew.disabled, "com água e ingredientes na entrada o ensopado libera")
	stew.pressed.emit()
	await _frames(3)
	_check(pot.cooking == "stew", "cozinha o prato escolhido (%s)" % pot.cooking)
	_check(int(pot.input.get("potato", 0)) == 2 and int(pot.input.get("turnip", 0)) == 2 and _have(&"red_berry") == 2,
			"gasta só o que está na entrada %s" % [pot.input])
	_check(_player.needs.canteen_sips == sips - 1, "gasta um gole")
	_check(panel.get_recipe_button("ration_herbivore").disabled, "ocupada não aceita outra")
	pot.request_start.rpc_id(1, "ration_herbivore", 1)
	_check(pot.cooking == "stew" and panel.get_notice_text() == tr("NOTICE_MACHINE_BUSY"), "o host recusa ocupada")
	pot.tick(pot.cook_seconds + 0.1)
	await _frames(2)
	_check(pot.batch == "stew" and _output(panel, &"stew") != null, "lote na saída")
	panel.get_take_all_button().pressed.emit()
	await _frames(2)
	_check(_have(&"stew") == 1 and not pot.has_ready_batch(), "Pegar tudo leva o ensopado")
	for bad: Array in [["nada", 1], ["stew", 0], ["stew", -2]]:
		pot.request_start.rpc_id(1, bad[0], bad[1])
	_check(not pot.is_cooking(), "receita desconhecida e lotes fora da faixa são descartados")
	# Estrago do que fica dentro.
	_bag({&"meat": 4})
	panel.close()
	pot.input = {}
	await _open(pot)
	pot.request_move.rpc_id(1, "meat", 4, true)
	var meat := _item(&"meat")
	pot.tick_spoil(meat.spoil_epoch_seconds + 1.0)
	_check(int(pot.input.get(String(meat.spoils_into.id), 0)) == 1 and int(pot.input.get("meat", 0)) == 3, "carne na panela estraga 1 por vez %s" % [pot.input])
	# Save: novo, antigo e adulterado; destruição devolve o que há dentro.
	pot.load_save_data({"cooking": "stew", "time_left": 5.0, "batch": "", "batch_amount": 0, "input": {"potato": 3}})
	var saved: Dictionary = JSON.parse_string(JSON.stringify(pot.get_save_data()))
	pot.load_save_data(saved)
	_check(pot.cooking == "stew" and int(pot.input.get("potato", 0)) == 3, "save novo ida e volta")
	pot.load_save_data({"cooking": "", "time_left": 0.0, "batch": "stew", "batch_amount": 1})
	_check(pot.has_ready_batch() and pot.input.is_empty(), "save antigo, sem entrada, carrega o lote")
	pot.load_save_data({"input": {"potato": 9999, "stone": 5, "x": 1}, "batch": "stew", "batch_amount": 1})
	_check(pot.input == {"potato": pot.input_capacity}, "save adulterado é cortado %s" % [pot.input])
	_check(pot.get_drop_contents() == {"potato": pot.input_capacity, "stew": 1}, "quebrar devolve entrada e lote")
	_panel().close()


## Uma tabela só para as três fontes; o carvão sai da queima (bloco 220).
func _fuel() -> void:
	print("-- combustível")
	var fire := _place(&"kit_campfire") as Campfire
	var pot := _place(&"kit_cooking_pot") as CookingPot
	var forge := _place(&"kit_forge") as Forge
	var machines: Array[Machine] = [fire, pot, forge]
	for machine in machines:
		machine.set_physics_process(false)
	_check(FireBox.TABLE.entries.size() == 4 and FireBox.find(_item(&"charcoal")) == null, "tabela: 4 combustíveis, carvão não")
	for entry: Array in [[&"thatch", 30.0, 0], [&"wood", 60.0, 1], [&"plank", 60.0, 1], [&"match", 90.0, 0]]:
		for machine in machines:
			var what := "%s em %s" % [entry[0], machine.get_title_key()]
			machine.load_save_data({})
			_bag({entry[0]: 1})
			var reason: String = machine.apply_move(_player, _item(entry[0]), 1, true)
			_check(reason == "" and _fire_of(machine) == entry[1] and _have(entry[0]) == 0, "%s: %.0f s" % [what, _fire_of(machine)])
			machine.call(&"tick", entry[1] - 0.5)
			var early := _coal_of(machine) == 0 and _fire_of(machine) > 0.0 and _hot(machine)
			machine.call(&"tick", 0.5)
			_check(early and _fire_of(machine) == 0.0 and not _hot(machine) and _coal_of(machine) == entry[2],
					"%s: carvão %d só ao terminar" % [what, _coal_of(machine)])
	# Várias unidades, em passos pequenos, com o save no meio; a palha na frente não dá carvão.
	for machine in machines:
		var what := machine.get_title_key()
		machine.load_save_data({})
		_bag({&"thatch": 1, &"wood": 2, &"plank": 1})
		for id: StringName in [&"thatch", &"wood", &"plank"]:
			machine.apply_move(_player, _item(id), 2, true)
		for i in 895:
			machine.call(&"tick", 0.1)
		_check(_coal_of(machine) == 0, "%s: nenhum antes da primeira madeira acabar" % what)
		var saved: Dictionary = JSON.parse_string(JSON.stringify(machine.call(&"get_save_data")))
		machine.load_save_data({})
		machine.load_save_data(saved)
		for i in 1300:
			machine.call(&"tick", 0.1)
		_check(_coal_of(machine) == 3 and _fire_of(machine) == 0.0, "%s: 3 madeiras e tábua, 3 carvões (%d)" % [what, _coal_of(machine)])
		machine.load_save_data({"seconds_left": 10.0, "fuel": 10.0, "charcoal_marks": [-1.0, 500.0, "x", 10.0]})
		machine.call(&"tick", 10.0)
		_check(_coal_of(machine) == 1, "%s: marca adulterada é descartada (%d)" % [what, _coal_of(machine)])
	# Saída cheia: o carvão se perde e o fogo segue.
	fire.load_save_data({"output": {"meat_cooked": fire.output_capacity}})
	pot.load_save_data({"coal": pot.charcoal_capacity})
	forge.load_save_data({"coal": forge.coal_capacity})
	for machine in machines:
		var before := _coal_of(machine)
		_bag({&"wood": 2})
		machine.apply_move(_player, _item(&"wood"), 2, true)
		machine.call(&"tick", 61.0)
		_check(_coal_of(machine) == before and _fire_of(machine) == 59.0, "%s: saída cheia perde o carvão sem travar" % machine.get_title_key())
	# Teto: o terceiro fósforo cabe (270 s), o quarto não.
	for machine in machines:
		machine.load_save_data({})
		_bag({&"match": 5})
		machine.apply_move(_player, _item(&"match"), 5, true)
		var reason: String = machine.apply_move(_player, _item(&"match"), 1, true)
		_check(_fire_of(machine) == 270.0 and _have(&"match") == 2 and reason.ends_with("_FULL"), "%s: teto (%s)" % [machine.get_title_key(), reason])
	# Panela sem fogo não cozinha nem esquenta.
	pot.load_save_data({})
	_bag({})
	pot.input = {"potato": 2, "turnip": 2}
	_player.needs.canteen_sips = 3
	_check(pot.start(_player, pot.find_recipe("stew")) == "" and pot.is_cooking(), "apagada aceita o pedido")
	pot.tick(pot.cook_seconds * 5.0)
	_check(pot.time_left == pot.cook_seconds and not pot.has_ready_batch() and not _hot(pot)
			and pot.get_state_text() == tr("FIRE_NO_FUEL"), "panela apagada não cozinha nem aquece")
	pot.load_save_data({"cooking": "stew", "time_left": 20.0, "fuel": 5.0})
	pot.tick(100.0)
	_check(pot.time_left == 15.0 and not pot.is_lit(), "apagou no meio: guarda o ponto (%.0f)" % pot.time_left)
	_bag({&"thatch": 1})
	pot.apply_move(_player, _item(&"thatch"), 1, true)
	pot.tick(15.0)
	_check(pot.batch == "stew" and _hot(pot), "reacesa, termina; acesa continua quente")
	pot.load_save_data({"coal": 2, "batch": "stew", "batch_amount": 1})
	_check(pot.get_drop_contents() == {"stew": 1, "charcoal": 2} and pot.get_output_stacks().size() == 2, "lote e carvão na saída")
	_bag({})
	pot.apply_move(_player, _item(&"charcoal"), 2, false)
	_check(pot.coal == 0 and _have(&"charcoal") == 2, "carvão vai para a mochila")
	# Save antigo da panela: apagada, sem perder ingredientes nem a lenha da entrada.
	_bag({})
	pot.load_save_data({"cooking": "stew", "time_left": 12.0, "input": {"potato": 3, "wood": 2}})
	_check(not pot.is_lit() and pot.is_cooking() and pot.time_left == 12.0 and pot.input == {"potato": 3, "wood": 2},
			"panela antiga carrega apagada %s" % [pot.input])
	pot.apply_move(_player, _item(&"wood"), 2, false)
	_check(_have(&"wood") == 2 and pot.input == {"potato": 3}, "a lenha antiga volta para a mochila")
	# Save antigo da fogueira: o que já queimava não dá carvão.
	fire.load_save_data({"seconds_left": 50.0, "charcoal_acc": 2})
	fire.tick(50.0)
	_check(_coal_of(fire) == 0 and not fire.is_lit(), "fogueira antiga carrega o fogo, sem carvão pendente")
	for machine in machines:
		machine.free()


func _fire_of(machine: Machine) -> float:
	if machine is Campfire:
		return (machine as Campfire).get_seconds_left()
	return machine.get(&"fuel_seconds")


func _coal_of(machine: Machine) -> int:
	if machine is Campfire:
		return int((machine as Campfire).output.get("charcoal", 0))
	return machine.get(&"coal")


func _hot(machine: Machine) -> bool:
	return (machine.get_node("HeatSource") as HeatSource).active


func _mortar() -> void:
	print("-- pilão")
	var mortar := _place(&"kit_pestle") as Mortar
	await _common(mortar, &"stone", "pilão")
	_bag({&"stone": 8, &"flint": 8, &"meat_rotten": 2, &"herb": 2})
	var panel := await _open(mortar)
	await _drag(_you(panel, &"stone"), _input_slot(panel), KEY_CTRL)
	_check(panel.get_view().is_choosing() and mortar.input.is_empty(), "Ctrl+arrastar abre a escolha")
	panel.get_view().get_slider().value = 3
	panel.get_view().get_confirm_button().pressed.emit()
	await _frames(3)
	_check(int(mortar.input.get("stone", 0)) == 3 and _have(&"stone") == 5, "põe a quantidade escolhida")
	await _frames(2)
	_check(panel.get_recipe_button("narcotic").disabled, "ingrediente só na mochila: não mói")
	for put: Array in [["stone", 2], ["flint", 5], ["meat_rotten", 1], ["herb", 1]]:
		mortar.request_move.rpc_id(1, put[0], put[1], true)
	await _frames(3)
	_check(panel.get_recipe_button("narcotic") != null and panel.get_recipe_button("match", true).text == tr("BTN_GRIND").format({"n": 5}), "escolha e vários lotes")
	panel.get_recipe_button("narcotic").pressed.emit()
	await _frames(2)
	_check(mortar.cooking == "narcotic" and mortar.lots == 1, "mói a mistura escolhida, 1 lote (%s)" % mortar.cooking)
	mortar.tick(100.0)
	await _frames(2)
	_check(mortar.batch == "narcotic" and mortar.batch_amount == 2, "lote pronto")
	panel.get_take_all_button().pressed.emit()
	await _frames(2)
	_check(_have(&"narcotic") == 2, "Pegar tudo")
	panel.get_recipe_button("match", true).pressed.emit()
	await _frames(2)
	_check(mortar.lots == 5 and mortar.input.is_empty() and _have(&"stone") == 3 and _have(&"flint") == 3,
			"5 lotes só da entrada (%d, pedra %d na mochila)" % [mortar.lots, _have(&"stone")])
	mortar.load_save_data({"cooking": "match", "lots": 2, "time_left": 3.0, "batch": "match", "batch_amount": 2})
	_check(mortar.lots == 2 and mortar.batch_amount == 2 and mortar.input.is_empty(), "save antigo carrega")
	panel.close()


func _benches() -> void:
	print("-- bancadas")
	_player.progress.level = 100
	# Toda estação citada numa receita tem de estar na lista abaixo.
	var wanted: Dictionary[StringName, bool] = {}
	for r: RecipeData in Catalog.get_recipes():
		if r.requires_station != &"":
			wanted[r.requires_station] = true
	_check(wanted.size() == 3 and wanted.has_all([&"rustic_workbench", &"carpenter_bench", &"smith_table"]),
			"estações de criação cobertas: %s" % [wanted.keys()])
	for entry: Array in [[&"kit_rustic_workbench", &"rustic_workbench"], [&"kit_carpenter_bench", &"carpenter_bench"],
			[&"kit_smith_table", &"smith_table"]]:
		var bench := _place(entry[0])
		var panel := _hud_panel("BenchPanel") as BenchPanel
		var recipes := Catalog.get_recipes().filter(
				func(r: RecipeData) -> bool: return r.requires_station == entry[1])
		var recipe: RecipeData = recipes[0]
		_player.inventory.load_save_data({})
		for item: ItemData in recipe.ingredients:
			(bench as CraftingStation).storage.deposit(item, recipe.ingredients[item])
		var first: ItemData = recipe.ingredients.keys()[0]
		_player.inventory.add_item(first, recipe.ingredients[first])
		await _stand(bench.global_position)
		var interaction := bench.find_children("*", "StationInteraction", true, false)[0] as StationInteraction
		interaction.interact(_player)
		await _frames(3)
		_check(panel.visible and panel.get_station_id() == entry[1], "%s: [E] abre a tela" % entry[1])
		_check(panel.get_recipe_rows().size() == recipes.size(), "%s: %d receitas" % [entry[1], recipes.size()])
		_check(panel.get_view().get_grid(false).get_slot_for(first) != null, "%s: mochila à esquerda" % entry[1])
		var grid := panel.get_view().get_grid(false)
		var slot := grid.get_slot_for(first)
		var row := panel.get_row(recipe)
		_check(grid.is_visible_in_tree() and slot.is_visible_in_tree() and slot.get_global_rect().has_area()
				and panel.get_global_rect().encloses(slot.get_global_rect()), "%s: grade desenhada dentro da tela" % entry[1])
		_check(row.is_visible_in_tree() and grid.get_global_rect().end.x < row.get_global_rect().position.x,
				"%s: receitas visíveis à direita da grade" % entry[1])
		var other := panel.get_view().get_grid(true)
		_check(other.is_visible_in_tree() and other.get_slots().size() == 16
				and grid.get_global_rect().end.x < other.get_global_rect().position.x
				and other.get_global_rect().end.x < row.get_global_rect().position.x,
				"%s: inventário da bancada entre a mochila e as receitas" % entry[1])
		var rect := panel.get_global_transform() * Rect2(Vector2.ZERO, panel.size)
		_check(rect.position.y >= 0.0 and rect.end.y <= 648.0 - 90.0, "%s: cabe na janela %s" % [entry[1], rect])
		panel.get_row(recipe).craft_button.pressed.emit()
		await _frames(3)
		var stock := (bench as CraftingStation).storage
		_check(_player.inventory.get_amount(recipe.result_item) == 0 and stock.get_amount(recipe.result_item) >= 1,
				"%s: cria da bancada, produto na bancada" % entry[1])
		var consumed := true
		for item: ItemData in recipe.ingredients:
			consumed = consumed and stock.get_amount(item) == 0
		_check(consumed and _player.inventory.get_amount(first) == recipe.ingredients[first],
				"%s: criar tira os ingredientes só da bancada" % entry[1])
		_check(row.is_chip_missing(first) and row.craft_button.disabled, "%s: mostra o que falta e trava o botão" % entry[1])
		panel.close()
		_check(not _player.is_ui_busy(), "%s: fecha" % entry[1])
		interaction.interact(_player)
		await _frames(3)
		_player.place_at(bench.global_position + Vector3(0.0, 0.1, 30.0))
		await _frames(3)
		_check(not panel.visible, "%s: longe a tela fecha" % entry[1])
	_check(not (_player.is_ui_busy()), "bancadas soltam o jogador")


func _garden() -> void:
	print("-- canteiro")
	var bed := _place(&"kit_garden_bed") as GardenBed
	var seeds := _hud_panel("SeedPanel") as SeedPanel
	_bag({&"seed_potato": 3, &"wood": 2})
	await _stand(bed.global_position)
	_check(bed.opens_local_ui(_player), "vazio abre tela")
	_check(seeds.plant_or_ask(bed) == "" and seeds.visible and bed.crop_id == &"", "sem semente na barra, abre a tela")
	_check(_you(seeds, &"seed_potato") != null and _you(seeds, &"wood") == null, "só as sementes à esquerda")
	var replant := bed.replant
	seeds.get_replant_button().pressed.emit()
	await _frames(2)
	_check(bed.replant != replant, "botão do replantio")
	await _drag(_you(seeds, &"seed_potato"), _input_slot(seeds))
	_check(bed.crop_id != &"" and _have(&"seed_potato") == 2 and not seeds.visible, "arrastar a semente planta uma (%d)" % _have(&"seed_potato"))
	var other := _place(&"kit_garden_bed") as GardenBed
	await _stand(other.global_position)
	_player.hotbar.assign(_player.hotbar.selected_slot, _item(&"seed_potato"))
	await _frames(2)
	_check(seeds.plant_or_ask(other) == "" and not seeds.visible and other.crop_id != &"" and _have(&"seed_potato") == 1,
			"semente selecionada na barra planta direto")
	_bag({})
	var third := _place(&"kit_garden_bed") as GardenBed
	await _stand(third.global_position)
	_check(seeds.plant_or_ask(third) == "NOTICE_GARDEN_NO_SEED" and not seeds.visible, "sem semente, aviso")
