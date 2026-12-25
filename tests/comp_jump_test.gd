extends SceneTree
## Regra do autor (2026-12-24): Comps não cercam, atacam de onde estão, e saltar sobre eles
## permite escapar. Mede o pulo por cima de um Comp, a mordida no ar e o que o bando faz depois.
## godot --headless --fixed-fps 60 --path <worktree> -s tests/comp_jump_test.gd
## (use APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados.)

const ErrorCounter = preload("res://tests/error_counter.gd")

## Distância do centro do jogador ao centro de cada Comp: logo além do encontro dos corpos.
const RING: float = 0.7
const JUMP_FRAMES: int = 90
const CHASE_FRAMES: int = 360
## A proteção de quem acabou de nascer dura 5 s.
const PROTECTION_FRAMES: int = 330
## Meia largura do corredor, em torno do Comp, que conta como "por cima dele".
const OVER_DISTANCE: float = 0.35

var _checks: int = 0
var _fails: int = 0
var _errors := ErrorCounter.new()
var _world: Node3D
var _player: Node3D
var _health: Node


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
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.5, 0)
	_world.add_child(floor_body)
	_player = load("res://scenes/player/player.tscn").instantiate()
	_player.name = "1"
	_player.set("player_name", "Tester")
	_player.position = Vector3(0, 0.05, 0)
	_world.add_child(_player)
	# Sem a proteção de recém-nascido (bloco 247), que esconde o jogador dos selvagens por 5 s.
	_player.end_spawn_protection()
	_health = _player.get_node("Health")
	await _frames(30)


func _comp(at: Vector3) -> Node3D:
	var dino: Node3D = load("res://scenes/dinos/dino.tscn").instantiate()
	dino.set("species", load("res://data/especies/compsognathus.tres"))
	dino.set("wild_level", 1)
	dino.position = at
	_world.add_child(dino)
	# De frente para o jogador, no centro.
	dino.rotation.y = atan2(at.x, at.z)
	return dino


## Bando em volta do jogador; o primeiro fica na frente (-Z), no caminho da saída.
func _pack(size: int) -> Array[Node3D]:
	await _setup()
	var comps: Array[Node3D] = []
	for index: int in size:
		var angle := TAU * index / size
		comps.append(_comp(Vector3(-sin(angle) * RING, 0.02, -cos(angle) * RING)))
	return comps


func _feet() -> float:
	return _player.global_position.y


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _bite(comp: Node3D) -> float:
	var before: float = _health.call("get_health")
	comp.set("_target", _player)
	comp.call("_strike_area")
	var lost: float = before - _health.call("get_health")
	_health.call("set_health", _health.get("max_health"))
	return lost


func _jump_over(size: int) -> void:
	var comps := await _pack(size)
	for comp in comps:
		comp.set_physics_process(false)
	await _frames(5)
	var front := comps[0]
	var height: float = front.call("get_body_height")
	var apex := 0.0
	var lowest_over := INF
	var went_through := false
	Input.action_press("move_forward")
	Input.action_press("jump")
	for i in JUMP_FRAMES:
		await physics_frame
		if i == 2:
			Input.action_release("jump")
		apex = maxf(apex, _feet())
		if _flat_distance(_player.global_position, front.global_position) < OVER_DISTANCE:
			lowest_over = minf(lowest_over, _feet())
		went_through = went_through or _player.get_node("DinoSqueeze").call("is_passing", front)
	Input.action_release("move_forward")
	await _frames(20)
	var z := _player.global_position.z
	print("    pulo: ápice %.2f m, pés sobre o Comp %.2f m, corpo do Comp %.2f m, z final %.2f" % [
		apex, lowest_over, height, z])
	_check(lowest_over > height, "bando de %d: os pés passam acima do Comp" % size)
	_check(not went_through, "bando de %d: passou por cima, sem atravessar o corpo" % size)
	_check(z < -RING - 1.0, "bando de %d: saiu do bando" % size)


func _bite_in_air() -> void:
	var comps := await _pack(2)
	for comp in comps:
		comp.set_physics_process(false)
	await _frames(PROTECTION_FRAMES)
	var front := comps[0]
	var height: float = front.call("get_body_height")
	_check(_bite(front) > 0.0, "no chão, a mordida acerta")
	var air_frames := 0
	var air_hits := 0
	var highest_hit := 0.0
	Input.action_press("jump")
	for i in JUMP_FRAMES:
		await physics_frame
		if i == 2:
			Input.action_release("jump")
		if _player.is_on_floor() or _feet() <= height:
			continue
		air_frames += 1
		if _bite(front) > 0.0:
			air_hits += 1
			highest_hit = maxf(highest_hit, _feet())
	print("    no ar acima de %.2f m: %d passos, %d mordidas acertadas (a mais alta a %.2f m)" % [
		height, air_frames, air_hits, highest_hit])
	_check(air_frames > 20, "o pulo fica acima do Comp por mais de um terço de segundo")
	_check(air_hits == 0, "no ar, acima do Comp, a mordida não acerta")
	await _frames(10)
	_check(_bite(front) > 0.0, "de volta ao chão, a mordida acerta")

	# Alvo em terreno mais alto, com os pés no chão, segue ao alcance (não é pulo).
	var block := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.6, 1.0, 0.6)
	shape.shape = box
	block.add_child(shape)
	block.position = Vector3(0, 0.5, 0)
	_world.add_child(block)
	_player.position = Vector3(0, 1.02, 0)
	await _frames(20)
	_check(_player.is_on_floor() and _feet() > height and _bite(front) > 0.0,
			"de pé num degrau de 1 m, a mordida ainda acerta")


## IA ligada: o bando ataca, o jogador pula para fora e segue correndo.
func _escape_under_attack(size: int, sprints: bool) -> void:
	var comps := await _pack(size)
	for comp in comps:
		comp.set_physics_process(false)
	await _frames(PROTECTION_FRAMES)
	var chase: int = load("res://scenes/dinos/dino.gd").get_script_constant_map()["State"]["CHASE"]
	for comp in comps:
		comp.set_physics_process(true)
		comp.set("_target", _player)
		comp.call("_enter", chase)
	var start: float = _health.call("get_health")
	Input.action_press("move_forward")
	Input.action_press("jump")
	for i in CHASE_FRAMES:
		await physics_frame
		if i == 2:
			Input.action_release("jump")
			if sprints:
				Input.action_press("sprint")
		if i == JUMP_FRAMES or i == CHASE_FRAMES - 1:
			var lines: Array[String] = []
			for comp in comps:
				var offset := comp.global_position - _player.global_position
				lines.append("%.1f m a %d graus, estado %d" % [
					Vector2(offset.x, offset.z).length(),
					roundi(rad_to_deg(atan2(offset.x, -offset.z))), comp.call("get_state")])
			print("    %.1f s: z %.1f, vida %.1f de %.1f; Comps (0 grau = à frente): %s" % [
				(i + 1) / 60.0, _player.global_position.z, _health.call("get_health"), start,
				"; ".join(lines)])
	Input.action_release("move_forward")
	Input.action_release("sprint")
	var how := "correndo" if sprints else "andando"
	_check(_player.global_position.z < -10.0, "sob ataque, bando de %d, %s: o jogador saiu" % [size, how])
	var ahead := 0
	for comp in comps:
		if comp.global_position.z < _player.global_position.z:
			ahead += 1
	_check(ahead == 0, "ninguém vai à frente do jogador para fechar o caminho (%d)" % ahead)


## Curioso sem bando: chega até o anel, para e encara, sem andar de lado.
func _curious_only_stares(spot: Vector3) -> void:
	await _setup()
	var constants: Dictionary = load("res://scenes/dinos/dino.gd").get_script_constant_map()
	var curious: int = constants["State"]["CURIOUS"]
	var spots := [spot]
	var comps: Array[Node3D] = []
	for start: Vector3 in spots:
		var comp := _comp(start)
		comp.set("_home", start)
		comp.set("_target", _player)
		comp.call("_enter", curious)
		comps.append(comp)
	await _frames(360)
	var ring: float = comps[0].get("species").curious_ring
	var before: Array[Vector3] = []
	for comp in comps:
		before.append(comp.global_position)
	await _frames(600)
	for index: int in comps.size():
		var comp := comps[index]
		var to_player := _player.global_position - comp.global_position
		to_player.y = 0.0
		var drift := _flat_distance(comp.global_position, before[index])
		var facing := (-comp.global_basis.z).dot(to_player.normalized())
		var turned := rad_to_deg(Vector2(spots[index].x, spots[index].z).angle_to(
				Vector2(comp.global_position.x, comp.global_position.z)))
		print("    curioso %d: a %.2f m (anel %.1f), andou %.3f m em 10 s, desvio de ângulo %.1f, frente %.3f" % [
			index, to_player.length(), ring, drift, turned, facing])
		_check(comp.call("get_state") == curious, "curioso %d: segue curioso" % index)
		_check(to_player.length() > ring - 0.3 and to_player.length() < ring + 0.7, "curioso %d: parou no anel" % index)
		_check(drift < 0.05 and absf(turned) < 8.0, "curioso %d: não anda de lado" % index)
		_check(facing > 0.97, "curioso %d: encara o jogador" % index)


func _run() -> void:
	# Um de cada vez: dois juntos já contam como bando. O segundo começa dentro do alcance do anel.
	await _curious_only_stares(Vector3(0, 0.02, -9.0))
	await _curious_only_stares(Vector3(3.6, 0.02, 0))
	for size: int in [2, 3, 4]:
		await _jump_over(size)
	await _bite_in_air()
	print("  -- depois de saltar, correndo (7 m/s contra 5,5 do Comp)")
	await _escape_under_attack(4, true)
	print("  -- depois de saltar, andando (4 m/s)")
	await _escape_under_attack(4, false)

	_world.queue_free()
	await _frames(2)
	_check(_errors.count == 0, "nenhum erro da engine (%d)" % _errors.count)
	print("FINAL checks=%d fails=%d" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)
