extends SceneTree
## Achados do QA rodada 2 (bloco 247): renascer aleatório, Comps que não acampam, soco em bicho
## baixo, avisos de sede, detalhe da fruta, dodô não se cura na morte do jogador, peça sobre si,
## [E] escondido na instalação, prompt da carcaça e a dica de que a Vida não volta sozinha.
## godot --headless --fixed-fps 60 --path <worktree> -s tests/qa_r2_test.gd
## (use APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados.)

const ErrorCounter = preload("res://tests/error_counter.gd")

## Chão plano da clareira.
const ARENA := Vector3(30.0, 0.0, 30.0)

var _checks: int = 0
var _fails: int = 0
var _errors := ErrorCounter.new()
var _world: Node3D
var _player: Player


func _initialize() -> void:
	OS.add_logger(_errors)
	create_timer(900.0).timeout.connect(quit.bind(1))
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
	current_scene.get_node("%TestWorldCheck").button_pressed = false
	current_scene.get_node("%AloneButton").pressed.emit()
	await _frames(60)
	_world = current_scene as Node3D
	_player = Player.get_local(self)
	await _test_respawn()
	_clear_dinos()
	for group: StringName in [&"trees", &"rocks", &"ore_veins", Bush.BUSHES_GROUP]:
		for node: Node in get_nodes_in_group(group):
			node.free()
	await _test_punch()
	await _test_comp_leash()
	await _test_protection()
	await _test_dodo_on_death()
	_test_texts()
	await _test_thirst_warnings()
	await _test_health_note()
	await _test_placement()
	await _test_carcass_prompt()
	root.get_node("Network").leave()
	for i in 20:
		await process_frame
	_check(_errors.count == 0, "sem erros de script (%d)" % _errors.count)
	print("FINAL qa_r2 checks=%d fails=%d" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)


func _clear_dinos() -> void:
	for node: Node in _world.get_node("Dinos").get_children():
		node.free()


func _spawn(id: StringName, at: Vector3, level: int = 1) -> Dino:
	var dino := _world.spawn_dino_by_id(id, level, Transform3D(Basis(), at)) as Dino
	await _frames(5)
	return dino


func _place(at: Vector3) -> void:
	_player.global_position = at + Vector3.UP * 0.1
	_player.velocity = Vector3.ZERO


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _test_respawn() -> void:
	print("-- renascer aleatório")
	var deaths := _world.get_node("DeathManager") as DeathManager
	var comp := await _spawn(&"compsognathus", Vector3(0.0, 0.2, 14.0))
	deaths.rng.seed = 7
	var spots: Array[Vector3] = []
	var closest := INF
	for i in 60:
		var spot := deaths.pick_random_spot(_player)
		spots.append(spot)
		closest = minf(closest, RespawnRules.get_hunter_distance(self, spot))
	var far := 0
	var widest := 0.0
	for spot in spots:
		if _flat_distance(spot, _world.get_node("SpawnPoint").position) > 35.0:
			far += 1
		for other in spots:
			widest = maxf(widest, _flat_distance(spot, other))
	_check(closest >= 40.0, "nenhum carnívoro a menos de 40 m (mais perto: %.1f)" % closest)
	_check(far >= 30 and widest > 100.0, "espalhados: %d de 60 a mais de 35 m do início, abertura %.0f m" % [far, widest])
	comp.free()


func _test_punch() -> void:
	print("-- soco no Comp")
	var tried := 0
	var landed := 0
	for entry: Array in [[0.0, 0.55], [30.0, 0.55], [50.0, 0.6], [-55.0, 0.6], [0.0, 1.0], [20.0, 1.3]]:
		_place(ARENA)
		await _frames(10)
		var facing := _player.get_facing()
		var at := _player.global_position + facing.rotated(Vector3.UP, deg_to_rad(entry[0])) * float(entry[1])
		var comp := await _spawn(&"compsognathus", at)
		comp.set_physics_process(false)
		comp.global_position = at
		await _frames(3)
		var health := comp.health.get_health()
		_player.melee_attack._cooldown_left = 0.0
		_player.melee_attack._server_cooldown_left = 0.0
		_player.stamina.set_fraction(1.0)
		_player.melee_attack.attack()
		await _frames(2)
		tried += 1
		if comp.health.get_health() < health:
			landed += 1
		else:
			print("  errou: %s graus a %s m" % entry)
		comp.free()
	_check(landed == tried, "soco acerta o Comp colado ou à frente (%d de %d)" % [landed, tried])
	# Atrás das costas continua errando.
	_place(ARENA)
	await _frames(10)
	var behind := await _spawn(&"compsognathus", _player.global_position - _player.get_facing() * 1.0)
	behind.set_physics_process(false)
	await _frames(3)
	var full := behind.health.get_health()
	_player.melee_attack._cooldown_left = 0.0
	_player.melee_attack._server_cooldown_left = 0.0
	_player.melee_attack.attack()
	await _frames(2)
	_check(behind.health.get_health() == full, "soco não acerta o que está atrás")
	behind.free()


func _test_comp_leash() -> void:
	print("-- Comps voltam para casa")
	_player.health.reset(100000.0)
	_player.end_spawn_protection()
	var home := ARENA + Vector3(0.0, 0.2, 0.0)
	_place(ARENA + Vector3(0.0, 0.0, 4.0))
	var comps: Array[Dino] = [await _spawn(&"compsognathus", home), await _spawn(&"compsognathus", home + Vector3(1.2, 0.0, 0.0))]
	var chased := false
	for i in 900:
		await physics_frame
		if comps[0].get_state() == Dino.State.CHASE:
			chased = true
			break
	_check(chased, "o par parte para o ataque")
	# O jogador foge em passos curtos para o oeste, até 90 m.
	var farthest := 0.0
	for step in 90:
		_place(ARENA + Vector3(-float(step), 0.0, 4.0))
		await _frames(30)
		for comp in comps:
			farthest = maxf(farthest, _flat_distance(comp.global_position, home))
	_check(farthest < 50.0, "desistem perto de 40 m de casa (foram a %.1f m)" % farthest)
	_place(ARENA + Vector3(-90.0, 0.0, 4.0))
	await _frames(60 * 90)
	var back := 0.0
	for comp in comps:
		back = maxf(back, _flat_distance(comp.global_position, home))
	_check(back < 25.0, "voltam ao território (a %.1f m de casa)" % back)
	_clear_dinos()


func _test_protection() -> void:
	print("-- recém-nascido não é alvo")
	_player.health.reset(100000.0)
	_place(ARENA)
	_player.start_spawn_protection()
	var comps: Array[Dino] = [
		await _spawn(&"compsognathus", ARENA + Vector3(0.0, 0.2, 3.0)),
		await _spawn(&"compsognathus", ARENA + Vector3(1.0, 0.2, 3.0)),
	]
	var noticed := false
	for i in 240:
		await physics_frame
		noticed = noticed or comps[0].get_state() in [Dino.State.CURIOUS, Dino.State.CHASE, Dino.State.ATTACK]
	_check(not noticed, "4 s protegido: os Comps não reparam")
	var engaged := false
	for i in 900:
		await physics_frame
		engaged = engaged or comps[0].get_state() in [Dino.State.CURIOUS, Dino.State.CHASE, Dino.State.ATTACK]
	_check(engaged, "acabada a proteção, voltam a reparar")
	_clear_dinos()


func _test_dodo_on_death() -> void:
	print("-- dodô ferido e a morte do jogador")
	_place(ARENA)
	_player.health.reset(100.0)
	var dodo := await _spawn(&"dodo", ARENA + Vector3(0.0, 0.2, 4.0), 2)
	dodo.health.set_health(4.8)
	_player.health.take_damage(1000.0, null)
	await _frames(2)
	_check(_player.is_dead(), "jogador morreu")
	_check(dodo.health.get_health() < 5.5, "vida do dodô não volta na hora (%.1f)" % dodo.health.get_health())
	dodo.free()
	_player.revive_at(ARENA)
	await _frames(5)


func _test_texts() -> void:
	print("-- detalhe da fruta")
	var text := ItemText.describe(Catalog.find_item(&"red_berry"), _player.inventory, null)
	var first := text.get_slice("\n", 0).to_lower()
	_check(first.contains("fome") and first.contains("sede"), "primeira linha fala de fome e sede: %s" % text)


func _test_thirst_warnings() -> void:
	print("-- avisos de sede")
	var needs := _player.needs
	var seen: Array[String] = []
	var record := func(key: String) -> void:
		if key.contains("THIRST") or key.contains("DEHYDR"):
			seen.append(key)
	needs.notice.connect(record)
	needs.thirst = 100.0
	needs.hunger = 100.0
	var at: Array[float] = []
	for i in 4000:
		var before := seen.size()
		needs.tick(1.0)
		needs.hunger = 100.0
		if seen.size() > before:
			at.append(needs.thirst)
		if needs.thirst <= 0.0:
			break
	needs.tick(1.0)
	_check(seen == ["NOTICE_THIRSTY", "NOTICE_VERY_THIRSTY", "NOTICE_DEHYDRATED"], "um aviso por faixa (%s)" % [seen])
	_check(at.size() == 3 and at[0] > 29.0 and at[0] <= 30.0 and at[1] > 9.0 and at[1] <= 10.0, "em 30%% e 10%% (%s)" % [at])
	var hud := _world.get_node("PlayerHud") as PlayerHud
	var logged := ""
	for label: Label in hud.get_activity_log().find_children("*", "Label", true, false):
		logged += label.text + "\n"
	_check(logged.contains(tr("NOTICE_VERY_THIRSTY")), "aviso fica no registro")
	needs.notice.disconnect(record)
	needs.thirst = 100.0
	needs.tick(0.1)
	_player.health.reset(_player.health.max_health)


func _test_health_note() -> void:
	print("-- Vida volta devagar")
	_player.end_spawn_protection()
	_player.health.reset(100.0)
	await _frames(2)
	_player.health.take_damage(60.0, null)
	await _frames(2)
	var hud := _world.get_node("PlayerHud") as PlayerHud
	var logged := ""
	for label: Label in hud.get_activity_log().find_children("*", "Label", true, false):
		logged += label.text + "\n"
	_check(logged.contains(tr("LOG_SLOW_HEAL")), "registro diz que a vida volta devagar")
	var rows := PlayerStatsColumn.build_rows(_player.health, _player.stamina, null)
	_check(rows.any(func(row: Dictionary) -> bool: return row.get("name") == "PLAYER_HEALTH_NOTE"), "inventário mostra a nota")
	_check(tr("PLAYER_HEALTH_NOTE") != "PLAYER_HEALTH_NOTE", "nota traduzida")
	_player.health.reset(100.0)


func _test_placement() -> void:
	print("-- instalação")
	_place(ARENA)
	_player.health.reset(100.0)
	await _frames(10)
	var here := _player.global_position
	var fit := StructureRules.check(_player.builder, StructureRules.FLOOR, here, 0.0, here, 8.0)
	_check(fit.reason == "NOTICE_STRUCT_SELF", "piso sobre si mesmo: %s" % fit.reason)
	var comp := await _spawn(&"compsognathus", here + Vector3(0.3, 0.0, 0.3))
	comp.set_physics_process(false)
	await _frames(3)
	fit = StructureRules.check(_player.builder, StructureRules.FLOOR, here, 0.0, here, 8.0)
	_check(fit.reason == "NOTICE_STRUCT_BODY", "com um dino junto: %s" % fit.reason)
	comp.free()
	var kit := Catalog.find_item(&"kit_thatch_floor")
	_player.inventory.add_item(kit, 1)
	var bush := (load("res://scenes/mundo/bush.tscn") as PackedScene).instantiate() as Bush
	bush.position = ARENA + _player.get_facing() * 1.0
	_world.add_child(bush)
	await _frames(20)
	var hud := _world.get_node("PlayerHud") as PlayerHud
	_check(hud.get_prompt_text().contains("[E]"), "perto do arbusto há [E]: %s" % hud.get_prompt_text())
	_player.builder.start_placement(kit)
	await _frames(5)
	_check(_player.builder.is_placing() and hud.get_prompt_text().is_empty(), "instalando: sem [E] (%s)" % hud.get_prompt_text())
	_player.builder.cancel_placement()
	await _frames(5)
	_check(hud.get_prompt_text().contains("[E]"), "cancelou: o [E] volta")
	bush.free()


func _test_carcass_prompt() -> void:
	print("-- prompt da carcaça")
	_place(ARENA)
	var comp := await _spawn(&"compsognathus", ARENA + Vector3(0.0, 0.2, 2.0))
	comp.health.take_damage(10000.0, _player)
	await _frames(10)
	var prompt: String = (comp.find_children("*", "DinoInteraction", true, false)[0] as DinoInteraction).get_prompt()
	_check(prompt.contains(tr("PROMPT_CARCASS_HIDE_AXE")) and prompt.contains(tr("PROMPT_CARCASS_TOOLS")), prompt)
	comp.free()
