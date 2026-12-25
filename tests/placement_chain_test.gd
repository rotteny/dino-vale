extends SceneTree
## Instalação em sequência (bloco 240): confirmar não sai do modo enquanto houver cópia na mochila;
## giro mantido; Esc para sem gastar; recusa (local ou do host) não sai; dica com a contagem;
## anéis de alcance e o "Instalar" único, que conta a mochila e a bancada de origem (bloco 241).
## godot --headless --fixed-fps 60 --path <worktree> -s tests/placement_chain_test.gd
## (use APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados.)

const ErrorCounter = preload("res://tests/error_counter.gd")
## Linha da grade livre de objetos do mapa de teste.
const ROW: int = 20

var _checks: int = 0
var _fails: int = 0
var _errors := ErrorCounter.new()
var _world: Node3D
var _player: Player
var _builder: Builder
var _exhausted: int = 0


func _initialize() -> void:
	OS.add_logger(_errors)
	_run()


func _run() -> void:
	await process_frame
	await _open_world()
	await _floors()
	await _walls()
	await _cancel()
	await _refusal()
	await _single()
	await _furniture()
	await _bench()
	root.get_node("Network").leave()
	await _frames(20)
	_check(_errors.count == 0, "sem erros de script (%d)" % _errors.count)
	print("FINAL checks=%d fails=%d" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
	print("ok: " if ok else "FALHA: ", what)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame


func _open_world() -> void:
	change_scene_to_file("res://scenes/ui/main_menu.tscn")
	for i in 20:
		await process_frame
	current_scene.get_node("%TestWorldCheck").button_pressed = true
	current_scene.get_node("%AloneButton").pressed.emit()
	await _frames(30)
	for i in 600:
		if root.get_node_or_null("LoadingScreen") == null or not (root.get_node("LoadingScreen/Root") as Control).is_visible_in_tree():
			break
		await process_frame
	_world = current_scene as Node3D
	for node: Node in _world.get_node("Dinos").get_children():
		node.free()
	_player = get_first_node_in_group(&"players") as Player
	_player.progress.level = 100
	_builder = _player.builder
	_builder.placement_exhausted.connect(func() -> void: _exhausted += 1)
	await _frames(3)


func _item(id: String) -> ItemData:
	return Catalog.find_item(StringName(id))


func _have(id: String) -> int:
	return _player.inventory.get_amount(_item(id))


func _give(id: String, amount: int) -> void:
	_player.inventory.add_item(_item(id), amount)


func _clear(id: String) -> void:
	if _have(id) > 0:
		_player.inventory.spend({_item(id): _have(id)} as Dictionary[ItemData, int])


func _pieces(kit_id: String) -> Array[Structure]:
	var found: Array[Structure] = []
	for piece: Structure in get_nodes_in_group(StructureRules.GROUP):
		if not piece.is_queued_for_deletion() and String(piece.kit_id) == kit_id:
			found.append(piece)
	return found


func _stand_near(spot: Vector3) -> void:
	_player.global_position = Vector3(spot.x, 0.1, spot.z + 3.0)
	_player.velocity = Vector3.ZERO


## O ponto da borda norte da célula.
func _edge(x: int) -> Vector3:
	return StructureRules.cell_center(Vector2i(x, ROW)) + Vector3(0.0, 0.0, -0.9)


## Mira no ponto e confirma na hora (antes de o quadro seguinte mirar de novo).
func _place_at(spot: Vector3) -> void:
	_stand_near(spot)
	_builder.set_placement_spot(spot)
	_builder.confirm_placement()
	await _frames(3)


func _press(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	_builder._input(event)


func _hint() -> String:
	var label := current_scene.get_node("PlayerHud").get("_build_hint_label") as Label
	return label.text if label.visible else ""


func _count_line(id: String, amount: int) -> String:
	return "%s x%d\n" % [tr(_item(id).name_key), amount]


func _floors() -> void:
	print("-- fundações em sequência")
	_give("kit_wood_floor", 6)
	_builder.start_placement(_item("kit_wood_floor"))
	_check(_hint().begins_with(_count_line("kit_wood_floor", 6)), "dica mostra 6 fundações: %s" % _hint().get_slice("\n", 0))
	for x in range(10, 16):
		await _place_at(StructureRules.cell_center(Vector2i(x, ROW)))
	_check(_pieces("kit_wood_floor").size() == 6 and not _builder.is_placing() and _exhausted == 1,
			"6 fundações seguidas, sai sozinho e avisa uma vez (%d)" % _pieces("kit_wood_floor").size())


func _walls() -> void:
	print("-- 3 paredes, giro mantido")
	_exhausted = 0
	_give("kit_wood_wall", 3)
	_builder.start_placement(_item("kit_wood_wall"))
	_press(&"build_rotate_right")
	_press(&"build_rotate_right")
	var yaw := _builder.get_yaw_degrees()
	_check(is_equal_approx(yaw, 180.0), "girou 180 graus")
	for i in 3:
		await _place_at(_edge(10 + i))
		if i < 2:
			_check(_builder.is_placing() and _builder.get_placing_kit() == _item("kit_wood_wall") \
					and _builder.get_yaw_degrees() == yaw and _builder.get_ghost() != null,
					"depois da parede %d continua, mesmo item e giro" % (i + 1))
			_check(_hint().begins_with(_count_line("kit_wood_wall", 2 - i)), "contagem: %s" % _hint().get_slice("\n", 0))
	var walls := _pieces("kit_wood_wall")
	_check(walls.size() == 3 and _have("kit_wood_wall") == 0, "3 paredes instaladas sem reabrir nada")
	_check(walls.size() == 3 and is_equal_approx(walls[0].rotation.y, walls[2].rotation.y), "as 3 com o mesmo giro")
	_check(not _builder.is_placing() and _hint().is_empty() and _exhausted == 1, "sai sozinho e avisa")


func _cancel() -> void:
	print("-- Esc no meio")
	_exhausted = 0
	_give("kit_wood_wall", 3)
	_builder.start_placement(_item("kit_wood_wall"))
	await _place_at(_edge(13))
	var escape := InputEventKey.new()
	escape.physical_keycode = KEY_ESCAPE
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	_builder._input(escape)
	await _frames(2)
	_check(not _builder.is_placing() and _have("kit_wood_wall") == 2 and _exhausted == 0, "Esc para e mantém 2 na mochila")
	_clear("kit_wood_wall")


func _refusal() -> void:
	print("-- recusa não sai")
	var taken := StructureRules.cell_center(Vector2i(10, ROW))
	var free := StructureRules.cell_center(Vector2i(16, ROW))
	_give("kit_wood_floor", 3)
	_builder.start_placement(_item("kit_wood_floor"))
	await _place_at(taken)
	_check(_builder.is_placing() and _have("kit_wood_floor") == 3, "prévia vermelha (lugar ocupado): não gasta nem sai")
	# A prévia está verde, mas outro pedido ocupa o lugar antes: quem hospeda recusa.
	var reasons: Array[String] = []
	var record := func(key: String) -> void: reasons.append(key)
	_builder.build_failed.connect(record)
	_stand_near(free)
	_builder.set_placement_spot(free)
	_check(_builder.is_placement_ok(), "célula livre antes")
	_builder.call("_request_build", &"kit_wood_floor", free, 0.0, StructureRules.RISE_DEFAULT)
	_builder.confirm_placement()
	_check(not reasons.is_empty() and _builder.is_placing() and _have("kit_wood_floor") == 2,
			"recusa do host: continua no modo com 2 (%s)" % [reasons])
	_builder.build_failed.disconnect(record)
	_builder.cancel_placement()
	_clear("kit_wood_floor")


func _single() -> void:
	print("-- uma cópia só")
	_exhausted = 0
	_give("kit_wood_wall", 1)
	_builder.start_placement(_item("kit_wood_wall"))
	await _place_at(_edge(14))
	_check(not _builder.is_placing() and _exhausted == 0, "uma peça: sai sem aviso")


func _furniture() -> void:
	print("-- móvel com giro e anéis de alcance")
	var id := ""
	for item: ItemData in Catalog.get_items():
		if item.is_kit() and not item.placement_range_group.is_empty() and item.placement_range_hint > 0.0 \
				and not item.requires_foundation and item.min_foundation_tier == 0 and item.grid_piece == &"":
			id = String(item.id)
			break
	_check(not id.is_empty(), "há kit com alcance (%s)" % id)
	_give(id, 2)
	_builder.start_placement(_item(id))
	for i in 3:
		_press(&"build_rotate_right")
	var rings := _builder.get_built_range_rings().size()
	await _place_at(Vector3(52.0, 0.0, 52.0))
	await _frames(3)
	_check(_builder.is_placing() and is_equal_approx(_builder.get_yaw_degrees(), 45.0) \
			and is_equal_approx(_builder.get_ghost().rotation.y, deg_to_rad(45.0)), "giro de 45 graus mantido")
	_check(_builder.get_built_range_rings().size() == rings + 1, "o instalado ganha anel de alcance")
	await _place_at(Vector3(58.0, 0.0, 52.0))
	_check(not _builder.is_placing() and _have(id) == 0, "segundo móvel instalado e sai")


func _bench() -> void:
	print("-- Instalar da bancada")
	_world.call("_on_structure_built", _item("kit_rustic_workbench").placed_scene, Vector3(30.0, 0.0, 30.0), 0.0, 0.0, {}, _player)
	var bench := _world.get_node("Structures").get_child(-1) as CraftingStation
	var panel := current_scene.get_node("PlayerHud").find_children("*", "BenchPanel", true, false)[0] as BenchPanel
	# Sai do instante "ocupado" depois do último posicionamento (contado em tempo real).
	OS.delay_msec(Builder.AFTERGLOW_MSEC + 50)
	var id := "kit_wood_floor"
	var kit := _item(id)

	# 1 cópia, só na bancada: instala, gasta dela e sai.
	_exhausted = 0
	await _open(bench)
	bench.storage.deposit(kit, 1)
	panel.call("_on_install_pressed", kit)
	await _frames(2)
	_check(_builder.is_placing() and _have(id) == 0 and bench.storage.get_amount(kit) == 1, "nada vai para a mochila antes de instalar")
	await _place_from(bench, _edge_of(bench, 0))
	_check(not _builder.is_placing() and bench.storage.get_amount(kit) == 0 and _exhausted == 0, "1 cópia: instala da bancada e sai")

	# Várias: 1 na mochila e 2 na bancada; a mochila sai primeiro.
	await _open(bench)
	_give(id, 1)
	bench.storage.deposit(kit, 2)
	panel.call("_on_install_pressed", kit)
	await _frames(2)
	_check(_hint().begins_with(_count_line(id, 3)), "dica conta mochila e bancada: %s" % _hint().get_slice("\n", 0))
	await _place_from(bench, _edge_of(bench, 1))
	_check(_have(id) == 0 and bench.storage.get_amount(kit) == 2 and _builder.is_placing(), "gasta a mochila primeiro")
	await _place_from(bench, _edge_of(bench, 2))
	_check(bench.storage.get_amount(kit) == 1 and _builder.is_placing(), "depois a bancada")
	await _place_from(bench, _edge_of(bench, 3))
	_check(bench.storage.get_amount(kit) == 0 and not _builder.is_placing() and _exhausted == 1, "acaba e sai")

	# Longe da bancada: conta só a mochila.
	_exhausted = 0
	await _open(bench)
	_give(id, 1)
	bench.storage.deposit(kit, 2)
	panel.call("_on_install_pressed", kit)
	_player.place_at(bench.global_position + Vector3(0.0, 0.1, 12.0))
	await _frames(3)
	_check(_builder.get_copies() == 1 and _hint().begins_with(_count_line(id, 1)), "longe: só a mochila")
	_player.place_at(bench.global_position + Vector3(0.0, 0.1, 1.8))
	await _frames(3)
	_check(_builder.get_copies() == 3, "de volta, conta a bancada de novo")
	_builder.cancel_placement()
	_check(_have(id) == 1 and bench.storage.get_amount(kit) == 2, "Esc não gasta nada")

	# Última da mochila gasta longe da bancada: sai e avisa onde está o resto.
	var reasons: Array[String] = []
	var record := func(key: String) -> void: reasons.append(key)
	_builder.build_failed.connect(record)
	await _open(bench)
	panel.call("_on_install_pressed", kit)
	_player.place_at(bench.global_position + Vector3(0.0, 0.1, 12.0))
	await _frames(3)
	_clear(id)
	await _frames(2)
	_check(not _builder.is_placing() and reasons == ["NOTICE_BENCH_KITS_FAR"], "longe e sem mochila: sai e avisa %s" % [reasons])
	# Quem hospeda recusa bancada longe ou inventada.
	var spot := _player.global_position + Vector3(0.0, 0.0, -3.0)
	for path: String in [String(bench.get_path()), "/root/nada", "x".repeat(500)]:
		_builder.call("_request_build", kit.id, spot, 0.0, StructureRules.RISE_DEFAULT, false, path)
	_check(bench.storage.get_amount(kit) == 2, "pedido longe ou forjado não mexe na bancada")
	_builder.build_failed.disconnect(record)
	_give(id, 1)

	# Bancada removida no meio: sobra a mochila.
	await _open(bench)
	panel.call("_on_install_pressed", kit)
	bench.get_parent().remove_child(bench)
	bench.queue_free()
	await _frames(3)
	_check(_builder.is_placing() and _builder.get_copies() == 1, "sem a bancada, conta a mochila")
	_builder.cancel_placement()
	_clear(id)


func _open(bench: CraftingStation) -> void:
	OS.delay_msec(Builder.AFTERGLOW_MSEC + 50)
	_player.place_at(bench.global_position + Vector3(0.0, 0.1, 1.8))
	await _frames(3)
	(bench.find_children("*", "StationInteraction", true, false)[0] as StationInteraction).interact(_player)
	await _frames(3)


## O meio de uma célula livre perto da bancada.
func _edge_of(bench: CraftingStation, index: int) -> Vector3:
	var cell := StructureRules.cell_of(bench.global_position) + Vector2i(index - 1, -2)
	return StructureRules.cell_center(cell)


## Como _place_at, mas sem sair do alcance da bancada.
func _place_from(bench: CraftingStation, spot: Vector3) -> void:
	_player.global_position = Vector3(bench.global_position.x, 0.1, bench.global_position.z - 1.8)
	_player.velocity = Vector3.ZERO
	_builder.set_placement_spot(spot)
	_builder.confirm_placement()
	await _frames(3)
