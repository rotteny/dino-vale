extends SceneTree
## Pilhas por item (bloco 211): pilha máxima, não empilháveis, cheio por espaço e por peso, o
## vestido fora dos lugares, estrago 1 por vez, carne podre sumindo, geladeira e cocho, save antigo
## com excedente e pedidos forjados.
## godot --headless --fixed-fps 60 --path <worktree> -s tests/stacks_test.gd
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
	_item_table()
	_stacking()
	_full_by_slot_and_weight()
	await _worn()
	_spoiling()
	await _boxes()
	_old_saves()
	_loot()
	_forged_requests()
	await _panel()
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
	# O relógio dos quadros não entra nas contas: só os ticks chamados pelo teste.
	_inventory.set_physics_process(false)
	await _frames(3)


func _item(id: StringName) -> ItemData:
	return Catalog.get_item(id)


func _clear() -> void:
	_inventory.load_save_data({})


func _amounts(stacks: Array) -> Array:
	var amounts: Array = []
	for index in stacks.size():
		var entry: Variant = stacks[index]
		if entry is Array:
			amounts.append(entry[1])
	return amounts


func _bag_amounts() -> Array:
	return _amounts(_inventory.get_grid_stacks())


func _item_table() -> void:
	var expected := {
		"wood": 200, "plank": 200, "fiber": 200, "thatch": 200, "meat": 100, "stone": 100,
		"kit_wood_wall": 50, "stew": 20, "egg_dodo": 20, "kit_wood_gate": 5, "kit_garden_bed": 10,
		"kit_forge": 1, "egg_dodo_fertile": 1, "egg_triceratops": 1, "axe": 1, "bow": 1,
		"shirt_fiber": 1, "saddle_triceratops": 1, "canteen": 1,
	}
	var wrong: Array = []
	for id: String in expected:
		if _item(id).max_stack != expected[id]:
			wrong.append("%s=%d" % [id, _item(id).max_stack])
	for item: ItemData in Catalog.get_items():
		if (item.is_egg() or item.is_tool() or item.is_wearable() or item.is_saddle() or item.is_canteen()) \
				and item.max_stack != 1:
			wrong.append(String(item.id))
	_check(wrong.is_empty(), "pilha máxima de cada item conforme a spec %s" % [wrong])


func _stacking() -> void:
	_clear()
	_check(_inventory.add_item(_item(&"meat"), 101) == 101 and _bag_amounts() == [100, 1], "101 carnes viram 100 + 1")
	_inventory.add_item(_item(&"axe"), 2)
	_check(_bag_amounts() == [100, 1, 1, 1], "2 machados ocupam 2 lugares %s" % [_bag_amounts()])
	_clear()
	for owner_name: String in ["a", "b"]:
		_inventory.add_egg({"species": "dodo", "owner": owner_name})
	_check(_inventory.get_used_slots() == 2 and _inventory.get_amount(_item(&"egg_dodo_fertile")) == 2,
			"2 ovos da mesma espécie ocupam 2 lugares")
	_clear()
	_inventory.add_item(_item(&"wood"), 250)
	_check(_inventory.arrange(0, 5, 60) and _bag_amounts() == [140, 50, 60], "dividir abre pilha no lugar pedido %s" % [_bag_amounts()])
	_check(_inventory.arrange(5, 0, 60) and _inventory.get_slot_stack(0)["amount"] == 200 and _bag_amounts() == [200, 50],
			"juntar para na pilha máxima %s" % [_bag_amounts()])
	_check(_inventory.arrange(1, 0, 50) and _inventory.get_slot_stack(0)["amount"] == 50, "pilha cheia troca de lugar")
	_check(_inventory.get_amount(_item(&"wood")) == 250, "arrumar não cria nem apaga")


func _full_by_slot_and_weight() -> void:
	_clear()
	var rejected: Array = []
	var on_rejected := func(item: ItemData) -> void: rejected.append(item)
	_inventory.item_rejected.connect(on_rejected)
	_check(_inventory.add_item(_item(&"axe"), 31) == 30 and _inventory.get_used_slots() == 30, "30 lugares, o 31º não entra")
	_check(rejected.size() == 1, "e avisa")
	_check(_inventory.add_item(_item(&"wood"), 1) == 0, "sem lugar, nem 1 madeira")
	_clear()
	_inventory.add_item(_item(&"axe"), 29)
	_inventory.add_item(_item(&"wood"), 190)
	_check(_inventory.add_item(_item(&"wood"), 50) == 10, "só completa a pilha parcial, o resto fica na origem")
	var cost: Dictionary[ItemData, int] = {_item(&"axe"): 1}
	var none: Dictionary[ItemData, int] = {}
	_check(not _inventory.has_room_after_spending(none, _item(&"stone"), 1)
			and _inventory.has_room_after_spending(cost, _item(&"stone"), 1), "criar conta o lugar que o custo libera")
	var bush := get_first_node_in_group(&"bushes") as Bush
	if bush == null:
		bush = _world.get_node("Bushes").get_child(0) as Bush
	var before := bush.fiber_left + bush.fruit_left
	bush.interact(_player)
	_check(before > 0 and bush.fiber_left + bush.fruit_left == before, "coleta sem lugar não consome o recurso")
	_inventory.item_rejected.disconnect(on_rejected)
	# Peso: com o teto ligado, para pelo peso antes dos lugares.
	_clear()
	var max_weight := _inventory.max_weight
	_inventory.allow_overweight = false
	_inventory.max_weight = 10.0
	_check(_inventory.add_item(_item(&"stone"), 50) == 10, "cheio por peso antes dos lugares")
	_inventory.allow_overweight = true
	_inventory.max_weight = max_weight


func _worn() -> void:
	_clear()
	_inventory.add_item(_item(&"shirt_fiber"), 1)
	_inventory.add_item(_item(&"axe"), 29)
	_check(_inventory.get_used_slots() == 30, "mochila cheia com a camisa dentro")
	_player.equipment.equip_item(_item(&"shirt_fiber"))
	await _frames(2)
	_check(_inventory.get_used_slots() == 29 and _inventory.get_amount(_item(&"shirt_fiber")) == 1,
			"vestida, a camisa libera o lugar (%d)" % _inventory.get_used_slots())
	_check(_inventory.add_item(_item(&"wood"), 5) == 5, "e o lugar recebe outra coisa")
	var saved := _inventory.get_slot_save_data()
	var totals := _inventory.get_save_data()
	var equipment_data := _player.equipment.get_save_data()
	_inventory.load_save_data(totals, saved)
	_player.equipment.load_save_data(equipment_data)
	_check(_inventory.get_used_slots() == 30 and _inventory.get_amount(_item(&"shirt_fiber")) == 1,
			"save e carga mantêm o vestido fora dos lugares")
	_player.equipment.unequip_slot(EquipmentRules.Slot.CHEST)
	await _frames(2)
	_check(_inventory.get_used_slots() == 31 and _inventory.get_amount(_item(&"shirt_fiber")) == 1,
			"tirar com a mochila cheia deixa excedente, sem perder")


func _spoiling() -> void:
	var meat := _item(&"meat")
	var rot := _item(&"meat_rotten")
	var full := meat.spoil_epoch_seconds
	_clear()
	_inventory.add_item(meat, 100)
	_inventory.tick_spoil(full - 1.0)
	_check(_inventory.get_amount(meat) == 100, "antes do tempo cheio, nada estraga")
	_inventory.tick_spoil(2.0)
	_check(_inventory.get_amount(meat) == 99 and _inventory.get_amount(rot) == 1, "estraga exatamente 1")
	_inventory.tick_spoil(full - 2.0)
	_check(_inventory.get_amount(meat) == 99, "o relógio reiniciou inteiro")
	_inventory.tick_spoil(2.0)
	_check(_inventory.get_amount(meat) == 98, "e perde a segunda")
	_inventory.tick_spoil(full * 3.0)
	_check(_inventory.get_amount(meat) == 95, "quadro longo tira a conta certa (%d)" % _inventory.get_amount(meat))
	# Juntar fica com o menor, dividir copia.
	_clear()
	_inventory.add_item(meat, 10, 30.0)
	_inventory.arrange(0, 1, 5)
	_check(_inventory.get_slot_stack(1)["left"] == 30.0 and _inventory.get_slot_stack(0)["left"] == 30.0, "dividir copia o relógio")
	_inventory.arrange(1, 0, 5)
	_check(_inventory.get_slot_stack(0)["left"] == 30.0, "dividir e juntar não atrasa a perda")
	_inventory.add_item(meat, 1, 10.0)
	_check(_inventory.get_slot_stack(0)["left"] == 10.0, "juntar fica com o menor")
	_inventory.add_item(meat, 1)
	_check(_inventory.get_slot_stack(0)["left"] == 10.0, "carne fresca não rejuvenesce a pilha")
	# A podre também estraga e some.
	_clear()
	_inventory.add_item(rot, 2)
	_inventory.tick_spoil(rot.spoil_epoch_seconds + 1.0)
	_check(_inventory.get_amount(rot) == 1 and _inventory.get_used_slots() == 1, "a carne podre estraga e some, 1 por vez")
	# Sem lugar para a podre, ela some.
	_clear()
	_inventory.add_item(_item(&"axe"), 29)
	_inventory.add_item(meat, 2)
	_inventory.tick_spoil(full + 1.0)
	_check(_inventory.get_amount(meat) == 1 and _inventory.get_amount(rot) == 0 and _inventory.get_used_slots() == 30,
			"podre sem lugar some")
	# Fruta não vira nada (autor, 2026-12-25): some 1 por vez, na mochila e na sacolinha.
	for id: StringName in [&"red_berry", &"lilac_berry", &"yellow_berry", &"orange"]:
		var fruit := _item(id)
		_check(fruit.is_fruit and fruit.spoils_into == null, "%s não vira outra coisa" % id)
		_check(Fridge.accepts(fruit), "%s ainda entra na geladeira" % id)
		_clear()
		_inventory.add_item(fruit, 3)
		_inventory.tick_spoil(fruit.spoil_epoch_seconds + 1.0)
		_check(_inventory.get_amount(fruit) == 2 and _inventory.get_used_slots() == 1,
				"%s estraga e some, 1 por vez" % id)
		_check(_inventory.get_amount(_item(&"food_rotten")) == 0, "%s não deixa comida estragada" % id)
		var bag := LootRules.sanitize({"items": {String(id): 3}})
		LootRules.tick_spoil(bag, fruit.spoil_epoch_seconds + 1.0)
		_check(int(bag["items"].get(String(id), 0)) == 2 and not bag["items"].has("food_rotten"),
				"%s na sacolinha some sem resto" % id)


func _boxes() -> void:
	var fridge := (load("res://scenes/mundo/fridge.tscn") as PackedScene).instantiate() as Fridge
	var feeder := (load("res://scenes/mundo/feeder.tscn") as PackedScene).instantiate() as Feeder
	_world.add_child(fridge)
	_world.add_child(feeder)
	fridge.global_position = Vector3(20.0, 0.0, 20.0)
	feeder.global_position = Vector3(24.0, 0.0, 20.0)
	await _frames(2)
	fridge.set_physics_process(false)
	feeder.set_physics_process(false)
	var meat := _item(&"meat")
	var full := meat.spoil_epoch_seconds
	_check(fridge.get_slot_count() == 12 and feeder.get_slot_count() == 8, "geladeira 12 lugares, cocho 8")
	fridge.stock = {"meat": 2000}
	_check(fridge.get_room_for(meat) == 0 and fridge.get_used_slots() == 20, "escrever além dos lugares vira excedente")
	fridge.stock = {"meat": 100}
	_check(fridge.get_room_for(meat) == 1100, "12 pilhas de 100")
	feeder.stock = {"meat": 100}
	_check(feeder.get_room_for(meat) == 700, "8 pilhas de 100")
	fridge.tick(full * 5.0 - 5.0)
	feeder.tick(full * 2.0 - 5.0)
	_check(fridge.get_amount(meat) == 100 and feeder.get_amount(meat) == 100, "geladeira 5x e cocho 2x: ainda nada")
	fridge.tick(10.0)
	feeder.tick(10.0)
	_check(fridge.get_amount(meat) == 99 and feeder.get_amount(meat) == 99
			and fridge.get_amount(_item(&"meat_rotten")) == 1, "perdem 1 cada no seu ritmo")
	var foods: Array[ItemData] = [meat]
	_check(feeder.take_food(foods) == meat and feeder.get_amount(meat) == 98, "o dino come 1 do cocho")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(fridge.get_save_data()))
	var layout := fridge.layout.duplicate()
	fridge.load_save_data(saved)
	_check(fridge.layout == layout, "save e carga mantêm os lugares da caixa")
	fridge.queue_free()
	feeder.queue_free()


func _old_saves() -> void:
	# Save antigo: só totais, sem pilhas. 60 kg de coisas em mais de 30 lugares.
	SpoilRules.set_legacy_clock({"meat": 50.0})
	_inventory.load_save_data({"axe": 32, "meat": 130, "egg_dodo_fertile": 1}, null, {"meat": 4})
	_inventory.load_egg_save_data([{"species": "dodo", "owner": "x"}])
	_check(_inventory.get_amount(_item(&"axe")) == 32 and _inventory.get_amount(_item(&"meat")) == 130
			and _inventory.get_eggs().size() == 1, "save antigo não perde nada")
	_check(_inventory.get_used_slots() == 35 and _inventory.get_slot_count() >= 35, "o que passa é excedente à vista (%d)" % _inventory.get_used_slots())
	_check(_inventory.get_spoil_left(_item(&"meat")) == 50.0, "carne velha do save antigo leva o relógio salvo")
	_check(_inventory.add_item(_item(&"meat"), 1) == 1 and _inventory.add_item(_item(&"wood"), 1) == 0,
			"excedente não abre lugar novo (só completa pilha comum)")
	var cost: Dictionary[ItemData, int] = {_item(&"axe"): 6}
	_inventory.spend(cost)
	_check(_inventory.get_used_slots() == 29 and _inventory.get_slot_count() == 30, "baixou: o excedente some (%d)" % _inventory.get_used_slots())
	_check(_inventory.add_item(_item(&"wood"), 1) == 1, "e volta a receber")
	SpoilRules.set_legacy_clock(null)
	_clear()
	var chest := (load("res://scenes/mundo/storage_chest.tscn") as PackedScene).instantiate() as StorageChest
	_world.add_child(chest)
	chest.load_save_data({"stock": {"axe": 20, "wood": 100}})
	_check(chest.get_amount(_item(&"axe")) == 20 and chest.get_amount(_item(&"wood")) == 100 and chest.get_used_slots() == 21,
			"baú antigo com mais pilhas que lugares não perde nada")
	chest.load_save_data({"slots": [{"id": "wood", "n": 1000}, {"id": "nada", "n": 1}, "lixo"]})
	_check(chest.get_amount(_item(&"wood")) == 1000 and chest.get_used_slots() == 5, "pilha adulterada é repartida")
	chest.free()


func _loot() -> void:
	var meat := _item(&"meat")
	var pack := LootRules.sanitize({"items": {"meat": 5}})
	LootRules.tick_spoil(pack, meat.spoil_epoch_seconds + 1.0)
	_check(pack["items"]["meat"] == 4 and pack["items"]["meat_rotten"] == 1, "na sacolinha também é 1 por vez")
	_clear()
	_inventory.add_item(_item(&"axe"), 30)
	var other := LootRules.sanitize({"items": {"meat": 5}})
	_check(LootRules.give_to(other, _player, false) == 0 and other["items"]["meat"] == 5, "sem lugar, fica na sacolinha")
	# 30 pilhas na mochila e a camisa no corpo: o dono recupera tudo de uma vez.
	_clear()
	_inventory.add_item(_item(&"axe"), 29)
	_inventory.add_item(_item(&"shirt_fiber"), 1)
	_player.equipment.load_save_data({"chest": "shirt_fiber"})
	_inventory.add_item(_item(&"wood"), 1)
	var pack_full := LootRules.take_all(_player)
	LootRules.give_to(pack_full, _player, true)
	_check(LootRules.is_empty(pack_full) and _inventory.get_used_slots() == 30
			and _player.equipment.chest == &"shirt_fiber", "morrer cheio e recolher devolve tudo, vestido inclusive")
	_player.equipment.load_save_data({})


func _forged_requests() -> void:
	_clear()
	_inventory.add_item(_item(&"wood"), 10)
	_check(not _inventory.arrange(7, 0, 1) and not _inventory.arrange(0, 99, 1) and not _inventory.arrange(0, -1, 1)
			and not _inventory.arrange(0, 1, -5), "lugar inexistente e quantidade negativa são descartados")
	_check(_inventory.take_portions(_item(&"wood"), -3).is_empty() and _inventory.get_amount(_item(&"wood")) == 10,
			"nada muda")


func _panel() -> void:
	_clear()
	_inventory.add_item(_item(&"wood"), 250)
	var panel := _find_inventory_panel(root)
	panel.set_open(true)
	await _frames(3)
	var slots := panel.get_slots()
	_check(slots[0].amount == 200 and slots[1].amount == 50 and slots[0].item == slots[1].item, "a grade mostra duas pilhas do mesmo item")
	slots[1].pressed.emit()
	_check(panel.get_detail_texts()["amount"].contains("50"), "o detalhe é da pilha escolhida")
	panel.arrange_requested.emit(1, 8, 20)
	await _frames(3)
	_check(slots[8].amount == 20 and slots[1].amount == 30, "arrastar e dividir pela tela")
	panel.set_open(false)


func _find_inventory_panel(node: Node) -> InventoryPanel:
	if node is InventoryPanel:
		return node
	for child in node.get_children():
		var found := _find_inventory_panel(child)
		if found != null:
			return found
	return null
