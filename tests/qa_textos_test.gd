extends SceneTree
## Achados de texto e interface do playtest de 25/12 (bloco 244): avisos velhos, textos por item,
## função do dino, pilha que acaba, equipado no lugar, pontos livres e 1 toque = 1 palha.
##   godot --headless --path . -s tests/qa_textos_test.gd

const WORLD: String = "res://scenes/mundo/test_world.tscn"
const ErrorCounter = preload("res://tests/error_counter.gd")

var _checks: int = 0
var _fails: int = 0
var _errors := ErrorCounter.new()


func _init() -> void:
	OS.add_logger(_errors)
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	TranslationServer.set_locale("pt_BR")
	_check_texts()
	_check_functions()
	_check_worn_place()
	await _check_world()
	_fails += _errors.count
	print("FINAL qa_textos checks=%d fails=%d" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)


func _check_texts() -> void:
	var text := ItemText.describe(Catalog.get_item(&"red_berry"), null, null)
	_check(text.contains("repõe") and not text.contains("; Repõe") and not text.contains("mata"), "fruta: %s" % text)
	for id: StringName in [&"food_rotten", &"egg_dodo", &"seed_potato", &"seed_corn"]:
		var use := ItemText.describe(Catalog.get_item(id), null, null)
		_check(use != tr("INV_EFFECT_RESOURCE") and not use.begins_with("INV_"), "%s diz o uso: %s" % [id, use])
	_check(tr("LOG_ROTTED").format({"n": 1, "item": "Lilosa"}) == "Apodreceu: 1 Lilosa", "apodreceu")
	for key: String in ["BUILD_HINT", "BUILD_HINT_GRID", "BUILD_HINT_FLOOR"]:
		_check(tr(key).begins_with("Clique: instalar") and tr(key).contains("Esc"), "%s: %s" % [key, tr(key)])
	for locale: String in ["pt_BR", "en"]:
		var translation := TranslationServer.get_translation_object(locale)
		for key: String in ["INV_EFFECT_PLAYER_BOTH", "BTN_GRIND", "HUD_FREE_POINTS", "INV_CAN_CRAFT_NOW", "UI_DINO_APTITUDE_HINT", "UI_DINO_BOND_HINT", "UI_DINO_TRAINING_HINT"]:
			_check(String(translation.get_message(key)) != "", "%s traduzida em %s" % [key, locale])


func _check_functions() -> void:
	for file in DirAccess.get_files_at("res://data/especies"):
		var path := file.trim_suffix(".remap")
		if not path.ends_with(".tres"):
			continue
		var species := load("res://data/especies/" + path) as DinoSpecies
		var line := DinoStatsPanel.build_function_text(species)
		_check(line.begins_with("Função: ") and not line.contains("DINO_FUNCTION"), "%s: %s" % [species.id, line])
		var genes := DinoGenes.new()
		var aptitude := DinoStatsPanel.format_value(species, genes, DinoGenes.Attribute.APTITUDE)
		_check(aptitude != "-", "%s: aptidão %s" % [species.id, aptitude])


func _check_worn_place() -> void:
	var inventory := Inventory.new()
	root.add_child(inventory)
	var wood := Catalog.get_item(&"wood")
	var pickaxe := Catalog.get_item(&"pickaxe")
	inventory.add_item(wood, 1)
	inventory.add_item(pickaxe, 1)
	inventory.add_item(Catalog.get_item(&"stone"), 1)
	inventory.set_worn([pickaxe] as Array[ItemData])
	_check(_shown(inventory, 1) == pickaxe, "equipado fica no mesmo lugar")
	inventory.add_item(Catalog.get_item(&"fiber"), 1)
	_check(_shown(inventory, 1) == pickaxe, "item novo não toma o lugar do equipado")
	var data := inventory.get_slot_save_data()
	inventory.load_save_data({}, data)
	_check(_shown(inventory, 1) == pickaxe, "lugar do equipado sobrevive ao save")
	inventory.set_worn([] as Array[ItemData])
	_check(_shown(inventory, 1) == pickaxe and not inventory.is_worn_slot(1), "tirado volta ao mesmo lugar")
	inventory.queue_free()


func _shown(inventory: Inventory, index: int) -> ItemData:
	var entry: Variant = inventory.get_grid_stacks()[index]
	return entry[0] if entry is Array else null


func _check_world() -> void:
	var world := (load(WORLD) as PackedScene).instantiate()
	root.add_child(world)
	current_scene = world
	for i in 20:
		await physics_frame
	var player := get_first_node_in_group(&"players") as Player
	var hud := world.find_children("*", "PlayerHud", true, false)[0] as PlayerHud
	var panel := hud.get_inventory_panel()

	# Aviso velho: o convite a instalar e o erro somem quando a ação acontece.
	hud._show_notice("NOTICE_STRUCT_NEEDS_FOUNDATION")
	hud._clear_stale_notice()
	_check(hud.get_notice_text() == "", "erro some ao instalar")
	hud._show_notice("NOTICE_UNDER_ATTACK")
	hud._clear_stale_notice()
	_check(hud.get_notice_text() == tr("NOTICE_UNDER_ATTACK"), "outros avisos ficam")

	# Pilha que acaba ao comer: nada fica selecionado.
	var berry := Catalog.get_item(&"red_berry")
	player.inventory.spend({berry: player.inventory.get_amount(berry)})
	player.inventory.add_item(berry, 1)
	player.inventory.add_item(Catalog.get_item(&"lilac_berry"), 1)
	player.needs.hunger = 10.0
	panel.set_open(true)
	await process_frame
	panel.select_item(berry)
	panel.get_install_button().pressed.emit()
	for i in 5:
		await process_frame
	_check(player.inventory.get_amount(berry) == 0, "comeu a fruta")
	_check(panel.get_selected() == null and not panel.get_install_button().visible, "nada selecionado depois")
	panel.set_open(false)

	# Pontos livres: sinal no HUD.
	var xp_bar := hud._center.xp_bar
	player.progress.free_points = 3
	player.progress.changed.emit()
	_check(xp_bar.get_points_text().contains("+3"), "pontos livres no HUD: %s" % xp_bar.get_points_text())
	player.progress.free_points = 0
	player.progress.changed.emit()
	_check(xp_bar.get_points_text() == "", "sem pontos, sem sinal")

	await _check_grass(world, player)


## 1 toque = 1 palha, mesmo tocando mais depressa que a recarga.
func _check_grass(world: Node, player: Player) -> void:
	var picker: GrassPicker = null
	for node in world.find_children("*", "Area3D", true, false):
		if node is GrassPicker and (node as GrassPicker).source.is_harvestable():
			picker = node
			break
	player.global_position = picker.global_position
	picker.source.reserve = 4
	var thatch := picker.item
	var before := player.inventory.get_amount(thatch)
	for tap in 3:
		picker.interact(player)
	_check(player.inventory.get_amount(thatch) == before + 1 and picker.get_queued(player) == 2, "toques guardados")
	for i in int(picker.cooldown_seconds * 2.0 * Engine.physics_ticks_per_second) + 30:
		player.global_position = picker.global_position
		await physics_frame
	_check(player.inventory.get_amount(thatch) == before + 3 and picker.get_queued(player) == 0,
			"3 toques, 3 palhas: %d" % (player.inventory.get_amount(thatch) - before))


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
		print("FAIL ", label)
