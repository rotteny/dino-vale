extends SceneTree
## Primeiros passos (bloco 173): cada passo concluído pela ação real do jogo, XP uma vez só,
## a linha no canto, a opção de desligar, save/load, save antigo e dois jogadores separados.
## godot --headless --fixed-fps 60 --path <worktree> -s tests/first_steps_test.gd
## (use APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados.)

const ErrorCounter = preload("res://tests/error_counter.gd")

## Chão plano perto do nascimento, onde o teste constrói.
const SPOT := Vector2(0.0, 0.0)
## Um erro de script para o teste sem sair; o relógio encerra.
const TIMEOUT_SECONDS: float = 420.0

var _checks: int = 0
var _fails: int = 0
var _errors := ErrorCounter.new()
var _spot: Vector3
## Nome do jogador local: a chave dele no save.
var _name: String = ""


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
	print("ok: " if ok else "FALHA: ", what)


func _initialize() -> void:
	OS.add_logger(_errors)
	create_timer(TIMEOUT_SECONDS).timeout.connect(quit.bind(1))
	_run()


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _open_world() -> Player:
	change_scene_to_file("res://scenes/ui/main_menu.tscn")
	for i in 20:
		await process_frame
	current_scene.get_node("%TestWorldCheck").button_pressed = false
	current_scene.get_node("%AloneButton").pressed.emit()
	await _frames(60)
	for node: Node in current_scene.get_node("Dinos").get_children():
		if not (node as Dino).taming.is_tamed():
			node.free()
	_spot = MapLayout.load_default().ground_point(SPOT.x, SPOT.y)
	var player := Player.get_local(self)
	player.global_position = _spot + Vector3.UP * 0.1
	player.velocity = Vector3.ZERO
	await _frames(30)
	_name = player.player_name
	return player


func _leave(player: Player) -> void:
	# Sem XP de descoberta ao voltar, para medir só o que os passos pagariam.
	for species: DinoSpecies in Catalog.SPECIES:
		player.progress._species_seen[String(species.id)] = true
	if player.rider.is_mounted():
		player.rider.dismount()
	player.global_position = MapLayout.load_default().ground_point(0.0, 0.0) + Vector3.UP * 0.2
	await _frames(5)
	root.get_node("Network").leave()
	for i in 20:
		await process_frame


func _hud() -> PlayerHud:
	return current_scene.get_node("PlayerHud") as PlayerHud


func _item(id: StringName) -> ItemData:
	return Catalog.find_item(id)


func _give(player: Player, recipe: RecipeData) -> void:
	for item: ItemData in recipe.ingredients:
		player.inventory.add_item(item, recipe.ingredients[item])


func _recipe(id: StringName) -> RecipeData:
	return Catalog.find_recipe_for(_item(id))


## Fabrica pelo Crafter, como o botão "Criar": receita de bancada, só com a bancada aberta e o
## material dentro dela.
func _craft(player: Player, id: StringName) -> void:
	var recipe := _recipe(id)
	var bench: CraftingStation = null
	for node: CraftingStation in get_nodes_in_group(CraftingStation.GROUP):
		if node.station_id == recipe.requires_station:
			bench = node
	if recipe.requires_station == &"":
		_give(player, recipe)
	else:
		_check(bench != null, "há bancada para %s" % id)
		if bench == null:
			return
		for item: ItemData in recipe.ingredients:
			bench.storage.deposit(item, recipe.ingredients[item])
		player.place_at(bench.global_position + Vector3(0.0, 0.1, 1.8))
		await _frames(3)
		bench.storage.interact(player)
	player.crafter.craft(recipe, bench)
	await _frames(3)
	if bench != null:
		_hud().find_children("*", "BenchPanel", true, false)[0].call("close")
		await _frames(3)


## Instala pelo pedido do Builder, como o clique de confirmar.
func _build(player: Player, kit: StringName, offset: Vector3) -> void:
	player.inventory.add_item(_item(kit), 1)
	if not player.builder.build_failed.is_connected(print):
		player.builder.build_failed.connect(print)
	player.builder._request_build(kit, _spot + offset, 0.0, StructureRules.RISE_DEFAULT)
	await _frames(5)


func _spawn(id: StringName, offset: Vector3) -> Dino:
	var at := Transform3D(Basis(), _spot + offset + Vector3.UP * 0.1)
	return current_scene.spawn_dino_by_id(id, 1, at) as Dino


## Doma de verdade, comida a comida (só a mastigação é pulada).
func _tame(player: Player, dino: Dino) -> void:
	for i in 80:
		if dino.taming.is_tamed():
			break
		if not dino.species.passive_taming and not dino.taming.is_asleep():
			dino.taming.add_torpor(100000.0)
		player.inventory.add_item(dino.species.taming_food, 1)
		dino.taming._digestion_left = 0.0
		dino.taming.feed(player)
	await _frames(3)


func _current(player: Player) -> String:
	var step := player.first_steps.get_current()
	return String(step.id) if step != null else ""


## XP total ganho, somando os níveis.
func _total_xp(player: Player) -> int:
	var total := player.progress.xp
	for level in range(1, player.progress.level):
		total += player.progress.get_config().xp_to_next(level)
	return total


func _run() -> void:
	await process_frame
	var player := await _open_world()
	var config := FirstStepsConfig.get_default()
	var hint := _hud().get_first_steps_hint()
	var panel := _hud().get_inventory_panel()

	_check(config.steps.size() == 11, "11 passos nos dados")
	_check_texts(config)
	_check(_current(player) == "pickaxe", "mundo novo: passo 1")
	hint.tick(0.3)
	_check(hint.get_text().contains("picareta") or hint.get_text().contains("pickaxe"), "linha na tela: %s" % hint.get_text())
	_check(not hint.get_text().contains("{"), "teclas preenchidas")
	_check(hint.get_counter_text().contains("0/3"), "contador: %s" % hint.get_counter_text())
	_check(panel.get_row(_recipe(&"pickaxe")).is_marked(), "receita do passo marcada")
	panel.set_open(true)
	await _frames(3)
	_check(not hint.visible, "escondida com o inventário aberto")
	var first_row := panel.get_row(_recipe(&"pickaxe"))
	_check(panel.get_rows()[first_row.get_index()] == first_row, "receita do passo no lugar de sempre, só marcada")
	panel.set_open(false)
	await _frames(3)
	_check(hint.visible, "volta ao fechar")

	# 1: picareta. O XP do passo é a diferença em relação a fabricar de novo.
	await _craft(player, &"pickaxe")
	_check(player.first_steps.is_done(&"pickaxe") and _current(player) == "eat", "passo 1 pela fabricação")
	var recipe_first := player.progress.get_config()
	var tier := player.progress.get_recipe_tier(_recipe(&"pickaxe"))
	var craft_xp := recipe_first.craft_base_xp + recipe_first.craft_tier_xp * tier
	_check(_total_xp(player) == craft_xp + recipe_first.first_craft_xp + config.xp_per_step,
			"XP do passo somado: %d" % _total_xp(player))
	var before := _total_xp(player)
	await _craft(player, &"pickaxe")
	_check(_total_xp(player) - before == craft_xp, "XP do passo uma vez só")
	hint.tick(0.1)
	_check(hint.is_showing_done(), "linha verde ao concluir")
	hint.tick(FirstStepsHint.DONE_SECONDS)
	_check(not hint.visible, "some depois de 2 s")
	hint.tick(FirstStepsHint.NEXT_SECONDS)
	hint.tick(0.3)
	_check(hint.get_text().contains("vermelhona") or hint.get_text().contains("red berry"), "próximo passo entra: %s" % hint.get_text())
	_check(hint.get_counter_text().contains("0/1"), "contador da fruta: %s" % hint.get_counter_text())

	# 2: comer. Beber do cantil e comida recusada não contam.
	player.inventory.add_item(_item(&"canteen"), 1)
	player.needs.canteen_sips = 1
	player.needs.thirst = 50.0
	_check(player.needs.use_item(_item(&"canteen")) == "" and not player.first_steps.is_done(&"eat"), "beber não é comer")
	player.needs._use_left = 0.0
	player.needs.hunger = 100.0
	player.needs.thirst = 100.0
	player.inventory.add_item(_item(&"red_berry"), 1)
	_check(player.needs.use_item(_item(&"red_berry")) != "" and not player.first_steps.is_done(&"eat"), "recusado não conta")
	player.needs.hunger = 80.0
	before = _total_xp(player)
	player.needs.request_use(_item(&"red_berry"))
	await _frames(3)
	_check(player.first_steps.is_done(&"eat") and _current(player) == "floor", "passo 2 ao comer")
	_check(_total_xp(player) - before == config.xp_per_step, "XP de comer: %d" % (_total_xp(player) - before))

	# Fora de ordem: o dodô antes do piso marca o passo dele e a linha segue no primeiro pendente.
	await _tame(player, _spawn(&"dodo", Vector3(8, 0, 8)))
	_check(player.first_steps.is_done(&"tame_dodo") and _current(player) == "floor", "passo do dodô pela doma, fora de ordem")
	_check(not player.first_steps.is_done(&"tame_mount"), "dodô não é montaria")

	# Instalar: piso, bancada e saco.
	await _build(player, &"kit_thatch_floor", Vector3(0, 0, -3))
	_check(player.first_steps.is_done(&"floor") and _current(player) == "workbench", "passo 3 pelo piso instalado")
	await _build(player, &"kit_rustic_workbench", Vector3(0, 0, -3))
	_check(player.first_steps.is_done(&"workbench") and _current(player) == "axe", "passo 4 pela bancada instalada")
	# Machado na bancada.
	await _craft(player, &"axe")
	_check(player.first_steps.is_done(&"axe") and _current(player) == "bed", "passo 5 pelo machado")
	await _build(player, &"kit_sleeping_bag", Vector3(3, 0, 1))
	_check(player.first_steps.is_done(&"bed") and _current(player) == "feeder", "passo 6 pelo saco de dormir")

	# 8: comedouro, depois do dodô.
	for i in 3:
		hint.tick(6.0)
	_check(hint.get_text().contains("comedouro") or hint.get_text().contains("feeder"), "passo do comedouro: %s" % hint.get_text())
	_check(not hint.get_text().contains("sede") and not hint.get_text().contains("água"), "comedouro não fala de sede")
	_check(hint.get_pinned_recipe() == _recipe(&"kit_feeder"), "receita do comedouro marcada")
	_check(hint.get_counter_text().contains("/8") and hint.get_counter_text().contains("/6"), "contador do comedouro: %s" % hint.get_counter_text())
	before = _total_xp(player)
	await _build(player, &"kit_feeder", Vector3(-3, 0, 2))
	_check(not player.first_steps.is_done(&"feeder"), "comedouro vazio não conclui")
	var feeder := get_first_node_in_group(Feeder.FEEDERS_GROUP) as Feeder
	player.inventory.add_item(_item(&"red_berry"), 1)
	feeder.interact(player)
	feeder.request_move.rpc_id(1, "red_berry", 1, true)
	await _frames(3)
	feeder.request_close()
	call_group(StorageBox.PANEL_GROUP, "close")
	await _frames(3)
	_check(player.first_steps.is_done(&"feeder") and _current(player) == "sleep_arrow", "passo 8 com fruta no comedouro")
	_check(_total_xp(player) - before >= config.xp_per_step, "XP do comedouro")

	# 9: o contador anda um elo por vez.
	hint.set_enabled(true)
	for i in 3:
		hint.tick(6.0)
	_check(hint.get_pinned_recipe() == _recipe(&"bow"), "elo 1: arco")
	player.inventory.add_item(_item(&"bow"), 1)
	_check(hint.get_pinned_recipe() == _recipe(&"kit_pestle"), "elo 2: pilão")
	player.inventory.add_item(_item(&"narcotic"), 1)
	_check(hint.get_pinned_recipe() == _recipe(&"arrow_sleep"), "elo 4: flecha de sono")
	await _craft(player, &"arrow_sleep")
	_check(player.first_steps.is_done(&"sleep_arrow") and _current(player) == "tame_mount", "passo 9 pela flecha")

	# 10 e 11.
	for i in 3:
		hint.tick(6.0)
	_check(hint.get_text().contains("Parasaur"), "passo 10 sugere o Parasauro: %s" % hint.get_text())
	var para := Catalog.get_species(&"parasaurolophus")
	_check(hint.get_counter_text().contains("0/%d" % para.taming_food_amount), "contador da sugestão: %s" % hint.get_counter_text())
	var nychus := _spawn(&"deinonychus", Vector3(-4, 0, 0))
	await _tame(player, nychus)
	_check(player.first_steps.is_done(&"tame_mount") and _current(player) == "ride", "passo 10 pela doma da montaria")
	_check(hint.get_pinned_recipe() == _recipe(&"saddle_deinonychus"), "sela da montaria domada")
	nychus.saddle_level = 1
	nychus.global_position = player.global_position + Vector3(1.5, 0, 0)
	player.rider._request_mount.rpc_id(1, nychus.get_path())
	await _frames(5)
	_check(player.first_steps.is_done(&"ride") and _current(player) == "", "passo 11 ao montar")
	for i in 3:
		hint.tick(6.0)
	_check(not hint.visible, "depois do 11, nada")

	# Segundo jogador na mesma partida: progresso separado.
	player.rider.dismount()
	current_scene._add_player(2, "Bia", PlayerAppearance.DEFAULT)
	await _frames(20)
	var other := current_scene.get_node("Players/2") as Player
	_check(_current(other) == "pickaxe", "segundo jogador começa do passo 1")
	await _frames(5)
	# A posição do outro vem da rede dele: constrói perto de onde ele nasceu.
	var other_xp := _total_xp(other)
	await _build(other, &"kit_sleeping_bag", other.global_position - _spot + Vector3(0, 0, 2.5))
	_check(other.first_steps.is_done(&"bed") and not other.first_steps.is_done(&"pickaxe"), "passo só de quem fez")
	_check(_total_xp(other) - other_xp == config.xp_per_step, "XP do passo ao segundo: %d" % (_total_xp(other) - other_xp))

	# Desligar esconde; o progresso segue contando; religar mostra.
	var options := (load("res://scenes/ui/options_panel.tscn") as PackedScene).instantiate() as OptionsPanel
	current_scene.add_child(options)
	options.open()
	var check := options.get_node("%FirstStepsCheck") as CheckBox
	_check(check.button_pressed, "opção ligada por padrão")
	player.first_steps._done.erase(&"ride")
	for i in 3:
		hint.tick(6.0)
	_check(hint.visible, "com passo pendente, aparece")
	check.button_pressed = false
	_check(not hint.visible and not UiSettings.is_first_steps_enabled(), "desligada esconde e fica salva")
	_check(not panel.get_row(_recipe(&"saddle_deinonychus")).is_marked(), "desligada tira a marca")
	check.button_pressed = true
	_check(hint.visible, "religada mostra")
	options.free()
	player.first_steps._done[&"ride"] = true

	# Save e load: o próprio save mantém (com um passo pendente para ver a diferença).
	player.first_steps._done.erase(&"bed")
	var xp_saved := _total_xp(player)
	await _leave(player)
	var save := SaveGame.read()
	var mine: Dictionary = save["players"][_name]
	_check((mine["first_steps"] as Array).size() == 10, "save guarda os ids")
	_check(int(mine["first_steps_version"]) == 2, "save guarda a versão")
	player = await _open_world()
	_check(_current(player) == "bed" and player.first_steps.is_done(&"ride"), "carregado igual")
	_check(_total_xp(player) == xp_saved, "carregar não paga XP")
	await _leave(player)

	# Id estranho no save é ignorado.
	await _test_save(func(data: Dictionary, _save: Dictionary) -> void: data["first_steps"] = ["axe", "nada", 7], ["axe"], "ids desconhecidos ignorados")
	# Save de antes dos passos novos (sem versão): só quem já passou deles os recebe.
	await _test_save(_before_block_190.bind(["pickaxe"]), ["pickaxe"], "v1 na picareta: comer segue pendente")
	await _test_save(_before_block_190.bind(["pickaxe", "floor", "workbench"]),
			["pickaxe", "eat", "floor", "workbench"], "v1 já no machado: comer marcado")
	await _test_save(_before_block_190.bind(["pickaxe", "tame_dodo"]),
			["pickaxe", "eat", "tame_dodo"], "v1 com dodô recém-domado: comedouro pendente")
	await _test_save(_before_block_190.bind(["tame_dodo", "sleep_arrow"]),
			["eat", "tame_dodo", "feeder", "sleep_arrow"], "v1 depois do comedouro: marcado")
	var old_all: Array = ["pickaxe", "floor", "workbench", "axe", "bed", "tame_dodo", "sleep_arrow", "tame_mount", "ride"]
	var all: Array = config.steps.map(func(step: FirstStep) -> String: return String(step.id))
	await _test_save(_before_block_190.bind(old_all), all, "v1 terminado: nada reaparece")
	await _test_save(func(data: Dictionary, _save: Dictionary) -> void: data["first_steps"] = ["tame_dodo"],
			["tame_dodo"], "save novo fora de ordem não marca comer")
	# Save antigo com dino domado: tudo feito.
	await _test_save(func(data: Dictionary, _save: Dictionary) -> void: data.erase("first_steps"), all, "antigo com dino domado: tudo")
	# Sem dino e nível baixo: pelo que o save prova.
	var clean := SaveGame.read()
	clean["dinos"] = []
	clean["structures"] = []
	SaveGame.write(clean)
	await _test_save(_old.bind(1, ["pickaxe"]), ["pickaxe"], "antigo com picareta fabricada")
	await _test_save(_old.bind(1, ["axe"]), ["pickaxe", "eat", "floor", "workbench", "axe"], "antigo com machado (bancada prova)")
	await _test_save(_old.bind(1, []), [], "antigo sem prova: nada")
	await _test_save(_old.bind(3, []), all, "antigo nível 3: tudo")
	# Peças no mundo: o piso tem dono; a bancada só conta se ele fabricou o kit dela.
	await _test_save(_with_piece.bind(&"kit_thatch_floor", []), ["pickaxe", "eat", "floor"], "antigo com piso dele")
	await _test_save(_with_piece.bind(&"kit_rustic_workbench", ["kit_rustic_workbench"]),
			["pickaxe", "eat", "floor", "workbench"], "antigo com bancada dele")
	await _test_save(_with_piece.bind(&"kit_rustic_workbench", []), [], "bancada de outro não conta")

	_check(_errors.count == 0, "sem erro no log (%d)" % _errors.count)
	print("%d checks, %d falhas" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)


## Save antigo com uma peça no mundo (o piso anota o dono; a bancada não).
func _with_piece(data: Dictionary, save: Dictionary, kit: StringName, crafted: Array) -> void:
	_old(data, save, 1, crafted)
	save["structures"] = [{
		"scene": _item(kit).placed_scene.resource_path,
		"position": [3.0, 5.0, 3.0], "yaw": 0.0,
		"state": {"built_by": _name},
	}]
	if _item(kit).grid_piece == &"":
		(save["structures"][0] as Dictionary).erase("state")


## Save com os primeiros passos de antes do bloco 190 (sem a chave de versão).
func _before_block_190(data: Dictionary, _save: Dictionary, ids: Array) -> void:
	data.erase("first_steps_version")
	data["first_steps"] = ids


## Vira o save do jogador num de antes dos primeiros passos.
func _old(data: Dictionary, _save: Dictionary, level: int, crafted: Array) -> void:
	data.erase("first_steps")
	data["inventory"] = {}
	data.erase("inventory_slots")
	data["hotbar"] = {}
	data["equipment"] = {}
	data["progress"] = {"level": level, "quota": {"crafted": crafted}}


func _test_save(edit: Callable, expected: Array, what: String) -> void:
	var save := SaveGame.read()
	edit.call(save["players"][_name], save)
	SaveGame.write(save)
	var player := await _open_world()
	var xp := _total_xp(player)
	var got := player.first_steps.get_save_data()
	_check(got == expected, "%s: %s" % [what, got])
	var saved_xp: int = save["players"][_name].get("progress", {}).get("xp", 0)
	_check(player.progress.xp == saved_xp, "%s: sem XP (%d, total %d)" % [what, player.progress.xp, xp])
	await _leave(player)


func _check_texts(config: FirstStepsConfig) -> void:
	for locale: String in ["pt_BR", "en"]:
		var translation := load("res://data/traducoes/texts.%s.translation" % locale) as Translation
		var keys: Array = config.steps.map(func(step: FirstStep) -> String: return step.text_key)
		keys.append("OPT_FIRST_STEPS")
		var missing := keys.filter(func(key: String) -> bool: return String(translation.get_message(key)).is_empty())
		_check(missing.is_empty(), "traduções %s: %s" % [locale, missing])
