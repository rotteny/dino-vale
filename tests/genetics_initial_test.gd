extends SceneTree
## Regra do autor (2026-12-24): os filhotes herdam os status iniciais do dino (fim da doma ou
## nascimento), nunca os do momento da cruza. Bloco A de docs/specs/genetica-e-niveis.md.
## godot --headless --fixed-fps 60 --path <worktree> -s tests/genetics_initial_test.gd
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
	_test_wild_and_child()
	_test_training_not_inherited()
	_test_save_and_migration()
	await _test_taming_and_breeding()
	_world.queue_free()
	await process_frame
	await process_frame
	print("RESULT checks=%d fails=%d errors=%d" % [_checks, _fails, _errors.count])
	quit(0 if _fails == 0 and _errors.count == 0 else 1)


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func _same_base(a: DinoGenes, b: DinoGenes) -> bool:
	return a.get_base_points() == b.get_base_points() and a.get_base_values() == b.get_base_values()


func _is_frozen(genes: DinoGenes) -> bool:
	return genes.has_base() and genes.base_points == genes.points and genes.base_values == genes.values


func _copy(genes: DinoGenes) -> DinoGenes:
	return DinoGenes.from_dict(genes.to_dict())


func _test_wild_and_child() -> void:
	var mother := DinoGenes.roll(20, _rng(1))
	var father := DinoGenes.roll(25, _rng(2))
	_check(_is_frozen(mother) and _is_frozen(father), "selvagem sorteado: status iniciais iguais aos atuais")
	var egg := NestRules.roll_egg_genes(15, _rng(3))
	_check(_is_frozen(egg), "ovo de ninho: status iniciais proprios")
	var frozen := 0
	var mutants := 0
	for i in 500:
		var child := DinoGenes.breed(mother, father, _rng(100 + i))
		frozen += int(_is_frozen(child))
		mutants += int(child.mutated_attr >= 0)
	_check(frozen == 500 and mutants > 0, "filhote nasce com os seus (mutacao incluida): %d/500, %d mutantes" % [frozen, mutants])


func _test_training_not_inherited() -> void:
	var mother := DinoGenes.roll(20, _rng(4))
	var father := DinoGenes.roll(25, _rng(5))
	var trained_mother := _copy(mother)
	var trained_father := _copy(father)
	trained_mother.add_random_points(20, _rng(6))
	trained_father.add_random_points(20, _rng(7))
	_check(trained_father.get_level() == father.get_level() + 20 and _same_base(trained_father, father),
		"treino sobe os atuais e nao mexe nos iniciais")
	var equal := 0
	for i in 200:
		var plain := DinoGenes.breed(mother, father, _rng(1000 + i))
		var after := DinoGenes.breed(trained_mother, trained_father, _rng(1000 + i))
		equal += int(plain.to_dict() == after.to_dict())
	_check(equal == 200, "pais treinados e nao treinados, mesma semente, mesmo filhote: %d/200" % equal)


func _test_save_and_migration() -> void:
	var genes := DinoGenes.roll(20, _rng(8))
	genes.trained = 6
	genes.add_random_points(6, _rng(9))
	var text := JSON.stringify(genes.to_dict())
	var loaded := DinoGenes.from_dict(JSON.parse_string(text))
	_check(_same_base(loaded, genes) and loaded.points == genes.points, "save JSON mantem iniciais e atuais")

	var old: Dictionary = genes.to_dict()
	old.erase("base_points")
	old.erase("base_values")
	var migrated := DinoGenes.from_dict(old)
	_check(migrated.get_level() == genes.get_level(), "migracao nao baixa o nivel")
	_check(migrated.has_base() and _level_of(migrated.base_points) == genes.get_level() - 6,
		"migracao: nivel inicial = atual menos o treino")
	var bounded := true
	for i in 5:
		bounded = bounded and migrated.base_points[i] <= migrated.points[i] \
			and migrated.base_values[i] <= migrated.values[i] \
			and migrated.base_values[i] >= DinoGenes.MIN_GAIN * migrated.base_points[i] \
			and migrated.base_values[i] <= DinoGenes.FULL_GAIN * migrated.base_points[i]
	_check(bounded, "migracao: valores iniciais dentro da faixa")
	old["trained"] = 0
	_check(_is_frozen(DinoGenes.from_dict(old)), "migracao sem treino (selvagem, ovo): iniciais = atuais")

	var known := {"points": [8, 2, 0, 0, 0], "values": [800, 200, 0, 0, 0], "trained": 3}
	var estimate := DinoGenes.from_dict(known)
	_check(Array(estimate.base_points) == [5, 2, 0, 0, 0] and Array(estimate.base_values) == [500, 200, 0, 0, 0],
		"migracao tira o treino do maior atributo")

	var dirty: Dictionary = genes.to_dict()
	dirty["base_points"] = [999, -5, "x", NAN, 3]
	dirty["base_values"] = [999999, -1, null, 4, 5]
	var clean := DinoGenes.from_dict(dirty)
	var safe := clean.has_base()
	for i in 5:
		safe = safe and clean.base_points[i] >= 0 and clean.base_points[i] <= clean.points[i] \
			and clean.base_values[i] >= 0 and clean.base_values[i] <= clean.values[i]
	_check(safe, "dado invalido: iniciais limitados entre 0 e os atuais")

	var hidden := HostSecrets.strip({"genes": genes.to_dict()})
	var sent: Dictionary = hidden["genes"]
	_check(not sent.has("base_points") and not sent.has("base_values"), "iniciais nao vao pela rede")


func _level_of(points: PackedInt32Array) -> int:
	var level := 1
	for amount in points:
		level += amount
	return level


func _dino(at: Vector3, level: int, sex: DinoGenes.Sex) -> Dino:
	var dino := (load("res://scenes/dinos/dino.tscn") as PackedScene).instantiate() as Dino
	dino.species = load("res://data/especies/triceratops.tres")
	dino.wild_level = level
	dino.position = at
	_world.add_child(dino)
	dino.genes.sex = sex
	return dino


func _tame(dino: Dino) -> void:
	dino.taming.adopt("Tester")
	dino.taming.tamed.emit()


func _train(dino: Dino, levels: int) -> void:
	var goal := dino.genes.trained + levels
	for i in 2000:
		if dino.genes.trained >= goal:
			return
		dino.training._reserve = dino.training.config.reserve_max
		dino.training.award(40)


func _test_taming_and_breeding() -> void:
	# O treino só roda com o dono na partida (DinoTraining.can_train).
	var player := (load("res://scenes/player/player.tscn") as PackedScene).instantiate()
	player.name = "1"
	player.set("player_name", "Tester")
	player.set("position", Vector3(0, 0, 20))
	_world.add_child(player)
	var mother := _dino(Vector3.ZERO, 30, DinoGenes.Sex.FEMALE)
	var father := _dino(Vector3(3, 0, 0), 20, DinoGenes.Sex.MALE)
	await physics_frame
	_check(mother.genes.get_level() == 30 and _is_frozen(mother.genes), "selvagem na cena: iniciais prontos")

	_tame(mother)
	_tame(father)
	_check(mother.genes.get_level() == 45 and _is_frozen(mother.genes),
		"doma herda: iniciais no nivel %d (selvagem 30)" % _level_of(mother.genes.get_base_points()))
	_check(father.genes.get_level() == 30 and _is_frozen(father.genes), "doma do pai: 20 vira 30 nos iniciais")

	var mother_initial := _copy(mother.genes)
	var father_initial := _copy(father.genes)
	_train(mother, 10)
	_train(father, 10)
	_check(mother.genes.get_level() == 55 and father.genes.get_level() == 40, "treino real subiu 10 niveis")
	_check(_same_base(mother.genes, mother_initial) and _same_base(father.genes, father_initial),
		"treino real nao mexe nos iniciais")

	# Save do dino inteiro, pelo JSON, e um save antigo do mesmo dino.
	var saved: Dictionary = JSON.parse_string(JSON.stringify(mother.get_save_data()))
	var other := _dino(Vector3(9, 0, 0), 5, DinoGenes.Sex.FEMALE)
	other.load_save_data(saved)
	_check(_same_base(other.genes, mother_initial) and other.genes.points == mother.genes.points,
		"save do dino mantem os iniciais")
	saved.erase("base_points")
	saved.erase("base_values")
	other.load_save_data(saved)
	_check(other.genes.get_level() == 55 and _level_of(other.genes.base_points) == 45,
		"save antigo do dino: nivel 55, iniciais 45")

	# Acasalamento, gravidez salva e carregada, e o ovo.
	mother.breeding._partner = father
	mother.breeding._finish_mating()
	var pregnancy: Dictionary = JSON.parse_string(JSON.stringify(mother.breeding.get_save_data()))
	mother.breeding.load_save_data(pregnancy)
	var eggs: Array[Dictionary] = []
	mother.breeding.egg_laid.connect(func(egg: Dictionary) -> void: eggs.append(egg))
	mother.breeding.rng.seed = 77
	mother.breeding._lay_egg()
	var expected := DinoGenes.breed(mother_initial, father_initial, _rng(77))
	var child := DinoGenes.from_dict(eggs[0]["genes"])
	_check(child.points == expected.points and child.values == expected.values and _is_frozen(child),
		"ovo de pais treinados sai dos iniciais (nivel %d)" % child.get_level())

	# O filhote tem os seus, e o treino dele nao passa adiante.
	var newborn := (load("res://scenes/dinos/dino.tscn") as PackedScene).instantiate() as Dino
	newborn.species = mother.species
	newborn.birth_data = {"genes": eggs[0]["genes"], "owner": "Tester"}
	newborn.position = Vector3(15, 0, 0)
	_world.add_child(newborn)
	newborn.growth_age = Dino.ADULT_SECONDS
	_train(newborn, 5)
	_check(newborn.genes.get_level() == child.get_level() + 5 and _same_base(newborn.genes, child),
		"filhote treinado mantem os status de nascimento")
