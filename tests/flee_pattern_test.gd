extends SceneTree
## Fuga desordenada (bloco 238): bando de dodôs atingido se espalha, ninguém corre no sentido
## oposto exato, o rumo muda várias vezes e a fuga dura o tempo mínimo.
## godot --headless --fixed-fps 60 --path <worktree> -s tests/flee_pattern_test.gd
## (use APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados.)

const ErrorCounter = preload("res://tests/error_counter.gd")

const PACK_SIZE: int = 4
## Intervalo entre amostras do rumo, em quadros.
const SAMPLE_FRAMES: int = 6
## Folga da curva: rumo a menos disto do sentido oposto conta como "em linha reta", em graus.
const STRAIGHT_DEGREES: float = 25.0

var _checks: int = 0
var _fails: int = 0
var _errors := ErrorCounter.new()
var _world: Node3D
var _player: Player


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
	_player.position = Vector3(0, 0.5, 8)
	_world.add_child(_player)


func _pack() -> Array[Dino]:
	var herd := Herd.new()
	herd.id = 1
	var found: Array[Dino] = []
	for i in PACK_SIZE:
		var dino := load("res://scenes/dinos/dino.tscn").instantiate() as Dino
		dino.species = load("res://data/especies/dodo.tres")
		dino.wild_level = 5
		dino.position = Vector3((i - 1.5) * 2.0, 0.3, 0.0)
		_world.add_child(dino)
		dino.join_herd(herd)
		dino.get_flee_route().rng.seed = 100 + i
		found.append(dino)
	return found


func _angle_from(away: Vector3, move: Vector3) -> float:
	return rad_to_deg(Vector2(away.x, away.z).angle_to(Vector2(move.x, move.z)))


func _run() -> void:
	_setup()
	var pack := _pack()
	await _frames(30)
	var species := pack[0].species
	var threat := _player.global_position
	var starts: Array[Vector3] = []
	var last: Array[Vector3] = []
	for dino in pack:
		starts.append(dino.global_position)
		last.append(dino.global_position)
	pack[1].health.take_damage(5.0, _player)
	_check(pack.all(func(d: Dino) -> bool: return d.get_state() == Dino.State.FLEE), "o bando todo foge")

	var minimum := FleeRoute.get_min_seconds(species)
	var samples := int(minimum * 60.0) / SAMPLE_FRAMES
	var first: Array[float] = []
	var turns: Array[int] = []
	var straight: int = 0
	var moving: int = 0
	var anchor: Array[float] = []
	first.resize(PACK_SIZE)
	var history: Array[PackedFloat32Array] = []
	history.resize(PACK_SIZE)
	turns.resize(PACK_SIZE)
	anchor.resize(PACK_SIZE)
	anchor.fill(NAN)
	for sample in samples:
		await _frames(SAMPLE_FRAMES)
		for i in PACK_SIZE:
			var dino := pack[i]
			var move := dino.global_position - last[i]
			last[i] = dino.global_position
			# Rumo em relação ao sentido oposto à ameaça, medido onde o dino está.
			var away := dino.global_position - threat
			# 1,5 s: já reagiu e já virou o corpo.
			if sample == 1500 / 100:
				first[i] = _angle_from(starts[i] - threat, dino.global_position - starts[i])
			if sample < 10 or Vector2(move.x, move.z).length() < 0.05:
				continue
			moving += 1
			var angle := _angle_from(away, move)
			history[i].append(angle)
			if absf(angle) < STRAIGHT_DEGREES:
				straight += 1
			if is_nan(anchor[i]):
				anchor[i] = angle
			elif absf(angle - anchor[i]) > 15.0:
				turns[i] += 1
				anchor[i] = angle

	print("direções em 1,5 s (graus): ", first)
	print("mudanças de rumo: ", turns, "; amostras em linha reta: ", straight, " de ", moving)
	for i in PACK_SIZE:
		_check(absf(first[i]) > STRAIGHT_DEGREES, "dodô %d não sai no sentido oposto (%.0f graus)" % [i, first[i]])
		_check(turns[i] >= 4, "dodô %d muda de rumo (%d)" % [i, turns[i]])
	var different := true
	for i in PACK_SIZE:
		for j in range(i + 1, PACK_SIZE):
			# Sincronizados teriam o mesmo rumo o tempo todo: aqui a diferença média é grande.
			var total: float = 0.0
			var count := mini(history[i].size(), history[j].size())
			for k in count:
				total += absf(history[i][k] - history[j][k])
			different = different and total / maxi(count, 1) > 20.0
	_check(different, "rumos diferentes entre si ao longo da fuga")
	_check(first.max() - first.min() > 60.0, "o bando se abre (%.0f graus)" % (first.max() - first.min()))
	_check(moving > samples * 2 and straight < moving * 0.15, "quase nunca em linha reta para longe")
	_check(minimum >= 12.0, "mínimo de %.1f s" % minimum)
	_check(pack.all(func(d: Dino) -> bool: return d.get_state() == Dino.State.FLEE), "ainda foge no fim do mínimo")
	await _frames(int(minimum * (FleeRoute.DURATION_SPREAD + 1.0) * 60.0))
	_check(pack.all(func(d: Dino) -> bool: return d.get_state() != Dino.State.FLEE), "depois se acalma")

	_check(_errors.count == 0, "sem erro de script (%d)" % _errors.count)
	print("%d verificações, %d falhas" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)
