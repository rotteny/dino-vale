extends SceneTree
## Calor somado e temperatura ambiente (bloco 194a): fontes, altitude, vulcão, zona, noite, índice
## espacial, desempenho e a fogueira de verdade no mundo.
## godot --headless --fixed-fps 60 --path <worktree> -s tests/heat_field_test.gd
## (use APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados.)

const ErrorCounter = preload("res://tests/error_counter.gd")

const BASE := Vector3(30.0, 0.0, 30.0)

var _checks: int = 0
var _fails: int = 0
var _errors := ErrorCounter.new()
## Carregados só depois do primeiro quadro, quando as classes do projeto já existem.
var _layout: MapLayout
var _config: ClimateConfig


func _initialize() -> void:
	OS.add_logger(_errors)
	_run()


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
	print("ok: " if ok else "FALHA: ", what)


func _check_near(value: float, expected: float, what: String, margin: float = 1.0) -> void:
	_check(absf(value - expected) <= margin, "%s (esperado %.1f, deu %.2f)" % [what, expected, value])


func _run() -> void:
	await process_frame
	_layout = MapLayout.load_default()
	_config = load(ClimateConfig.DEFAULT_PATH) as ClimateConfig
	_test_source_curve()
	_test_ambient()
	_test_grid()
	_test_nodes()
	_test_performance()
	await _test_world()
	_check(_errors.count == 0, "nenhum erro da engine (%d)" % _errors.count)
	print("RESULTADO: %d conferências, %d falhas" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)


func _ambient(point: Vector3, night: float = 0.0) -> float:
	return HeatRules.ambient_at(point, _layout, _config, night)


func _test_source_curve() -> void:
	var grid := HeatGrid.new()
	grid.put(1, Vector3.ZERO, 100.0, 7.0)
	for pair: Array in [[0.0, 100.0], [0.7, 100.0], [1.0, 100.0], [2.5, 75.0], [4.0, 50.0],
			[5.5, 25.0], [7.0, 0.0], [30.0, 0.0]]:
		_check_near(HeatRules.sources_at(Vector3(pair[0], 0.0, 0.0), grid), pair[1],
				"fogueira a %.1f m" % pair[0])
	_check_near(HeatRules.sources_at(Vector3(0.0, 4.0, 0.0), grid), 50.0, "a distância é 3D (4 m acima)")
	grid.put(2, Vector3(8.0, 0.0, 0.0), 100.0, 7.0)
	_check_near(HeatRules.sources_at(Vector3(4.0, 0.0, 0.0), grid), 100.0, "duas a 4 m somam 100")


func _test_ambient() -> void:
	_check_near(_ambient(_layout.ground_point(0.0, 0.0)), 0.0, "clareira é 0")
	_check_near(_ambient(Vector3(0.0, 22.0, 0.0)), 0.0, "a 22 m ainda não esfria")
	_check_near(_ambient(Vector3(0.0, 49.0, 0.0)), -81.0, "y = 49 m")
	_check_near(_ambient(Vector3(0.0, 200.0, 0.0)), -140.0, "o frio da altitude tem teto")
	var center := _layout.relief.volcano_center
	_check_near(_ambient(Vector3(center.x, 0.0, center.y + 20.0)), 260.0, "a 20 m do vulcão")
	_check_near(_ambient(Vector3(center.x, 90.0, center.y)), 260.0, "o vulcão anula o frio da altitude")
	_check_near(_ambient(Vector3(center.x, 0.0, center.y + 80.0)), 130.0, "a 80 m do vulcão, meio calor")
	_check_near(_ambient(Vector3(center.x, 0.0, center.y + 135.0)), 0.0, "a 135 m o vulcão não esquenta")
	_check_near(_ambient(Vector3(center.x, 49.0, center.y + 80.0)), 89.5, "no meio do caminho, altitude pela metade")
	_check_near(_ambient(Vector3.ZERO, 1.0), -40.0, "noite cheia (gancho)")
	_check_near(_ambient(Vector3.ZERO, 0.5), -20.0, "anoitecer (gancho)")
	# Zona com temperatura própria, numa cópia para não sujar o recurso do mapa.
	var cold := MapLayout.new()
	var snow := ZoneData.new()
	snow.center = Vector2(10.0, 10.0)
	snow.radius = 5.0
	snow.ambient_heat = -90.0
	cold.zones = [snow]
	_check_near(HeatRules.ambient_at(Vector3(12.0, 0.0, 10.0), cold, _config), -90.0, "zona fria")
	_check_near(HeatRules.ambient_at(Vector3(40.0, 0.0, 10.0), cold, _config), 0.0, "fora da zona fria")


func _test_grid() -> void:
	var grid := HeatGrid.new()
	# Do outro lado da divisa de célula e em coordenada negativa.
	grid.put(1, Vector3(-0.5, 0.0, -0.5), 100.0, 7.0)
	_check_near(HeatRules.sources_at(Vector3(3.5, 0.0, -0.5), grid), 50.0, "acha a fonte da célula vizinha")
	grid.put(1, Vector3(100.0, 0.0, 100.0), 100.0, 7.0)
	_check_near(HeatRules.sources_at(Vector3(-0.5, 0.0, -0.5), grid), 0.0, "movida, não sobra no lugar antigo")
	_check_near(HeatRules.sources_at(Vector3(100.0, 0.0, 104.0), grid), 50.0, "movida, vale no lugar novo")
	_check(grid.size() == 1, "mover não duplica")
	grid.put(1, Vector3(100.0, 0.0, 100.0), 0.0, 7.0)
	_check(grid.size() == 0, "sem calor sai do índice")
	grid.put(2, Vector3.ZERO, 120.0, 20.0)
	_check_near(HeatRules.sources_at(Vector3(17.0, 0.0, 0.0), grid), 120.0 * 3.0 / 19.0, "alcance maior que a célula")
	grid.put(3, Vector3(NAN, 0.0, 0.0), 100.0, 7.0)
	_check(grid.size() == 1, "posição inválida não entra")
	grid.remove(2)
	grid.remove(2)
	_check(grid.size() == 0 and grid.get_near(Vector3.ZERO).is_empty(), "remover limpa as células")


func _test_nodes() -> void:
	var source := HeatSource.new()
	source.position = Vector3(5.0, 0.0, 5.0)
	root.add_child(source)
	_check_near(Climate.sources_at(Vector3(9.0, 0.0, 5.0)), 50.0, "HeatSource entra ao nascer")
	source.position = Vector3(50.0, 0.0, 5.0)
	# O aviso de transformação sai no fim do quadro; aqui força já.
	source.force_update_transform()
	_check_near(Climate.sources_at(Vector3(54.0, 0.0, 5.0)), 50.0, "HeatSource acompanha o movimento")
	source.active = false
	_check_near(Climate.sources_at(Vector3(50.0, 0.0, 5.0)), 0.0, "apagada dá 0")
	source.active = true
	_check_near(Climate.sources_at(Vector3(50.0, 0.0, 5.0)), 100.0, "reacesa volta")
	source.free()
	_check(Climate.sources.size() == 0, "HeatSource sai ao ser removido")

	var fire := load("res://scenes/mundo/campfire.tscn").instantiate() as Campfire
	fire.position = BASE
	root.add_child(fire)
	fire.set_physics_process(false)
	_check_near(Climate.sources_at(BASE + Vector3(4.0, 0.0, 0.0)), 50.0, "fogueira acesa esquenta")
	fire.tick(fire.initial_seconds + 1.0)
	_check(not fire.is_lit(), "a lenha acabou")
	_check_near(Climate.sources_at(BASE + Vector3(1.0, 0.0, 0.0)), 0.0, "fogueira apagada não esquenta")
	fire.free()


## Base grande: centenas de fontes, e muito mais consultas do que o jogo faz por segundo
## (400 ovos a cada 0,5 s = 800).
func _test_performance() -> void:
	var grid := HeatGrid.new()
	# 2000 fontes espalhadas numa área de 400 x 400 m.
	var random := RandomNumberGenerator.new()
	random.seed = 194
	for i in 2000:
		grid.put(i, Vector3(random.randf_range(-200.0, 200.0), 0.0, random.randf_range(-200.0, 200.0)),
				100.0, 7.0)
	var points: Array[Vector3] = []
	for i in 800:
		points.append(Vector3(random.randf_range(-200.0, 200.0), 0.0, random.randf_range(-200.0, 200.0)))
	var most := 0
	var start := Time.get_ticks_usec()
	for point in points:
		HeatRules.sources_at(point, grid)
	var spread := Time.get_ticks_usec() - start
	for point in points:
		most = maxi(most, grid.get_near(point).size())
	_check(most < 40, "consulta olha só a vizinhança (no máximo %d de 2000 fontes)" % most)
	_check(spread < 10000, "800 consultas com 2000 fontes em %.2f ms (limite 10)" % (spread / 1000.0))
	# Sem teto: nenhuma fonte fica de fora, mesmo todas no mesmo lugar.
	var pile := HeatGrid.new()
	for i in 500:
		pile.put(i, Vector3.ZERO, 1.0, 7.0)
	_check_near(HeatRules.sources_at(Vector3(1.0, 0.0, 0.0), pile), 500.0, "500 fontes juntas somam todas")


## A fogueira instalada no jogo entra no serviço, e sair do mundo não deixa fonte para trás.
func _test_world() -> void:
	change_scene_to_file("res://scenes/ui/main_menu.tscn")
	for i in 20:
		await process_frame
	current_scene.get_node("%TestWorldCheck").button_pressed = true
	current_scene.get_node("%AloneButton").pressed.emit()
	for i in 30:
		await physics_frame
	var world := current_scene
	var player := get_first_node_in_group(&"players") as Player
	var spot := _layout.ground_point(BASE.x, BASE.z)
	var before := Climate.sources_at(spot + Vector3(1.0, 0.0, 0.0))
	world.call("_on_structure_built", Catalog.find_item(&"kit_campfire").placed_scene, spot, 0.0, 0.0, {}, player)
	await physics_frame
	_check_near(Climate.sources_at(spot + Vector3(1.0, 0.0, 0.0)) - before, 100.0,
			"fogueira instalada no mundo")
	_check_near(Climate.heat_at(spot + Vector3(1.0, 0.0, 0.0)), before + 100.0, "ambiente 0 + fogueira")
	root.get_node("Network").leave()
	for i in 20:
		await process_frame
	_check(Climate.sources.size() == 0, "sair do mundo esvazia o índice (%d)" % Climate.sources.size())
