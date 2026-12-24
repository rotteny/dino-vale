extends SceneTree
## Teto de nível por dino e curva de XP (bloco 209, B1 de docs/specs/genetica-e-niveis.md).
## godot --headless --fixed-fps 60 --path <worktree> -s tests/dino_level_cap_test.gd
## (use APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados.)

const ErrorCounter = preload("res://tests/error_counter.gd")

var _checks: int = 0
var _fails: int = 0
var _errors := ErrorCounter.new()
var _world: Node3D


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
	_test_cap_table()
	_test_curve()
	_test_breeding_cap()
	_test_save()
	await _test_in_game()
	_world.queue_free()
	await process_frame
	await process_frame
	print("RESULT checks=%d fails=%d errors=%d" % [_checks, _fails, _errors.count])
	quit(0 if _fails == 0 and _errors.count == 0 else 1)


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func _genes(level: int) -> DinoGenes:
	return DinoGenes.roll(level, _rng(level))


## Os oito casos da tabela da seção 3 (nível selvagem, eficiência, L0, teto) e as mutações.
func _test_cap_table() -> void:
	var table: Array = [
		[1, 1.0, 2, 39], [5, 1.0, 8, 39], [13, 1.0, 20, 40], [19, 0.0, 19, 39],
		[20, 1.0, 30, 60], [30, 0.0, 30, 60], [30, 0.6, 39, 78], [30, 1.0, 45, 90],
	]
	var species: DinoSpecies = load("res://data/especies/triceratops.tres")
	for row: Array in table:
		var wild: int = row[0]
		var initial := wild + roundi(wild * species.max_level_bonus * float(row[1]))
		var cap := TrainingRules.level_cap(initial, 0)
		_check(initial == row[2] and cap == row[3],
			"selvagem %d a %d%%: L0 %d, teto %d" % [wild, int(float(row[1]) * 100.0), initial, cap])
	_check(_genes(2).get_level_cap() == 39 and _genes(39).get_level_cap() == 78 and _genes(45).get_level_cap() == 90,
		"genes: L0 2, 39 e 45 dao tetos 39, 78 e 90")
	_check(TrainingRules.level_cap(45, 1) == 90, "uma mutacao nao passa do dobro (L0 45: 90)")
	_check(TrainingRules.level_cap(47, 1) == 93 and TrainingRules.level_cap(92, 2) == 96,
		"mutacao soma 3 ao limite: 93 e 96")
	_check(TrainingRules.level_cap(75, 20) == 150 and TrainingRules.level_cap(100, 30) == 150,
		"teto absoluto de 150")


func _test_curve() -> void:
	_check(TrainingRules.xp_for_next(0) == 80 and TrainingRules.xp_for_next(1) == 100
		and TrainingRules.xp_for_next(44) == 960, "curva 80 + 20n: 80, 100, ..., 960")
	_check(TrainingRules.xp_for_next(20) == 480, "os 20 niveis deixaram de ser limite")
	var total := 0
	for n in 45:
		total += TrainingRules.xp_for_next(n)
	_check(total == 23400, "45 para 90 pede 23 400 XP: %d" % total)


func _test_breeding_cap() -> void:
	var mother := _genes(90)
	var father := _genes(90)
	var plain_over := 0
	var mutant_highest := 0
	for i in 2000:
		var child := DinoGenes.breed(mother, father, _rng(100 + i))
		if child.mutated_attr < 0:
			plain_over += int(child.get_level() > 90)
		else:
			mutant_highest = maxi(mutant_highest, child.get_level())
	_check(plain_over == 0, "cria sem mutacao para em 90")
	_check(mutant_highest == 92, "cria mutante passa a 92 (maximo %d)" % mutant_highest)


func _test_save() -> void:
	# Domado com 45 que ganhou 25 níveis: passa dos 20 antigos e volta igual.
	var genes := _genes(45)
	genes.trained = 25
	genes.add_random_points(25, _rng(3))
	genes.xp = 100
	var loaded := DinoGenes.from_dict(JSON.parse_string(JSON.stringify(genes.to_dict())))
	_check(loaded.get_level() == 70 and loaded.trained == 25 and loaded.get_initial_level() == 45
		and loaded.xp == 100 and loaded.get_level_cap() == 90, "save mantem nivel 70, L0 45, teto 90 e XP")

	var stale: Dictionary = genes.to_dict()
	stale["trained"] = 3
	_check(DinoGenes.from_dict(stale).trained == 25, "niveis de XP saem dos status iniciais")

	# Save antigo (curva 300 + 60n, sem status iniciais): nível fica, XP cabe no próximo nível.
	var old: Dictionary = genes.to_dict()
	old.erase("base_points")
	old.erase("base_values")
	old["trained"] = 20
	old["xp"] = 1400
	var migrated := DinoGenes.from_dict(old)
	_check(migrated.get_level() == 70 and migrated.get_initial_level() == 50 and migrated.get_level_cap() == 90,
		"save antigo: nivel 70, L0 50, teto 90")
	_check(migrated.xp == TrainingRules.xp_for_next(20) - 1, "XP antigo cortado: %d" % migrated.xp)

	# Acima do teto: o nível não baixa.
	var kept := DinoGenes.from_dict(_genes(120).to_dict())
	_check(kept.get_level() == 120 and kept.is_at_level_cap(), "acima do teto: fica em 120 e nao ganha")


func _dino(at: Vector3, level: int) -> Dino:
	var dino := (load("res://scenes/dinos/dino.tscn") as PackedScene).instantiate() as Dino
	dino.species = load("res://data/especies/triceratops.tres")
	dino.wild_level = level
	dino.position = at
	_world.add_child(dino)
	return dino


func _tame(dino: Dino) -> void:
	dino.taming.adopt("Tester")
	dino.taming.tamed.emit()


## Dá `amount` de XP com a reserva cheia. Devolve o que entrou.
func _award(dino: Dino, amount: int) -> int:
	dino.training._reserve = dino.training.config.reserve_max
	return int(dino.training.award(amount))


## Dá XP até parar de entrar ou até o nível pedido. Devolve o total.
func _feed(dino: Dino, goal: int = DinoGenes.MAX_LEVEL) -> int:
	var total := 0
	for i in 5000:
		if dino.genes.get_level() >= goal:
			break
		var granted := _award(dino, 40)
		if granted == 0:
			break
		total += granted
	return total


func _test_in_game() -> void:
	# O treino só roda com o dono na partida (DinoTraining.can_train).
	var player := (load("res://scenes/player/player.tscn") as PackedScene).instantiate()
	player.name = "1"
	player.set("player_name", "Tester")
	player.set("position", Vector3(0, 0, 20))
	_world.add_child(player)
	var adult := _dino(Vector3.ZERO, 1)
	var baby := _dino(Vector3(6, 0, 0), 30)
	var hunter := _dino(Vector3(12, 0, 0), 30)
	var small := _dino(Vector3(18, 0, 0), 1)
	await physics_frame
	_tame(adult)
	_tame(baby)
	_tame(hunter)

	_check(adult.genes.get_level() == 2 and adult.genes.trained == 0, "domado nivel 2, sem nivel de XP")
	_award(adult, 40)
	_award(adult, 39)
	_check(adult.genes.get_level() == 2 and adult.genes.xp == 79, "79 XP ainda nao sobem")
	_award(adult, 1)
	_check(adult.genes.get_level() == 3 and adult.genes.xp == 0, "o primeiro nivel custa 80")
	_feed(adult)
	_check(adult.genes.get_level() == 39 and adult.genes.trained == 37 and adult.genes.xp == 0,
		"adulto ganha ate o teto: nivel %d" % adult.genes.get_level())
	_check(_award(adult, 40) == 0 and adult.training.is_complete(), "no teto nao entra XP")
	var panel: Script = load("res://scenes/ui/dino_stats_panel.gd")
	_check(panel.build_training_text(adult.genes) == String(TranslationServer.translate("UI_DINO_TRAINING_DONE")),
		"painel diz completo no teto")

	baby.growth_age = 0.0
	var born_level := baby.genes.get_level()
	_check(not baby.is_adult() and _feed(baby) == 0 and baby.genes.get_level() == born_level and baby.genes.xp == 0,
		"filhote nao ganha XP")
	baby.growth_age = Dino.ADULT_SECONDS
	_check(baby.is_adult() and baby.genes.trained == 0, "adulto comeca em n = 0")
	_feed(baby, born_level + 21)
	_check(baby.genes.get_level() == born_level + 21, "o mesmo dino, adulto, passa de 20 niveis")

	# Sem nível mínimo do alvo: nível 45 contra selvagem 1.
	_check(hunter.genes.get_level() == 45 and small.genes.get_level() == 1, "cacador 45 contra alvo 1")
	_check(hunter.training.can_reward_strike(small), "selvagem fraco conta")
	hunter.training.on_strike(small, 0.5, false)
	_check(hunter.genes.xp == 7, "metade da Vida de um nivel 1 vale 7: %d" % hunter.genes.xp)
	hunter.training.on_strike(small, 0.5, true)
	_check(hunter.genes.xp == 17, "com o abate, 17: %d" % hunter.genes.xp)

	var saved: Dictionary = JSON.parse_string(JSON.stringify(adult.get_save_data()))
	var other := _dino(Vector3(24, 0, 0), 5)
	other.load_save_data(saved)
	_check(other.genes.get_level() == 39 and other.genes.trained == 37 and other.genes.is_at_level_cap(),
		"save do dino na cena mantem nivel e teto")
