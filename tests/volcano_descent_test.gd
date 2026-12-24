extends SceneTree
## Vulcão (bloco 170): quem sobe andando também desce. Jogador a pé e montarias pequena, média
## e gigante sobem a rampa até a borda e depois descem pela rampa, pelos lados e de dentro da
## cratera.
## godot --headless --fixed-fps 60 --path <worktree> -s tests/volcano_descent_test.gd
## (use APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados.)

class ErrorCounter extends Logger:
	var count: int = 0
	func _log_error(_f: String, _fn: String, _l: int, _c: String, rationale: String, _e: bool, _t: int, _s: Array) -> void:
		count += 1
		print("  ERRO CAPTURADO: ", rationale)

## O Parasaurolophus vem primeiro: foi montado nele que o autor ficou preso.
const MOUNTS: Array[StringName] = [&"parasaurolophus", &"deinonychus", &"stegosaurus", &"triceratops", &"brontosaurus", &"tyrannosaurus"]
const SECONDS: int = 6
## Menos que isto em SECONDS é estar preso, em metros.
const MIN_PROGRESS: float = 10.0

var _checks: int = 0
var _fails: int = 0
var _errors := ErrorCounter.new()
var _layout: MapLayout
var _center: Vector2
var _up: Vector2
## A montaria corre em vez de andar.
var _run_mount: bool = false


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
	print("ok: " if ok else "FALHA: ", what)


func _initialize() -> void:
	OS.add_logger(_errors)
	_run()


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _run() -> void:
	await process_frame
	change_scene_to_file("res://scenes/ui/main_menu.tscn")
	for i in 20:
		await process_frame
	current_scene.get_node("%TestWorldCheck").button_pressed = true
	current_scene.get_node("%AloneButton").pressed.emit()
	await _frames(120)
	_layout = MapLayout.load_default()
	_center = _layout.relief.volcano_center
	_up = _layout.relief.volcano_ramp_direction.normalized()
	var player := get_first_node_in_group(&"players") as Player
	var mounts := {}
	for node: Node in current_scene.get_node("Dinos").get_children():
		var dino := node as Dino
		if dino and dino.taming.is_owned_by(player) and dino.species.id in MOUNTS and not mounts.has(dino.species.id):
			mounts[dino.species.id] = dino
		else:
			node.free()
	# Quem não achou lugar perto do jogador no mundo de teste entra por aqui.
	for id: StringName in MOUNTS:
		if not mounts.has(id):
			var at := Transform3D(Basis(), _layout.ground_point(150.0, -30.0))
			var spawned := current_scene.spawn_dino_by_id(id, 15, at) as Dino
			spawned.taming.adopt(player.player_name)
			spawned.saddle_level = 1
			mounts[id] = spawned
	_check(mounts.size() == MOUNTS.size(), "montarias prontas (%d)" % mounts.size())
	# Sem fome durante o passeio: a vida só muda se houver dano de queda.
	for dino: Dino in mounts.values():
		dino.food = dino.species.max_food
	# Primeiro com os pedregulhos no lugar, no Parasaurolophus: desce de verdade, até longe.
	var rider_mount := mounts[&"parasaurolophus"] as Dino
	for dino: Dino in mounts.values():
		dino.set_physics_process(false)
		dino.global_position = _layout.ground_point(150.0 + mounts.values().find(dino) * 14.0, 0.0)
	player.set_physics_process(false)
	rider_mount.set_physics_process(true)
	rider_mount.start_ride()
	await _test_boulders(rider_mount)
	await _test_ledge(rider_mount)
	rider_mount.end_ride()
	player.set_physics_process(true)
	# Pedregulhos fora: aqui se mede o relevo.
	for boulder: Node in get_nodes_in_group(Boulder.GROUP):
		boulder.free()
	# Os dinos esperam longe, parados, e cada um é testado sozinho.
	for dino: Dino in mounts.values():
		dino.set_physics_process(false)
		dino.global_position = _layout.ground_point(150.0 + mounts.values().find(dino) * 14.0, 0.0)
	await _test_walker("jogador a pé", player, null)
	player.set_physics_process(false)
	player.global_position = _layout.ground_point(-40.0, -40.0)
	for id: StringName in MOUNTS:
		var mount := mounts[id] as Dino
		mount.set_physics_process(true)
		# Montado de verdade, sem proteção: o cavaleiro apanharia se o passeio virasse queda.
		player.end_spawn_protection()
		player.rider.mount(mount)
		await _test_walker(String(id), mount, mount)
		if id == &"parasaurolophus":
			_run_mount = true
			await _test_walker("parasaurolophus correndo", mount, mount)
			_run_mount = false
		player.rider.dismount()
		player.global_position = _layout.ground_point(-40.0, -40.0)
		mount.set_physics_process(false)
		mount.global_position = _layout.ground_point(150.0, 30.0)
	_check(_errors.count == 0, "sem erros em runtime (%d)" % _errors.count)
	print("FINAL checks=%d fails=%d" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)


## Ponto a `out` metros do centro do vulcão, `degrees` a partir do rumo da rampa.
func _at(out: float, degrees: float) -> Vector2:
	return _center + _up.rotated(deg_to_rad(degrees)) * out


func _put(body: CharacterBody3D, spot: Vector2) -> void:
	body.global_position = _layout.ground_point(spot.x, spot.y) + Vector3.UP * 3.0
	body.velocity = Vector3.ZERO
	await _frames(90)


## Anda na direção dada por até `seconds`; `mount` null é o jogador a pé.
func _drive(body: CharacterBody3D, mount: Dino, towards: Vector2, seconds: float, until: float = INF) -> float:
	var direction := Vector3(towards.x, 0.0, towards.y).normalized()
	var start := body.global_position
	var player := body as Player
	var healths := _healths()
	var before := healths.map(func(h: Health) -> float: return h.get_health())
	if mount == null:
		player._camera_rig.global_rotation.y = atan2(-direction.x, -direction.z)
		Input.action_press("move_forward")
	else:
		mount.rotation.y = atan2(-direction.x, -direction.z)
	# O que o host mediria se este jogador fosse de um cliente: a cada quadro e com pacotes
	# atrasados (uma posição a cada meio segundo). Descendo a pé, nunca pode virar queda.
	var every := RemoteFallEstimator.new()
	var late := RemoteFallEstimator.new()
	var seen := 0.0
	for i in int(seconds * 60.0):
		if player != null:
			var gravity := player.get_gravity().length() * player.fall_gravity_scale
			# Só conta o que o host daria por visto sem o aviso do dono.
			var height := every.step(player, player.global_position, gravity)
			if every.is_certain():
				seen = maxf(seen, height)
			if i % 30 == 0:
				height = late.step(player, player.global_position, gravity)
				if late.is_certain():
					seen = maxf(seen, height)
		if mount != null:
			mount.set_ride_command(direction, _run_mount)
		await physics_frame
		if (body.global_position - start).dot(direction) >= until:
			break
	if mount == null:
		Input.action_release("move_forward")
	else:
		mount.set_ride_command(Vector3.ZERO, false)
	if FallRules.get_player_fraction(seen) > 0.0:
		_check(false, "estimativa do host viu queda de %.1f m andando" % seen)
	# Descer (e subir) andando nunca é queda (bloco 171), nem para o cavaleiro. A galope, as
	# faces com mais de 45 graus lançam a montaria no ar: aí a queda é de verdade para o
	# cavaleiro (só se anota), mas o dino continua sem se machucar.
	for i in healths.size():
		if _run_mount and healths[i].get_parent() is Player:
			if healths[i].get_health() < before[i]:
				print("info: a galope o cavaleiro perdeu %.1f (vida %.1f)" % [before[i] - healths[i].get_health(), healths[i].get_health()])
		elif healths[i].get_health() < before[i] - 0.001:
			_check(false, "%s: %s levou dano andando: %.1f -> %.1f" % [body.name, healths[i].get_parent().name, before[i], healths[i].get_health()])
	return (body.global_position - start).dot(direction)


## Vida do jogador e das montarias, para flagrar dano de queda.
func _healths() -> Array[Health]:
	var healths: Array[Health] = []
	for being: Node in get_nodes_in_group(&"players") + current_scene.get_node("Dinos").get_children():
		healths.append(Health.of(being as Node3D))
	return healths


func _test_walker(label: String, body: CharacterBody3D, mount: Dino) -> void:
	var relief := _layout.relief
	var rim := relief.crater_radius
	# Sobe a rampa andando.
	await _put(body, _at(75.0, 0.0))
	var from := body.global_position.y
	await _drive(body, mount, -_up, 30.0, 75.0 - rim)
	var climbed := body.global_position.y
	print("info: %s subiu de %.1f até %.1f (borda = %.1f)" % [label, from, climbed, _layout.height_at(_at(rim, 0.0).x, _at(rim, 0.0).y)])
	if climbed > from + 20.0:
		var down := await _drive(body, mount, _up, SECONDS)
		_check(down >= MIN_PROGRESS, "%s: desce a rampa de onde subiu (%.1f m, parede=%s)" % [label, down, body.is_on_wall()])
	# Na borda, para todos os lados.
	for degrees: float in [0.0, 45.0, 90.0, 135.0, 180.0, 225.0, 270.0, 315.0]:
		var spot := _at(rim + 2.0, degrees)
		await _put(body, spot)
		var y := body.global_position.y
		var progress := await _drive(body, mount, spot - _center, SECONDS)
		_check(progress >= MIN_PROGRESS, "%s: desce da borda a %d graus (%.1f m, desceu %.1f m, parede=%s)" % [label, int(degrees), progress, y - body.global_position.y, body.is_on_wall()])
	# De dentro da cratera, sai. O ruído deixa um trecho da parede de dentro íngreme demais para
	# subir (barrado na subida, o que vale); o que não pode é ficar sem saída.
	var exits := 0
	for degrees: float in [0.0, 90.0, 180.0, 270.0]:
		await _put(body, _center)
		await _drive(body, mount, _up.rotated(deg_to_rad(degrees)), 15.0, rim + 15.0)
		var out := Vector2(body.global_position.x, body.global_position.z).distance_to(_center)
		print("info: %s na cratera a %d graus chegou a %.1f m do centro" % [label, int(degrees), out])
		if out > rim + 3.0:
			exits += 1
	_check(exits >= 3, "%s: sai da cratera (%d de 4 rumos)" % [label, exits])


func _test_boulders(mount: Dino) -> void:
	var rim := _layout.relief.crater_radius
	var ways := 0
	for degrees: float in [0.0, 45.0, 90.0, 135.0, 180.0, 225.0, 270.0, 315.0]:
		var spot := _at(rim + 2.0, degrees)
		await _put(mount, spot)
		var y := mount.global_position.y
		await _drive(mount, mount, spot - _center, 20.0, 45.0)
		var drop := y - mount.global_position.y
		print("info: com pedregulhos, a %d graus desceu %.1f m" % [int(degrees), drop])
		if drop >= 20.0:
			ways += 1
	_check(ways >= 6, "com pedregulhos, desce da borda (%d de 8 rumos)" % ways)


## De cima de algo construído a beirada alta continua recusada.
func _test_ledge(mount: Dino) -> void:
	var top := _layout.ground_point(20.0, -20.0) + Vector3.UP * 8.0
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(20.0, 1.0, 20.0)
	shape.shape = box
	body.add_child(shape)
	current_scene.add_child(body)
	body.global_position = top
	mount.global_position = top + Vector3.UP * 0.6
	mount.velocity = Vector3.ZERO
	await _frames(60)
	await _drive(mount, mount, Vector2(1.0, 0.0), 6.0)
	_check(mount.global_position.y > top.y, "não se joga de cima de uma construção (y=%.1f, topo=%.1f)" % [mount.global_position.y, top.y])
	body.free()
