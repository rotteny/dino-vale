extends SceneTree
## Dino muito maior passa por cima do menor e, correndo, o atropela: pares por altura, só
## correndo, cooldown, sem dano entre aliados e sem travar no caminho.
## godot --headless --fixed-fps 60 --path <worktree> -s tests/dino_overrun_test.gd
## (use APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados.)

const ErrorCounter = preload("res://tests/error_counter.gd")

const START_Z: float = 14.0
const GOAL_Z: float = -14.0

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


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _setup() -> void:
	if _world != null:
		_world.queue_free()
		await _frames(2)
	_world = Node3D.new()
	root.add_child(_world)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	body.add_child(shape)
	body.position = Vector3(0, -0.5, 0)
	_world.add_child(body)


## IA desligada: o teste dirige o movimento, o resto é o código do jogo.
func _dino(species: String, at: Vector3, tamed: bool = false, growth: float = -1.0) -> Dino:
	var dino := load("res://scenes/dinos/dino.tscn").instantiate() as Dino
	dino.species = load("res://data/especies/%s.tres" % species)
	dino.wild_level = 5
	dino.position = at
	_world.add_child(dino)
	if growth >= 0.0:
		dino.growth_age = growth
		dino.call("_refresh_growth_body")
	if tamed:
		dino.taming.set("_owner_name", "Tester")
	dino.set_physics_process(false)
	return dino


## Anda em linha reta para -Z pela mesma sequência do jogo: move_and_slide e depois _pass_over.
func _walk(dino: Dino, speed: float, goal: float, max_frames: int = 900) -> bool:
	for i in max_frames:
		await physics_frame
		dino.velocity = Vector3(0.0, -1.0, -speed)
		dino.move_and_slide()
		dino.call("_pass_over", speed)
		if dino.global_position.z <= goal:
			return true
	return false


func _species_ids() -> Array[String]:
	var ids: Array[String] = []
	for file: String in DirAccess.get_files_at("res://data/especies"):
		if file.trim_suffix(".remap").ends_with(".tres") and not file.begins_with("."):
			ids.append(file.trim_suffix(".remap").trim_suffix(".tres"))
	ids.sort()
	return ids


func _list_pairs(label: String, big_growth: float, small_growth: float) -> Array[String]:
	await _setup()
	var pairs: Array[String] = []
	var bigs: Dictionary[String, Dino] = {}
	var smalls: Dictionary[String, Dino] = {}
	var x := 0.0
	for id: String in _species_ids():
		x += 20.0
		bigs[id] = _dino(id, Vector3(x, 0.1, 30), false, big_growth)
		smalls[id] = _dino(id, Vector3(x, 0.1, 60), false, small_growth)
	for big: String in bigs:
		var under: Array[String] = []
		for small: String in smalls:
			if DinoOverrun.can_pass(bigs[big], smalls[small]):
				under.append(small)
				pairs.append(big + ">" + small)
		if not under.is_empty():
			print("info: %s: %s (%.2f m) passa sobre %s" % [label, big, bigs[big].get_body_height(), ", ".join(under)])
	return pairs


func _test_pairs() -> void:
	var adults := await _list_pairs("adultos", -1.0, -1.0)
	for pair: String in ["tyrannosaurus>deinonychus", "tyrannosaurus>citipati", "brontosaurus>dodo",
			"triceratops>dodo", "deinonychus>compsognathus", "parasaurolophus>dodo"]:
		_check(pair in adults, "atravessa: %s" % pair)
	for pair: String in ["tyrannosaurus>triceratops", "tyrannosaurus>ankylosaurus", "triceratops>deinonychus",
			"ankylosaurus>dodo", "deinonychus>dodo", "compsognathus>dodo", "tyrannosaurus>tyrannosaurus"]:
		_check(not pair in adults, "não atravessa: %s" % pair)
	await _list_pairs("adulto sobre filhote", -1.0, 0.0)


func _test_path(tamed: bool, big_id: String, small_id: String, what: String) -> void:
	await _setup()
	var big := _dino(big_id, Vector3(0, 0.05, START_Z), tamed)
	var small := _dino(small_id, Vector3(0, 0.05, 0))
	await _frames(10)
	var spot := small.global_position
	var full := small.health.get_health()
	var arrived := await _walk(big, big.species.walk_speed, GOAL_Z, 1500)
	_check(arrived, "%s: andando, chegou ao destino (z = %.2f)" % [what, big.global_position.z])
	_check(spot.distance_to(small.global_position) < 0.3, "%s: o menor ficou no lugar" % what)
	_check(is_equal_approx(small.health.get_health(), full), "%s: andando não atropela" % what)
	await _walk(big, big.species.walk_speed, GOAL_Z - 4.0)
	_check(big.get_collision_exceptions().is_empty() and small.get_collision_exceptions().is_empty(),
			"%s: a colisão voltou nos dois" % what)


func _test_blocked() -> void:
	await _setup()
	var big := _dino("triceratops", Vector3(0, 0.05, START_Z))
	var other := _dino("deinonychus", Vector3(0, 0.05, 0))
	await _frames(10)
	await _walk(big, big.species.walk_speed, GOAL_Z, 600)
	_check(not big.get_overrun().is_passing(other) and big.get_collision_exceptions().is_empty(),
			"Triceratops não passa por cima do Deinonychus")


## Parado sobre a vítima, a velocidade informada é a de corrida: mede só o cooldown.
func _test_cooldown() -> void:
	await _setup()
	var big := _dino("tyrannosaurus", Vector3(0, 0.05, 0))
	var small := _dino("deinonychus", Vector3(0, 0.05, -0.5))
	await _frames(5)
	big.get_overrun().add(small)
	var expected := small.health.max_health * DinoOverrun.TRAMPLE_FRACTION
	var full := small.health.get_health()
	big.get_overrun().tick(big.species.run_speed * 0.8)
	_check(is_equal_approx(small.health.get_health(), full), "abaixo da corrida não atropela")
	for i in 150:
		await physics_frame
		big.get_overrun().tick(big.species.run_speed)
	var lost := full - small.health.get_health()
	_check(is_equal_approx(lost, expected * 3.0), "2,5 s sobre a vítima = 3 atropelamentos (%.2f de %.2f)" % [lost, expected])
	# Montado sem correr não atropela, mesmo com o passo montado perto da corrida.
	await _frames(70)
	full = small.health.get_health()
	big.set("_state", Dino.State.MOUNTED)
	big.get_overrun().tick(big.species.run_speed)
	_check(is_equal_approx(small.health.get_health(), full), "montado sem correr não atropela")
	big.set("_ride_is_running", true)
	big.get_overrun().tick(big.species.run_speed)
	_check(small.health.get_health() < full, "montado correndo atropela")


## Com a IA e o _physics_process do jogo: o Rex persegue um alvo com um menor no caminho.
func _test_chase() -> void:
	await _setup()
	var big := _dino("tyrannosaurus", Vector3(0, 0.05, 11))
	var goal := _dino("triceratops", Vector3(0, 0.05, -11))
	var small := _dino("deinonychus", Vector3(0, 0.05, 0))
	await _frames(10)
	var full := small.health.get_health()
	big.set("_target", goal)
	big.call("_enter", Dino.State.CHASE)
	big.set_physics_process(true)
	for i in 600:
		await physics_frame
		if big.global_position.z < -3.0:
			break
	big.set_physics_process(false)
	_check(big.global_position.z < -3.0, "perseguindo: passou pelo menor (z = %.2f)" % big.global_position.z)
	_check(small.health.get_health() < full, "perseguindo: atropelou (perdeu %.2f)" % (full - small.health.get_health()))


func _test_run(big_id: String, small_id: String, big_tamed: bool, small_tamed: bool, hurts: bool, what: String,
		small_growth: float = -1.0) -> void:
	await _setup()
	var big := _dino(big_id, Vector3(0, 0.05, START_Z), big_tamed)
	var small := _dino(small_id, Vector3(0, 0.05, 0), small_tamed, small_growth)
	await _frames(10)
	var full := small.health.get_health()
	var arrived := await _walk(big, big.species.run_speed, GOAL_Z)
	var lost := full - small.health.get_health()
	_check(arrived, "%s: correndo, não travou" % what)
	if hurts:
		var hits := lost / (small.health.max_health * DinoOverrun.TRAMPLE_FRACTION)
		_check(hits > 0.99 and hits < 2.01, "%s: atropelou (%.2f golpes)" % [what, hits])
	else:
		_check(is_zero_approx(lost), "%s: sem dano (perdeu %.2f)" % [what, lost])


func _player(at: Vector3, protected: bool = false) -> Player:
	var player := load("res://scenes/player/player.tscn").instantiate() as Player
	player.name = "1"
	player.player_name = "Tester"
	player.position = at
	_world.add_child(player)
	if not protected:
		player.end_spawn_protection()
	return player


func _test_player(big_id: String, tamed: bool, speed_fraction: float, hurts: bool, passes: bool, what: String,
		protected: bool = false) -> void:
	await _setup()
	var player := _player(Vector3(0, 0.05, 0), protected)
	var big := _dino(big_id, Vector3(0, 0.05, START_Z), tamed)
	await _frames(30)
	if not protected:
		player.end_spawn_protection()
	var spot := player.global_position
	var full := player.health.get_health()
	var was_passing := false
	var highest := 0.0
	var speed := big.species.run_speed * speed_fraction
	for i in 900:
		await physics_frame
		if protected:
			player.start_spawn_protection()
		big.velocity = Vector3(0.0, -1.0, -speed)
		big.move_and_slide()
		big.call("_pass_over", speed)
		was_passing = was_passing or big.get_overrun().is_passing_player(player)
		highest = maxf(highest, player.global_position.y)
		if big.global_position.z <= GOAL_Z:
			break
	var lost := full - player.health.get_health()
	var moved := Vector2(player.global_position.x - spot.x, player.global_position.z - spot.z).length()
	print("info: %s: z do dino %.1f, jogador andou %.2f m, subiu a %.2f, perdeu %.2f" % [
		what, big.global_position.z, moved, highest, lost])
	_check(was_passing == passes, "%s: passa por cima = %s" % [what, passes])
	if passes:
		_check(big.global_position.z <= GOAL_Z, "%s: o dino não travou" % what)
		_check(moved < 0.3 and highest < 0.3, "%s: o jogador não foi empurrado nem lançado" % what)
	if hurts:
		var hits := lost / (player.health.max_health * DinoOverrun.TRAMPLE_FRACTION)
		# 1 golpe por segundo enquanto o corpo está por cima: o Bronto é comprido e lento.
		var most := ceilf((big.species.body_length + 1.5) / speed)
		_check(hits > 0.99 and hits < most + 0.01, "%s: atropelou (%.2f golpes, teto %.0f)" % [what, hits, most])
	else:
		_check(is_zero_approx(lost), "%s: sem dano (perdeu %.2f)" % [what, lost])
	big.global_position.z = GOAL_Z
	big.call("_pass_over", 0.0)
	_check(big.get_collision_exceptions().is_empty() and player.get_collision_exceptions().is_empty(),
			"%s: a colisão voltou nos dois" % what)


func _test_player_species() -> void:
	await _setup()
	var chargers: Array[String] = []
	for id: String in _species_ids():
		var dino := _dino(id, Vector3(20.0 * chargers.size(), 0.1, 30))
		if DinoOverrun.is_charging(dino, dino.species.run_speed):
			chargers.append(id)
		dino.free()
	print("info: atropelam jogador: ", chargers)
	_check(chargers == ["brontosaurus", "tyrannosaurus"], "só Bronto e Rex adultos atropelam jogador")
	var young := _dino("tyrannosaurus", Vector3(0, 0.1, 0), false, 900.0)
	_check(not DinoOverrun.is_charging(young, young.species.run_speed), "Rex jovem não atropela jogador")


func _run() -> void:
	await _test_player_species()
	await _test_player("tyrannosaurus", false, 1.0, true, true, "Rex selvagem correndo")
	await _test_player("brontosaurus", false, 1.0, true, true, "Bronto selvagem correndo")
	await _test_player("tyrannosaurus", false, 0.4, false, false, "Rex selvagem andando")
	await _test_player("tyrannosaurus", true, 1.0, false, false, "Rex domado correndo")
	await _test_player("carnotaurus", false, 1.0, false, false, "Carno correndo")
	await _test_player("tyrannosaurus", false, 1.0, false, true, "Rex sobre jogador protegido", true)
	await _test_pairs()
	await _test_path(false, "tyrannosaurus", "deinonychus", "Rex e Deinonychus")
	await _test_path(true, "triceratops", "dodo", "Triceratops domado e dodô")
	await _test_path(false, "deinonychus", "compsognathus", "Deinonychus e Comp")
	await _test_blocked()
	await _test_cooldown()
	await _test_chase()
	await _test_run("tyrannosaurus", "deinonychus", false, false, true, "selvagem sobre selvagem")
	await _test_run("tyrannosaurus", "deinonychus", false, true, true, "selvagem sobre domado")
	await _test_run("triceratops", "dodo", true, false, true, "domado sobre selvagem")
	await _test_run("triceratops", "dodo", true, true, false, "domado sobre domado")
	await _test_run("tyrannosaurus", "tyrannosaurus", false, false, false, "selvagem sobre filhote da espécie", 0.0)
	_world.queue_free()
	await _frames(2)
	_check(_errors.count == 0, "nenhum erro da engine (%d)" % _errors.count)
	print("FINAL checks=%d fails=%d" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)
