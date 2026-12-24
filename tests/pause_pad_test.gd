extends SceneTree
## Start do controle (bloco 177): abre e fecha a pausa e faz o resto que o Esc faz.
## godot --headless --fixed-fps 60 --path <worktree> -s tests/pause_pad_test.gd
## (use APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados.)

class ErrorCounter extends Logger:
	var count: int = 0
	func _log_error(_f: String, _fn: String, _l: int, _c: String, rationale: String, _e: bool, _t: int, _s: Array) -> void:
		count += 1
		print("  ERRO CAPTURADO: ", rationale)

const TIMEOUT_SECONDS: float = 120.0

var _checks: int = 0
var _fails: int = 0
var _errors := ErrorCounter.new()


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
	print("ok: " if ok else "FALHA: ", what)


func _initialize() -> void:
	OS.add_logger(_errors)
	create_timer(TIMEOUT_SECONDS).timeout.connect(quit.bind(1))
	_run()


func _frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame


## Aperta e solta, pelo mesmo caminho de um controle de verdade.
func _pad(button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.device = 0
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
		await _frames(3)


func _esc() -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.physical_keycode = KEY_ESCAPE
		event.pressed = pressed
		Input.parse_input_event(event)
		await _frames(3)


func _run() -> void:
	await process_frame
	change_scene_to_file("res://scenes/ui/main_menu.tscn")
	for i in 20:
		await process_frame
	current_scene.get_node("%TestWorldCheck").button_pressed = false
	current_scene.get_node("%AloneButton").pressed.emit()
	await _frames(60)
	for node: Node in current_scene.get_node("Dinos").get_children():
		if not (node as Dino).taming.is_tamed():
			node.free()
	var player := Player.get_local(self)
	var hud := current_scene.get_node("PlayerHud") as PlayerHud
	var pause := hud.get_pause_menu()
	var inventory := hud.get_inventory_panel()

	_check_actions()

	await _pad(JOY_BUTTON_START)
	_check(pause.is_open() and player.is_menu_open(), "Start abre a pausa")
	await _pad(JOY_BUTTON_START)
	_check(not pause.is_open() and not player.is_menu_open(), "Start fecha a pausa")
	await _pad(JOY_BUTTON_B)
	_check(not pause.is_open(), "B não abre a pausa")
	await _pad(JOY_BUTTON_START)
	await _pad(JOY_BUTTON_B)
	_check(not pause.is_open(), "B continua fechando a pausa")
	await _esc()
	_check(pause.is_open(), "Esc continua abrindo")
	await _pad(JOY_BUTTON_START)
	_check(not pause.is_open(), "Start fecha a pausa aberta pelo Esc")

	await _pad(JOY_BUTTON_START)
	var options := pause.find_child("OptionsPanel", true, false) as OptionsPanel
	options.open()
	await _frames(3)
	await _pad(JOY_BUTTON_START)
	_check(not options.visible and pause.is_open(), "com as opções abertas, Start fecha só as opções")
	await _pad(JOY_BUTTON_START)

	inventory.set_open(true)
	await _frames(3)
	await _pad(JOY_BUTTON_START)
	_check(not inventory.visible and not pause.is_open(), "com a mochila aberta, Start fecha a mochila")

	var at := Transform3D(Basis(), player.global_position + Vector3(4.0, 0.5, 0.0))
	var dino := current_scene.spawn_dino_by_id(&"parasaurolophus", 1, at) as Dino
	await _frames(3)
	for i in 80:
		if dino.taming.is_tamed():
			break
		dino.taming.add_torpor(100000.0)
		player.inventory.add_item(dino.species.taming_food, 1)
		dino.taming._digestion_left = 0.0
		dino.taming.feed(player)
	var screen := hud.find_children("*", "DinoScreen", true, false)[0] as DinoScreen
	_check(screen.open_for(dino), "tela do dino abriu")
	await _frames(3)
	await _pad(JOY_BUTTON_START)
	_check(not screen.visible and not pause.is_open(), "com a tela do dino aberta, Start fecha a tela")
	dino.free()

	var kit := Catalog.find_item(&"kit_campfire")
	player.inventory.add_item(kit, 1)
	player.builder.start_placement(kit)
	await _frames(3)
	_check(player.builder.is_placing(), "começou a posicionar")
	await _pad(JOY_BUTTON_START)
	_check(not player.builder.is_placing() and not pause.is_open(), "posicionando, Start cancela a construção")
	await _frames(30)

	var chat := hud.get_activity_log()
	chat.begin_typing()
	await _frames(3)
	_check(chat.is_typing(), "chat abriu")
	await _pad(JOY_BUTTON_START)
	_check(not chat.is_typing() and not pause.is_open(), "digitando, Start só fecha o chat")

	player.health.take_damage(1000000.0, null)
	await _frames(10)
	_check(player.is_dead(), "jogador morreu")
	await _pad(JOY_BUTTON_START)
	_check(not pause.is_open(), "na tela de morte, Start não abre a pausa")

	root.get_node("Network").leave()
	await _frames(20)
	_check(_errors.count == 0, "sem erros de script (%d)" % _errors.count)
	print("FINAL checks=%d fails=%d" % [_checks, _fails])
	quit(0 if _fails == 0 else 1)


## O Start só entrou nas duas ações do Esc.
func _check_actions() -> void:
	var with_start: Array[String] = []
	for action: StringName in InputMap.get_actions():
		for event: InputEvent in InputMap.action_get_events(action):
			var pad := event as InputEventJoypadButton
			if pad != null and pad.button_index == JOY_BUTTON_START:
				with_start.append(String(action))
	with_start.sort()
	_check(with_start == ["build_cancel", "ui_cancel"], "Start só em build_cancel e ui_cancel: %s" % [with_start])
