extends SceneTree
## Espaço pessoal no grupo (bloco 226): bando parado e andando fica solto e junto, seguidores
## não se empilham, o combate não é atrapalhado e o custo com 200 dinos cabe no quadro.
## godot --headless --fixed-fps 60 --path <worktree> -s tests/herd_spacing_test.gd
## (use APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados.)

const ErrorCounter = preload("res://tests/error_counter.gd")

## Teto do custo de refazer a conta de 200 dinos espalhados, em ms (ela se divide em ~15 quadros).
const PASS_LIMIT_MS: float = 40.0

var _checks: int = 0
var _fails: int = 0
var _errors := ErrorCounter.new()
var _world: Node3D
var _player: Player
var _next_herd: int = 1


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


func _setup(player_at: Vector3) -> void:
	if _world != null:
		_world.queue_free()
		await _frames(3)
	_world = Node3D.new()
	root.add_child(_world)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(600, 1, 600)
	shape.shape = box
	body.add_child(shape)
	body.position = Vector3(0, -0.5, 0)
	_world.add_child(body)
	_player = load("res://scenes/player/player.tscn").instantiate() as Player
	_player.name = "1"
	_player.player_name = "Tester"
	_player.position = player_at
	_world.add_child(_player)
	# Sem a proteção de recém-nascido (bloco 247), que esconde o jogador dos selvagens por 5 s.
	_player.end_spawn_protection()


func _dino(id: String, at: Vector3, owner_name: String = "") -> Dino:
	var dino := load("res://scenes/dinos/dino.tscn").instantiate() as Dino
	dino.species = load("res://data/especies/%s.tres" % id)
	dino.wild_level = 5
	dino.position = at
	_world.add_child(dino)
	if not owner_name.is_empty():
		dino.taming.adopt(owner_name)
		dino.defender.refresh_membership()
		dino.set_whistle_order(Dino.State.FOLLOW)
	return dino


func _pack(id: String, count: int, center: Vector3) -> Array[Dino]:
	var herd := Herd.new()
	herd.id = _next_herd
	_next_herd += 1
	var found: Array[Dino] = []
	for i in count:
		# Nascem quase no mesmo ponto: o pior caso.
		var dino := _dino(id, center + Vector3(i * 0.4, 0.3, i * 0.2))
		dino.join_herd(herd)
		found.append(dino)
	return found


func _flat_gap(a: Node3D, b: Node3D) -> float:
	return Vector2(a.global_position.x - b.global_position.x, a.global_position.z - b.global_position.z).length()


func _nearest(dino: Dino, others: Array[Dino]) -> float:
	var best := INF
	for other in others:
		if other != dino:
			best = minf(best, _flat_gap(dino, other))
	return best


func _percentile(values: Array[float], fraction: float) -> float:
	values.sort()
	return values[int(fraction * (values.size() - 1))]


## Amostra um bando solto por `seconds` segundos: vizinho mais próximo e distância ao líder.
func _sample_pack(id: String, count: int, seconds: int) -> void:
	await _setup(Vector3(250, 0.5, 250))
	var pack := _pack(id, count, Vector3.ZERO)
	var species := pack[0].species
	await _frames(20 * 60)
	var idle: Array[float] = []
	var moving: Array[float] = []
	var spread: Array[float] = []
	for second in seconds:
		await _frames(60)
		var leader := pack[0].herd.get_leader()
		for dino in pack:
			var gap := _nearest(dino, pack)
			if dino.get_state() == Dino.State.WANDER:
				moving.append(gap)
			else:
				idle.append(gap)
			if dino != leader:
				spread.append(_flat_gap(dino, leader))
	var spacing := species.herd_spacing
	print("  %s: parado mediana %.1f, p5 %.1f (%d); andando mediana %.1f, p5 %.1f (%d); ao líder p95 %.1f, máx %.1f" % [
			id, _percentile(idle, 0.5), _percentile(idle, 0.05), idle.size(),
			_percentile(moving, 0.5), _percentile(moving, 0.05), moving.size(),
			_percentile(spread, 0.95), _percentile(spread, 1.0)])
	_check(idle.size() > 20 and moving.size() > 20, "%s: passou tempo parado e andando" % id)
	for sample: Array in [["parado", idle], ["andando", moving]]:
		var values: Array[float] = sample[1]
		var median := _percentile(values, 0.5)
		_check(median >= spacing * 0.8 and median <= spacing * 1.6,
				"%s %s: vizinho típico perto de %.1f m (%.1f)" % [id, sample[0], spacing, median])
		_check(_percentile(values, 0.05) >= spacing * 0.45, "%s %s: quase nunca colados" % [id, sample[0]])
	_check(_percentile(spread, 0.95) <= species.herd_radius * 1.2, "%s: bando dentro do raio do grupo" % id)


func _followers(id: String, count: int) -> void:
	await _setup(Vector3(0, 0.5, 0))
	await _frames(10)
	var pack: Array[Dino] = []
	for i in count:
		pack.append(_dino(id, Vector3(-30 + (i % 4) * 0.5, 0.3, (i / 4) * 0.5), "Tester"))
	var species := pack[0].species
	await _frames(40 * 60)
	var gaps: Array[float] = []
	var far := 0.0
	var before: Array[Vector3] = []
	for dino in pack:
		gaps.append(_nearest(dino, pack))
		far = maxf(far, _flat_gap(dino, _player))
		before.append(dino.global_position)
	await _frames(5 * 60)
	var moved := 0.0
	for i in pack.size():
		moved = maxf(moved, pack[i].global_position.distance_to(before[i]))
	var spacing := species.herd_spacing
	var median := _percentile(gaps, 0.5)
	var limit := species.follow_distance + spacing * sqrt(float(count)) * 1.2
	print("  %d %s seguindo: vizinho mediana %.1f, mín %.1f; mais longe do dono %.1f; andou %.2f" % [
			count, id, median, _percentile(gaps, 0.0), far, moved])
	_check(median >= spacing * 0.7 and median <= spacing * 1.6, "%d %s: espaçados (%.1f m)" % [count, id, median])
	_check(_percentile(gaps, 0.0) >= spacing * 0.45, "%d %s: ninguém empilhado" % [count, id])
	_check(far <= limit, "%d %s: juntos do dono (%.1f <= %.1f)" % [count, id, far, limit])
	_check(moved < 1.0, "%d %s: assentam, sem ficar indo e voltando (%.2f)" % [count, id, moved])
	# O dono se afasta: a fila inteira vai atrás.
	_player.global_position = Vector3(60, 0.5, 0)
	await _frames(40 * 60)
	far = 0.0
	for dino in pack:
		far = maxf(far, _flat_gap(dino, _player))
	_check(far <= limit, "%d %s: todos acompanham o dono (%.1f <= %.1f)" % [count, id, far, limit])


func _curious() -> void:
	await _setup(Vector3(0, 0.5, 0))
	await _frames(10)
	var species: DinoSpecies = load("res://data/especies/compsognathus.tres")
	# Um só: com dois por perto o bando já ataca (pack_attack_size).
	var comps := _pack("compsognathus", 1, Vector3(9, 0, 0))
	await _frames(15 * 60)
	for comp in comps:
		var gap := _flat_gap(comp, _player)
		_check(absf(gap - species.curious_ring) <= 1.0, "Comp curioso encara no anel (%.1f m)" % gap)


func _combat() -> void:
	await _setup(Vector3(0, 0.5, 0))
	await _frames(10)
	var pack := _pack("deinonychus", 3, Vector3(8, 0, 0))
	var full := _player.health.get_health()
	for dino in pack:
		dino._react_to(_player, false)
	var closest: Array[float] = [INF, INF, INF]
	for i in 6 * 60:
		await physics_frame
		for n in pack.size():
			closest[n] = minf(closest[n], _flat_gap(pack[n], _player))
	var reached := closest.filter(func(gap: float) -> bool: return gap < 3.0).size()
	_check(reached == 3 and _player.health.get_health() < full,
			"em combate o bando chega junto e acerta (%d de 3 chegaram)" % reached)


func _cost() -> void:
	await _setup(Vector3(0, 0.5, 0))
	await _frames(10)
	var pack: Array[Dino] = []
	for i in 200:
		pack.append(_dino("deinonychus", Vector3(-40 + (i % 20) * 4.0, 0.3, -20 + (i / 20) * 4.0), "Tester"))
	await _frames(30)
	var start := Time.get_ticks_usec()
	for dino in pack:
		dino.get_spacing().update()
	var spread_ms := (Time.get_ticks_usec() - start) / 1000.0
	print("  200 dinos: %.1f ms por volta completa (%.2f ms por quadro)" % [spread_ms, spread_ms / 15.0])
	_check(spread_ms < PASS_LIMIT_MS, "custo com 200 dinos (%.1f ms < %.0f)" % [spread_ms, PASS_LIMIT_MS])


func _run() -> void:
	seed(226)
	await _sample_pack("deinonychus", 3, 180)
	await _sample_pack("triceratops", 3, 180)
	await _sample_pack("compsognathus", 4, 120)
	await _followers("deinonychus", 12)
	await _followers("triceratops", 5)
	await _followers("deinonychus", 40)
	await _curious()
	await _combat()
	await _cost()
	_check(_errors.count == 0, "sem erros no log (%d)" % _errors.count)
	print("%d conferências, %d falhas" % [_checks, _fails])
	_world.queue_free()
	await _frames(3)
	OS.remove_logger(_errors)
	quit(1 if _fails > 0 else 0)
