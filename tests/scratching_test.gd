extends SceneTree
## Coçada (bloco 153): toda espécie de data/especies/ com ombros se coça parada; o dodô não.
## godot --headless --fixed-fps 60 --path <worktree> -s tests/scratching_test.gd
## (use APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados.)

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


func _clip(d: Dino) -> String:
	return String(d._animation.current_animation).trim_prefix(d.species.animation_prefix)


func _run() -> void:
	_root3d = Node3D.new()
	root.add_child(_root3d)
	_solid(Vector3(0, -0.5, 0), Vector3(2000, 1, 2000))
	_player = load("res://scenes/player/player.tscn").instantiate() as Player
	_player.name = "1"
	_player.player_name = "Tester"
	_player.position = Vector3(0, 0.5, 300)
	_root3d.add_child(_player)
	await _frames(10)
	var files := Array(DirAccess.get_files_at("res://data/especies")).filter(func(f: String) -> bool: return f.ends_with(".tres"))
	_check(not files.is_empty(), "%d espécies em data/especies" % files.size())
	for file: String in files:
		await _species(file.get_basename())
	print("FINAL checks=%d fails=%d errors=%d" % [_checks, _fails, _errors.count])
	quit(1 if _fails + _errors.count > 0 else 0)


func _solid(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	_root3d.add_child(body)


func _globals(d: Dino) -> Array:
	var out := []
	var to_dino := d.global_transform.affine_inverse() * d._skeleton.global_transform
	for i in d._skeleton.get_bone_count():
		var t := d._skeleton.get_bone_global_pose(i)
		out.append(Transform3D(t.basis, to_dino * t.origin))
	return out


func _diff(a: Transform3D, b: Transform3D) -> float:
	return a.origin.distance_to(b.origin) + a.basis.x.distance_to(b.basis.x) + a.basis.y.distance_to(b.basis.y)


## Toca ate o fim e mede: maior mudanca das pernas que nao cocam, da raiz do corpo, e o quanto a
## ponta que coca se aproxima do alvo.
func _measure(d: Dino) -> void:
	var sk := d._skeleton
	var foot := d.species.scratches_with_foot
	var quad := sk.get_bone_parent(sk.find_bone("FrontFoot.R")) == 0
	var base := _globals(d)
	var at := d.global_position
	var yaw := d.rotation.y
	d._scratch._left = 0.0
	await process_frame
	await process_frame
	var id := d.species.id
	var wanted := "ScratchFoot" if foot else "ScratchRub"
	_check(d._scratch.is_active and _clip(d) == wanted, "%s: coca parado (%s)" % [id, _clip(d)])
	var legs := 0.0
	var scratching := 0.0
	var gap := 0.0
	var head_move := 0.0
	var shin_error := 0.0
	var moved := 0.0
	var before := INF
	var best := INF
	var frames := 0
	var tip := sk.find_bone("BackFoot.R" if foot else "Head_end")
	var spot_of := func() -> Vector3:
		var pose: Array[Transform3D] = []
		for i in sk.get_bone_count():
			pose.append(sk.get_bone_pose(i))
		if foot:
			return ScratchClip.get_scratch_spot(sk, pose, quad)
		var hips := sk.get_bone_global_pose(sk.find_bone("Torso")).origin
		return Vector3(-absf(sk.get_bone_global_pose(sk.find_bone("BackUpLeg.R")).origin.x), hips.y, hips.z)
	before = sk.get_bone_global_pose(tip).origin.distance_to(spot_of.call())
	var to_dino := d.global_transform.affine_inverse() * sk.global_transform
	var rest_shin: float = sk.get_bone_global_pose(sk.find_bone("BackLowLeg.R")).origin.distance_to(sk.get_bone_global_pose(sk.find_bone("BackFoot.R")).origin)
	var torso: float = (base[sk.find_bone("Head")].origin as Vector3).distance_to(base[sk.find_bone("Hips")].origin)
	while d._scratch.is_active and frames < 400:
		await process_frame
		frames += 1
		var now := _globals(d)
		for i in sk.get_bone_count():
			var n := sk.get_bone_name(i)
			if n == "Body" or n == "root" or n.contains("Leg") or n.contains("Foot"):
				var change := _diff(base[i], now[i])
				if foot and n in ["BackUpLeg.R", "BackLowLeg.R", "BackLowLeg.R_end", "BackFoot.R", "BackFoot.R_end"]:
					scratching = maxf(scratching, change)
				else:
					legs = maxf(legs, change)
		var distance := sk.get_bone_global_pose(tip).origin.distance_to(spot_of.call())
		best = minf(best, distance)
		head_move = maxf(head_move, _diff(base[sk.find_bone("Head")], now[sk.find_bone("Head")]))
		var shin: float = sk.get_bone_global_pose(sk.find_bone("BackLowLeg.R")).origin.distance_to(sk.get_bone_global_pose(sk.find_bone("BackFoot.R")).origin)
		if frames > 18:
			shin_error = maxf(shin_error, absf(shin - rest_shin) / rest_shin)
		moved = maxf(moved, at.distance_to(d.global_position) + absf(d.rotation.y - yaw))
	var seconds := frames / 60.0
	_check(seconds > 1.5 and seconds < 2.5, "%s: dura %.2f s" % [id, seconds])
	_check(legs < 0.02, "%s: pernas que nao cocam e corpo parados (%.4f)" % [id, legs])
	_check(moved < 0.01, "%s: dino nao sai do lugar (%.4f)" % [id, moved])
	_check(head_move > 0.2, "%s: cabeca se mexe (%.2f)" % [id, head_move])
	_check(best < before * (0.8 if foot else 0.65), "%s: %s chega perto do alvo (%.2f -> %.2f)" % [id, "pata" if foot else "cabeca", before, best])
	if foot:
		_check(scratching > 0.3 and shin_error < 0.12, "%s: pata coca, pe junto da canela (mexeu %.2f, erro %.3f)" % [id, scratching, shin_error])
	await _frames(30)
	_check(_clip(d) == "Idle", "%s: volta ao Idle (%s)" % [id, _clip(d)])


func _try(d: Dino, what: String, expected: bool) -> void:
	# O sorteio natural não pode cair dentro da espera: a coçada começaria sozinha e o
	# `_left = 0` abaixo a encerraria, em vez de começar.
	d._scratch.stop()
	d._scratch._left = 100.0
	await _frames(20)
	d._scratch._left = 0.0
	await process_frame
	await process_frame
	_check(d._scratch.is_active == expected, "%s %s: coca=%s (%s)" % [d.species.id, what, expected, _clip(d)])


func _force(d: Dino) -> void:
	d._scratch._left = 0.0
	await process_frame
	await process_frame


func _species(id: String) -> void:
	_player.position = Vector3(100, 0.5, 112)
	var d := _make_dino(id, Vector3(100, 0.3, 120), "Tester", Dino.State.STAY)
	await _frames(45)
	if d._skeleton.find_bone("Shoulders") < 0:
		await _check_never_scratches(d)
		return
	await _measure(d)

	# Sozinho, sem forcar: acontece dentro do intervalo.
	var seen := 0
	for i in 26 * 60:
		await process_frame
		if _clip(d).begins_with("Scratch"):
			seen += 1
	_check(seen > 60 and seen < 8 * 130, "%s: coca de vez em quando sozinho (%d quadros em 26 s)" % [id, seen])

	d._scratch.stop()
	await _try(d, "em ficar", true)
	d.begin_eating(9999.0)
	await _frames(2)
	await process_frame
	_check(not d._scratch.is_active and _clip(d) == "Idle", "%s: comer interrompe" % id)
	await _try(d, "comendo", false)
	d.stop_eating()

	d._enter(Dino.State.MOUNTED)
	d.set_ride_command(Vector3.ZERO, false)
	await _try(d, "montado parado", true)
	d.set_ride_command(Vector3.FORWARD, false)
	await _frames(20)
	await process_frame
	_check(not d._scratch.is_active and not _clip(d).begins_with("Scratch"), "%s: andar montado interrompe (%s)" % [id, _clip(d)])
	await _try(d, "montado andando", false)
	d.set_ride_command(Vector3.ZERO, false)
	await _frames(60)

	d._enter(Dino.State.STAY)
	await _try(d, "parado de novo", true)
	d._enter(Dino.State.ATTACK)
	await process_frame
	await process_frame
	_check(not d._scratch.is_active and _clip(d) == "Attack", "%s: ataque interrompe (%s)" % [id, _clip(d)])
	await _try(d, "atacando", false)
	d.free()

	var wild := _make_dino(id, Vector3(0, 0.3, 0), "")
	await _frames(30)
	_player.position = Vector3(0, 0.5, 20)
	wild.set_physics_process(false)
	wild._enter(Dino.State.IDLE)
	await _try(wild, "selvagem parado", true)
	wild._enter(Dino.State.WANDER)
	await process_frame
	await process_frame
	_check(_clip(wild) == "Walk" or wild.get_action() == "Idle", "%s passeando" % id)
	_check(not wild._scratch.is_active, "%s: passear interrompe" % id)
	wild._enter(Dino.State.IDLE)
	wild.taming.add_torpor(1.0e9)
	await _try(wild, "nocauteado", false)
	wild.health.take_damage(1e9, null)
	await _try(wild, "morto", false)
	wild.free()

	# Cliente de rede: coca sozinho, sem nada pela rede.
	_player.position = Vector3(-60, 0.5, 8)
	var c := load("res://scenes/dinos/dino.tscn").instantiate() as Dino
	c.species = load("res://data/especies/%s.tres" % id)
	c.set_multiplayer_authority(2)
	c.net_position = Vector3(-60, 0.0, 0)
	_root3d.add_child(c)
	c.health._health = c.species.max_health
	await _try(c, "cliente parado", true)
	var walk := func() -> void: c.net_position += Vector3(c.species.walk_speed / 60.0, 0, 0)
	c._action = "Walk"
	c._on_state_received()
	physics_frame.connect(walk)
	await _frames(40)
	_check(not c._scratch.is_active and _clip(c) == "Walk", "%s: cliente andando nao coca (%s)" % [id, _clip(c)])
	physics_frame.disconnect(walk)
	c.free()

	# Citipati com ovo no raio fica quieto.
	if id == "citipati":
		_player.position = Vector3(200, 0.5, 8)
		var sitter := _make_dino(id, Vector3(200, 0.3, 0), "Tester", Dino.State.STAY)
		await _frames(30)
		_check(sitter._scratch.can_scratch() == true, "citipati em ficar sem ovo coca")
		var egg := load("res://scenes/mundo/fertile_egg.tscn").instantiate() as FertileEgg
		egg.species_id = &"citipati"
		egg.position = sitter.global_position + Vector3(1.5, 0, 0)
		_root3d.add_child(egg)
		await _try(sitter, "chocando", false)
		egg.free()
		await _try(sitter, "depois que o ovo saiu", true)
		sitter.free()

	# Longe da camera (LOD): nao comeca.
	var cam := Camera3D.new()
	cam.position = Vector3(0, 5, 200)
	_root3d.add_child(cam)
	cam.make_current()
	var far := _make_dino(id, Vector3(0, 0.3, -100), "Tester", Dino.State.STAY)
	await _frames(40)
	_check(far._anim_step > 0.0, "%s longe: LOD ligado" % id)
	await _try(far, "longe da camera", false)
	far.free()
	cam.free()


## O dodô não tem os ossos que a coçada gira: nunca nasce com ela nem toca o clipe.
func _check_never_scratches(d: Dino) -> void:
	var played := 0
	for i in 26 * 60:
		await process_frame
		if _clip(d).begins_with("Scratch"):
			played += 1
	_check(d._scratch == null and played == 0, "%s: sem ombros, não coça (%d quadros)" % [d.species.id, played])
	d.free()
