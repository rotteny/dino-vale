extends SceneTree
## Ajustes do playtest (bloco 168): requisito de piso na receita, ordem da lista, painel acima
## da barra, salvar ao fechar, degrau da montaria e proteção ao nascer.
## godot --headless --path <worktree> -s tests/ajustes_playtest_test.gd
## (use APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados.)

const ErrorCounter = preload("res://tests/error_counter.gd")

## Três descobertas de 40 XP passam dos 100 do nível 1.
const NEARBY_SPECIES: int = 3
const NEARBY_DISTANCE: float = 8.0

var _checks: int = 0
var _fails: int = 0
var _errors := ErrorCounter.new()


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
	print("ok: " if ok else "FALHA: ", what)


func _initialize() -> void:
	OS.add_logger(_errors)
	_run()


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _enter_world(test_world: bool) -> void:
	change_scene_to_file("res://scenes/ui/main_menu.tscn")
	for i in 20:
		await process_frame
	current_scene.get_node("%TestWorldCheck").button_pressed = test_world
	current_scene.get_node("%AloneButton").pressed.emit()
	await _frames(20)


func _run() -> void:
	await process_frame
	# Tamanho base do projeto: é onde o painel disputa espaço com a barra.
	root.size = Vector2i(1152, 648)
	await _enter_world(false)
	var player := get_first_node_in_group(&"players") as Player
	_check_protection_on_spawn(player)
	_stage_wild_dinos(player)
	await _frames(6 * 60)
	var seen: Array = player.progress._species_seen.keys()
	print("info: nível %d, XP %d/%d aos 6 s, espécies vistas = %s" % [player.progress.level, player.progress.xp, player.progress.get_xp_needed(), seen])
	_check(seen.size() >= NEARBY_SPECIES, "descobre as espécies por perto (%d)" % seen.size())
	_check(_total_xp(player.progress) == seen.size() * player.progress.get_config().discovery_xp, "XP inicial é só o de descobrir espécies")
	_check_protection_expired(player)
	await _check_recipes()
	_check_close_saves()
	root.get_node("Network").leave()
	await _frames(20)
	await _enter_world(true)
	await _check_mount_step(get_first_node_in_group(&"players") as Player)
	root.get_node("Network").leave()
	await _frames(20)
	_check(_errors.count == 0, "sem erros em runtime (%d)" % _errors.count)
	print("FINAL checks=%d fails=%d" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)


## O spawn é sorteado: carnívoro perto matava o jogador quando a proteção acabava. Os dinos ficam
## parados, e algumas espécies vêm para perto, para a descoberta ser sempre a mesma (e passar de nível).
func _stage_wild_dinos(player: Player) -> void:
	var dinos := current_scene.get_node("Dinos")
	dinos.process_mode = Node.PROCESS_MODE_DISABLED
	var moved := {}
	for dino: Dino in dinos.get_children():
		if moved.size() >= NEARBY_SPECIES or moved.has(dino.species.id):
			continue
		moved[dino.species.id] = true
		dino.global_position = player.global_position + Vector3(NEARBY_DISTANCE + 3.0 * moved.size(), 0.5, 0.0)


## XP ganho desde o nível 1, contando o que já virou nível.
func _total_xp(progress: PlayerProgress) -> int:
	var total := progress.xp
	for level in range(1, progress.level):
		total += progress.get_config().xp_to_next(level)
	return total


func _any_dino() -> Dino:
	for node: Node in current_scene.get_node("Dinos").get_children():
		var dino := node as Dino
		if dino and not dino.health.is_dead():
			return dino
	return null


func _check_protection_on_spawn(player: Player) -> void:
	var dino := _any_dino()
	var before := player.health.get_health()
	_check(player.is_spawn_protected(), "entra no mundo protegido")
	player.health.take_damage(20.0, dino)
	_check(is_equal_approx(player.health.get_health(), before), "golpe de dino não tira vida ao nascer")


func _check_protection_expired(player: Player) -> void:
	var dino := _any_dino()
	var before := player.health.get_health()
	_check(not player.is_spawn_protected(), "proteção acaba depois de 5 s")
	player.health.take_damage(5.0, dino)
	_check(player.health.get_health() < before, "depois disso o golpe vale")
	# Um golpe nunca tira mais que uma fração da Vida máxima (BonusRules).
	for i in 20:
		player.health.take_damage(9999.0, dino)
	_check(player.is_dead(), "jogador morre")
	player.revive_at(player.global_position)
	_check(player.is_spawn_protected() and not player.is_dead(), "renasce protegido")
	player.melee_attack.attack()
	_check(not player.is_spawn_protected() and not player.health.immune_to_dinos, "atacar tira a proteção")


func _check_recipes() -> void:
	var hud := current_scene.find_children("*", "PlayerHud", true, false)[0] as PlayerHud
	var panel := hud.get_inventory_panel()
	panel.set_open(true)
	for i in 5:
		await process_frame
	var expected := {"kit_rustic_workbench": "RECIPE_PLACE_FOUNDATION", "kit_forge": "RECIPE_PLACE_STONE", "kit_thatch_wall": "RECIPE_PLACE_BY_FLOOR", "kit_campfire": ""}
	var texts := {}
	for row in panel.get_rows():
		texts[String(row.recipe.result_item.id)] = row.get_place_text()
	for id: String in expected:
		var wanted: String = tr(expected[id]) if expected[id] != "" else ""
		_check(texts.get(id) == wanted and (expected[id] == "" or wanted != expected[id]), "requisito de %s: '%s'" % [id, texts.get(id)])
	for locale: String in ["pt_BR", "en"]:
		var translation := TranslationServer.get_translation_object(locale)
		for key: String in ["RECIPE_PLACE_FOUNDATION", "RECIPE_PLACE_STONE", "RECIPE_PLACE_BY_FLOOR"]:
			_check(String(translation.get_message(key)) != "", "%s traduzida em %s" % [key, locale])

	var player := get_first_node_in_group(&"players") as Player
	var list: Node = panel.get_rows()[0].get_parent()
	var last_craftable: RecipeRow = null
	for row in panel.get_rows():
		if row.recipe.requires_station == &"" and row.recipe.required_level <= player.progress.level:
			last_craftable = row
	for item: ItemData in last_craftable.recipe.ingredients:
		player.inventory.add_item(item, last_craftable.recipe.ingredients[item])
	for i in 3:
		await process_frame
	var order: Array = []
	for row: RecipeRow in list.get_children():
		order.append(row.recipe)
	_check(order == panel.get_rows().map(func(row: RecipeRow) -> RecipeData: return row.recipe), "lista em ordem fixa")
	panel.get_craft_filter().button_pressed = true
	_check(panel.get_rows().any(func(row: RecipeRow) -> bool: return row.visible) == panel.get_rows().any(
			func(row: RecipeRow) -> bool: return row.get_rank() == 0 and panel._get_recipe_tab(row.recipe) == panel.get_tab()) and panel.get_rows().all(
			func(row: RecipeRow) -> bool: return not row.visible or row.get_rank() == 0), "filtro: só o que dá para fazer agora")
	panel.get_craft_filter().button_pressed = false

	var bar := hud._center.hotbar_bar
	var panel_bottom := (panel.get_global_transform() * Rect2(Vector2.ZERO, panel.size)).end.y
	var bar_top := bar.get_global_rect().position.y
	var panel_top := (panel.get_global_transform() * Rect2(Vector2.ZERO, panel.size)).position.y
	_check(panel_bottom <= bar_top and panel_top >= 0.0, "painel %.0f..%.0f acima da barra %.0f" % [panel_top, panel_bottom, bar_top])
	panel.set_open(false)


func _check_close_saves() -> void:
	var path: String = load("res://scripts/save_game.gd").get_file_path()
	DirAccess.remove_absolute(path)
	root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	_check(FileAccess.file_exists(path), "fechar a janela salva o mundo (%s)" % path)


func _make_block(at: Vector3, height: float, forward: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6.0, height, 6.0)
	shape.shape = box
	body.add_child(shape)
	current_scene.add_child(body)
	body.global_position = at + forward * 6.0 + Vector3.UP * height * 0.5
	body.rotation.y = atan2(-forward.x, -forward.z)
	return body


func _check_mount_step(player: Player) -> void:
	var mount: Dino = null
	for node: Node in current_scene.get_node("Dinos").get_children():
		var dino := node as Dino
		if dino and dino.species.id == &"deinonychus" and dino.taming.is_owned_by(player):
			mount = dino
	_check(mount != null, "Nychus domado no mundo de teste")
	for node: Node in current_scene.get_node("Dinos").get_children():
		if node != mount:
			node.free()
	print("info: degrau do Nychus = %.2f m" % mount.get_mount_step_height())
	for case: Array in [[1.0, true], [2.5, false]]:
		var height: float = case[0]
		var origin := Vector3(-30.0 if case[1] else 30.0, 0.05, 30.0)
		player.rider.dismount()
		mount.global_position = origin
		mount.velocity = Vector3.ZERO
		await _frames(10)
		player.rider.mount(mount)
		await _frames(5)
		var forward: Vector3 = player._camera_rig.get_move_direction(Vector2(0.0, -1.0))
		mount.rotation.y = atan2(-forward.x, -forward.z)
		var block := _make_block(mount.global_position, height, forward)
		Input.action_press("move_forward")
		var top := 0.0
		for i in 90:
			await physics_frame
			if (mount.global_position - origin).dot(forward) > 4.0:
				top = maxf(top, mount.global_position.y)
		Input.action_release("move_forward")
		var travelled := (mount.global_position - origin).dot(forward)
		var climbed := top > height - 0.1
		_check(climbed == case[1], "bloco de %.1f m: %s (andou %.1f m, y=%.2f)" % [height, "sobe" if case[1] else "barra", travelled, top])
		block.free()
