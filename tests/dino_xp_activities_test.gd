extends SceneTree
## XP do dino por atividades (bloco 213, B2 de docs/specs/genetica-e-niveis.md).
## godot --headless --fixed-fps 60 --path <worktree> -s tests/dino_xp_activities_test.gd
## (use APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados.)

const ErrorCounter = preload("res://tests/error_counter.gd")

var _checks: int = 0
var _fails: int = 0
var _errors := ErrorCounter.new()
var _world: Node3D
var _player: Node3D
var _layout: MapLayout = MapLayout.load_default()
var _spots: int = 0


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
	print("ok: " if ok else "FALHA: ", what)


func _initialize() -> void:
	OS.add_logger(_errors)
	await process_frame
	_run.call_deferred()


func _run() -> void:
	_world = Node3D.new()
	root.add_child(_world)
	# O treino só roda com o dono na partida (DinoTraining.can_train).
	_player = (load("res://scenes/player/player.tscn") as PackedScene).instantiate()
	_player.name = "1"
	_player.set("player_name", "Tester")
	_player.set("position", Vector3(0, 0, 400))
	_world.add_child(_player)
	_player.set_physics_process(false)
	await physics_frame
	_test_config()
	await _test_quotas_and_reserve()
	await _test_gather()
	await _test_fight()
	await _test_work()
	await _test_explore()
	await _test_carry()
	await _test_brood()
	await _test_watch_and_care()
	await _test_baby()
	await _test_save()
	_world.queue_free()
	await process_frame
	await process_frame
	print("RESULT checks=%d fails=%d errors=%d" % [_checks, _fails, _errors.count])
	quit(0 if _fails == 0 and _errors.count == 0 else 1)


func _species(id: String) -> DinoSpecies:
	return load("res://data/especies/%s.tres" % id)


## Um dino parado (sem física nem relógio próprio), num canto só dele.
func _dino(id: String, level: int = 1, tamed: bool = true, at: Vector3 = Vector3.INF) -> Dino:
	var dino := (load("res://scenes/dinos/dino.tscn") as PackedScene).instantiate() as Dino
	dino.species = _species(id)
	dino.wild_level = level
	if at == Vector3.INF:
		_spots += 1
		at = Vector3(1000.0 + 60.0 * _spots, 0.0, 1000.0)
	dino.position = at
	_world.add_child(dino)
	dino.set_physics_process(false)
	dino.training.set_physics_process(false)
	if tamed:
		dino.taming.adopt("Tester")
		dino.food = dino.species.max_food
	return dino


## XP inteiro já ganho, contando os níveis.
func _total(dino: Dino) -> int:
	var total := dino.genes.xp
	for n in dino.genes.trained:
		total += TrainingRules.xp_for_next(n)
	return total


func _clear() -> void:
	for child in _world.get_children():
		if child != _player:
			child.queue_free()
	await process_frame
	await physics_frame


func _test_config() -> void:
	var config := DinoXpConfig.load_default()
	_check(config != null and config.reserve_max == 400.0 and config.reserve_per_minute == 40.0,
		"Resource de XP: reserva de 400, 40 por minuto")
	var expected := {&"gather": 1200.0, &"combat": 1200.0, &"work": 480.0, &"terrain": 600.0,
		&"carry": 400.0, &"brood": 900.0, &"watch": 400.0, &"care": 600.0}
	_check(config.quotas.size() == DinoXpConfig.ACTIVITIES.size()
		and DinoXpConfig.ACTIVITIES.all(func(id: StringName) -> bool: return config.quotas.get(id) == expected[id]),
		"cotas por hora de cada atividade")


func _test_quotas_and_reserve() -> void:
	var dino := _dino("triceratops", 30)
	await physics_frame
	var training := dino.training
	_check(training.award(400.0) == 400.0 and training.award(10.0) == 0.0, "a reserva guarda 400 e acaba")
	training.tick(60.0)
	_check(is_equal_approx(training.get_reserve(), 40.0), "enche 40 por minuto: %.1f" % training.get_reserve())
	training.tick(3000.0)
	_check(training.get_reserve() == 400.0, "nunca passa de 400")

	var capped := _dino("triceratops", 30)
	var gathered := 0.0
	for i in 3:
		capped.training._reserve = 400.0
		gathered += capped.training.award(400.0, DinoXpConfig.GATHER)
	_check(is_equal_approx(gathered, 1200.0), "cota de coleta: 1200 em cheio")
	capped.training._reserve = 400.0
	var before := _total(capped)
	for i in 10:
		capped.training.on_gather({"x": 1})
	_check(_total(capped) - before == 2, "acima da cota rende 20%% e a fracao acumula: %d" % (_total(capped) - before))
	_check(capped.training.award(100.0, DinoXpConfig.COMBAT) == 100.0, "a cota de uma nao afeta a outra")
	capped.training.tick(3600.0)
	_check(capped.training.award(1.0, DinoXpConfig.GATHER) == 1.0, "depois de uma hora a cota volta")

	# Na cota sozinha: nunca mais de 40 por minuto em média.
	var greedy := _dino("triceratops", 30)
	greedy.training._reserve = 0.0
	var total := 0.0
	for i in 60:
		greedy.training.tick(60.0)
		total += greedy.training.award(1000.0)
	_check(is_equal_approx(total, 2400.0), "uma hora rende no maximo 2400: %.0f" % total)
	await _clear()


func _test_gather() -> void:
	var trike := _dino("triceratops", 1, true, Vector3.ZERO)
	var bush := (load("res://scenes/mundo/bush.tscn") as PackedScene).instantiate() as Bush
	bush.position = Vector3(0.0, 0.0, -trike.species.attack_range * 0.8)
	_world.add_child(bush)
	await physics_frame
	await physics_frame
	# O golpe do cavaleiro: só montado (ou na luta) se coleta.
	trike.start_ride()
	trike._strike_area()
	_check(not trike.bag.is_empty() and _total(trike) == 1,
		"golpe que pos item na carga rende 1 (xp %d, carga %.1f)" % [_total(trike), trike.bag.get_weight()])
	trike.training.on_gather({})
	_check(_total(trike) == 1, "golpe sem nada na carga rende 0")
	await _clear()


func _test_fight() -> void:
	var trike := _dino("triceratops", 1, true, Vector3.ZERO)
	var reach := trike.species.body_length * 0.5 + 1.0
	var rex := _dino("tyrannosaurus", 15, false, Vector3(0.0, 0.0, -reach - 1.0))
	await physics_frame
	await physics_frame
	var value := 10.0 + 4.0 * 15.0
	trike._strike_area()
	var taken := 1.0 - rex.health.get_fraction()
	_check(taken > 0.0 and taken < 1.0 and _total(trike) == floori(taken * value),
		"golpe real paga a fracao tirada: %.3f x %.0f = %d" % [taken, value, _total(trike)])
	await _clear()

	var hunter := _dino("triceratops", 30)
	var weak := _dino("compsognathus", 1, false)
	_check(hunter.training.can_reward_strike(weak), "nivel 30 contra selvagem 1 conta: sem nivel minimo")
	hunter.training.on_strike(weak, 1.0, true)
	_check(_total(hunter) == 17, "alvo nivel 1 inteiro com abate: 17 (%d)" % _total(hunter))
	hunter.training.on_strike(weak, 1.0, false)
	_check(_total(hunter) == 17, "regenerou e apanhou de novo: nao paga de novo")
	var big := _dino("tyrannosaurus", 30, false)
	hunter.training.on_strike(big, 0.6, false)
	hunter.training.on_strike(big, 0.6, false)
	hunter.training.on_strike(big, 0.6, true)
	_check(absi(_total(hunter) - 17 - 162) <= 1, "nivel 30: no maximo 100%% da Vida mais o abate (%d)" % (_total(hunter) - 17))

	var tame := _dino("tyrannosaurus", 30)
	_check(not hunter.training.can_reward_strike(tame), "alvo domado rende 0")
	var sleeper := _dino("tyrannosaurus", 30, false)
	sleeper.taming._is_asleep = true
	_check(not hunter.training.can_reward_strike(sleeper), "alvo dormindo rende 0")
	var down := _dino("tyrannosaurus", 30, false)
	down._enter(Dino.State.UNCONSCIOUS)
	_check(not hunter.training.can_reward_strike(down), "alvo nocauteado rende 0")

	var calm := _dino("triceratops", 5, false)
	var floor_piece := (load("res://scenes/mundo/thatch_floor.tscn") as PackedScene).instantiate() as Node3D
	floor_piece.position = calm.position + Vector3(8.0, 0.0, 0.0)
	_world.add_child(floor_piece)
	await physics_frame
	_check(not hunter.training.can_reward_strike(calm), "calmo a 8 m de construcao rende 0")
	calm._enter(Dino.State.CHASE)
	_check(hunter.training.can_reward_strike(calm), "atacando, conta mesmo perto da base")
	calm._enter(Dino.State.IDLE)
	floor_piece.position = calm.position + Vector3(25.0, 0.0, 0.0)
	_check(hunter.training.can_reward_strike(calm), "a 25 m da construcao conta")
	await _clear()


func _test_work() -> void:
	var dodo := _dino("dodo", 1)
	var station := (load("res://scenes/mundo/henhouse.tscn") as PackedScene).instantiate() as WorkStation
	station.position = dodo.position
	_world.add_child(station)
	await physics_frame
	dodo._work_station = station
	dodo._work_at_station(0.1)
	_check(station.stored == 1 and _total(dodo) == 8, "produto guardado no posto rende 8 (%d)" % _total(dodo))
	station.stored = station.capacity
	dodo._work_at_station(10000.0)
	_check(_total(dodo) == 8, "posto cheio rende 0")
	await _clear()


func _test_explore() -> void:
	var zone := _layout.zones[0]
	var center := Vector3(zone.center.x, 0.0, zone.center.y)
	var trike := _dino("triceratops", 30, true, center)
	await physics_frame
	var training := trike.training
	training.tick(1.0)
	_check(_total(trike) == 0, "parado e desmontado nao explora")
	trike.change_order()
	trike.change_order()
	training.tick(1.0)
	_check(_total(trike) == 0, "seguindo sem carga nao explora")

	trike.start_ride()
	training.tick(1.0)
	_check(_total(trike) == 102, "montado: zona nova 100 e quadrado novo 2 (%d)" % _total(trike))
	for i in 3600:
		training.tick(1.0)
	_check(_total(trike) == 102, "60 min parado montado nao rende mais nada (%d)" % _total(trike))

	# Círculo de 10 m de raio no meio de um quadrado.
	var size := training.config.cell_size
	var middle := Vector3((floorf(center.x / size) + 0.5) * size, 0.0, (floorf(center.z / size) + 0.5) * size)
	trike.global_position = middle
	training.tick(1.0)
	var start := _total(trike)
	for i in 3600:
		trike.global_position = middle + Vector3(cos(i * 0.3), 0.0, sin(i * 0.3)) * 10.0
		training.tick(1.0)
	_check(_total(trike) - start < 10, "60 min em circulo de 10 m rende menos de 10 (%d)" % (_total(trike) - start))

	trike.global_position = middle + Vector3(size, 0.0, 0.0)
	start = _total(trike)
	training.tick(1.0)
	_check(_total(trike) - start == 2, "quadrado novo de novo rende 2")
	trike.global_position = middle
	start = _total(trike)
	training.tick(1.0)
	_check(_total(trike) == start, "voltar ao recem-pisado rende 0")
	trike.global_position = middle + Vector3(size, 0.0, 0.0)
	training.tick(1.0)
	training.tick(1201.0)
	trike.global_position = middle
	start = _total(trike)
	training.tick(1.0)
	_check(_total(trike) - start == 2, "20 min depois o quadrado vale outra vez")

	var saved: Dictionary = JSON.parse_string(JSON.stringify(trike.get_save_data()))
	var other := _dino("triceratops", 30, false, center)
	other.load_save_data(saved)
	other.set_physics_process(false)
	other.start_ride()
	start = _total(other)
	other.training.tick(1.0)
	_check(_total(other) - start <= 2, "zona nao paga de novo depois de salvar e carregar (%d)" % (_total(other) - start))

	var poor := _dino("triceratops", 30, true, center)
	poor.training._reserve = 50.0
	poor.start_ride()
	poor.training.explore()
	_check(_total(poor) == 2, "sem reserva para a zona inteira, ela espera")
	poor.training._reserve = 400.0
	poor.training.explore()
	_check(_total(poor) == 102, "e paga depois (%d)" % _total(poor))
	await _clear()


func _test_carry() -> void:
	var trike := _dino("triceratops", 1, true, Vector3(500.0, 0.0, 500.0))
	await physics_frame
	var training := trike.training
	_check(trike.get_order() == Dino.State.FOLLOW or trike.set_owner_order(Dino.State.FOLLOW), "seguindo")
	# Sem sela são 4 espaços, pouco para 40% do peso em item leve: com a sela de carga (bloco 218).
	trike.saddle_kind = ItemData.SaddleKind.CARGO
	trike.saddle_level = 1
	var item: ItemData = trike.species.get_carry_items()[0]
	var wanted := ceili(trike.bag.get_capacity() * 0.4 / item.weight)
	trike.bag.add(item, wanted - 2)
	training.tick(1.0)
	_check(_total(trike) == 0, "menos de 40% da Carga nao rende")
	trike.bag.add(item, 2)
	trike.global_position.x += 48.0
	training.tick(1.0)
	_check(_total(trike) == 1, "carregado e seguindo, quadrado novo rende 1 (%d)" % _total(trike))
	for i in 100:
		training.tick(1.0)
	_check(_total(trike) == 1, "parado nao rende")
	trike.start_ride()
	trike.global_position.x += 48.0
	training._reserve = 400.0
	training._zones[_layout.zones[0].id] = true
	var zone := _layout.zone_at(trike.global_position)
	if zone != null:
		training._zones[zone.id] = true
	var before := _total(trike)
	training.tick(1.0)
	_check(_total(trike) - before == 3, "montado e carregado soma com explorar: 3 (%d)" % (_total(trike) - before))
	await _clear()


func _test_brood() -> void:
	var citipati := _dino("citipati", 1)
	await physics_frame
	citipati.training.on_brood(60.0)
	_check(_total(citipati) == 5, "um ovo-minuto rende 5")
	citipati.set_owner_order(Dino.State.STAY)
	var egg := (load("res://scenes/mundo/fertile_egg.tscn") as PackedScene).instantiate() as FertileEgg
	egg.load_data({"species": "citipati", "genes": DinoGenes.roll(1).to_dict(), "owner": "Tester",
		"age": 0.0, "incubation": 0.0, "integrity": 100.0, "brooded": 0.0})
	egg.position = citipati.position + Vector3(1.0, 0.0, 0.0)
	_world.add_child(egg)
	egg.set_physics_process(false)
	await physics_frame
	citipati.brooder.tick()
	var speed := citipati.brooder.get_speed()
	var before := _total(citipati)
	egg.tick(120.0)
	_check(absi(_total(citipati) - before - floori(10.0 * speed)) <= 1,
		"chocando 2 min: 5 por ovo-minuto de incubacao (%d)" % (_total(citipati) - before))
	egg.incubation = egg.hatch_seconds - 0.5
	egg.brooded = egg.hatch_seconds - 0.5
	before = _total(citipati)
	egg.tick(1.0)
	_check(absi(_total(citipati) - before - 30) <= 1, "bonus de 30 ao chocar (%d)" % (_total(citipati) - before))
	await _clear()


func _test_watch_and_care() -> void:
	var para := _dino("parasaurolophus", 1)
	var animal := Node3D.new()
	var baby := Node3D.new()
	_world.add_child(animal)
	_world.add_child(baby)
	await physics_frame
	var training := para.training
	training.on_alert(animal)
	training.on_alert(animal)
	_check(_total(para) == 60, "aviso rende 60, o mesmo animal descansa")
	training.tick(301.0)
	training.on_alert(animal)
	_check(_total(para) == 120, "depois de 300 s rende de novo")
	training.on_care(baby)
	training.on_care(baby)
	_check(_total(para) == 130, "alimentar filhote rende 10 uma vez por minuto")
	training.tick(61.0)
	training.on_care(baby)
	_check(_total(para) == 140, "depois de 60 s rende de novo")
	await _clear()


func _test_baby() -> void:
	var zone := _layout.zones[0]
	var baby := _dino("triceratops", 30, true, Vector3(zone.center.x, 0.0, zone.center.y))
	var wild := _dino("compsognathus", 1, false)
	await physics_frame
	baby.growth_age = 0.0
	var training := baby.training
	training.on_gather({"x": 1})
	training.on_work()
	training.on_brood(600.0)
	training.on_hatch()
	training.on_alert(wild)
	training.on_care(wild)
	baby.start_ride()
	training.tick(1.0)
	_check(not training.can_reward_strike(wild) and _total(baby) == 0, "filhote nao ganha XP em nada")
	_check(training.get_save_data().is_empty(), "nem guarda historico")
	await _clear()


func _test_save() -> void:
	var dino := _dino("triceratops", 30)
	await physics_frame
	_check(dino.training.get_save_data().is_empty(), "dino sem historico nao grava nada")
	var training := dino.training
	training.award(400.0, DinoXpConfig.GATHER)
	training.tick(600.0)
	training.award(400.0, DinoXpConfig.GATHER)
	training.tick(600.0)
	training.award(400.0, DinoXpConfig.GATHER)
	training.award(0.5, DinoXpConfig.CARRY)
	training._zones[_layout.zones[1].id] = true
	training._cells[training.get_cell_key(Vector3.ZERO)] = training._clock - 100.0
	training._cells[7] = training._clock - 5000.0
	var saved: Dictionary = JSON.parse_string(JSON.stringify(dino.get_save_data()))
	var stored: Dictionary = saved["training"]
	_check(stored["cells"].size() == 2, "quadrado vencido fica fora do save")
	var other := _dino("triceratops", 5, false)
	other.load_save_data(saved)
	var loaded := other.training
	_check(is_equal_approx(loaded.get_reserve(), training.get_reserve()), "reserva volta: %.2f" % loaded.get_reserve())
	_check(is_equal_approx(loaded._quota_used[DinoXpConfig.GATHER], 1200.0)
		and is_equal_approx(loaded._quota_age, 1200.0), "cota e idade da janela voltam")
	loaded._reserve = 400.0
	_check(is_equal_approx(loaded.award(10.0, DinoXpConfig.GATHER), 2.0), "salvar e carregar nao zera a cota")
	_check(loaded._zones.has(_layout.zones[1].id) and loaded._cells.size() == 1, "zona e quadrado voltam")
	_check(loaded._clock - loaded._cells[loaded.get_cell_key(Vector3.ZERO)] == 100.0, "com a idade certa")

	loaded.load_save_data({"reserve": INF, "fraction": "x", "hour": -5, "quota": {"gather": NAN, "zzz": 9},
		"zones": ["nao_existe", 3, String(_layout.zones[0].id)], "cells": [1, "a", -4, 2, 9]})
	_check(loaded.get_reserve() == 400.0 and loaded._fraction == 0.0 and loaded._quota_used.is_empty()
		and loaded._zones.size() == 1 and loaded._cells.is_empty(), "save adulterado e saneado")
	loaded.load_save_data(null)
	_check(loaded.get_save_data().is_empty(), "save antigo: sem historico, reserva cheia")
	await _clear()
