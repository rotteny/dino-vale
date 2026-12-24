extends SceneTree
## Calor somado no ovo (bloco 191a), forja e panela como fontes (191c), ambiente (191d) e a
## carência de save antigo (spec `docs/specs/calor-do-ovo.md`, seção 6).
## godot --headless --fixed-fps 60 --path <worktree> -s tests/egg_heat_test.gd
## (exige APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados: o teste apaga o mundo salvo.)

const ErrorCounter = preload("res://tests/error_counter.gd")

const EGG_PATH: String = "res://scenes/mundo/fertile_egg.tscn"
## Ponto da clareira: ambiente 0.
const BASE := Vector3(30.0, 0.0, 30.0)
## Faixas da spec, seção 2.2.
const RANGES: Dictionary = {
	&"dodo": [30, 200], &"compsognathus": [40, 180], &"citipati": [50, 170],
	&"deinonychus": [60, 160], &"parasaurolophus": [60, 160], &"stegosaurus": [80, 170],
	&"triceratops": [80, 170], &"ankylosaurus": [80, 160], &"carnotaurus": [90, 170],
	&"brontosaurus": [130, 200], &"tyrannosaurus": [170, 230],
}

var _checks: int = 0
var _fails: int = 0
var _errors := ErrorCounter.new()
var _layout: MapLayout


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
	_layout = MapLayout.load_default()
	_test_ranges()
	_test_campfires()
	_test_environment()
	_test_grace()
	_test_texts()
	_test_machines()
	await _test_world()
	_check(_errors.count == 0, "sem erros em runtime (%d)" % _errors.count)
	print("FINAL checks=%d fails=%d" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)


func _egg(id: StringName, at: Vector3) -> FertileEgg:
	var egg := (load(EGG_PATH) as PackedScene).instantiate() as FertileEgg
	egg.load_data({"species": String(id)})
	egg.position = at
	root.add_child(egg)
	egg.set_physics_process(false)
	return egg


func _source(at: Vector3, intensity: float = 100.0, reach: float = 7.0) -> HeatSource:
	var source := HeatSource.new()
	source.intensity = intensity
	source.reach = reach
	source.position = at
	root.add_child(source)
	return source


## `count` fogueiras em volta do ponto, todas à mesma distância.
func _ring(at: Vector3, count: int, distance: float) -> Array[HeatSource]:
	var ring: Array[HeatSource] = []
	for i in count:
		ring.append(_source(at + Vector3(distance, 0.0, 0.0).rotated(Vector3.UP, TAU * i / count)))
	return ring


func _free_all(nodes: Array) -> void:
	for node: Node in nodes:
		node.free()


## Um passo de 1 s: true se chocou um pouco sem perder nada; false se só perdeu integridade.
func _incubates(egg: FertileEgg) -> bool:
	var before := egg.incubation
	var whole := egg.integrity
	egg.tick(1.0)
	_check_consistent(egg, before, whole)
	return egg.incubation > before


func _check_consistent(egg: FertileEgg, before: float, whole: float) -> void:
	if (egg.incubation > before) == (egg.integrity < whole):
		_check(false, "choca ou estraga, nunca os dois nem nenhum (%s)" % egg.species_id)


## Critério 2: igual ao mínimo ou ao máximo incuba; 1 a menos ou a mais, não.
func _test_ranges() -> void:
	for id: StringName in RANGES:
		var species := Catalog.get_species(id)
		var low: float = RANGES[id][0]
		var high: float = RANGES[id][1]
		_check(species.egg_heat_min == low and species.egg_heat_max == high,
				"%s: faixa %.0f a %.0f" % [id, low, high])
		var results: Array[bool] = []
		for heat: float in [low - 1.0, low, high, high + 1.0]:
			var egg := _egg(id, BASE)
			var source := _source(BASE, heat)
			results.append(_incubates(egg))
			egg.free()
			source.free()
		_check(results == [false, true, true, false], "%s: bordas da faixa %s" % [id, results])


## Critérios 1, 3 e 4: fogueiras de verdade (100 e 7 m).
func _test_campfires() -> void:
	for pair: Array in [[1.0, 100.0], [4.0, 50.0], [7.0, 0.0]]:
		var egg := _egg(&"dodo", BASE)
		var fires := _ring(BASE, 1, pair[0])
		_check(absf(egg.read_heat() - pair[1]) <= 1.0, "ovo a %.0f m da fogueira: %.1f" % [pair[0], egg.read_heat()])
		_free_all(fires + [egg])
	var two := _egg(&"dodo", BASE)
	var pair_of_fires := _ring(BASE, 2, 4.0)
	_check(absf(two.read_heat() - 100.0) <= 1.0, "duas a 4 m: %.1f" % two.read_heat())
	_free_all(pair_of_fires + [two])
	for id: StringName in [&"tyrannosaurus", &"brontosaurus"]:
		var egg := _egg(id, BASE)
		var fire := _source(BASE)
		var warm := 0
		for step in 76:
			fire.position = BASE + Vector3(step * 0.1, 0.0, 0.0)
			fire.force_update_transform()
			if egg.read_temperature() == EggRules.Temperature.IDEAL:
				warm += 1
		_check(warm == 0, "%s: nenhuma posição com uma fogueira choca (%d)" % [id, warm])
		_free_all([fire, egg])
	for case: Array in [[&"tyrannosaurus", 2, 1.5, EggRules.Temperature.IDEAL],
			[&"tyrannosaurus", 3, 1.0, EggRules.Temperature.HOT],
			[&"dodo", 1, 0.7, EggRules.Temperature.IDEAL], [&"dodo", 1, 5.0, EggRules.Temperature.IDEAL],
			[&"stegosaurus", 1, 2.2, EggRules.Temperature.IDEAL], [&"stegosaurus", 1, 2.5, EggRules.Temperature.COLD],
			[&"triceratops", 1, 1.0, EggRules.Temperature.IDEAL], [&"brontosaurus", 2, 3.0, EggRules.Temperature.IDEAL]]:
		var egg := _egg(case[0], BASE)
		var fires := _ring(BASE, case[1], case[2])
		var got := egg.read_temperature()
		_check(got == case[3], "%s com %d fogueira(s) a %.1f m: calor %.0f" % [case[0], case[1], case[2], egg.read_heat()])
		_free_all(fires + [egg])
	# O calor é refeito a cada 0,5 s: apagar o fogo passa a valer dentro desse prazo.
	var egg := _egg(&"dodo", BASE)
	var fire := _source(BASE)
	egg.tick(0.1)
	_check(egg.heat == 100.0 and egg.temperature == EggRules.Temperature.IDEAL, "calor replicado: %.0f" % egg.heat)
	fire.active = false
	for i in 6:
		egg.tick(0.1)
	_check(egg.heat == 0.0 and egg.temperature == EggRules.Temperature.COLD, "fogo apagado vale em até 0,5 s")
	_free_all([fire, egg])


## Critérios 10 e 11: vulcão, montanha e noite, sem Citipati.
func _test_environment() -> void:
	var center := _layout.relief.volcano_center
	var rex := _egg(&"tyrannosaurus", Vector3(center.x + 50.0, 0.0, center.y))
	_check(_incubates(rex), "Rex sem fogo a 50 m do vulcão incuba (%.0f)" % rex.read_heat())
	rex.free()
	var peak := Vector3(0.0, 62.0, 0.0)
	var dodo := _egg(&"dodo", peak)
	var fire := _source(peak + Vector3(1.0, 0.0, 0.0))
	_check(not _incubates(dodo), "dodô no pico com uma fogueira a 1 m não (%.0f)" % dodo.read_heat())
	_free_all([fire, dodo])
	var night_rex := _egg(&"tyrannosaurus", BASE)
	var fires := _ring(BASE, 3, 2.5)
	_check(_incubates(night_rex), "Rex com três a 2,5 m de dia (%.0f)" % night_rex.read_heat())
	Climate.night_factor = 1.0
	_check(_incubates(night_rex), "e de noite (%.0f)" % night_rex.read_heat())
	Climate.night_factor = 0.0
	_free_all(fires + [night_rex])


## Ovo com carência: a idade anda, a integridade não cai por 300 s e depois cai.
func _test_grace() -> void:
	var egg := (load(EGG_PATH) as PackedScene).instantiate() as FertileEgg
	egg.load_data({"species": "stegosaurus", "grace": 99999.0})
	egg.position = BASE
	root.add_child(egg)
	egg.set_physics_process(false)
	_check(egg.grace == 300.0, "carência limitada a 300 (%.0f)" % egg.grace)
	egg.tick(299.0)
	_check(egg.integrity == 100.0 and egg.age == 299.0 and egg.incubation == 0.0, "frio na carência não estraga")
	egg.tick(31.0)
	_check(absf(egg.integrity - 90.0) < 0.01, "só o que passa da carência estraga (%.1f)" % egg.integrity)
	_check(egg.get_save_data()["grace"] == 0.0, "carência vai no save")
	_check(not EggRules.sanitize(egg.get_save_data()).has("grace"), "no inventário a carência se perde")
	egg.free()


func _test_texts() -> void:
	var rex := ItemText._describe_egg(Catalog.find_egg_item(&"tyrannosaurus"))
	var dodo := ItemText._describe_egg(Catalog.find_egg_item(&"dodo"))
	_check(rex.contains(tr("INV_EFFECT_EGG")) and rex.contains(tr("INV_EGG_NEEDS_MORE_HEAT")),
			"texto do Rex: %s" % rex)
	_check(dodo.contains(tr("INV_EFFECT_EGG")) and not dodo.contains(tr("INV_EGG_NEEDS_MORE_HEAT")), "texto do dodô")
	_check(tr("LOG_EGG_HEAT_CHANGED") != "LOG_EGG_HEAT_CHANGED", "aviso da migração traduzido")


## Critério 12: a forja trabalhando e a panela acesa esquentam (bloco 220: panela por fogo).
func _test_machines() -> void:
	var forge := (load("res://scenes/mundo/forge.tscn") as PackedScene).instantiate() as Forge
	forge.position = BASE
	root.add_child(forge)
	forge.set_physics_process(false)
	var at := BASE + Vector3(1.0, 0.0, 0.0)
	_check(Climate.sources_at(at) == 0.0, "forja parada dá 0")
	forge.load_save_data({"mode": "SMELT", "ore": 2, "fuel": forge.smelt_seconds})
	_check(forge.is_working() and Climate.sources_at(at) == 120.0, "forja trabalhando dá 120 a 1 m")
	_check(absf(Climate.sources_at(BASE + Vector3(8.0, 0.0, 0.0))) < 0.001, "e nada a 8 m")
	var fire := _source(at + Vector3(1.0, 0.0, 0.0))
	var rex := _egg(&"tyrannosaurus", at)
	_check(Climate.heat_at(at) == 220.0, "no ponto se sente 220 (%.0f)" % Climate.heat_at(at))
	_check(_incubates(rex), "forja e fogueira a 1 m chocam o Rex")
	forge.tick(forge.smelt_seconds)
	_check(not forge.is_working() and Climate.sources_at(at) == 100.0, "acabou o material, a forja esfria")
	_free_all([rex, fire, forge])

	var pot := (load("res://scenes/mundo/cooking_pot.tscn") as PackedScene).instantiate() as CookingPot
	pot.position = BASE
	root.add_child(pot)
	pot.set_physics_process(false)
	_check(Climate.sources_at(at) == 0.0, "panela parada dá 0")
	pot.load_save_data({"cooking": "stew", "time_left": 20.0})
	_check(pot.is_cooking() and Climate.sources_at(at) == 0.0, "panela sem fogo não esquenta")
	pot.load_save_data({"cooking": "stew", "time_left": 20.0, "fuel": 30.0})
	_check(pot.is_cooking() and Climate.sources_at(at) == 60.0, "panela acesa dá 60")
	_check(Climate.sources_at(BASE + Vector3(5.0, 0.0, 0.0)) == 0.0, "e nada a 5 m")
	pot.tick(21.0)
	_check(not pot.is_cooking() and Climate.sources_at(at) == 60.0, "pronta e ainda acesa, segue quente")
	pot.tick(10.0)
	_check(Climate.sources_at(at) == 0.0, "apagou, a panela esfria")
	pot.free()
	_check(Climate.sources.size() == 0, "nenhuma fonte sobrou (%d)" % Climate.sources.size())


func _enter_world() -> Node:
	change_scene_to_file("res://scenes/ui/main_menu.tscn")
	for i in 20:
		await process_frame
	current_scene.get_node("%AloneButton").pressed.emit()
	for i in 150:
		await physics_frame
	await process_frame
	return current_scene


func _last_egg(world: Node) -> FertileEgg:
	var eggs := world.get_node("Eggs")
	return eggs.get_child(eggs.get_child_count() - 1) as FertileEgg


## Critério 6, e o Citipati (critério 5) com o chocador de verdade.
func _test_world() -> void:
	SaveGame.start_new()
	var world := await _enter_world()
	var player := get_first_node_in_group(&"players") as Player
	var spot: Vector3 = world.layout.ground_point(BASE.x, BASE.z) + Vector3.UP * 0.2
	await _test_brooder(world, player, spot)
	world._on_egg_laid({"species": "stegosaurus", "owner": player.player_name, "position": spot})
	for i in 3:
		await physics_frame
	_check(_last_egg(world).grace == 0.0, "ovo novo não tem carência")
	world.save_world()
	# Save da regra antiga: sem a chave de carência.
	var saved := SaveGame.read()
	for entry: Dictionary in saved["eggs"]:
		entry.erase("grace")
	SaveGame.write(saved)
	player = null
	world = await _enter_world()
	var egg := _last_egg(world)
	var kept: float = saved["eggs"][-1]["integrity"]
	_check(egg.grace > 290.0 and egg.grace <= 300.0 and egg.integrity == kept,
			"save antigo: carência %.0f e integridade %.0f" % [egg.grace, egg.integrity])
	var log_text := _log_count(world, tr("LOG_EGG_HEAT_CHANGED"))
	_check(log_text == 1, "o dono é avisado uma vez (%d)" % log_text)
	world.save_world()
	_check(SaveGame.read().get("egg_heat_notices") == [], "aviso entregue sai do save")
	world = await _enter_world()
	_check(_log_count(world, tr("LOG_EGG_HEAT_CHANGED")) == 0, "carregando de novo não avisa")
	_check(_last_egg(world).grace < 300.0, "a carência continua de onde parou (%.0f)" % _last_egg(world).grace)
	root.get_node("Network").leave()
	for i in 20:
		await process_frame


## Quantos textos visíveis no mundo e na interface são iguais a `text`.
func _log_count(world: Node, text: String) -> int:
	var found := 0
	for label: Node in world.find_children("*", "Label", true, false):
		if (label as Label).text == text:
			found += 1
	return found


func _test_brooder(world: Node, player: Player, spot: Vector3) -> void:
	var species := Catalog.get_species(&"citipati")
	var dino: Dino = world.spawn_dino(species, 1, Transform3D(Basis.IDENTITY, spot + Vector3(1.0, 0.0, 0.0)))
	dino.growth_age = Dino.ADULT_SECONDS
	dino.taming.adopt(player.player_name)
	dino.change_order()
	dino.food = dino.species.max_food
	for i in 60:
		await physics_frame
	dino.set_physics_process(false)
	var brood := dino.find_children("*", "Brooder", true, false)[0] as Brooder
	var center := _layout.relief.volcano_center
	for case: Array in [["clareira", &"tyrannosaurus", spot, 0.0, 0], ["pico", &"brontosaurus", Vector3(0.0, 62.0, 0.0), 0.0, 0],
			["vulcão", &"dodo", Vector3(center.x, 0.0, center.y), 0.0, 0], ["noite", &"tyrannosaurus", spot, 1.0, 0],
			["três fogueiras a 1 m", &"dodo", spot, 0.0, 3]]:
		Climate.night_factor = case[3]
		dino.global_position = (case[2] as Vector3) + Vector3(1.0, 0.0, 0.0)
		var egg := _egg(case[1], case[2])
		var fires := _ring(case[2], case[4], 1.0)
		brood.tick()
		egg.tick(1.0)
		var middle := EggRules.ideal_heat(Catalog.get_species(case[1]))
		_check(egg.is_brooded and egg.brooded > 0.0 and egg.temperature == EggRules.Temperature.IDEAL \
				and egg.heat == snappedf(middle, 5.0) and egg.integrity == 100.0,
				"Citipati, %s: %s no meio da faixa (%.0f)" % [case[0], case[1], egg.heat])
		_free_all(fires + [egg])
	Climate.night_factor = 0.0
	dino.queue_free()
	for i in 3:
		await physics_frame
