extends SceneTree
## Voz do dodô: cada evento (passeio, dor, alerta ao fugir, morte) chega ao DinoVoicePool.
## godot --headless --fixed-fps 60 --path <worktree> -s tests/dodo_voice_test.gd
## (use APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados.)

var _checks: int = 0
var _fails: int = 0
var _root3d: Node3D
var _dino: Node3D


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
	print("ok: " if ok else "FALHA: ", what)


func _initialize() -> void:
	await process_frame
	_run.call_deferred()


## Espera (até `seconds`) o dodô estar com um som deste tipo no DinoVoicePool.
func _heard(kind: StringName, seconds: float) -> bool:
	for i in int(seconds * 60.0) + 1:
		var pool := root.find_child("DinoVoicePool", true, false)
		if pool != null:
			for index: int in pool._players.size():
				if pool._speakers[index] == _dino and pool._kinds[index] == kind:
					return true
		await process_frame
	return false


func _run() -> void:
	_root3d = Node3D.new()
	root.add_child(_root3d)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400, 1, 400)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.5, 0)
	_root3d.add_child(floor_body)
	var camera := Camera3D.new()
	_root3d.add_child(camera)
	camera.global_position = Vector3(0, 3, 6)
	camera.current = true
	# O agressor é um jogador: o dodô só foge de quem é jogador ou dino.
	var attacker: Node3D = load("res://scenes/player/player.tscn").instantiate()
	attacker.name = "1"
	attacker.set("player_name", "Tester")
	attacker.position = Vector3(4, 0.5, 0)
	_root3d.add_child(attacker)

	# Carregados em tempo de execução: os autoloads só existem depois do _initialize.
	var voices: GDScript = load("res://scripts/dino_voices.gd")
	_dino = load("res://scenes/dinos/dino.tscn").instantiate()
	_dino.set("species", load("res://data/especies/dodo.tres"))
	_dino.set("wild_level", 5)
	_dino.position = Vector3(0, 0.2, 0)
	_root3d.add_child(_dino)
	for i in 90:
		await process_frame
	# A câmera do jogador assume ao nascer; quem ouve no teste é a do teste.
	camera.current = true

	_dino.get("_voice").set("_idle_left", 0.0)
	_check(await _heard(voices.IDLE, 0.5), "passeio")
	var health: Node = _dino.get_node("Health")
	health.take_damage(5.0, attacker)
	_check(await _heard(voices.HURT, 0.2), "dor")
	_check(await _heard(voices.AGGRO, 1.5), "alerta ao fugir, depois da dor")
	for i in 90:
		await process_frame
	health.take_damage(1000.0, attacker)
	_check(await _heard(voices.DEATH, 0.5), "morte")

	print("FINAL checks=%d fails=%d" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)
