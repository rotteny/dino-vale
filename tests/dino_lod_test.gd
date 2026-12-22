extends SceneTree
## godot --headless --fixed-fps 60 --path <worktree> -s <este arquivo>

class ErrorCounter extends Logger:
	var count: int = 0
	func _log_error(_f: String, _fn: String, _l: int, _c: String, rationale: String, _e: bool, _t: int, _s: Array) -> void:
		count += 1
		print("  ERRO CAPTURADO: ", rationale)

var _checks: int = 0
var _fails: int = 0
var _errors := ErrorCounter.new()
var _root3d: Node3D
var _player: Player
var _cam: Camera3D


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
		print("FALHA: ", what)
	else:
		print("ok: ", what)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _make_dino(id: String, at: Vector3, owner_name: String, order: Dino.State = Dino.State.FOLLOW) -> Dino:
	var d := load("res://scenes/dinos/dino.tscn").instantiate() as Dino
	d.species = load("res://data/especies/%s.tres" % id)
	d.wild_level = 5
	d.position = at
	_root3d.add_child(d)
	if not owner_name.is_empty():
		d.taming.adopt(owner_name)
		d.defender.refresh_membership()
		d.set_whistle_order(order)
	return d


func _initialize() -> void:
	OS.add_logger(_errors)
	await process_frame
	_run.call_deferred()


func _run() -> void:
	_root3d = Node3D.new()
	root.add_child(_root3d)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(500, 1, 500)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.5, 0)
	_root3d.add_child(floor_body)
	_player = load("res://scenes/player/player.tscn").instantiate() as Player
	_player.name = "1"
	_player.player_name = "Tester"
	_player.position = Vector3(5, 0.5, 0)
	_root3d.add_child(_player)
	await _frames(10)

	# --- Regras puras ---
	_check(DinoLod.animation_step(10.0, false) == 0.0, "perto (<=25 m) nunca reduz, nem fora do quadro")
	_check(DinoLod.animation_step(40.0, true) == 0.0, "a vista ate 60 m: quadro a quadro")
	_check(DinoLod.animation_step(90.0, true) == DinoLod.ANIM_MID_STEP, "a vista de 60 a 120 m: 20 Hz")
	_check(DinoLod.animation_step(200.0, true) == DinoLod.ANIM_FAR_STEP, "a vista a mais de 120 m: 10 Hz")
	_check(DinoLod.animation_step(40.0, false) == DinoLod.ANIM_OFFSCREEN_STEP, "fora do quadro e longe: passo lento")
	_check(DinoLod.is_far_from_players(self, Vector3(0, 0, -150), false), "150 m do jogador e longe")
	_check(not DinoLod.is_far_from_players(self, Vector3(0, 0, -50), false), "50 m do jogador nao e longe")

	# --- 3: golpe que mata de uma vez chama o defensor ---
	var defender := _make_dino("deinonychus", Vector3(0, 0.5, 0), "Tester", Dino.State.STAY)
	var victim := _make_dino("compsognathus", Vector3(3, 0.5, 0), "Tester", Dino.State.STAY)
	var foe := _make_dino("triceratops", Vector3(0, 0.5, -8), "")
	foe.set_physics_process(false)
	await _frames(5)
	var before_grid := Defender.grid_size()
	_check(before_grid >= 2, "grade guarda os domados (%d)" % before_grid)
	var signalled := [0]
	victim.health.fatal_hit.connect(func(_s: Node3D) -> void: signalled[0] += 1)
	var killed := victim.health.take_damage(1000000.0, foe)
	_check(killed and victim.health.is_dead(), "golpe matou de uma vez")
	_check(signalled[0] == 1, "fatal_hit saiu uma vez")
	_check(defender.get_state() == Dino.State.CHASE and defender._target == foe, "defensor persegue quem matou o aliado de uma vez")

	# --- 4: grade espacial ---
	var d2 := _make_dino("stegosaurus", Vector3(100, 0.5, 100), "Tester", Dino.State.STAY)
	await _frames(3)
	var cell_before: Vector2i = d2.defender._cell
	_check(Defender.grid_size() == before_grid + 1, "novo domado entra na grade")
	_check(cell_before == Vector2i(6, 6), "celula de 16 m: (100,100) -> (6,6), veio %s" % cell_before)
	d2.global_position = Vector3(-100, 0.5, 100)
	d2.defender.update_cell()
	_check(d2.defender._cell == Vector2i(-7, 6), "mudar de lugar muda de celula")
	var near_count := 0
	var center := Defender._cell_of(Vector3(0, 0, 0))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			near_count += Defender._cells.get(Vector2i(center.x + dx, center.y + dz), {}).size()
	_check(near_count == 2, "na vizinhanca do ponto (0,0) so os 2 domados de perto (%d)" % near_count)
	d2.free()
	_check(Defender.grid_size() == before_grid, "domado liberado sai da grade")
	var wildcomp := _make_dino("compsognathus", Vector3(20, 0.5, 20), "")
	_check(Defender.grid_size() == before_grid, "selvagem fora da grade")
	wildcomp.free()
	defender.free()
	victim.free()
	foe.free()

	# --- 2: IA longe pensa devagar mas as contas continuam certas ---
	var near := _make_dino("triceratops", Vector3(5, 0.5, 15), "Tester", Dino.State.STAY)
	var far := _make_dino("triceratops", Vector3(0, 0.5, -150), "Tester", Dino.State.STAY)
	await _frames(70)
	_check(not near._ai_far and far._ai_far, "perto pensa normal, longe pensa devagar")
	near.food = near.species.max_food
	far.food = far.species.max_food
	near.health.take_damage(near.health.max_health * 0.5, null)
	far.health.take_damage(far.health.max_health * 0.5, null)
	var near_hp0 := near.health.get_health()
	var far_hp0 := far.health.get_health()
	var near_t0 := near._state_time
	var far_t0 := far._state_time
	await _frames(1200)
	var lost_near := near.species.max_food - near.food
	var lost_far := far.species.max_food - far.food
	_check(lost_near > 0.0 and absf(lost_far - lost_near) <= lost_near * 0.03, "fome igual perto e longe (%.3f x %.3f)" % [lost_near, lost_far])
	var gain_near := near.health.get_health() - near_hp0
	var gain_far := far.health.get_health() - far_hp0
	_check(gain_near > 0.0 and absf(gain_far - gain_near) <= maxf(near.species.regen_per_second * near.health.max_health * 2.0, 0.01), "regeneracao igual perto e longe (%.3f x %.3f)" % [gain_near, gain_far])
	_check(absf((far._state_time - far_t0) - (near._state_time - near_t0)) < 0.6, "relogio do estado conta o tempo real (%.2f x %.2f)" % [far._state_time - far_t0, near._state_time - near_t0])
	near.free()
	far.free()

	# --- 2: seguidor longe alcanca o dono, no mesmo tempo com e sem LOD ---
	var times := {}
	for enabled in [false, true]:
		DinoLod.enabled = enabled
		var f := _make_dino("triceratops", Vector3(0, 0.5, -120), "Tester", Dino.State.FOLLOW)
		var frames := 0
		while frames < 3600:
			await physics_frame
			frames += 1
			if f.global_position.distance_to(_player.global_position) <= f.species.follow_distance + 1.5:
				break
		times[enabled] = frames
		print("  seguidor chegou em ", frames, " quadros (LOD ", enabled, ") a ", f.global_position.distance_to(_player.global_position), " m")
		f.free()
	DinoLod.enabled = true
	_check(times[true] < 3600, "seguidor longe alcanca o dono com LOD")
	_check(absf(float(times[true] - times[false])) <= maxf(60.0, times[false] * 0.15), "tempo de chegada parecido (%d x %d quadros)" % [times[true], times[false]])

	# --- 1: LOD de animacao ---
	_cam = Camera3D.new()
	_cam.position = Vector3(0, 5, 200)
	_root3d.add_child(_cam)
	_cam.make_current()
	var idle := _make_dino("compsognathus", Vector3(30, 0.5, -150), "")
	await _frames(30)
	_check(idle._anim_step > 0.0, "dino longe e a vista anima em passo reduzido (%.3f)" % idle._anim_step)
	_check(idle._animation.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL, "AnimationPlayer em modo manual")
	var p0 := idle._animation.current_animation_position
	await _frames(20)
	var p1 := idle._animation.current_animation_position
	_check(not is_equal_approx(p0, p1), "a animacao longe ainda avanca (%.3f -> %.3f)" % [p0, p1])

	var attack_frames := {}
	var corpse_frames := {}
	for enabled in [false, true]:
		DinoLod.enabled = enabled
		var d := _make_dino("deinonychus", Vector3(-30, 0.5, -150), "")
		d.set_physics_process(false)
		await _frames(40)
		d._enter(Dino.State.ATTACK)
		if enabled:
			_check(d._anim_step == 0.0, "golpe volta a animacao ao passo exato")
		var n := 0
		while d.get_state() == Dino.State.ATTACK and n < 600:
			d._process_attack(1.0 / 60.0)
			d._state_time += 1.0 / 60.0
			await physics_frame
			n += 1
		attack_frames[enabled] = n
		d.health.take_damage(1000000.0, null)
		var m := 0
		while d.collision_layer == 0 and m < 600:
			await physics_frame
			m += 1
		corpse_frames[enabled] = m
		d.free()
	DinoLod.enabled = true
	_check(attack_frames[true] < 600 and absi(attack_frames[true] - attack_frames[false]) <= 2, "ciclo do golpe igual com e sem LOD (%d x %d quadros)" % [attack_frames[true], attack_frames[false]])
	_check(corpse_frames[true] < 600 and absi(corpse_frames[true] - corpse_frames[false]) <= 2, "corpo completa igual com e sem LOD (%d x %d quadros)" % [corpse_frames[true], corpse_frames[false]])

	_check(_errors.count == 0, "nenhum erro de runtime (%d)" % _errors.count)
	print("RESULTADO: %d checks, %d falhas" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)
