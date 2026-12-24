extends SceneTree
## Therizino, bloco T1 (docs/specs/therizino.md): nasce só na floresta (mundo novo e save antigo),
## defende o espaço pessoal (bramido e 2 s para sair), não dispara com Comp, herbívoro ou quem está
## montado em herbívoro, vence um Carno do mesmo nível e perde para um Rex do mesmo nível.
## godot --headless --fixed-fps 60 --path <worktree> -s tests/therizino_test.gd
## (exige APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados: o teste apaga o mundo salvo.)

const ErrorCounter = preload("res://tests/error_counter.gd")

const SPECIES_ID: StringName = &"therizinosaurus"
const ZONE_ID: StringName = &"z5_floresta"
## Faixa de Vida que sobra para quem vence a luta (spec, seção 10).
const LEFT_MIN: float = 0.2
const LEFT_MAX: float = 0.4
const LEVELS: Array[int] = [1, 15, 30]

var _checks: int = 0
var _fails: int = 0
var _errors := ErrorCounter.new()
var _world: Node
var _player: Player
var _species: DinoSpecies
var _lab: Vector3


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
	print("ok: " if ok else "FALHA: ", what)


func _initialize() -> void:
	_errors.skip_warnings = true
	OS.add_logger(_errors)
	_run.call_deferred()


func _frames(count: int) -> void:
	for i in count:
		await physics_frame
	await process_frame


func _run() -> void:
	if OS.get_environment("DINO_VALE_SAVE").is_empty():
		print("FALHA: defina DINO_VALE_SAVE antes (o teste apaga o mundo salvo)")
		quit(1)
		return
	await process_frame
	SaveGame.start_new()
	await _enter_world()
	_species = Catalog.get_species(SPECIES_ID)
	_check_wild_spawn("mundo novo")
	await _check_old_save()
	await _clear_wild()
	_lab = _ground(-20.0, 60.0)
	await _check_warning()
	await _check_ignored()
	for level in LEVELS:
		await _check_fight(&"carnotaurus", level, true)
		await _check_fight(&"tyrannosaurus", level, false)
	_check(_errors.count == 0, "sem erros em runtime (%d)" % _errors.count)
	print("FINAL checks=%d fails=%d" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)


func _enter_world() -> void:
	change_scene_to_file("res://scenes/ui/main_menu.tscn")
	for i in 20:
		await process_frame
	current_scene.get_node("%AloneButton").pressed.emit()
	await _frames(150)
	_world = current_scene
	_player = get_first_node_in_group(&"players") as Player
	_player.needs.set_physics_process(false)


func _ground(x: float, z: float) -> Vector3:
	return _world.layout.ground_point(x, z) + Vector3.UP * 0.2


func _dinos() -> Array:
	return get_nodes_in_group(&"beings").filter(
		func(node: Node) -> bool: return node is Dino and not node.is_queued_for_deletion()
	)


func _clear_wild() -> void:
	for dino: Dino in _dinos():
		dino.queue_free()
	await _frames(3)


func _check_wild_spawn(label: String) -> void:
	var zone: ZoneData = _world.layout.get_zone(ZONE_ID)
	var found := _dinos().filter(func(d: Dino) -> bool: return d.species.id == SPECIES_ID)
	_check(found.size() >= 1 and found.size() <= 2, "%s: 1 a 2 Therizinos (%d)" % [label, found.size()])
	for dino: Dino in found:
		var level := dino.genes.get_level()
		_check(zone.contains(dino.global_position, _species.wander_radius), "%s: na floresta" % label)
		_check(level >= 8 and level <= 25 and dino.herd != null and dino.herd.size() == 1, "%s: nível %d, sozinho" % [label, level])
	for other: ZoneData in _world.layout.zones:
		if other.id != ZONE_ID:
			_check(other.get_spawn(SPECIES_ID) == null, "%s: fora de %s" % [label, other.id])


## Save de antes do bloco: sem a espécie nos dinos, no mapa e nos alvos de bando.
func _check_old_save() -> void:
	_world.save_world()
	var saved := SaveGame.read()
	saved["dinos"] = (saved["dinos"] as Array).filter(
		func(d: Dictionary) -> bool: return str(d["species"]) != String(SPECIES_ID))
	saved["map_species"] = (saved["map_species"] as Array).filter(
		func(entry: Variant) -> bool: return not str(entry).contains(String(SPECIES_ID)))
	for key: String in (saved["herd_targets"] as Dictionary).keys():
		if key.contains(String(SPECIES_ID)):
			saved["herd_targets"].erase(key)
	_check(SaveGame.write(saved), "save antigo montado")
	# Sem salvar de novo ao sair: o mundo aberto escreveria a espécie de volta.
	await _enter_world()
	_check_wild_spawn("save antigo")


func _make(id: StringName, level: int, at: Vector3) -> Dino:
	var dino: Dino = _world.spawn_dino(Catalog.get_species(id), level, Transform3D(Basis.IDENTITY, at))
	dino.growth_age = Dino.ADULT_SECONDS
	# Pontos divididos por igual, com o ganho médio (70) em cada nível.
	var share := (level - 1) / 5
	for i in dino.genes.points.size():
		dino.genes.points[i] = share + int(i < (level - 1) % 5)
		dino.genes.values[i] = (level - 1) * 14
	dino.taming.setup(dino.species, dino.genes)
	dino._apply_genes()
	return dino


func _place_player(at: Vector3) -> void:
	_player.health.heal(9999.0)
	_player.global_position = at + Vector3.UP * 0.3
	_player.velocity = Vector3.ZERO


## Um Therizino parado no lugar, pronto para o caso.
func _make_guard() -> Dino:
	await _clear_wild()
	_place_player(_lab + Vector3(40.0, 0.0, 0.0))
	var dino := _make(SPECIES_ID, 1, _lab)
	await _frames(60)
	return dino


## Anda o mundo até `seconds` e devolve os estados por que o dino passou.
func _watch(dino: Dino, seconds: float) -> Dictionary:
	var seen := {}
	for i in int(seconds * 60.0):
		await physics_frame
		seen[dino.get_state()] = true
	return seen


func _near(dino: Dino, distance: float) -> Vector3:
	var at := dino.global_position + Vector3(0.0, 0.0, distance)
	return _ground(at.x, at.z)


func _check_warning() -> void:
	var dino := await _make_guard()
	var health := _player.health.get_fraction()
	_place_player(_near(dino, 7.0))
	await _watch(dino, 1.0)
	_check(dino.get_state() == Dino.State.WARN and dino.get_action() == "Warn", "a 7 m, ergue o pescoço (%d, %s)" % [dino.get_state(), dino.get_action()])
	_check(dino.find_children("AnimationPlayer", "", true, false)[0].has_animation(_species.animation_prefix + "Warn"), "tem a animação do aviso")
	_check(DinoVoices.get_stream(SPECIES_ID, DinoVoices.AGGRO, 0) != null, "tem o bramido")
	_place_player(_near(dino, 16.0))
	var seen := await _watch(dino, 5.0)
	_check(not seen.has(Dino.State.CHASE) and not seen.has(Dino.State.ATTACK), "saiu a tempo: não é perseguido")
	_check(dino.get_state() != Dino.State.WARN and _player.health.get_fraction() >= health, "volta à vida, jogador inteiro")

	dino = await _make_guard()
	_place_player(_near(dino, 6.0))
	var warned := 0
	var waited := 0
	var full := _player.health.get_fraction()
	for i in 600:
		await physics_frame
		waited = i
		warned += int(dino.get_state() == Dino.State.WARN)
		if _player.health.get_fraction() < full:
			break
	_check(warned >= int(_species.territorial_warn_seconds * 60.0) - 2, "quem fica ouve o aviso inteiro (%.2f s)" % (warned / 60.0))
	_check(_player.health.get_fraction() < full, "quem fica apanha (%.1f s)" % (waited / 60.0))

	dino = await _make_guard()
	dino.taming.adopt(_player.player_name)
	_place_player(_near(dino, 5.0))
	_check(not (await _watch(dino, 3.0)).has(Dino.State.WARN), "domado não avisa")


func _check_ignored() -> void:
	for case: Array in [[&"compsognathus", false], [&"triceratops", false], [&"carnotaurus", true]]:
		var dino := await _make_guard()
		var other := _make(case[0], 1, _near(dino, 6.0))
		other.set_physics_process(false)
		var seen := await _watch(dino, 1.5)
		_check(seen.has(Dino.State.WARN) == case[1], "%s a 6 m: avisa = %s" % [case[0], case[1]])
	var guard := await _make_guard()
	var mount := _make(&"triceratops", 1, _near(guard, 6.0))
	mount.set_physics_process(false)
	mount.taming.adopt(_player.player_name)
	mount.saddle_level = 1
	_place_player(mount.global_position)
	_player.rider.mount(mount)
	_check(_player.rider.is_mounted() and not (await _watch(guard, 1.5)).has(Dino.State.WARN), "montado em herbívoro: não avisa")
	_player.rider.dismount()


## Os dois partem um para o outro e lutam até um cair.
func _check_fight(rival_id: StringName, level: int, therizino_wins: bool) -> void:
	await _clear_wild()
	_place_player(_lab + Vector3(60.0, 0.0, 0.0))
	var theri := _make(SPECIES_ID, level, _lab)
	var rival := _make(rival_id, level, _ground(_lab.x, _lab.z + 8.0))
	await _frames(2)
	theri._react_to(rival)
	rival._react_to(theri)
	var seconds := 0.0
	var winner := theri if therizino_wins else rival
	var loser := rival if therizino_wins else theri
	# Vida do vencedor no quadro anterior: o carnívoro se cura ao devorar quem acabou de matar.
	var left := 1.0
	while seconds < 120.0 and not theri.health.is_dead() and not rival.health.is_dead():
		left = winner.health.get_fraction()
		await physics_frame
		seconds += 1.0 / 60.0
		# Quem larga a briga (cansaço, interesse) volta: aqui é até o fim.
		for pair: Array in [[theri, rival], [rival, theri]]:
			var me: Dino = pair[0]
			if not me.health.is_dead() and not pair[1].health.is_dead() and me._target != pair[1]:
				me._react_to(pair[1])
	_check(loser.health.is_dead() and not winner.health.is_dead() and left >= LEFT_MIN and left <= LEFT_MAX,
			"nv %d x %s: vence %s, sobra %d%% em %.0f s" % [level, rival_id, winner.species.id, roundi(left * 100.0), seconds]
			if loser.health.is_dead() else
			"nv %d x %s: era para vencer %s; theri %d%%, rival %d%%" % [level, rival_id, winner.species.id,
					roundi(theri.health.get_fraction() * 100.0), roundi(rival.health.get_fraction() * 100.0)])
