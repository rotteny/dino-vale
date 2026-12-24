extends SceneTree
## Dinos pequenos não prendem o jogador: cercado, andando ele passa e os empurra; parado, o corpo
## segue sólido; dino grande continua barrando. Filhote conta pelo tamanho que tem.
## godot --headless --fixed-fps 60 --path <worktree> -s tests/dino_squeeze_test.gd
## (use APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados.)

const ErrorCounter = preload("res://tests/error_counter.gd")

## Meio vão do cercado de três paredes; a saída (-Z) fica cheia de dinos.
const PEN_HALF: float = 0.75
const WALK_FRAMES: int = 240
const ESCAPED_Z: float = -4.0

var _checks: int = 0
var _fails: int = 0
var _errors := ErrorCounter.new()
var _world: Node3D
var _player: Node3D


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


func _wall(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	_world.add_child(body)


## IA desligada: o que se mede é a colisão, não o comportamento.
func _dino(species: String, at: Vector3, growth: float = -1.0) -> Node3D:
	var dino: Node3D = load("res://scenes/dinos/dino.tscn").instantiate()
	dino.set("species", load("res://data/especies/%s.tres" % species))
	dino.set("wild_level", 5)
	dino.position = at
	_world.add_child(dino)
	if growth >= 0.0:
		dino.set("growth_age", growth)
		dino.call("_refresh_growth_body")
	dino.set_physics_process(false)
	return dino


func _setup() -> void:
	if _world != null:
		_world.queue_free()
		await _frames(2)
	_world = Node3D.new()
	root.add_child(_world)
	_wall(Vector3(0, -0.5, 0), Vector3(200, 1, 200))
	_player = load("res://scenes/player/player.tscn").instantiate()
	_player.name = "1"
	_player.set("player_name", "Tester")
	_player.position = Vector3(0, 0.05, 0)
	_world.add_child(_player)
	await _frames(30)


## Cercado em U aberto para -Z (a frente), com os dinos tapando a saída e encostados no jogador.
func _pen(species: String, spots: Array, growth: float = -1.0) -> Array[Node3D]:
	await _setup()
	_wall(Vector3(-PEN_HALF - 0.25, 1.5, 0), Vector3(0.5, 3, 3))
	_wall(Vector3(PEN_HALF + 0.25, 1.5, 0), Vector3(0.5, 3, 3))
	_wall(Vector3(0, 1.5, 1.0), Vector3(2.5, 3, 0.5))
	var dinos: Array[Node3D] = []
	for spot: Vector3 in spots:
		dinos.append(_dino(species, spot, growth))
	await _frames(10)
	return dinos


func _walk_forward() -> float:
	Input.action_press("move_forward")
	await _frames(WALK_FRAMES)
	Input.action_release("move_forward")
	await _frames(30)
	return _player.global_position.z


func _escapes(species: String, spots: Array, what: String, growth: float = -1.0) -> void:
	var dinos := await _pen(species, spots, growth)
	var starts: Array[Vector3] = []
	for dino in dinos:
		starts.append(dino.global_position)
	var z := await _walk_forward()
	_check(z < ESCAPED_Z, "%s: saiu do cercado (z = %.2f)" % [what, z])
	var moved := 0
	for index in dinos.size():
		if starts[index].distance_to(dinos[index].global_position) > 0.1:
			moved += 1
		_check(dinos[index].global_position.y > -0.1, "%s: dino %d não afundou" % [what, index])
	_check(moved > 0, "%s: empurrou %d dino(s)" % [what, moved])
	_check(_player.get_collision_exceptions().is_empty(), "%s: a colisão voltou depois" % what)


func _run() -> void:
	# Ninguém passa a ser pequeno ou grande sem querer.
	await _setup()
	for file: String in DirAccess.get_files_at("res://data/especies"):
		if not file.trim_suffix(".remap").ends_with(".tres") or file.begins_with("."):
			continue
		var id := file.trim_suffix(".remap").trim_suffix(".tres")
		var dino := _dino(id, Vector3(30, 0.1, 30))
		var small: bool = id in ["compsognathus", "dodo"]
		_check(dino.call("is_pushable") == small, "%s adulto cede passagem = %s" % [id, small])
		dino.free()

	await _escapes("compsognathus", [
		Vector3(-0.45, 0.05, -0.55), Vector3(0.0, 0.05, -0.55), Vector3(0.45, 0.05, -0.55),
		Vector3(0.0, 0.05, -0.95), Vector3(-0.45, 0.05, 0.3), Vector3(0.45, 0.05, 0.3),
	], "bando de Comps")
	await _escapes("dodo", [
		Vector3(-0.4, 0.05, -0.75), Vector3(0.4, 0.05, -0.75), Vector3(0.0, 0.05, -1.55),
	], "dodôs")
	await _escapes("triceratops", [Vector3(0.0, 0.05, -1.3)], "filhote de Triceratops", 0.0)

	# Parado, o dodô segue sólido: ninguém o empurra nem desliga a colisão.
	var idle := await _pen("dodo", [Vector3(0.0, 0.05, -1.0)])
	var before := idle[0].global_position
	await _frames(60)
	_check(before.distance_to(idle[0].global_position) < 0.01, "parado: o dodô não se mexe")
	_check(_player.get_collision_exceptions().is_empty(), "parado: corpo sólido")

	# Grande continua barrando.
	var big := await _pen("deinonychus", [Vector3(0.0, 0.05, -1.6)])
	var spot := big[0].global_position
	var z := await _walk_forward()
	_check(z > spot.z, "Deinonychus adulto barra o caminho (z = %.2f)" % z)
	_check(spot.distance_to(big[0].global_position) < 0.05, "Deinonychus não é empurrado")

	_world.queue_free()
	await _frames(2)
	_check(_errors.count == 0, "nenhum erro da engine (%d)" % _errors.count)
	print("FINAL checks=%d fails=%d" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)
