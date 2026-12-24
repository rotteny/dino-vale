extends SceneTree
## Ponte da IA (BotBridge): com a porta, anda, pula e lê o estado; sem o argumento, não abre nada.
## godot --headless --path <worktree> -s tests/bot_bridge_test.gd -- --bot-port=8765
## (use APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados: o mundo carrega o save.)

const ErrorCounter = preload("res://tests/error_counter.gd")

var _checks: int = 0
var _fails: int = 0
var _errors := ErrorCounter.new()
var _port: int = 0
var _peer: StreamPeerTCP
var _buffer: String = ""
var _bytes := PackedByteArray()
var _next_id: int = 0


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
		print("FALHA: ", what)
	else:
		print("ok: ", what)


func _initialize() -> void:
	OS.add_logger(_errors)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--bot-port="):
			_port = int(argument.trim_prefix("--bot-port="))
	_run()


func _run() -> void:
	await process_frame
	var bridge := root.get_node("BotBridge")
	if _port == 0:
		_check(not bridge.is_listening(), "sem argumento a ponte não escuta")
		_check(not bridge.is_processing(), "sem argumento a ponte não processa")
		_finish()
		return
	_check(bridge.is_listening(), "com argumento a ponte escuta")
	await _check_inert_without_argument()
	change_scene_to_file("res://scenes/ui/main_menu.tscn")
	for i in 20:
		await process_frame
	_peer = StreamPeerTCP.new()
	_check(_peer.connect_to_host("127.0.0.1", _port) == OK, "conecta")
	for i in 30:
		_peer.poll()
		await process_frame
	await _play()
	_finish()


func _finish() -> void:
	_check(_errors.count == 0, "nenhum erro da engine (%d)" % _errors.count)
	print("FINAL checks=%d fails=%d" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)


## Roda este mesmo teste sem o argumento, em outro processo.
func _check_inert_without_argument() -> void:
	var output: Array = []
	var code := OS.execute(OS.get_executable_path(), [
		"--headless", "--path", ProjectSettings.globalize_path("res://"),
		"-s", "tests/bot_bridge_test.gd",
	], output, true)
	# Só ASCII no trecho procurado: a saída do outro processo não volta em UTF-8 no Windows.
	if code != 0 or not str(output).contains("FINAL checks=3 fails=0"):
		print(code, output)
	_check(code == 0 and str(output).contains("FINAL checks=3 fails=0"), "processo sem argumento: inerte")
	var probe := TCPServer.new()
	_check(probe.listen(_port + 1, "127.0.0.1") == OK, "porta vizinha livre (controle)")
	probe.stop()


func _ask(request: Dictionary) -> Dictionary:
	_next_id += 1
	request["id"] = _next_id
	_peer.put_data((JSON.stringify(request) + "\n").to_utf8_buffer())
	var deadline := Time.get_ticks_msec() + 30000
	while not _buffer.contains("\n") and Time.get_ticks_msec() < deadline:
		_peer.poll()
		var available := _peer.get_available_bytes()
		if available > 0:
			# Um pedaço pode cortar um acento ao meio: junta os bytes antes de decodificar.
			_bytes.append_array(_peer.get_data(available)[1])
			if _bytes.has(10):
				_buffer = _bytes.get_string_from_utf8()
				_bytes.clear()
		else:
			await process_frame
	if not _buffer.contains("\n"):
		_check(false, "resposta de %s" % request["cmd"])
		return {}
	var line := _buffer.get_slice("\n", 0)
	_buffer = ""
	var reply: Dictionary = JSON.parse_string(line)
	_check(int(reply.get("id", -1)) == _next_id, "id de %s" % request["cmd"])
	return reply


func _result(request: Dictionary) -> Dictionary:
	var reply: Dictionary = await _ask(request)
	_check(reply.get("ok", false), "%s ok %s" % [request["cmd"], reply.get("error", "")])
	return reply.get("result", {})


func _play() -> void:
	var menu: Dictionary = await _result({"cmd": "ui"})
	_check(menu.get("scene", "") == "MainMenu", "ui mostra o menu")
	var intro: Node = current_scene.get_intro()
	if intro != null:
		intro.queue_free()
		await process_frame
	var out: Dictionary = await _result({"cmd": "state"})
	_check(out.get("in_world", true) == false, "fora do mundo no menu")
	await _result({"cmd": "click_ui", "path": str(current_scene.get_node("%AloneButton").get_path())})
	await _result({"cmd": "wait", "seconds": 3})
	var before: Dictionary = await _result({"cmd": "state"})
	_check(before.get("in_world", false), "click_ui abriu o mundo")
	for key: String in ["position", "look", "health", "hunger", "thirst", "stamina", "weight", "level",
			"dead", "mounted", "equipped", "inventory", "nearby"]:
		_check(before.has(key), "state tem " + key)
	_check(not before.get("nearby", []).is_empty(), "há coisas perto")
	print("  perto: ", before.get("nearby", []).slice(0, 3))

	await _result({"cmd": "move", "x": 0, "y": 1, "seconds": 1})
	var after: Dictionary = await _result({"cmd": "state"})
	var walked := _position(before).distance_to(_position(after))
	_check(walked > 2.0 and walked < 6.0, "move de 1 s andou %.2f m" % walked)
	await _result({"cmd": "wait", "seconds": 0.5})
	var rest: Dictionary = await _result({"cmd": "state"})
	await _result({"cmd": "wait", "seconds": 0.5})
	var still: Dictionary = await _result({"cmd": "state"})
	_check(_position(rest).distance_to(_position(still)) < 0.05, "soltou as teclas ao fim")

	await _result({"cmd": "press", "action": "jump"})
	var top := _position(still).y
	for i in 5:
		await _result({"cmd": "wait", "seconds": 0.08})
		var air: Dictionary = await _result({"cmd": "state", "limit": 0})
		top = maxf(top, _position(air).y)
	await _result({"cmd": "release", "action": "jump"})
	_check(top - _position(still).y > 0.3, "pulo subiu %.2f m" % (top - _position(still).y))

	await _result({"cmd": "wait", "seconds": 1})
	var yaw: float = (await _result({"cmd": "state", "limit": 0}))["look"]["yaw"]
	var looked: Dictionary = await _result({"cmd": "look", "yaw": 45, "pitch": 5})
	var turned := wrapf(looked.get("yaw", 0.0) - yaw, -180.0, 180.0)
	_check(absf(turned - 45.0) < 1.5, "look girou %.1f graus" % turned)

	# Posicionando uma construção a mira segue livre (o jogador de verdade gira a câmera).
	var player := get_first_node_in_group(&"players")
	var kit: Resource = load("res://data/itens/kit_sleeping_bag.tres")
	player.inventory.add_item(kit, 1)
	player.builder.start_placement(kit)
	_check(player.builder.is_placing() and player.is_ui_busy(), "posicionando uma construção")
	var placing: Dictionary = await _result({"cmd": "look", "yaw": -30, "pitch": 0})
	var back := wrapf(placing.get("yaw", 0.0) - looked.get("yaw", 0.0), -180.0, 180.0)
	_check(absf(back + 30.0) < 1.5, "look posicionando girou %.1f graus" % back)
	_check(player.builder.is_placing(), "look não cancela o posicionamento")
	player.builder.cancel_placement()

	# Abrir o inventário passa pelo _unhandled_input do HUD.
	await _result({"cmd": "tap", "action": "toggle_inventory"})
	var open: Dictionary = await _result({"cmd": "ui"})
	_check(open.get("menu_open", false), "inventário abriu: %s" % str(open.get("panels")))
	await _result({"cmd": "tap", "action": "toggle_inventory"})
	var closed: Dictionary = await _result({"cmd": "ui"})
	_check(not closed.get("menu_open", true), "inventário fechou")

	var actions: Dictionary = await _result({"cmd": "actions"})
	_check(actions.get("actions", []).has("attack"), "actions lista attack")
	var shot: Dictionary = await _ask({"cmd": "screenshot", "path": "C:/x.png"})
	_check(shot.get("ok", true) == false, "screenshot recusado em headless")
	var unknown: Dictionary = await _ask({"cmd": "nada"})
	_check(unknown.get("ok", true) == false, "comando desconhecido recusado")

	_peer.put_data("GET / HTTP/1.1\n".to_utf8_buffer())
	for i in 60:
		_peer.poll()
		if _peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			break
		# A resposta de erro chega antes do fim da conexão: lê para o poll ver o fechamento.
		if _peer.get_available_bytes() > 0:
			_peer.get_data(_peer.get_available_bytes())
		_peer.poll()
		await process_frame
	_check(_peer.get_status() != StreamPeerTCP.STATUS_CONNECTED, "linha que não é JSON derruba a conexão")


func _position(state: Dictionary) -> Vector3:
	var p: Dictionary = state["position"]
	return Vector3(p["x"], p["y"], p["z"])
