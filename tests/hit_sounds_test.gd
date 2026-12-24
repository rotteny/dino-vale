extends SceneTree
## Sons de impacto (bloco 237): golpe em árvore, arbusto, rocha, construção, carcaça e dino
## toca o som certo, no lugar do golpe e no bus SFX; o golpe de dino domado no cenário também.
## godot --headless --fixed-fps 60 --path <worktree> -s tests/hit_sounds_test.gd
## (use APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados.)

const ErrorCounter = preload("res://tests/error_counter.gd")

## Canto plano e livre do mapa de teste.
const BASE := Vector3(30.0, 0.0, 30.0)

var _checks: int = 0
var _fails: int = 0
var _errors := ErrorCounter.new()
var _world: Node3D
var _player: Player


func _initialize() -> void:
	OS.add_logger(_errors)
	_run()


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
	print("ok: " if ok else "FALHA: ", what)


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
	await _frames(30)
	_world = current_scene as Node3D
	for node: Node in _world.get_node("Dinos").get_children():
		node.free()
	for group: StringName in [&"trees", &"rocks", &"ore_veins", Bush.BUSHES_GROUP]:
		for node: Node in get_nodes_in_group(group):
			node.free()
	_player = get_first_node_in_group(&"players") as Player
	_player.global_position = BASE + Vector3.UP * 0.1
	await _frames(20)

	for entry: Array in [["res://scenes/mundo/tree.tscn", StructureRules.TIER_WOOD, "árvore"],
			["res://scenes/mundo/bush.tscn", StructureRules.TIER_WOOD, "arbusto"],
			["res://scenes/mundo/rock.tscn", StructureRules.TIER_STONE, "rocha"],
			["res://scenes/mundo/ore_deposit.tscn", StructureRules.TIER_STONE, "veio de minério"],
			["res://scenes/mundo/stone_wall.tscn", StructureRules.TIER_STONE, "parede de pedra"]]:
		await _test_scenery(entry[0], entry[1], entry[2])
	await _test_tool()
	await _test_wild_dino()
	await _test_tamed_dino_and_carcass()
	await _test_dino_strike()
	await _test_variation()

	root.get_node("Network").leave()
	for i in 20:
		await process_frame
	_check(_errors.count == 0, "sem erros de script (%d)" % _errors.count)
	print("FINAL hit_sounds checks=%d fails=%d" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)


func _spawn(path: String, at: Vector3) -> Node3D:
	var node := (load(path) as PackedScene).instantiate() as Node3D
	node.position = at
	_world.add_child(node)
	return node


func _in_front(distance: float) -> Vector3:
	var at := _player.global_position + _player.get_facing() * distance
	at.y = 0.0
	return at


func _dino(id: String, at: Vector3) -> Dino:
	var dino := load("res://scenes/dinos/dino.tscn").instantiate() as Dino
	dino.species = load("res://data/especies/%s.tres" % id)
	dino.wild_level = 1
	dino.position = at
	_world.get_node("Dinos").add_child(dino)
	return dino


func _silence() -> void:
	for sound: AudioStreamPlayer3D in _player._hit_effects.get_active_sounds():
		sound.stop()


func _sounds() -> Array[AudioStreamPlayer3D]:
	return _player._hit_effects.get_active_sounds()


## Há um som deste código de construção/cenário tocando?
func _playing_code(code: int) -> AudioStreamPlayer3D:
	for sound in _sounds():
		for variant in StructureSounds.VARIANTS:
			if sound.stream == StructureSounds.get_stream(code, variant):
				return sound
	return null


## Há um som de golpe em ser vivo (tipo e porte) tocando?
func _playing_hit(kind: StringName, size: StringName) -> AudioStreamPlayer3D:
	for sound in _sounds():
		for variant in HitSounds.VARIANTS:
			if sound.stream == HitSounds.get_stream(kind, size, variant):
				return sound
	return null


## Um golpe pelo caminho do jogo, sem esperar a recarga do anterior.
func _punch(victim: Dino = null) -> void:
	_player.stamina.set_fraction(1.0)
	_silence()
	# Um corpo posto em cima do jogador o ergue: volta ao chão antes de cada golpe.
	_player.global_position = BASE + Vector3.UP * 0.1
	if victim != null:
		victim.global_position = BASE + Vector3(0.0, 0.0, 12.0)
	await _frames(60)
	# O dino anda sozinho: volta para a frente na hora do golpe.
	if victim != null:
		victim.global_position = _in_front(1.8)
		await _frames(1)
	_player.melee_attack.attack()
	await _frames(2)


func _test_scenery(path: String, tier: int, what: String) -> void:
	var target := _spawn(path, _in_front(1.4))
	await _frames(3)
	await _punch()
	var sound := _playing_code(StructureSounds.get_hit_code(tier, HitSounds.MEDIUM))
	_check(sound != null and _sounds().size() == 1, "%s de mãos vazias: som certo" % what)
	_check(sound != null and sound.bus == UiSettings.BUS_SFX
			and sound.global_position.distance_to(_player.global_position) < 3.0, "%s: no ponto do golpe, bus SFX" % what)
	target.free()
	await _frames(3)


func _test_tool() -> void:
	var tool := Catalog.find_item(&"pickaxe")
	_player.inventory.add_item(tool, 1)
	_player.hotbar.equip_tool(tool)
	var rock := _spawn("res://scenes/mundo/rock.tscn", _in_front(1.5)) as ResourceNode
	await _frames(3)
	await _punch()
	var sound := _playing_code(StructureSounds.get_hit_code(StructureRules.TIER_STONE, HitSounds.MEDIUM))
	_check(sound != null and _sounds().size() == 1, "picareta na rocha: som de pedra")
	rock.free()
	_player.hotbar.unequip_tool()
	await _frames(3)


func _test_wild_dino() -> void:
	var dino := _dino("parasaurolophus", _in_front(2.0))
	await _frames(20)
	await _punch(dino)
	var sound := _playing_hit(HitSounds.PUNCH, HitSounds.MEDIUM)
	_check(sound != null, "soco em dino selvagem: som de soco na carne")
	dino.free()
	await _frames(3)


func _test_tamed_dino_and_carcass() -> void:
	var dino := _dino("parasaurolophus", _in_front(2.0))
	await _frames(10)
	dino.taming.adopt(_player.player_name)
	await _frames(3)
	_check(dino.taming.is_tamed(), "dino domado para o teste")
	var before := dino.health.get_fraction()
	await _punch(dino)
	_check(_playing_hit(HitSounds.PUNCH, HitSounds.MEDIUM) != null and dino.health.get_fraction() > before - 0.01,
			"soco em dino domado: som, sem dano")
	dino.health.take_damage(100000.0, null)
	await _frames(40)
	await _punch(dino)
	_check(_playing_hit(HitSounds.PUNCH, HitSounds.MEDIUM) != null, "soco em carcaça: som de carne")
	dino.free()
	await _frames(3)


func _test_dino_strike() -> void:
	var dino := _dino("triceratops", _in_front(8.0))
	await _frames(10)
	dino.taming.adopt(_player.player_name)
	await _frames(3)
	var forward := dino.global_basis.z
	for candidate: Vector3 in [dino.global_basis.z, -dino.global_basis.z]:
		if dino.is_in_strike_arc(candidate):
			forward = candidate
	var at := dino.global_position + forward * 2.0
	at.y = 0.0
	var tree := _spawn("res://scenes/mundo/tree.tscn", at) as ResourceNode
	var rock := _spawn("res://scenes/mundo/rock.tscn", at + Vector3(0.5, 0.0, 0.0)) as ResourceNode
	await _frames(3)
	_silence()
	StrikeGatherer.report_impacts(dino)
	await _frames(2)
	var size := HitSounds.size_for_species(&"triceratops")
	var wood := _playing_code(StructureSounds.get_hit_code(StructureRules.TIER_WOOD, size))
	_check(wood != null and _playing_code(StructureSounds.get_hit_code(StructureRules.TIER_STONE, size)) != null,
			"golpe de dino domado: madeira e pedra")
	_check(wood != null and wood.global_position.distance_to(tree.global_position) < 2.0, "som perto da árvore")
	tree.free()
	rock.free()
	_silence()
	StrikeGatherer.report_impacts(dino)
	await _frames(2)
	_check(_sounds().is_empty(), "golpe no vazio não soa")
	dino.free()


func _test_variation() -> void:
	var code := StructureSounds.get_hit_code(StructureRules.TIER_WOOD, HitSounds.MEDIUM)
	var pitches: Dictionary = {}
	var ok := true
	for i in 8:
		_silence()
		_player._hit_effects.show_hit(_in_front(1.0), 1.0, DamageRules.Kind.THUD, 0, code)
		var sound := _playing_code(code)
		if sound == null:
			ok = false
			break
		pitches[sound.pitch_scale] = true
		ok = ok and absf(sound.pitch_scale - 1.0) <= HitEffects.PITCH_JITTER + 0.001 \
				and sound.volume_db <= HitEffects.HIT_GAIN_DB and sound.volume_db >= HitEffects.HIT_GAIN_DB - HitEffects.VOLUME_JITTER_DB - 0.001
	_check(ok and pitches.size() > 1, "tom e volume variam dentro da faixa")
