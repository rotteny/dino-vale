extends Node
## Ponte para uma IA jogar como um jogador (playtest automático).
##
## Só liga em build de depuração E com `-- --bot-port=NNNN`. Fora disso não abre porta e não processa
## nada. Escuta apenas em 127.0.0.1, um cliente por vez, um JSON por linha.
## A entrada é injetada como eventos (Input.parse_input_event): o jogo a trata como teclado/controle.
## Lista de comandos em tools/bot/README.md.

const PORT_ARGUMENT: String = "--bot-port="
const LOOPBACK: String = "127.0.0.1"
const MIN_PORT: int = 1024
const MAX_PORT: int = 65535
const MAX_LINE_BYTES: int = 65536
const MAX_QUEUE: int = 64
const MAX_SECONDS: float = 120.0
const MAX_FRAMES: int = 7200
const TAP_PHYSICS_FRAMES: int = 3
const NEARBY_RADIUS: float = 40.0
const NEARBY_LIMIT: int = 20
const MAX_UI_ENTRIES: int = 80
const LOOK_TIMEOUT_SECONDS: float = 10.0
const LOOK_TOLERANCE: float = 0.5

var _server: TCPServer
var _client: StreamPeerTCP
var _buffer := PackedByteArray()
var _queue: Array[Dictionary] = []
var _busy: bool = false
## Muda quando o cliente cai: os comandos demorados em andamento param.
var _session: int = 0
## Ações que a ponte mantém apertadas, com a força de cada uma.
var _held: Dictionary[StringName, float] = {}


func _ready() -> void:
	set_process(false)
	var port := _read_port()
	if port == 0:
		return
	var server := TCPServer.new()
	var error := server.listen(port, LOOPBACK)
	if error != OK:
		push_warning("BotBridge: não foi possível escutar na porta %d (erro %d)." % [port, error])
		return
	_server = server
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(true)
	print("BotBridge: escutando em %s:%d" % [LOOPBACK, port])


func _process(_delta: float) -> void:
	_poll_connection()
	if _client != null and not _busy and not _queue.is_empty():
		_run(_queue.pop_front())


func is_listening() -> bool:
	return _server != null and _server.is_listening()


func _read_port() -> int:
	if not OS.is_debug_build():
		return 0
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(PORT_ARGUMENT):
			var port := int(argument.trim_prefix(PORT_ARGUMENT))
			return port if port >= MIN_PORT and port <= MAX_PORT else 0
	return 0


# Conexão

func _poll_connection() -> void:
	if _server.is_connection_available():
		var incoming := _server.take_connection()
		if _client == null:
			_client = incoming
		else:
			incoming.disconnect_from_host()
	if _client == null:
		return
	_client.poll()
	if _client.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		_drop_client()
		return
	var available := _client.get_available_bytes()
	if available > 0:
		var received: Array = _client.get_data(available)
		if received[0] == OK:
			_buffer.append_array(received[1])
			_parse_lines()


func _parse_lines() -> void:
	var end := _buffer.find(10)
	while end >= 0:
		var line := _buffer.slice(0, end).get_string_from_utf8().strip_edges()
		_buffer = _buffer.slice(end + 1)
		if not line.is_empty():
			var json := JSON.new()
			# Linha que não é um objeto JSON derruba a conexão: uma página web que tente
			# falar HTTP com a porta cai já na primeira linha.
			if json.parse(line) != OK or not json.data is Dictionary or _queue.size() >= MAX_QUEUE:
				_reply(null, false, "linha inválida ou fila cheia")
				_drop_client()
				return
			_queue.append(json.data)
		end = _buffer.find(10)
	if _buffer.size() > MAX_LINE_BYTES:
		_drop_client()


func _drop_client() -> void:
	if _client != null:
		_client.disconnect_from_host()
	_client = null
	_buffer.clear()
	_queue.clear()
	_session += 1
	_release_all()


func _reply(id: Variant, ok: bool, payload: Variant) -> void:
	if _client == null:
		return
	# O JSON lido traz todo número como float: devolve o id inteiro como veio.
	if id is float and id == floorf(id):
		id = int(id)
	var message: Dictionary = {"id": id, "ok": ok}
	message["result" if ok else "error"] = payload
	_client.put_data((JSON.stringify(message) + "\n").to_utf8_buffer())


# Comandos

## Cada comando devolve um Dictionary; a chave "error" indica falha.
func _run(request: Dictionary) -> void:
	_busy = true
	var session := _session
	var result: Dictionary = await _dispatch(request)
	if session == _session:
		if result.has("error"):
			_reply(request.get("id"), false, result["error"])
		else:
			_reply(request.get("id"), true, result)
		if str(request.get("cmd", "")) == "quit":
			_quit()
	_busy = false


func _dispatch(request: Dictionary) -> Dictionary:
	match str(request.get("cmd", "")):
		"actions":
			var names: Array[String] = []
			for action: StringName in InputMap.get_actions():
				names.append(String(action))
			return {"actions": names}
		"press":
			return await _press_command(request)
		"release":
			var released := _action_of(request)
			if released == &"":
				return _fail("ação desconhecida")
			_release(released)
			await get_tree().physics_frame
			return {}
		"tap":
			var tapped := _action_of(request)
			if tapped == &"":
				return _fail("ação desconhecida")
			return await _hold_actions({tapped: _strength_of(request)}, TAP_PHYSICS_FRAMES)
		"hold":
			var held := _action_of(request)
			if held == &"":
				return _fail("ação desconhecida")
			return await _hold_actions({held: _strength_of(request)}, _physics_frames_of(request))
		"move":
			return await _move(request)
		"look":
			return await _look(request)
		"wait":
			return await _wait(request)
		"state":
			return _state(request)
		"screenshot":
			return await _screenshot(request)
		"ui":
			return _ui()
		"click_ui":
			return await _click_ui(request)
		"quit":
			return {}
		_:
			return _fail("comando desconhecido")


func _fail(reason: String) -> Dictionary:
	return {"error": reason}


func _number(request: Dictionary, key: String, fallback: float) -> float:
	var value: Variant = request.get(key, fallback)
	if not (value is float or value is int) or not is_finite(float(value)):
		return fallback
	return float(value)


func _action_of(request: Dictionary) -> StringName:
	var action := StringName(str(request.get("action", "")))
	return action if InputMap.has_action(action) else &""


func _strength_of(request: Dictionary) -> float:
	return clampf(_number(request, "strength", 1.0), 0.0, 1.0)


func _physics_frames_of(request: Dictionary) -> int:
	var seconds := clampf(_number(request, "seconds", 0.0), 0.0, MAX_SECONDS)
	return maxi(1, roundi(seconds * Engine.physics_ticks_per_second))


func _press_command(request: Dictionary) -> Dictionary:
	var action := _action_of(request)
	if action == &"":
		return _fail("ação desconhecida")
	_press(action, _strength_of(request))
	await get_tree().physics_frame
	return {}


func _press(action: StringName, strength: float) -> void:
	_held[action] = strength
	_send_action(action, true, strength)


func _release(action: StringName) -> void:
	_held.erase(action)
	_send_action(action, false, 0.0)


func _release_all() -> void:
	for action: StringName in _held.keys():
		_release(action)


func _send_action(action: StringName, pressed: bool, strength: float) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	event.strength = strength
	_send_event(event)


## O flush entrega o evento já neste quadro, com ou sem foco na janela.
func _send_event(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _hold_actions(actions: Dictionary, frames: int) -> Dictionary:
	var session := _session
	for action: StringName in actions:
		_press(action, actions[action])
	for i: int in frames:
		await get_tree().physics_frame
		if session != _session:
			return {}
		# Ao perder o foco, a Godot solta tudo o que estava apertado: aperta de novo.
		for action: StringName in actions:
			if not Input.is_action_pressed(action):
				_press(action, actions[action])
	# O quadro do último passo de física ainda vai rodar: solta só depois dele.
	await get_tree().process_frame
	for action: StringName in actions:
		_release(action)
	await get_tree().physics_frame
	return {"physics_frames": frames}


## x: direita é positivo; y: frente é positivo. O módulo (até 1) é a inclinação do analógico.
func _move(request: Dictionary) -> Dictionary:
	var direction := Vector2(_number(request, "x", 0.0), _number(request, "y", 0.0)).limit_length(1.0)
	var actions: Dictionary = {}
	if not direction.is_zero_approx():
		var raw := _past_deadzone(direction, &"move_forward")
		if not is_zero_approx(raw.x):
			actions[&"move_right" if raw.x > 0.0 else &"move_left"] = absf(raw.x)
		if not is_zero_approx(raw.y):
			actions[&"move_forward" if raw.y > 0.0 else &"move_back"] = absf(raw.y)
	if request.get("sprint", false) == true:
		actions[&"sprint"] = 1.0
	return await _hold_actions(actions, _physics_frames_of(request))


## Compensa a zona morta que o Input.get_vector aplica.
func _past_deadzone(direction: Vector2, action: StringName) -> Vector2:
	var deadzone := InputMap.action_get_deadzone(action)
	var length := minf(direction.length(), 1.0)
	return direction.normalized() * (deadzone + (1.0 - deadzone) * length)


## yaw positivo olha para a direita, pitch positivo olha para cima (graus, relativos).
func _look(request: Dictionary) -> Dictionary:
	var player := _local_player()
	if player == null:
		return _fail("fora do mundo")
	var rig := _camera_of(player)
	var wanted := Vector2(_number(request, "yaw", 0.0), _number(request, "pitch", 0.0))
	# Posicionando uma construção o jogador real segue girando a câmera: só menu e morte impedem.
	if player.is_menu_open() or player.is_dead():
		return _fail("há um menu aberto ou o jogador está morto")
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := InputEventMouseMotion.new()
		motion.screen_relative = Vector2(wanted.x, -wanted.y) / rig.mouse_sensitivity
		motion.relative = motion.screen_relative
		_send_event(motion)
		await get_tree().process_frame
		await get_tree().process_frame
	else:
		await _look_with_stick(rig, wanted)
	if not is_instance_valid(rig):
		return _fail("fora do mundo")
	var angles := _camera_angles(rig)
	return {"yaw": snappedf(angles.x, 0.1), "pitch": snappedf(angles.y, 0.1)}


## Sem o mouse preso (headless), gira pelas ações do analógico direito.
func _look_with_stick(rig: CameraRig, wanted: Vector2) -> void:
	var session := _session
	var remaining := wanted
	var previous := _camera_angles(rig)
	var elapsed := 0.0
	var stuck := 0
	while elapsed < LOOK_TIMEOUT_SECONDS and remaining.length() > LOOK_TOLERANCE and stuck < 5:
		var delta := get_process_delta_time()
		var push := Vector2(remaining.x, -remaining.y) / maxf(rig.stick_speed * delta, 0.001)
		var raw := _past_deadzone(push.limit_length(1.0), &"look_left")
		_press_axis(&"look_left", &"look_right", raw.x)
		_press_axis(&"look_up", &"look_down", raw.y)
		await get_tree().process_frame
		if session != _session or not is_instance_valid(rig):
			break
		elapsed += delta
		var now := _camera_angles(rig)
		var turned := Vector2(wrapf(now.x - previous.x, -180.0, 180.0), now.y - previous.y)
		previous = now
		remaining -= turned
		stuck = stuck + 1 if turned.length() < 0.01 else 0
	for action: StringName in [&"look_left", &"look_right", &"look_up", &"look_down"]:
		if _held.has(action):
			_release(action)


func _press_axis(negative: StringName, positive: StringName, value: float) -> void:
	var wanted := positive if value > 0.0 else negative
	var other := negative if value > 0.0 else positive
	if _held.has(other):
		_release(other)
	if is_zero_approx(value):
		if _held.has(wanted):
			_release(wanted)
		return
	_press(wanted, minf(absf(value), 1.0))


func _wait(request: Dictionary) -> Dictionary:
	var session := _session
	if request.has("frames"):
		var frames := clampi(int(_number(request, "frames", 1.0)), 1, MAX_FRAMES)
		for i: int in frames:
			await get_tree().process_frame
			if session != _session:
				break
		return {}
	for i: int in _physics_frames_of(request):
		await get_tree().physics_frame
		if session != _session:
			break
	return {}


func _screenshot(request: Dictionary) -> Dictionary:
	if DisplayServer.get_name() == "headless":
		return _fail("sem janela (headless): não há o que fotografar")
	var path := str(request.get("path", ""))
	if not path.is_absolute_path() or path.get_extension().to_lower() != "png":
		return _fail("path precisa ser absoluto e terminar em .png")
	await RenderingServer.frame_post_draw
	var error := get_viewport().get_texture().get_image().save_png(path)
	if error != OK:
		return _fail("falha ao salvar (erro %d)" % error)
	return {"path": path}


func _quit() -> void:
	_release_all()
	# Mesmo aviso de fechar a janela: o mundo salva antes de sair.
	get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
	get_tree().quit()


# Estado (só leitura, direto de onde o jogo já guarda)

func _local_player() -> Player:
	for node: Node in get_tree().get_nodes_in_group(Player.PLAYERS_GROUP):
		if node is Player and node.is_multiplayer_authority():
			return node
	return null


func _camera_of(player: Player) -> CameraRig:
	return player.get_node("CameraRig") as CameraRig


## x = yaw (positivo para a direita), y = pitch (positivo para cima), em graus.
func _camera_angles(rig: CameraRig) -> Vector2:
	var forward := rig.get_forward()
	return Vector2(rad_to_deg(atan2(forward.x, -forward.z)), rad_to_deg(asin(clampf(forward.y, -1.0, 1.0))))


func _state(request: Dictionary) -> Dictionary:
	var player := _local_player()
	if player == null:
		return {"in_world": false}
	var rig := _camera_of(player)
	var angles := _camera_angles(rig)
	var inventory: Array[Dictionary] = []
	var items := player.inventory.get_items()
	for item: ItemData in items:
		inventory.append({"id": String(item.id), "amount": items[item]})
	var hotbar: Array[String] = []
	for slot: int in Hotbar.SLOT_COUNT:
		var slot_item := player.hotbar.get_slot_item(slot)
		hotbar.append(String(slot_item.id) if slot_item != null else "")
	var mounted: Variant = null
	var mount := player.rider.get_mount()
	if mount != null:
		mounted = {"id": str(mount.get_instance_id()), "species": String(mount.species.id)}
	var target := player.interactor.get_target()
	var radius := clampf(_number(request, "radius", NEARBY_RADIUS), 0.0, 500.0)
	var limit := clampi(int(_number(request, "limit", NEARBY_LIMIT)), 0, 200)
	return {
		"in_world": true,
		"position": _vector(player.global_position),
		"look": {"yaw": snappedf(angles.x, 0.1), "pitch": snappedf(angles.y, 0.1)},
		"health": {"current": snappedf(player.health.get_health(), 0.1), "max": player.health.max_health},
		"dead": player.is_dead(),
		"hunger": snappedf(player.needs.hunger, 0.1),
		"thirst": snappedf(player.needs.thirst, 0.1),
		"stamina": {"current": snappedf(player.stamina.get_stamina(), 0.1), "max": player.stamina.max_stamina},
		"weight": {
			"current": snappedf(player.inventory.get_weight(), 0.1),
			"max": player.inventory.max_weight,
		},
		"level": player.progress.level,
		"xp": player.progress.xp,
		"menu_open": player.is_menu_open(),
		"mounted": mounted,
		"equipped": String(player.hotbar.equipped_id),
		"selected_slot": player.hotbar.selected_slot,
		"hotbar": hotbar,
		"inventory": inventory,
		"interact_prompt": tr(target.get_prompt()) if is_instance_valid(target) else "",
		"nearby": _nearby(player, rig, radius, limit),
	}


func _vector(value: Vector3) -> Dictionary:
	return {"x": snappedf(value.x, 0.01), "y": snappedf(value.y, 0.01), "z": snappedf(value.z, 0.01)}


func _nearby(player: Player, rig: CameraRig, radius: float, limit: int) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var forward := rig.get_forward()
	forward.y = 0.0
	forward = forward.normalized()
	var right := forward.cross(Vector3.UP)
	var pending: Array[Node] = [get_tree().current_scene]
	while not pending.is_empty():
		var node: Node = pending.pop_back()
		if node == null or node == player:
			continue
		if node is Node3D and _is_thing(node):
			var thing := node as Node3D
			var offset := thing.global_position - player.global_position
			if thing.is_visible_in_tree() and offset.length() <= radius:
				var entry := _describe(thing)
				if not entry.is_empty():
					entry["id"] = str(thing.get_instance_id())
					entry["distance"] = snappedf(offset.length(), 0.01)
					entry["bearing"] = snappedf(rad_to_deg(atan2(offset.dot(right), offset.dot(forward))), 0.1)
					found.append(entry)
			continue
		pending.append_array(node.get_children())
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["distance"] < b["distance"])
	return found.slice(0, limit)


func _is_thing(node: Node) -> bool:
	return (
		node is Dino or node is Player or node is ResourceNode or node is Structure
		or node is Interactable or node is FertileEgg or node is Nest
	)


func _describe(node: Node3D) -> Dictionary:
	if node is Dino:
		var dino := node as Dino
		var tamed := dino.taming.is_tamed()
		return {
			"type": "carcass" if dino.get_state() == Dino.State.DEAD else "dino",
			"name": String(dino.species.id),
			"tamed": tamed,
			"owner": dino.taming.get_owner_name() if tamed else "",
			"ai": String(Dino.State.find_key(dino.get_state())),
			"level": dino.genes.get_level(),
			"health": {"current": snappedf(dino.health.get_health(), 0.1), "max": dino.health.max_health},
		}
	if node is Player:
		var other := node as Player
		return {"type": "player", "name": other.player_name, "health": {"current": other.health.get_health()}}
	if node is Pickup:
		var pickup := node as Pickup
		if pickup.item == null:
			return {}
		return {"type": "item", "name": String(pickup.item.id), "amount": pickup.amount}
	var kind := node.scene_file_path.get_file().get_basename()
	if kind.is_empty():
		kind = String((node.get_script() as Script).get_global_name()).to_snake_case()
	if node is ResourceNode:
		var resource := node as ResourceNode
		if not resource.is_harvestable():
			return {}
		return {"type": "resource", "name": kind, "reserve": resource.reserve}
	if node is Structure:
		var structure := node as Structure
		return {
			"type": "structure", "name": kind,
			"health": {"current": structure.health, "max": structure.max_health},
		}
	return {"type": "interactable", "name": kind}


# Telas e botões

func _ui_controls() -> Array[Control]:
	var controls: Array[Control] = []
	var pending: Array[Node] = [get_tree().root]
	while not pending.is_empty():
		var node: Node = pending.pop_back()
		if node is Control and (node as Control).is_visible_in_tree():
			controls.append(node as Control)
		var children := node.get_children()
		children.reverse()
		pending.append_array(children)
	return controls


func _text_of(control: Control) -> String:
	var text := ""
	if control is Button:
		text = (control as Button).text
	elif control is Label:
		text = (control as Label).text
	elif control is RichTextLabel:
		text = (control as RichTextLabel).get_parsed_text()
	elif control is LineEdit:
		text = (control as LineEdit).text
	return control.atr(text).strip_edges()


## Texto do controle ou, se ele não tem (slot, cartão), o dos filhos e a dica.
func _caption_of(control: Control) -> String:
	var text := _text_of(control)
	if not text.is_empty():
		return text
	var parts: PackedStringArray = []
	for child: Node in control.find_children("*", "Control", true, false):
		var child_text := _text_of(child as Control)
		if not child_text.is_empty():
			parts.append(child_text)
	if parts.is_empty() and not control.tooltip_text.is_empty():
		parts.append(control.atr(control.tooltip_text))
	return " | ".join(parts)


func _ui() -> Dictionary:
	var buttons: Array[Dictionary] = []
	var labels: Array[String] = []
	var panels: Array[String] = []
	var focused := ""
	for control: Control in _ui_controls():
		var script := control.get_script() as Script
		if script != null:
			var global_name := String(script.get_global_name())
			if global_name.ends_with("Panel") or global_name.ends_with("Screen") or global_name.ends_with("Menu"):
				panels.append(global_name)
		if control.has_focus():
			focused = String(control.get_path())
		if control is BaseButton or control.focus_mode == Control.FOCUS_ALL:
			if buttons.size() < MAX_UI_ENTRIES:
				buttons.append({
					"path": String(control.get_path()),
					"text": _caption_of(control),
					"class": control.get_class(),
					"disabled": control is BaseButton and (control as BaseButton).disabled,
					"focusable": control.focus_mode != Control.FOCUS_NONE,
				})
		elif control is Label or control is RichTextLabel:
			var text := _text_of(control)
			if not text.is_empty() and labels.size() < MAX_UI_ENTRIES:
				labels.append(text)
	var player := _local_player()
	var scene := get_tree().current_scene
	return {
		"scene": String(scene.name) if scene != null else "",
		"paused": get_tree().paused,
		"menu_open": player != null and player.is_menu_open(),
		"panels": panels,
		"focused": focused,
		"buttons": buttons,
		"labels": labels,
	}


## Acha por caminho, depois por texto igual, depois por trecho do texto.
func _find_control(request: Dictionary) -> Control:
	var path := str(request.get("path", ""))
	var text := str(request.get("text", "")).to_lower()
	var partial: Control = null
	for control: Control in _ui_controls():
		if not (control is BaseButton or control.focus_mode == Control.FOCUS_ALL):
			continue
		if not path.is_empty():
			if String(control.get_path()) == path:
				return control
			continue
		if text.is_empty():
			continue
		var caption := _caption_of(control).to_lower()
		if caption == text:
			return control
		if partial == null and caption.contains(text):
			partial = control
	return partial


func _click_ui(request: Dictionary) -> Dictionary:
	var control := _find_control(request)
	if control == null:
		return _fail("nenhum botão visível com esse texto ou caminho")
	if control is BaseButton and (control as BaseButton).disabled:
		return _fail("o botão está desabilitado")
	if control.focus_mode == Control.FOCUS_NONE:
		return _fail("o botão não recebe foco: um controle não alcança")
	var path := String(control.get_path())
	control.grab_focus()
	await get_tree().process_frame
	_press(&"ui_accept", 1.0)
	await get_tree().process_frame
	await get_tree().process_frame
	_release(&"ui_accept")
	await get_tree().process_frame
	await get_tree().process_frame
	return {"clicked": path}
