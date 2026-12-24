extends SceneTree
## Flechas (bloco 227): a mira vai no dino e o disparo segue o caminho de verdade (BowShooter).
## A flecha de sono para no corpo, dá metade do dano da comum e aplica torpor. A 10, 25 e 40 m,
## em 1ª e 3ª pessoa e montado, com o alvo parado, andando e dormindo.
## godot --headless --fixed-fps 60 --path <worktree> -s tests/arrow_test.gd
## (use APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados.)

const ErrorCounter = preload("res://tests/error_counter.gd")

const BASE := Vector3(30.0, 0.0, 30.0)
const DISTANCES: Array[float] = [10.0, 25.0, 40.0]
const MOVE_SPEED: float = 4.0
## A regeneração corre enquanto a flecha voa.
const DAMAGE_TOLERANCE: float = 0.6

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
	_run()


func _run() -> void:
	await _open_world()
	_give(&"bow", 1)
	_give(&"arrow_sleep", 110)
	_give(&"arrow", 50)
	_player.hotbar.equipped_id = &"bow"
	await _frames(5)
	await _body_center_cases()
	await _silhouette_cases()
	await _knocked_out_case()
	await _point_blank_case()
	await _mounted_cases()
	root.get_node("Network").leave()
	await _frames(5)
	print("RESULT checks=%d fails=%d errors=%d" % [_checks, _fails, _errors.count])
	quit(1 if _fails > 0 or _errors.count > 0 else 0)


## A mira no meio do corpo, a comum e a de sono lado a lado.
func _body_center_cases() -> void:
	for first_person: bool in [true, false]:
		var camera := "1ª pessoa" if first_person else "3ª pessoa"
		for species: StringName in [&"deinonychus", &"triceratops", &"parasaurolophus"]:
			for distance: float in DISTANCES:
				for moving: bool in [false, true]:
					var what := "%s, %s a %.0f m %s" % [camera, species, distance, "andando" if moving else "parado"]
					var plain := await _shoot(&"arrow", species, distance, first_person, moving)
					var sleep := await _shoot(&"arrow_sleep", species, distance, first_person, moving)
					_check_pair(what, plain, sleep)


func _check_pair(what: String, plain: Dictionary, sleep: Dictionary) -> void:
	_check(plain.damage > 0.0 and plain.stopped, "%s, comum: dano %.1f, parou no corpo %s" % [what, plain.damage, plain.stopped])
	_check(sleep.stopped and sleep.torpor > 0.0 and absf(sleep.damage - plain.damage * 0.5) <= DAMAGE_TOLERANCE,
			"%s, sono: dano %.1f, torpor %.1f%%, parou no corpo %s" % [what, sleep.damage, sleep.torpor, sleep.stopped])


## A mira em cima do que se vê do bicho (cabeça, quadril), perto o bastante para a queda não
## pesar: a flecha não pode atravessar o desenho.
func _silhouette_cases() -> void:
	for species: StringName in [&"compsognathus", &"dodo", &"citipati", &"deinonychus",
			&"parasaurolophus", &"carnotaurus", &"stegosaurus", &"triceratops", &"ankylosaurus",
			&"doedicurus", &"therizinosaurus", &"brontosaurus", &"tyrannosaurus"]:
		for bone: String in ["Head", "Hips"]:
			var got := await _shoot(&"arrow_sleep", species, 10.0, true, false, bone)
			_check(got.torpor > 0.0 and got.stopped, "%s a 10 m, mira no osso %s: torpor %.1f%%" % [species, bone, got.torpor])


## Mais uma flecha no dino que já dorme: a cabeça e o quadril, deitados.
func _knocked_out_case() -> void:
	for species: StringName in [&"deinonychus", &"parasaurolophus", &"triceratops", &"tyrannosaurus"]:
		for bone: String in ["Head", "Hips"]:
			var got := await _shoot(&"arrow_sleep", species, 10.0, true, false, bone, true)
			_check(got.torpor > 0.0 and got.damage > 0.0 and got.stopped,
					"%s dormindo, osso %s: dano %.1f, torpor %.1f%%" % [species, bone, got.damage, got.torpor])


## Encostado no bicho: a flecha não nasce do outro lado.
func _point_blank_case() -> void:
	for species: StringName in [&"deinonychus", &"triceratops"]:
		var reach := Catalog.get_species(species).body_radius + 0.45
		var got := await _shoot(&"arrow_sleep", species, reach, true, false)
		_check(got.torpor > 0.0 and got.stopped, "%s encostado (%.1f m): torpor %.1f%%" % [species, reach, got.torpor])


func _mounted_cases() -> void:
	var mount := await _spawn(&"deinonychus", BASE)
	mount.taming.adopt(_player.player_name)
	mount.saddle_level = 1
	await _frames(3)
	_player.rider.mount(mount)
	await _frames(20)
	_check(_player.rider.is_mounted(), "montou")
	for first_person: bool in [true, false]:
		for distance: float in DISTANCES:
			var what := "montado, %s a %.0f m" % ["1ª pessoa" if first_person else "3ª pessoa", distance]
			var plain := await _shoot(&"arrow", &"triceratops", distance, first_person, false)
			var sleep := await _shoot(&"arrow_sleep", &"triceratops", distance, first_person, false)
			_check_pair(what, plain, sleep)
	_player.rider.dismount()
	await _frames(10)
	mount.free()


## Põe um dino de lado à frente, aponta (no meio do corpo, ou no osso pedido) e dispara.
## Devolve o dano, o torpor (em % do máximo) e se a flecha parou no corpo.
func _shoot(ammo: StringName, species: StringName, distance: float, first_person: bool,
		moving: bool, bone: String = "", knocked_out: bool = false) -> Dictionary:
	if not _player.rider.is_mounted():
		_player.place_at(BASE + Vector3.UP * 0.1)
	_player.set_aiming(first_person)
	await _frames(20)
	var origin := _player.global_position
	var dino := await _spawn(species, Vector3(origin.x, 0.0, origin.z - distance))
	# De lado para o atirador, como num bicho pastando.
	dino.rotation.y = PI * 0.5
	if knocked_out:
		dino.set_physics_process(true)
		dino.receive_torpor(100000.0, _player)
		await _frames(180)
		dino.set_physics_process(false)
	var velocity := Vector3(MOVE_SPEED, 0.0, 0.0) if moving else Vector3.ZERO
	var size := dino.get_growth_scale()
	var target := func() -> Vector3:
		var point := dino.global_position + Vector3.UP * dino.species.body_height * size * 0.5
		if bone != "":
			var skeleton := dino.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
			point = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin
		# Quem atira num bicho andando aponta à frente dele.
		return point + velocity * (distance / 30.0)
	for i in 4:
		_aim(target.call())
		await _frames(2)
	_player.hotbar.select_ammo(Catalog.get_item(ammo))
	_player.stamina.set_fraction(1.0)
	_player.bow_shooter._cooldown_left = 0.0
	_player.bow_shooter._server_cooldown_left = 0.0
	if knocked_out:
		# Espaço para o torpor subir: dormindo ele está cheio.
		dino.taming._torpor *= 0.5
	var torpor := dino.taming.get_torpor_fraction()
	var health := dino.health.get_health()
	var arrows := _world.get_node("Arrows")
	_player.bow_shooter.shoot()
	var shot: Node = null
	var fired := false
	var last := origin
	for i in 240:
		await physics_frame
		dino.global_position += velocity / Engine.physics_ticks_per_second
		if not fired and arrows.get_child_count() > 0:
			shot = arrows.get_child(arrows.get_child_count() - 1)
			fired = true
		if fired:
			if not is_instance_valid(shot):
				break
			last = (shot as Node3D).global_position
	var flat := Vector2(last.x - dino.global_position.x, last.z - dino.global_position.z)
	var result := {
		"damage": health - dino.health.get_health(),
		"torpor": (dino.taming.get_torpor_fraction() - torpor) * 100.0,
		"stopped": fired and flat.length() <= dino.species.body_length + 1.0,
	}
	if (result.damage <= 0.0 and result.torpor <= 0.0) or not result.stopped:
		print("  errou: saiu %s, último ponto %s, dino %s" % [fired, last - origin, dino.global_position - origin])
	dino.free()
	await _frames(2)
	return result


## Gira a câmera até o centro da tela cair no ponto.
func _aim(point: Vector3) -> void:
	var rig := _player.get_node("CameraRig") as CameraRig
	var arm := rig.get_node("SpringArm3D") as SpringArm3D
	for i in 6:
		var to := point - rig.get_camera_position()
		var forward := rig.get_forward()
		rig.rotation.y += wrapf(atan2(-to.x, -to.z) - atan2(-forward.x, -forward.z), -PI, PI)
		arm.rotation.x += atan2(to.y, Vector2(to.x, to.z).length()) - atan2(forward.y, Vector2(forward.x, forward.z).length())
		rig.force_update_transform()
		arm.force_update_transform()


func _spawn(species: StringName, at: Vector3) -> Dino:
	var dino := _world.call("spawn_dino_by_id", species, 1, Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.2)) as Dino
	await _frames(40)
	dino.set_physics_process(false)
	# Ele andou enquanto pousava: volta ao ponto pedido, no chão em que está.
	dino.global_position = Vector3(at.x, dino.global_position.y, at.z)
	await _frames(2)
	return dino


func _give(id: StringName, amount: int) -> void:
	_player.inventory.add_item(Catalog.get_item(id), amount)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame


func _open_world() -> void:
	change_scene_to_file("res://scenes/ui/main_menu.tscn")
	for i in 20:
		await process_frame
	root.size = Vector2i(1152, 648)
	current_scene.get_node("%TestWorldCheck").button_pressed = true
	current_scene.get_node("%AloneButton").pressed.emit()
	await _frames(30)
	_world = current_scene as Node3D
	for node: Node in _world.get_node("Dinos").get_children():
		node.free()
	# Uma árvore na linha da mira mudaria o que se mede.
	for node: Node in _world.get_node("Trees").get_children():
		node.free()
	_player = get_first_node_in_group(&"players") as Player
	await _frames(3)
