extends SceneTree
## Achados do playtest de novato (bloco 179): saco vira ponto sozinho, cartão do dino sob as
## telas, "Instalado" só ao instalar, contador do dodô, sub-etapas das flechas de sono, aba da
## receita do passo e marcador da sacolinha.
## godot --headless --fixed-fps 60 --path <worktree> -s tests/novice_playtest_test.gd
## (use APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados.)

const ErrorCounter = preload("res://tests/error_counter.gd")

var _checks: int = 0
var _fails: int = 0
var _errors := ErrorCounter.new()
var _spot: Vector3


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
	print("ok: " if ok else "FALHA: ", what)


func _initialize() -> void:
	OS.add_logger(_errors)
	create_timer(300.0).timeout.connect(quit.bind(1))
	_run()


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _item(id: StringName) -> ItemData:
	return Catalog.find_item(id)


func _build(player: Player, kit: StringName, offset: Vector3) -> void:
	player.inventory.add_item(_item(kit), 1)
	player.builder._request_build(kit, _spot + offset, 0.0, StructureRules.RISE_DEFAULT)
	await _frames(5)


func _installed_lines(log: ActivityLog) -> int:
	var count := 0
	for text: String in log.get_history_texts():
		if text.begins_with(tr("LOG_INSTALLED").format({"item": ""})):
			count += 1
	return count


func _run() -> void:
	await process_frame
	change_scene_to_file("res://scenes/ui/main_menu.tscn")
	for i in 20:
		await process_frame
	current_scene.get_node("%TestWorldCheck").button_pressed = false
	current_scene.get_node("%AloneButton").pressed.emit()
	await _frames(60)
	for node: Node in current_scene.get_node("Dinos").get_children():
		node.free()
	_spot = MapLayout.load_default().ground_point(0.0, 0.0)
	var player := Player.get_local(self)
	player.global_position = _spot + Vector3.UP * 0.1
	await _frames(30)
	var hud := current_scene.get_node("PlayerHud") as PlayerHud
	var panel := hud.get_inventory_panel()
	var hint := hud.get_first_steps_hint()
	var log := hud.get_activity_log()
	hud.log_grace_msec = 0

	# 6: a mochila abre na aba da receita do passo.
	panel.set_open(true)
	_check(panel.get_tab() == InventoryPanel.Tab.TOOLS, "passo 1: abre em Ferramentas")
	panel.set_open(false)

	# 3: "Instalado" só ao instalar.
	player.inventory.add_item(_item(&"kit_thatch_floor"), 2)
	await _frames(3)
	var kit_cost: Dictionary[ItemData, int] = {_item(&"kit_thatch_floor"): 2}
	player.inventory.spend(kit_cost)
	await _frames(3)
	_check(_installed_lines(log) == 0, "kit que só sai da mochila não diz Instalado")
	await _build(player, &"kit_thatch_floor", Vector3(0, 0, -3))
	_check(_installed_lines(log) == 1, "instalar diz Instalado uma vez: %d" % _installed_lines(log))

	# 1: o primeiro saco vira o ponto; o segundo não toma o lugar; [E] troca.
	await _build(player, &"kit_sleeping_bag", Vector3(3, 0, 1))
	var first := SleepingBag.find_for(self, player.player_name)
	_check(first != null, "primeiro saco já é o ponto de renascimento")
	_check(log.get_history_texts().has(tr("LOG_SPAWN_AUTO")), "aviso no registro")
	await _build(player, &"kit_sleeping_bag", Vector3(-3, 0, 1))
	_check(SleepingBag.find_for(self, player.player_name) == first, "o segundo saco não muda o ponto")
	var second: SleepingBag = null
	for bag: SleepingBag in get_nodes_in_group(SleepingBag.GROUP):
		if bag != first:
			second = bag
	second.interact(player)
	_check(SleepingBag.find_for(self, player.player_name) == second, "[E] troca o ponto")

	# 4: dodô de nível 5 pede 5; sem dodô perto, sem número.
	var tame_step: FirstStep = null
	var sleep_step: FirstStep = null
	for step: FirstStep in player.first_steps.get_config().steps:
		if step.id == &"tame_dodo":
			tame_step = step
		if step.id == &"sleep_arrow":
			sleep_step = step
	var berry := _item(&"red_berry")
	_check(hint._get_target_recipe(tame_step) == Catalog.find_recipe_for(_item(&"club")), "dodô: primeiro o porrete")
	player.inventory.add_item(_item(&"club"), 1)
	_check(hint._get_needed(tame_step)[berry] == 0, "sem dodô por perto não promete número")
	var dodo := current_scene.spawn_dino_by_id(
			&"dodo", 30, Transform3D(Basis(), _spot + Vector3(5, 0.1, 5))) as Dino
	dodo.process_mode = Node.PROCESS_MODE_DISABLED
	await _frames(3)
	var needed: int = hint._get_needed(tame_step)[berry]
	_check(needed == dodo.taming.get_food_remaining() and needed > 3, "contador pede o do dodô nível %d: %d" % [dodo.taming.get_level(), needed])

	# 2: o cartão do dino não fica sobre as telas.
	var card := hud.get_dino_card()
	card.bind_dino(dodo)
	_check(card.visible, "cartão na tela")
	panel.set_open(true)
	await _frames(2)
	card.refresh()
	_check(not card.visible, "escondido com o inventário")
	panel.set_open(false)
	await _frames(2)
	_check(card.visible, "volta ao fechar")
	hud.get_pause_menu().open()
	await _frames(2)
	_check(not card.visible, "escondido na pausa")
	hud.get_pause_menu().close()
	await _frames(2)
	card.bind_dino(null)

	# 5: sub-etapas das flechas de sono.
	for step: FirstStep in player.first_steps.get_config().steps:
		if step == sleep_step:
			break
		player.first_steps._done[step.id] = true
	player.first_steps.changed.emit()
	for i in 3:
		hint.tick(6.0)
	_check(hint.get_text().contains("1 de 4") or hint.get_text().contains("1 of 4"), "elo do arco: %s" % hint.get_text())
	panel.set_open(true)
	_check(panel.get_tab() == InventoryPanel.Tab.TOOLS, "arco: aba Ferramentas")
	panel.set_open(false)
	player.inventory.add_item(_item(&"bow"), 1)
	hint.tick(0.3)
	_check(hint.get_text().contains("2 de 4") or hint.get_text().contains("2 of 4"), "elo do pilão: %s" % hint.get_text())
	panel.set_open(true)
	_check(panel.get_tab() == InventoryPanel.Tab.BUILDINGS, "pilão: aba Construções")
	panel.set_open(false)
	await _build(player, &"kit_pestle", Vector3(0, 0, 3))
	hint.tick(0.3)
	_check(hint.get_text().contains(tr("ITEM_HERB")) and hint.get_text().contains(tr("ITEM_MEAT_ROTTEN")),
			"elo do narcótico usa os nomes dos itens: %s" % hint.get_text())
	for locale: String in ["pt_BR", "en"]:
		var translation := load("res://data/traducoes/texts.%s.translation" % locale) as Translation
		var keys := sleep_step.chain_text_keys + ["STEP_SLEEP_ARROW", "STEP_TAME_DODO", "STEP_TAME_DODO_CLUB", "LOG_SPAWN_AUTO"]
		var missing := keys.filter(func(key: String) -> bool: return String(translation.get_message(key)).is_empty())
		_check(missing.is_empty(), "traduções %s: %s" % [locale, missing])

	# 7: marcador da sacolinha, só do dono, e some ao recolher.
	var marker := hud.get_death_bag_marker()
	var deaths := current_scene.get_node("DeathManager") as DeathManager if current_scene.has_node("DeathManager") else current_scene._deaths as DeathManager
	var pack := LootRules.empty_pack()
	pack["items"]["wood"] = 1
	var other := deaths.drop_bag("Outra", _spot + Vector3(0, 0, -20), pack.duplicate(true))
	var loose := deaths.drop_bag(player.player_name, _spot + Vector3(2, 0, -20), pack.duplicate(true), &"wood")
	marker.tick()
	_check(marker.get_marks().is_empty(), "sacolinha alheia e item largado não marcam")
	var mine := deaths.drop_bag(player.player_name, _spot + Vector3(0, 0, 25), pack.duplicate(true))
	await _frames(3)
	marker.tick()
	_check(marker.get_marks().size() == 1 and absi(int(marker.get_marks()[0]["distance"]) - 25) <= 2, "marca a minha: %s" % [marker.get_marks()])
	var at: Vector2 = marker.get_marks()[0]["position"]
	_check(Rect2(Vector2.ZERO, marker.size).has_point(at), "dentro da tela: %s de %s" % [at, marker.size])
	panel.set_open(true)
	marker.tick()
	_check(marker.get_marks().is_empty(), "some com o inventário")
	panel.set_open(false)
	mine.interact(player)
	await _frames(3)
	marker.tick()
	_check(marker.get_marks().is_empty(), "some ao recolher")
	other.queue_free()
	loose.queue_free()

	var screen := Vector2(1280, 720)
	_check(DeathBagMarker.place(Vector3(-10, 0, 5), Vector2.ZERO, false, screen).x == DeathBagMarker.MARGIN, "atrás à esquerda: borda esquerda")
	_check(DeathBagMarker.place(Vector3(0, 0, -5), Vector2(600, 300), true, screen) == Vector2(600, 300), "na tela: no lugar")

	_check(_errors.count == 0, "sem erro no log (%d)" % _errors.count)
	root.get_node("Network").leave()
	for i in 20:
		await process_frame
	print("FINAL checks=%d fails=%d" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)
