extends SceneTree
## Barrinhas do ovo (bloco 191b; spec `docs/specs/calor-do-ovo.md`, critérios 7 a 9).
## godot --headless --fixed-fps 60 --path <worktree> -s tests/egg_bars_test.gd
## (exige APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados: o teste apaga o mundo salvo.)

const ErrorCounter = preload("res://tests/error_counter.gd")

const EGG_PATH: String = "res://scenes/mundo/fertile_egg.tscn"
## Ponto da clareira: ambiente 0.
const BASE := Vector3(30.0, 0.0, 30.0)

var _checks: int = 0
var _fails: int = 0
var _errors := ErrorCounter.new()


func _initialize() -> void:
	_errors.skip_warnings = true
	OS.add_logger(_errors)
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
	print("ok: " if ok else "FALHA: ", what)


func _run() -> void:
	if OS.get_environment("DINO_VALE_SAVE").is_empty():
		print("FALHA: defina DINO_VALE_SAVE antes (o teste apaga o mundo salvo)")
		quit(1)
		return
	await process_frame
	_test_rules()
	_test_pointer()
	_test_egg_values()
	_test_inventory_view()
	_test_performance()
	await _test_world()
	_check(_errors.count == 0, "sem erros em runtime (%d)" % _errors.count)
	print("FINAL checks=%d fails=%d" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)


func _egg(data: Dictionary, at: Vector3 = BASE) -> FertileEgg:
	var egg := (load(EGG_PATH) as PackedScene).instantiate() as FertileEgg
	egg.load_data(data)
	egg.position = at
	root.add_child(egg)
	egg.set_physics_process(false)
	return egg


func _source(at: Vector3, intensity: float = 100.0) -> HeatSource:
	var source := HeatSource.new()
	source.intensity = intensity
	source.position = at
	root.add_child(source)
	return source


## Critério 7: o menor entre idade e integridade, e a cor.
func _test_rules() -> void:
	var cold := EggRules.BAD_TEMPERATURE_LOSS
	_check(EggRules.spoil_left(0.0, 100.0, 0.0) == 900.0, "no calor vale só a idade")
	_check(is_equal_approx(EggRules.spoil_left(0.0, 100.0, cold), 300.0), "frio: a integridade acaba antes")
	_check(EggRules.spoil_left(700.0, 100.0, cold) == 200.0, "velho: a idade acaba antes")
	_check(is_equal_approx(EggRules.spoil_left(0.0, 100.0, cold, 50.0), 350.0), "a carência soma")
	_check(is_equal_approx(EggRules.spoil_left(0.0, 50.0, EggRules.CARRIED_LOSS), 600.0), "guardado: 100 em 1200 s")
	_check(EggRules.spoils_by_integrity(0.0, 100.0, cold) and not EggRules.spoils_by_integrity(700.0, 100.0, cold)
			and not EggRules.spoils_by_integrity(0.0, 100.0, 0.0), "quem acaba primeiro")
	_check(EggRules.is_doomed(199.0, 100.0, 1.0) and not EggRules.is_doomed(200.0, 100.0, 1.0),
			"não nasce se o tempo não paga o choco que falta")
	_check(not EggRules.is_doomed(100.0, 100.0, 2.0), "o chocador mais rápido salva")
	_check(EggBars.spoil_color(false, false) == EggBars.AGE_COLOR
			and EggBars.spoil_color(false, true) == EggBars.INTEGRITY_COLOR
			and EggBars.spoil_color(true, false) == EggBars.DOOMED_COLOR
			and EggBars.spoil_color(true, true) == EggBars.DOOMED_COLOR, "cinza, laranja e vermelho")
	_check(EggBars.format_time(600.0) == "10:00" and EggBars.format_time(64.2) == "1:05", "m:ss")


func _close(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.01 and absf(a.g - b.g) < 0.01 and absf(a.b - b.b) < 0.01


## Ponteiro e faixa nos pixels da barra do Rex (170 a 230).
func _test_pointer() -> void:
	var from := EggBars.heat_x(170.0)
	var to := EggBars.heat_x(230.0)
	for case: Array in [[60.0, false], [200.0, true], [280.0, false]]:
		var image := EggBars.temperature_bar(170.0, 230.0, case[0])
		var x := EggBars.heat_x(case[0])
		_check(_close(image.get_pixel(x, 2), EggBars.POINTER_COLOR) and (x > from and x < to) == case[1],
				"ponteiro em %.0f: coluna %d, faixa %d a %d" % [case[0], x, from, to])
	var bare := EggBars.temperature_bar(170.0, 230.0)
	_check(_count(bare, EggBars.POINTER_COLOR) == 0, "sem calor não há ponteiro")
	var middle := 14
	_check(_close(bare.get_pixel(from - 6, middle), EggBars.COLD_COLOR)
			and _close(bare.get_pixel((from + to) / 2, middle), EggBars.RANGE_COLOR)
			and _close(bare.get_pixel(to + 6, middle), EggBars.HOT_COLOR)
			and _close(bare.get_pixel(from, middle), EggBars.TICK_COLOR)
			and _close(bare.get_pixel(to, middle), EggBars.TICK_COLOR), "azul, verde com traços, vermelho")
	_check(EggBars.heat_x(900.0) == EggBars.heat_x(300.0) and EggBars.heat_x(-120.0) == EggBars.heat_x(0.0),
			"fora da escala o ponteiro encosta na ponta")
	var dodo_width := EggBars.heat_x(200.0) - EggBars.heat_x(30.0)
	_check(to - from < dodo_width, "a faixa do Rex é menor que a do dodô (%d x %d)" % [to - from, dodo_width])


func _count(image: Image, color: Color) -> int:
	var found := 0
	for x in image.get_width():
		for y in image.get_height():
			if _close(image.get_pixel(x, y), color):
				found += 1
	return found


## Os valores que o ovo replica e desenha.
func _test_egg_values() -> void:
	# Com 30 s já chocados: um ovo novo e frio tem 299 s de integridade para 300 s de choco.
	var egg := _egg({"species": "dodo", "incubation": 30.0})
	egg.set_bars_visible(true)
	egg.tick(1.0)
	_check(egg.spoil_left == 300.0 and egg.spoil_by_integrity and egg.is_doomed == false,
			"dodô frio: 300 s, pela integridade, ainda dá (%.0f)" % egg.spoil_left)
	_check(_count(egg.get_bars_image(), EggBars.INTEGRITY_COLOR) > 0, "barra laranja")
	egg.free()

	egg = _egg({"species": "dodo", "integrity": 40.0})
	egg.set_bars_visible(true)
	egg.tick(1.0)
	_check(egg.spoil_left == 120.0 and egg.is_doomed, "frio sem tempo: não vai nascer (%.0f)" % egg.spoil_left)
	_check(_count(egg.get_bars_image(), EggBars.DOOMED_COLOR) > 0
			and _count(egg.get_bars_image(), EggBars.INTEGRITY_COLOR) == 0, "barra vermelha")
	var fire := _source(BASE)
	for i in 6:
		egg.tick(0.1)
	_check(egg.spoil_left == 900.0 - snappedf(egg.age, 5.0) or absf(egg.spoil_left - (900.0 - egg.age)) <= 2.5,
			"salvo no calor, a barra volta à idade (%.0f)" % egg.spoil_left)
	_check(not egg.is_doomed and not egg.spoil_by_integrity
			and _count(egg.get_bars_image(), EggBars.AGE_COLOR) > 0, "barra cinza")
	_check(_count(egg.get_bars_image(), EggBars.HATCH_GLOW_COLOR) == 0 or egg.get_incubation_fraction() > 0.0,
			"o choco brilha quando avança")
	egg.free()
	fire.free()

	egg = _egg({"species": "dodo", "incubation": 150.0, "age": 850.0})
	fire = _source(BASE)
	egg.set_bars_visible(true)
	egg.tick(1.0)
	_check(egg.spoil_left == 50.0 and egg.is_doomed and not egg.spoil_by_integrity, "velho demais, mesmo no calor")
	var image := egg.get_bars_image()
	var hatch_row := EggBars.HEAT_HEIGHT + EggBars.GAP + EggBars.FILL_HEIGHT / 2
	var half := EggBars.SCALE_LEFT + EggBars.SCALE_WIDTH / 2
	_check(_close(image.get_pixel(half - 3, hatch_row), EggBars.HATCH_GLOW_COLOR)
			and _close(image.get_pixel(half + 6, hatch_row), EggBars.BACK_COLOR), "choco pela metade, brilhando")
	egg.free()
	fire.free()
	_check((_egg({"species": "dodo"}).get_node_or_null("Label")) == null, "o ovo não tem mais placa de texto")
	for node: Node in root.get_children():
		if node is FertileEgg:
			node.free()


## Critério 8: no inventário, faixa sem ponteiro, choco e tempo.
func _test_inventory_view() -> void:
	var inventory := Inventory.new()
	root.add_child(inventory)
	for i in 7:
		inventory.add_egg({"species": "tyrannosaurus", "incubation": 150.0, "integrity": 50.0})
	var item := Catalog.find_egg_item(&"tyrannosaurus")
	var view := EggItemInfo.new()
	root.add_child(view)
	view.show_item(item, inventory)
	var rows := view.get_child_count() - 1
	_check(rows == mini(inventory.get_eggs().size(), EggItemInfo.MAX_ROWS) and rows > 0, "uma linha por ovo, até 5 (%d)" % rows)
	var bar := (view.get_child(0) as TextureRect).texture.get_image()
	_check(_count(bar, EggBars.POINTER_COLOR) == 0 and _count(bar, EggBars.RANGE_COLOR) > 0, "faixa sem ponteiro")
	var texts := view.find_children("*", "Label", true, false)
	_check(texts.size() == rows and (texts[0] as Label).text == "10:00", "tempo em m:ss")
	for label: Label in texts:
		_check(not label.text.contains("%"), "sem porcentagem")
	_check(not ItemText.describe(item, inventory, null).contains("%"), "o texto do item não tem porcentagem")
	view.show_item(Catalog.get_item(&"red_berry"), inventory)
	_check(not view.visible and view.get_child_count() == 0, "item que não é ovo não mostra nada")
	view.free()
	inventory.free()


## Critério 9: 400 ovos e 100 fogueiras; cada ovo recalcula 2 vezes por segundo.
func _test_performance() -> void:
	var nodes: Array[Node] = []
	for i in 100:
		nodes.append(_source(BASE + Vector3(i % 10 * 6.0, 0.0, i / 10 * 6.0)))
	var eggs: Array[FertileEgg] = []
	for i in 400:
		eggs.append(_egg({"species": "dodo"}, BASE + Vector3(i % 20 * 3.0, 0.0, i / 20 * 3.0)))
	var started := Time.get_ticks_usec()
	for pass_index in 20:
		for egg in eggs:
			egg.read_heat()
	var milliseconds := (Time.get_ticks_usec() - started) / 1000.0 / 10.0
	_check(milliseconds < 10.0, "calor de 400 ovos: %.2f ms por segundo de jogo" % milliseconds)
	for egg in eggs:
		egg.free()
	for node in nodes:
		node.free()


## Tela limpa (perto ou na mira) e a prévia de colocação, no jogo de verdade.
func _test_world() -> void:
	SaveGame.start_new()
	change_scene_to_file("res://scenes/ui/main_menu.tscn")
	for i in 20:
		await process_frame
	current_scene.get_node("%AloneButton").pressed.emit()
	for i in 150:
		await physics_frame
	await process_frame
	var world := current_scene
	var player := get_first_node_in_group(&"players") as Player
	var marks := player.builder.get_range_marks()
	var at := player.global_position
	var near := _egg({"species": "dodo"}, at + Vector3(3.0, 0.0, 0.0))
	var far := _egg({"species": "dodo"}, at + Vector3(15.0, 0.0, 0.0))
	marks.refresh()
	_check(near.are_bars_visible() and not far.are_bars_visible(), "barrinhas só a até 6 m")
	_check(near.get_bars_image() != null and far.get_bars_image() == null, "escondidas não são desenhadas")
	# Em headless a câmera não mira longe: o ponto da mira entra direto na regra.
	marks._update_egg_bars(player, far.global_position + Vector3(0.3, 0.0, 0.0))
	_check(far.are_bars_visible(), "mirado de longe, aparece")
	far.global_position = at + Vector3(15.0, 0.0, 0.0)
	near.global_position = at + Vector3(-12.0, 0.0, 0.0)
	marks.refresh()
	_check(not near.are_bars_visible() and not far.are_bars_visible(), "afastado, some")
	near.free()
	far.free()

	var item := Catalog.find_egg_item(&"dodo")
	player.inventory.add_egg({"species": "dodo"})
	player.builder.start_placement(item)
	var spot: Vector3 = world.layout.ground_point(BASE.x, BASE.z)
	player.builder.set_placement_spot(spot)
	_check(player.builder.get_ghost_heat() == 0.0, "prévia sem fogo: 0 (%.0f)" % player.builder.get_ghost_heat())
	var fire := _source(spot + Vector3(1.0, 0.0, 0.0))
	player.builder.set_placement_spot(spot)
	var ghost := player.builder.get_ghost()
	var expected := snappedf(Climate.heat_at(ghost.global_position), 5.0)
	_check(player.builder.get_ghost_heat() == expected and expected > 30.0,
			"prévia perto do fogo mostra o calor do ponto (%.0f)" % player.builder.get_ghost_heat())
	var bars := ghost.get_node("Bars") as Sprite3D
	_check(bars.texture != null and bars.texture.get_height() == EggBars.HEAT_HEIGHT, "só a barra de temperatura")
	player.builder.cancel_placement()
	_check(is_nan(player.builder.get_ghost_heat()), "cancelada, a prévia some")
	fire.free()
	root.get_node("Network").leave()
	for i in 20:
		await process_frame
