extends SceneTree
## Co-op de verdade: um host e um cliente headless (rode por tests/coop/run.sh).
## Blocos: spawn, steps (primeiros passos e reconexão), pickups, dodo, squeeze (cliente empurra
## dino pequeno), protection, fall (queda a
## pé, inclusive de um cliente que nunca manda o RPC), slopes (vulcão a passo e correndo, sem
## falso positivo), mounted (queda montado e desmontando no ar), storage (baú e bolsa do dino abertos
## pelos dois), machines e overrun (Rex correndo atropela o cliente).
## godot --headless --path <worktree> -s tests/coop/coop.gd -- --role=host|client --port=N
## O host pede e o cliente executa (funções c_*) pela ponte de h.gd.

const FLOOR_Y := 200.0
var H: Node
var net: Node
var role := ""
var port := 24600
var fails := 0
var checks := 0
var spot := Vector3(20, FLOOR_Y, -20)

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok: fails += 1
	print("ok: " if ok else "FALHA: ", what)

func info(what: String) -> void:
	print("info: ", what)

func frames(n: int) -> void:
	for i in n: await physics_frame

func secs(s: float) -> void:
	await create_timer(s).timeout

func world() -> Node:
	return current_scene

func ready_world() -> bool:
	var w := current_scene
	return w != null and w.has_method("is_play_ready") and w.is_play_ready()

func wait_world() -> bool:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 60000:
		await process_frame
		if ready_world(): return true
	return false

func me() -> Player:
	return world().get_node_or_null("Players/%d" % root.multiplayer.get_unique_id()) as Player

func add_platform() -> void:
	if world().has_node("TestFloor"): return
	var body := StaticBody3D.new()
	body.name = "TestFloor"
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	shape.shape = box
	body.add_child(shape)
	world().add_child(body)
	body.global_position = spot + Vector3.DOWN * 0.5

func _run() -> void:
	net = root.get_node("Network")
	for a in OS.get_cmdline_user_args():
		var p := a.trim_prefix("--").split("=", true, 1)
		if p[0] == "role": role = p[1]
		if p[0] == "port": port = int(p[1])
	H = (load(get_script().resource_path.get_base_dir() + "/h.gd") as GDScript).new()
	H.name = "H"
	H.runner = self
	root.add_child(H)
	if role == "host":
		await host_run()
	else:
		await client_run()

# ------------------------------------------------------------ cliente
func client_join() -> bool:
	net.player_name = "Ana"
	net.join("127.0.0.1", port)
	if not await wait_world():
		print("NOWORLD"); return false
	await secs(1.0)
	H.hello.rpc_id(1)
	return true

func client_run() -> void:
	await process_frame
	if not await client_join():
		quit(2); return
	await secs(600.0)
	quit(0)

func c_platform(_a: Array) -> Variant:
	add_platform()
	return true

func c_view(_a: Array) -> Variant:
	var p := me()
	return {"hp": p.health.get_health(), "max": p.health.max_health, "dead": p.is_dead(),
		"pos": p.global_position, "mounted": p.rider.is_mounted(), "floor": p.is_on_floor()}

func c_drop(a: Array) -> Variant:
	var height: float = a[0]
	var p := me()
	p.place_at(spot + Vector3.UP * height)
	var landed := false
	var t := Time.get_ticks_msec()
	await frames(3)
	while Time.get_ticks_msec() - t < 8000:
		await physics_frame
		if p.is_on_floor() and p.global_position.y < FLOOR_Y + 1.5:
			landed = true
			break
	await secs(0.6)
	return {"landed": landed, "hp": p.health.get_health(), "dead": p.is_dead()}

func c_place(a: Array) -> Variant:
	me().place_at(a[0])
	await secs(0.5)
	return true

## Cliente trapaceiro: move o corpo em queda livre pelas posições enviadas e nunca chama o RPC.
func c_silent_fall(a: Array) -> Variant:
	var p := me()
	p.set_physics_process(false)
	var from := spot + Vector3.UP * float(a[0])
	p.global_position = spot + Vector3.UP * 0.05
	p.net_position = p.global_position
	await frames(10)
	p.net_position = from
	p.global_position = from
	await frames(10)
	var gravity := p.get_gravity().length() * p.fall_gravity_scale
	var seconds := 0.0
	while p.net_position.y > FLOOR_Y:
		await physics_frame
		seconds += 1.0 / Engine.physics_ticks_per_second
		p.net_position.y = maxf(from.y - 0.5 * gravity * seconds * seconds, FLOOR_Y)
		p.global_position = p.net_position
	await secs(1.2)
	p.set_physics_process(true)
	return p.health.get_health()

## Anda (ou corre) encosta abaixo com os comandos de verdade, pulando de vez em quando.
func c_walk(a: Array) -> Variant:
	var p := me()
	p.place_at(a[0])
	await secs(1.5)
	var towards: Vector3 = a[1]
	var from := p.global_position
	p._camera_rig.global_rotation.y = atan2(-towards.x, -towards.z)
	Input.action_press("move_forward")
	if a[2]:
		Input.action_press("sprint")
	for i in int(float(a[3]) * Engine.physics_ticks_per_second):
		if a[4] and i % 90 == 45:
			Input.action_press("jump")
		elif i % 90 == 50:
			Input.action_release("jump")
		await physics_frame
	for action in ["move_forward", "sprint", "jump"]:
		Input.action_release(action)
	await secs(1.5)
	return {"down": from.y - p.global_position.y, "hp": p.health.get_health()}

func c_report(a: Array) -> Variant:
	me()._report_fall.rpc_id(1, a[0])
	await secs(0.4)
	return me().health.get_health()

func c_report_other(a: Array) -> Variant:
	world().get_node("Players/1")._report_fall.rpc_id(1, a[0])
	await secs(0.4)
	return true

func c_respawn(_a: Array) -> Variant:
	me().request_respawn(&"random")
	await secs(0.6)
	var p := me()
	return {"dead": p.is_dead(), "pos": p.global_position, "hp": p.health.get_health()}

func c_hit(_a: Array) -> Variant:
	me().melee_attack._request_hit.rpc_id(1, Vector3.FORWARD)
	await secs(0.4)
	return true

func c_dismount(a: Array) -> Variant:
	var p := me()
	var t := Time.get_ticks_msec()
	while p.global_position.y < float(a[0]) + 2.0 and Time.get_ticks_msec() - t < 8000:
		await physics_frame
	info("cliente ve a queda a %.1f m" % (p.global_position.y - FLOOR_Y))
	while p.rider.is_mounted() and p.global_position.y > float(a[0]) and Time.get_ticks_msec() - t < 8000:
		await physics_frame
	var at := p.global_position.y - FLOOR_Y
	p.rider._request_dismount.rpc_id(1)
	await secs(3.5)
	return {"at": at, "hp": p.health.get_health(), "mounted": p.rider.is_mounted(), "y": p.global_position.y - FLOOR_Y}

func c_interact(a: Array) -> Variant:
	var path := NodePath(a[0])
	me().interactor._request_interact.rpc_id(1, path)
	await secs(0.6)
	return true

func c_craft(a: Array) -> Variant:
	var recipes := Catalog.get_recipes()
	for i in recipes.size():
		if recipes[i].result_item.id == StringName(a[0]):
			me().get_node("Crafter")._request_craft.rpc_id(1, i)
			await secs(0.6)
			return true
	return false

func c_steps(_a: Array) -> Variant:
	var p := me()
	var cur := p.first_steps.get_current()
	return {"done": p.first_steps.get_save_data(), "synced": p.first_steps.is_synced(),
		"current": "" if cur == null else String(cur.id), "inv_red": p.inventory.get_amount(Catalog.get_item(&"red_berry")),
		"xp": p.progress.get_save_data()}

func c_inv(a: Array) -> Variant:
	return me().inventory.get_amount(Catalog.get_item(StringName(a[0])))

## Vida dos móveis e sacolinhas como o cliente os vê.
func c_furniture(_a: Array) -> Variant:
	var health := []
	for d: Durability in get_nodes_in_group(Durability.GROUP):
		health.append(d.health)
	var bags := []
	for bag: LootBag in get_nodes_in_group(LootBag.GROUP):
		if bag.debris_id != &"":
			bags.append(bag.get_prompt())
	return {"health": health, "bags": bags}

func c_repair(a: Array) -> Variant:
	var d := get_first_node_in_group(Durability.GROUP) as Durability
	if d == null:
		return false
	me().dismantler._request_repair.rpc_id(1, d.get_path(), int(a[0]))
	await secs(0.6)
	return true

## O que o cliente tem de um ovo do mundo: os valores das barrinhas e se elas aparecem.
func c_egg_bars(a: Array) -> Variant:
	var egg := world().get_node_or_null(a[0] as String) as FertileEgg
	if egg == null:
		return null
	return [egg.heat, egg.incubation, egg.integrity, egg.spoil_left, egg.spoil_by_integrity,
			egg.is_doomed, egg.are_bars_visible()]


func c_pickups(_a: Array) -> Variant:
	var out := {}
	for p: Node3D in world().get_node("Pickups").get_children():
		if not p.is_queued_for_deletion():
			out[String(p.name)] = [p.item.id, p.amount, p.global_position]
	return out

func c_dinos(_a: Array) -> Variant:
	var out := {}
	for d: Dino in world().get_node("Dinos").get_children():
		out[String(d.name)] = [String(d.species.id), d.global_position, d.taming.is_tamed()]
	return out

func c_dino(a: Array) -> Variant:
	var d := world().get_node_or_null("Dinos/" + str(a[0])) as Dino
	if d == null: return null
	var t := d.taming.get_tamer()
	return {"tamed": d.taming.is_tamed(), "mine": d.taming.is_owned_by(me()), "owner": "" if t == null else t.player_name, "pos": d.global_position, "model": d.species.id}

## Cliente parado enquanto um dino passa: mede o quanto saiu do lugar e se deixou de colidir.
func c_watch(a: Array) -> Variant:
	var p := me()
	var from := p.global_position
	var moved := 0.0
	var passed := false
	for i in int(float(a[1]) * Engine.physics_ticks_per_second):
		await physics_frame
		moved = maxf(moved, p.global_position.distance_to(from))
		var d := world().get_node_or_null("Dinos/" + str(a[0])) as Dino
		passed = passed or (d != null and d in p.get_collision_exceptions())
	return {"moved": moved, "passed": passed, "clean": p.get_collision_exceptions().is_empty(),
			"hp": p.health.get_health()}

func c_reconnect(_a: Array) -> Variant:
	_do_reconnect.call_deferred()
	return true

func _do_reconnect() -> void:
	await secs(0.5)
	net.leave()
	await secs(3.0)
	await client_join()

func c_box(_a: Array) -> Variant:
	var panel := get_first_node_in_group(StorageBox.PANEL_GROUP) as StoragePanel
	return {"open": panel.visible, "you": panel.get_rows("you"), "inside": panel.get_rows("inside")}

func c_box_move(a: Array) -> Variant:
	var box := get_first_node_in_group(StorageBox.PANEL_GROUP).get_box() as StorageBox
	box.request_move.rpc_id(1, a[0], a[1], a[2])
	await secs(0.8)
	return true

## Arruma a caixa (de, para, quantidade) e a mochila, como o arrasto da grade.
func c_box_arrange(a: Array) -> Variant:
	var box := get_first_node_in_group(StorageBox.PANEL_GROUP).get_box() as StorageBox
	box.request_arrange.rpc_id(1, a[0], a[1], a[2])
	await secs(0.8)
	return true

func c_bag_arrange(a: Array) -> Variant:
	me().inventory.request_arrange(a[0], a[1], a[2])
	await secs(0.8)
	return me().inventory.get_grid_stacks().filter(func(e: Variant) -> bool: return e != null).map(
			func(e: Array) -> Array: return [e[2], e[1]])

func c_box_organize(a: Array) -> Variant:
	var box := get_first_node_in_group(StorageBox.PANEL_GROUP).get_box() as StorageBox
	box.request_organize.rpc_id(1, a[0], "pt_BR")
	await secs(0.8)
	return true

func c_bag_organize(a: Array) -> Variant:
	me().inventory.request_organize(a[0])
	await secs(0.8)
	return me().inventory.get_grid_stacks().filter(func(e: Variant) -> bool: return e != null).map(
			func(e: Array) -> Array: return [String((e[0] as ItemData).id), e[1]])

func c_box_close(_a: Array) -> Variant:
	var panel := get_first_node_in_group(StorageBox.PANEL_GROUP) as StoragePanel
	var box := panel.get_box()
	panel.close()
	await secs(0.3)
	# Fechada: o host tem de recusar.
	box.request_move.rpc_id(1, "wood", 1, false)
	await secs(0.5)
	return true

func c_bench(_a: Array) -> Variant:
	var panel := root.find_children("*", "BenchPanel", true, false)[0] as BenchPanel
	return {"open": panel.visible, "inside": panel.get_rows("input") if panel.visible else PackedStringArray()}

func c_bench_move(a: Array) -> Variant:
	var panel := root.find_children("*", "BenchPanel", true, false)[0] as BenchPanel
	panel.get_station().storage.request_move.rpc_id(1, a[0], a[1], a[2])
	await secs(0.8)
	return true

func c_bench_craft(a: Array) -> Variant:
	var panel := root.find_children("*", "BenchPanel", true, false)[0] as BenchPanel
	for row in panel.get_recipe_rows():
		if row.recipe.result_item.id == StringName(a[0]):
			row.craft_button.pressed.emit()
	await secs(0.8)
	return true

func c_bench_close(a: Array) -> Variant:
	var panel := root.find_children("*", "BenchPanel", true, false)[0] as BenchPanel
	var box := panel.get_station().storage
	panel.close()
	await secs(0.3)
	box.request_move.rpc_id(1, a[0], 1, false)
	await secs(0.5)
	return true

func c_bag(a: Array) -> Variant:
	var screen := root.find_children("*", "DinoScreen", true, false)[0] as DinoScreen
	var dino := world().get_node("Dinos/" + str(a[0])) as Dino
	screen.open_for(dino)
	await secs(1.0)
	var item := Catalog.get_item(StringName(a[1]))
	screen.get_bag_panel().get_view().move_requested.emit(item, a[2], false, -1)
	await secs(0.8)
	var rows := screen.get_bag_panel().get_rows(true)
	screen.close()
	return {"rows": rows}

## O cliente abre a tela do dino e, se pedido, aperta o botão da sela `a[1]`. Devolve o que vê.
func c_saddle(a: Array) -> Variant:
	var screen := root.find_children("*", "DinoScreen", true, false)[0] as DinoScreen
	var dino := world().get_node("Dinos/" + str(a[0])) as Dino
	screen.open_for(dino)
	await secs(1.0)
	var pressed := false
	if not str(a[1]).is_empty():
		var button := screen.get_saddle_button(StringName(a[1]))
		pressed = button != null
		if pressed:
			button.pressed.emit()
		await secs(1.2)
	var seen := {"pressed": pressed, "kind": dino.saddle_kind, "level": dino.saddle_level,
		"slots": dino.get_bag_slots(), "notice": screen.get_notice_text(),
		"saddle": screen.get_saddle_text(), "weight": screen.get_bag_panel().get_weight_text()}
	screen.close()
	await secs(0.3)
	return seen

## O cliente mira no meio do dino `a[0]` e dispara a flecha `a[1]` pelo arco.
func c_arrow(a: Array) -> Variant:
	var p := me()
	var dino := world().get_node("Dinos/" + str(a[0])) as Dino
	p.hotbar.select_ammo(Catalog.get_item(StringName(a[1])))
	p.set_aiming(true)
	await secs(1.0)
	var rig := p.get_node("CameraRig") as CameraRig
	var arm := rig.get_node("SpringArm3D") as SpringArm3D
	var point := dino.global_position + Vector3.UP * dino.species.body_height * 0.5
	for i in 6:
		var to := point - rig.get_camera_position()
		var forward := rig.get_forward()
		rig.rotation.y += wrapf(atan2(-to.x, -to.z) - atan2(-forward.x, -forward.z), -PI, PI)
		arm.rotation.x += atan2(to.y, Vector2(to.x, to.z).length()) - atan2(forward.y, Vector2(forward.x, forward.z).length())
		rig.force_update_transform()
		arm.force_update_transform()
		await frames(2)
	p.bow_shooter.shoot()
	await secs(2.0)
	p.set_aiming(false)
	return true

## A flecha do cliente: a de sono para no dino do host, dá metade do dano e torpor.
func t_arrows() -> void:
	add_platform()
	await H.ask("platform")
	await heal()
	await H.ask("place", [spot + Vector3.UP * 0.1])
	cp().inventory.load_save_data({})
	give(&"bow", 1)
	give(&"arrow", 4)
	give(&"arrow_sleep", 4)
	await secs(1.0)
	var dealt := {}
	for ammo: String in ["arrow", "arrow_sleep"]:
		var dino := world().call("spawn_dino_by_id", &"triceratops", 1, Transform3D(Basis.IDENTITY, spot + Vector3(0, 0.3, -12))) as Dino
		await secs(1.5)
		dino.set_physics_process(false)
		await secs(0.5)
		var health := dino.health.get_health()
		await H.ask("arrow", [String(dino.name), ammo])
		dealt[ammo] = health - dino.health.get_health()
		if ammo == "arrow_sleep":
			check(dino.taming.get_torpor_fraction() > 0.0, "flecha de sono do cliente aplica torpor: %.0f%%" % (dino.taming.get_torpor_fraction() * 100.0))
		dino.queue_free()
		await secs(0.5)
	check(dealt.arrow > 0.0 and absf(dealt.arrow_sleep - dealt.arrow * 0.5) < 0.6, "dano do cliente: comum %.1f, sono %.1f" % [dealt.arrow, dealt.arrow_sleep])

## O cliente segura o botão de golpe com o machado por `a[0]` segundos; depois solta e espera.
func c_hold(a: Array) -> Variant:
	var p := me()
	p.hotbar.equip_tool(Catalog.get_item(&"axe"))
	await secs(0.5)
	var count := [0]
	var on_swung := func() -> void: count[0] += 1
	p.melee_attack.swung.connect(on_swung)
	var event := InputEventAction.new()
	event.action = &"attack"
	event.pressed = true
	Input.parse_input_event(event)
	await secs(a[0])
	var held: int = count[0]
	event = InputEventAction.new()
	event.action = &"attack"
	Input.parse_input_event(event)
	await secs(2.0)
	p.melee_attack.swung.disconnect(on_swung)
	return {"held": held, "after": count[0] - held}

func c_equip(a: Array) -> Variant:
	me().hotbar.equip_tool(Catalog.get_item(StringName(a[0])))
	await secs(0.5)
	return true

func c_hit_facing(a: Array) -> Variant:
	me().melee_attack._request_hit.rpc_id(1, a[0])
	await secs(0.8)
	return true

func c_torpor_bar(a: Array) -> Variant:
	var dino := world().get_node("Dinos").get_node_or_null(a[0]) as Dino
	if dino == null:
		return null
	var plate := dino.get_node("Nameplate") as Nameplate
	return {"visible": plate.is_torpor_bar_visible(), "shown": plate.get_torpor_shown()}

func c_facing(_a: Array) -> Variant:
	return me().get_facing()

## Árvore de teste: precisa existir nos dois lados, com o mesmo nome, pela replicação dela.
func add_tree(at: Vector3) -> void:
	var tree := (load("res://scenes/mundo/tree.tscn") as PackedScene).instantiate() as Node3D
	tree.name = "TestTree"
	tree.position = at
	world().add_child(tree)

func c_tree(a: Array) -> Variant:
	add_tree(a[0])
	return true

func c_tree_free(_a: Array) -> Variant:
	world().get_node("TestTree").queue_free()
	return true

## Botão seguro no cliente: cada golpe é um pedido normal e o host entrega 1 madeira por golpe.
func t_hold() -> void:
	add_platform()
	await H.ask("platform")
	await heal()
	await H.ask("place", [spot + Vector3.UP * 0.1])
	cp().inventory.load_save_data({})
	give(&"axe", 1)
	await secs(1.0)
	var facing: Vector3 = await H.ask("facing")
	await H.ask("tree", [spot + facing * 1.3])
	add_tree(spot + facing * 1.3)
	await secs(0.5)
	var seen: Dictionary = await H.ask("hold", [4.0])
	var wood := cp().inventory.get_amount(Catalog.get_item(&"wood"))
	check(seen.held >= 4 and seen.after == 0, "cliente segura e golpeia (%d), solta e para (%d)" % [seen.held, seen.after])
	check(wood >= seen.held - 1 and wood <= seen.held, "o host entrega a madeira de cada golpe: %d de %d" % [wood, seen.held])
	await H.ask("tree_free")
	world().get_node("TestTree").queue_free()
	await secs(0.3)

func c_machine(_a: Array) -> Variant:
	var panel := get_first_node_in_group(Machine.PANEL_GROUP) as MachinePanel
	return {"open": panel.visible, "input": panel.get_rows("input"), "output": panel.get_rows("output")}

## Segundos de fogo da panela aberta, como o cliente os vê.
func c_fire(_a: Array) -> Variant:
	var pot := (get_first_node_in_group(Machine.PANEL_GROUP) as MachinePanel).get_machine() as CookingPot
	return pot.fuel_seconds

func c_machine_move(a: Array) -> Variant:
	var machine := (get_first_node_in_group(Machine.PANEL_GROUP) as MachinePanel).get_machine()
	machine.request_move.rpc_id(1, a[0], a[1], a[2])
	await secs(0.8)
	return true

func c_machine_start(a: Array) -> Variant:
	var machine := (get_first_node_in_group(Machine.PANEL_GROUP) as MachinePanel).get_machine() as RecipeMachine
	machine.request_start.rpc_id(1, a[0], a[1])
	await secs(0.8)
	return true

func c_machine_close(_a: Array) -> Variant:
	var panel := get_first_node_in_group(Machine.PANEL_GROUP) as MachinePanel
	var machine := panel.get_machine()
	panel.close()
	await secs(0.3)
	machine.request_move.rpc_id(1, "stone", 1, true)
	await secs(0.5)
	return true

## Pilão no co-op: o cliente abre pelo host, põe material, escolhe a mistura e recolhe.
func t_machines() -> void:
	var at := Vector3(-30, 0, -30)
	await heal()
	var kit := Catalog.get_item(&"kit_pestle")
	cp().place_at(at + Vector3(0, 0.1, 1.8))
	await H.ask("place", [at + Vector3(0, 0.1, 1.8)])
	var host_player := world().get_node("Players/1") as Player
	world().call("_on_structure_built", kit.placed_scene, at, 0.0, 0.0, {}, host_player)
	await secs(1.0)
	var mortar := get_nodes_in_group(Durability.GROUP).filter(
		func(d: Node) -> bool: return d.get_parent() is Mortar)[0].get_parent() as Mortar
	cp().inventory.load_save_data({})
	give(&"stone", 4)
	give(&"flint", 4)
	await secs(0.5)
	mortar.interact(cp())
	await secs(0.8)
	await H.ask("machine_move", ["stone", 3, true])
	var seen: Dictionary = await H.ask("machine")
	check(seen.open and mortar.input == {"stone": 3} and seen.input == PackedStringArray(["%s x3" % tr("ITEM_STONE")]), "cliente abre o pilao e poe: host=%s cliente=%s" % [mortar.input, seen.input])
	await H.ask("machine_start", ["match", 2])
	check(mortar.cooking == "match" and mortar.lots == 2 and mortar.input == {"stone": 1}, "cliente escolhe a mistura: %s %d %s" % [mortar.cooking, mortar.lots, mortar.input])
	mortar.tick(100.0)
	await secs(1.2)
	seen = await H.ask("machine")
	check(seen.output.size() == 1, "o lote pronto chega ao cliente: %s" % [seen.output])
	await H.ask("machine_move", ["match", 4, false])
	check(cp().inventory.get_amount(Catalog.get_item(&"match")) == 4 and not mortar.has_ready_batch(), "cliente recolhe o lote")
	await H.ask("machine_close")
	check(mortar.input == {"stone": 1}, "fechado o pilao, o pedido do cliente e recusado: %s" % [mortar.input])
	# Fogo da panela (bloco 220): o cliente alimenta, o host decide e o tempo chega ao cliente.
	world().call("_on_structure_built", Catalog.get_item(&"kit_cooking_pot").placed_scene, at + Vector3(2.5, 0, 0), 0.0, 0.0, {}, host_player)
	await secs(1.0)
	var pot := get_nodes_in_group(Durability.GROUP).filter(
		func(d: Node) -> bool: return d.get_parent() is CookingPot)[0].get_parent() as CookingPot
	give(&"match", 1)
	await secs(0.5)
	pot.interact(cp())
	await secs(0.8)
	await H.ask("machine_move", ["match", 1, true])
	await secs(1.0)
	var seen_fire: float = await H.ask("fire")
	check(pot.fuel_seconds > 80.0 and pot.fuel_seconds <= 90.0 and absf(seen_fire - pot.fuel_seconds) < 3.0, "fogo da panela replicado: host=%.1f cliente=%.1f" % [pot.fuel_seconds, seen_fire])
	await H.ask("machine_close")

## Sequência começada pela bancada: os dois primeiros pontos são peças, o último é onde ficar.
func c_chain_bench(args: Array) -> Array:
	var me := world().get_node("Players/%d" % root.multiplayer.get_unique_id()) as Player
	var kit := Catalog.get_item(&"kit_wood_floor")
	var bench: CraftingStation = null
	for node: Node in world().get_node("Structures").get_children():
		if node is CraftingStation and (node as Node3D).global_position.distance_to(args[2]) < 2.0:
			bench = node
	var seen: Array = []
	me.place_at(args[2] + Vector3(0.0, 0.1, 0.0))
	await secs(0.5)
	me.builder.start_placement(kit, bench)
	for spot: Vector3 in [args[0], args[1]]:
		me.builder.set_placement_spot(spot)
		me.builder.confirm_placement()
		await secs(1.0)
		seen.append([me.builder.is_placing(), me.builder.get_copies()])
	return seen

## Instalação em sequência no cliente: a mochila dele só muda quando o host responde.
func c_chain(args: Array) -> Array:
	var me := world().get_node("Players/%d" % root.multiplayer.get_unique_id()) as Player
	var kit := Catalog.get_item(&"kit_wood_floor")
	var seen: Array = []
	me.builder.start_placement(kit)
	for spot: Vector3 in args:
		me.place_at(spot + Vector3(0.0, 0.1, 3.0))
		await secs(0.5)
		me.builder.set_placement_spot(spot)
		me.builder.confirm_placement()
		await secs(1.0)
		seen.append([me.builder.is_placing(), me.inventory.get_amount(kit)])
	return seen

# ------------------------------------------------------------ host
func host_run() -> void:
	net.player_name = "Hugo"
	await process_frame
	net.host(port, 8)
	if not await wait_world():
		print("NOWORLD"); quit(2); return
	print("HOST-READY")
	var t := Time.get_ticks_msec()
	while H.client_id == 0 and Time.get_ticks_msec() - t < 90000:
		await process_frame
	check(H.client_id != 0, "cliente conectou")
	if H.client_id == 0:
		quit(2); return
	await secs(1.0)
	var only := OS.get_environment("COOP_ONLY")
	for name in ["spawn", "steps", "pickups", "dodo", "squeeze", "protection", "fall", "slopes", "mounted", "repair", "storage", "bench", "machines", "overrun", "release", "egg_bars", "saddle", "arrows", "hold", "chain"]:
		if only.is_empty() or name in only.split(","):
			print("=== ", name)
			await call("t_" + name)
	print("RESULT checks=%d fails=%d" % [checks, fails])
	quit(0)

func t_chain() -> void:
	await heal()
	give(&"kit_wood_floor", 2)
	await secs(0.5)
	var seen: Array = await H.ask("chain", [StructureRules.cell_center(Vector2i(10, 20)), StructureRules.cell_center(Vector2i(11, 20))])
	check(seen == [[true, 1], [false, 0]], "cliente instala 2 fundações em sequência e sai: %s" % [seen])
	# Da bancada: 1 cópia na mochila e 1 na bancada de origem; o cliente começa por ela.
	var at := Vector3(-40, 0, -40)
	world().call("_on_structure_built", Catalog.get_item(&"kit_rustic_workbench").placed_scene, at, 0.0, 0.0, {}, world().get_node("Players/1"))
	var bench := world().get_node("Structures").get_child(-1) as CraftingStation
	var kit := Catalog.get_item(&"kit_wood_floor")
	bench.storage.deposit(kit, 1)
	give(&"kit_wood_floor", 1)
	await secs(1.0)
	var base := StructureRules.cell_of(at)
	seen = await H.ask("chain_bench", [StructureRules.cell_center(base + Vector2i(-1, -2)),
			StructureRules.cell_center(base + Vector2i(0, -2)), at + Vector3(0, 0, 1.8)])
	check(seen == [[true, 1], [false, 0]] and bench.storage.get_amount(kit) == 0,
			"cliente instala mochila e depois bancada: %s" % [seen])
	bench.get_parent().remove_child(bench)
	bench.queue_free()
	await secs(0.5)

func cp() -> Player:
	return world().get_node("Players/%d" % H.client_id) as Player

func hp() -> float:
	return cp().health.get_health()

func give(item: StringName, n: int) -> void:
	cp().inventory.add_item(Catalog.get_item(item), n)

## Móvel no co-op: vida chega ao cliente, o reparo dele passa pelo host e a quebra vira sacolinha.
func t_repair() -> void:
	var at := Vector3(30, 0, 30)
	# O bloco anterior pode deixar o cliente morto.
	await heal()
	var kit := Catalog.get_item(&"kit_rustic_workbench")
	cp().place_at(at + Vector3(0, 0.1, 2.0))
	await H.ask("place", [at + Vector3(0, 0.1, 2.0)])
	world().call("_on_structure_built", kit.placed_scene, at, 0.0, 0.0, {}, world().get_node("Players/1"))
	await secs(1.0)
	var life := get_first_node_in_group(Durability.GROUP) as Durability
	life.apply_damage(60.0)
	life.set("_damaged_frame", -1)
	await secs(0.8)
	var seen: Dictionary = await H.ask("furniture")
	check(seen.health == [60.0], "cliente ve a vida do movel: %s" % [seen.health])
	await H.ask("repair", [life.tier])
	check(life.health == 60.0, "sem material o host recusa o reparo")
	var cost := life.get_repair_cost()
	for item in cost:
		cp().inventory.add_item(item, cost[item])
	await secs(0.5)
	await H.ask("repair", [life.tier])
	await secs(0.5)
	seen = await H.ask("furniture")
	check(life.health == 120.0 and seen.health == [120.0], "cliente repara pelo host: host=%.0f cliente=%s" % [life.health, seen.health])
	var box := Catalog.get_item(&"kit_feeder")
	world().call("_on_structure_built", box.placed_scene, at + Vector3(8, 0, 0), 0.0, 0.0, {}, world().get_node("Players/1"))
	await secs(0.8)
	var feeder := get_first_node_in_group(Feeder.FEEDERS_GROUP) as Feeder
	feeder.stock = {"red_berry": 4}
	Durability.of(feeder).apply_damage(1000.0)
	await secs(1.0)
	seen = await H.ask("furniture")
	check(seen.health.size() == 1 and seen.bags.size() == 1, "quebrado some no cliente e aparece a sacolinha: %s" % [seen])

func t_spawn() -> void:
	var cv: Dictionary = await H.ask("view")
	var host_view := cp().global_position
	var hostp := (world().get_node("Players/1") as Player).global_position
	info("spawn host=%s cliente(no host)=%s cliente=%s" % [hostp, host_view, cv.pos])
	check(cv.pos.distance_to(host_view) < 0.3, "cliente nasce no mesmo lugar nos dois")
	var mine: Dictionary = await H.ask("dinos")
	var diff := 0.0
	var missing := 0
	for d: Dino in world().get_node("Dinos").get_children():
		if not mine.has(String(d.name)): missing += 1
		else: diff = maxf(diff, (mine[String(d.name)][1] as Vector3).distance_to(d.global_position))
	check(missing == 0 and mine.size() == world().get_node("Dinos").get_child_count(), "mesmos dinos nos dois: host=%d cliente=%d faltando=%d" % [world().get_node("Dinos").get_child_count(), mine.size(), missing])
	check(diff < 3.0, "posicoes dos dinos batem (maior diferenca %.2f m)" % diff)
	var pk: Dictionary = await H.ask("pickups")
	check(pk.size() == world().get_node("Pickups").get_child_count(), "mesmos itens soltos (%d)" % pk.size())

func t_steps() -> void:
	var s: Dictionary = await H.ask("steps")
	var hp1 := world().get_node("Players/1") as Player
	check(s.synced and s.done == [] and s.current == "pickaxe", "cliente comeca no passo 1: %s" % [s.done])
	# craft recusado sem ingredientes nao conclui
	await H.ask("craft", ["pickaxe"])
	check(cp().first_steps.get_save_data() == [], "craft sem material nao conclui")
	for r in Catalog.get_recipes():
		if r.result_item.id == &"pickaxe":
			for item in r.ingredients: cp().inventory.add_item(item, r.ingredients[item])
	await H.ask("craft", ["pickaxe"])
	await secs(0.5)
	s = await H.ask("steps")
	check(s.done == ["pickaxe"] and s.current == "eat", "cliente fabricou picareta: feito=%s atual=%s" % [s.done, s.current])
	check(cp().first_steps.get_save_data() == ["pickaxe"], "host tem o mesmo")
	check(hp1.first_steps.get_save_data() == [], "progresso do host separado: %s" % [hp1.first_steps.get_save_data()])
	world().save_world()
	var saved := SaveGame.read()
	var entry: Dictionary = saved.get("players", {}).get("Ana", {})
	check(entry.get("first_steps") == ["pickaxe"], "save do host guarda Ana: %s" % [entry.get("first_steps")])
	var old: int = H.client_id
	H.client_id = 0
	H.client_id = old
	await H.ask("reconnect")
	H.client_id = 0
	var t := Time.get_ticks_msec()
	while H.client_id == 0 and Time.get_ticks_msec() - t < 60000:
		await process_frame
	check(H.client_id != 0 and H.client_id != old, "cliente reconectou")
	await secs(1.5)
	s = await H.ask("steps")
	check(s.synced and s.done == ["pickaxe"] and s.current == "eat", "progresso volta ao reconectar: %s synced=%s" % [s.done, s.synced])
	info("xp apos reconectar: %s" % [s.xp])

func t_pickups() -> void:
	var w := world()
	var returns: PickupReturns = w.pickup_returns
	var target: Pickup = null
	for p: Pickup in w.get_node("Pickups").get_children():
		if p.slot != &"": target = p; break
	var pname := String(target.name)
	var item: StringName = target.item.id
	var slot := target.slot
	var origin: Vector3 = returns.get_slots()[slot]["position"]
	var before: Vector3 = target.global_position
	var had: int = await H.ask("inv", [String(item)])
	await H.ask("place", [before + Vector3(0, 0.2, 0.8)])
	await H.ask("interact", [String(target.get_path())])
	await secs(0.5)
	var pk: Dictionary = await H.ask("pickups")
	check(not w.get_node("Pickups").has_node(pname) and not pk.has(pname), "item %s (%s) some nos dois" % [pname, item])
	var has_now: int = await H.ask("inv", [String(item)])
	check(has_now > had, "cliente ganhou o item: %d -> %d" % [had, has_now])
	check(returns.get_pending().has(slot), "vaga ficou pendente")
	await H.ask("place", [before + Vector3(40, 1, 40)])
	await secs(0.5)
	returns.tick(PickupReturns.MAX_WAIT_SECONDS + 1.0)
	for i in 5:
		if not returns.get_pending().has(slot): break
		returns.tick(PickupReturns.RETRY_SECONDS + 1.0)
	await secs(1.0)
	var back: Pickup = null
	for p: Pickup in w.get_node("Pickups").get_children():
		if p.slot == slot: back = p
	check(back != null, "item voltou no host")
	if back == null: return
	pk = await H.ask("pickups")
	var cl: Array = pk.get(String(back.name), [])
	check(not cl.is_empty() and cl[0] == item and cl[1] == back.amount and (cl[2] as Vector3).distance_to(back.global_position) < 0.05,
		"voltou igual nos dois: host %s %s cliente %s" % [back.name, back.global_position, cl])
	check(back.global_position.distance_to(before) >= 2.9, "lugar novo (%.1f m do anterior, %.1f m da origem)" % [back.global_position.distance_to(before), back.global_position.distance_to(origin)])

## Cliente andando contra um dodô: o empurrão vai por RPC e quem move o dino é o host.
func t_squeeze() -> void:
	add_platform()
	await H.ask("platform")
	var from := spot + Vector3.UP * 0.1
	var ahead := spot + Vector3(0, 0.1, -1.5)
	await H.ask("place", [from])
	var dodo: Dino = world().spawn_dino_by_id(&"dodo", 1, Transform3D(Basis.IDENTITY, ahead))
	await secs(1.0)
	# Sem física no host, o dino só sai do lugar pelo pedido do cliente.
	dodo.set_physics_process(false)
	var start := dodo.global_position
	await H.ask("walk", [from, Vector3.FORWARD, false, 2.0, false])
	await secs(0.5)
	check(cp().global_position.z < start.z - 1.0, "cliente passou pelo dodo (z = %.2f, dodo estava em %.2f)" % [cp().global_position.z, start.z])
	check(dodo.global_position.distance_to(start) > 0.3, "host moveu o dodo %.2f m" % dodo.global_position.distance_to(start))
	var seen: Variant = await H.ask("dino", [String(dodo.name)])
	check(seen != null and (seen.pos as Vector3).distance_to(dodo.global_position) < 0.3, "cliente ve o dodo no lugar novo")
	dodo.queue_free()
	await secs(0.5)

func t_dodo() -> void:
	var w := world()
	var at := cp().global_position
	var layout := MapLayout.load_default()
	at = layout.ground_point(12.0, 12.0)
	await H.ask("place", [at + Vector3.UP * 0.2])
	var dodo: Dino = w.spawn_dino_by_id(&"dodo", 1, Transform3D(Basis.IDENTITY, at + Vector3(1.2, 0.2, 0)))
	await secs(1.0)
	var cd: Variant = await H.ask("dino", [String(dodo.name)])
	check(cd != null and String(cd.model) == "dodo" and not cd.tamed, "cliente ve o dodo selvagem: %s" % [cd])
	give(&"red_berry", 12)
	# Acordado não come: o cliente desmaia o dodô com o porrete e o host aplica dano e torpor.
	give(&"club", 1)
	await secs(0.5)
	await H.ask("equip", ["club"])
	var hits := 0
	while hits < 12 and not dodo.taming.is_asleep() and not dodo.health.is_dead():
		var facing: Vector3 = await H.ask("facing")
		dodo.global_position = cp().global_position + facing * 1.2
		# Um quadro de física para o corpo andar junto, senão o golpe procura onde ele estava.
		await secs(0.1)
		await H.ask("hit_facing", [facing])
		hits += 1
		if hits == 1:
			var bar: Variant = await H.ask("torpor_bar", [String(dodo.name)])
			check(bar != null and bar.visible and absf(bar.shown - dodo.taming.get_torpor_fraction()) < 0.1,
					"cliente ve a barra de torpor: %s (host %.2f)" % [bar, dodo.taming.get_torpor_fraction()])
	check(dodo.taming.is_asleep() and not dodo.health.is_dead() and hits <= 4, "cliente desmaia o dodo com o porrete em %d golpes" % hits)
	var path := String(dodo.get_node("Interaction").get_path()) if dodo.has_node("Interaction") else String(dodo._interaction.get_path())
	for i in 10:
		if dodo.taming.is_tamed(): break
		await H.ask("place", [dodo.global_position + Vector3(0.9, 0.2, 0)])
		await H.ask("interact", [path])
		info("comida %d tamed=%s frutas=%d pode=%s" % [i, dodo.taming.is_tamed(), cp().inventory.get_amount(Catalog.get_item(&"red_berry")), dodo.taming.can_take_food()])
		if not dodo.taming.is_tamed(): await secs(dodo.species.digestion_seconds + 0.5)
	await secs(1.0)
	cd = await H.ask("dino", [String(dodo.name)])
	check(dodo.taming.is_tamed() and cd != null and cd.tamed and cd.mine and cd.owner == "Ana", "cliente domou o dodo (visto nos dois): %s" % [cd])
	var s: Dictionary = await H.ask("steps")
	check("tame_dodo" in s.done, "passo tame_dodo pelo evento real: %s" % [s.done])
	# ovo no chao de femea selvagem
	var wild: Dino = w.spawn_dino_by_id(&"dodo", 1, Transform3D(Basis.IDENTITY, at + Vector3(-3, 0.2, 0)))
	await secs(0.5)
	wild.herd = w.population.create_loose_herd(&"dodo")
	wild.herd.zone_id = &"teste"
	var names: Dictionary = await H.ask("pickups")
	w._on_ground_egg(wild)
	await secs(1.0)
	var egg: Pickup = null
	for p: Pickup in w.get_node("Pickups").get_children():
		if p.zone_id == &"teste": egg = p
	var after: Dictionary = await H.ask("pickups")
	check(egg != null and after.has(String(egg.name)) and after[String(egg.name)][0] == &"egg_dodo", "cliente ve o ovo de dodo")
	if egg != null:
		var had: int = await H.ask("inv", ["egg_dodo"])
		await H.ask("place", [egg.global_position + Vector3(0, 0.2, 0.8)])
		await H.ask("interact", [String(egg.get_path())])
		var now: int = await H.ask("inv", ["egg_dodo"])
		check(now == had + 1, "cliente coletou o ovo: %d -> %d" % [had, now])

func t_protection() -> void:
	add_platform()
	await H.ask("platform")
	await H.ask("place", [spot + Vector3.UP * 0.3])
	await secs(1.0)
	cp().health.take_damage(10000.0, null)
	await secs(0.8)
	var v: Dictionary = await H.ask("view")
	check(v.dead, "cliente morto visto no cliente")
	var r: Dictionary = await H.ask("respawn")
	check(not r.dead and cp().is_spawn_protected(), "renasceu protegido (restam %.1f s)" % cp()._protection_left)
	info("renasceu em %s (host ve %s)" % [r.pos, cp().global_position])
	check((r.pos as Vector3).distance_to(cp().global_position) < 0.5, "lugar de renascer igual nos dois")
	var dino: Dino = world().get_node("Dinos").get_child(0)
	var full := hp()
	cp().health.take_damage(10.0, dino)
	await secs(0.3)
	v = await H.ask("view")
	check(is_equal_approx(hp(), full) and is_equal_approx(v.hp, full), "golpe de dino nao vale durante a protecao (%.1f/%.1f)" % [hp(), v.hp])
	await secs(5.0)
	check(not cp().is_spawn_protected(), "protecao acaba")
	cp().health.take_damage(10.0, dino)
	await secs(0.3)
	v = await H.ask("view")
	check(hp() < full - 1.0 and is_equal_approx(v.hp, hp()), "golpe vale depois: host %.1f cliente %.1f" % [hp(), v.hp])
	cp().start_spawn_protection()
	await H.ask("hit")
	check(not cp().is_spawn_protected(), "ataque do cliente encerra a protecao")
	cp().health.reset(cp().health.max_health)
	cp().start_spawn_protection()
	await H.ask("platform")
	await H.ask("place", [spot + Vector3.UP * 0.3])
	await secs(0.5)
	var d: Dictionary = await H.ask("drop", [20.0])
	check(d.landed and is_equal_approx(hp(), cp().health.max_health), "queda de 20 m durante protecao nao fere (%.1f)" % hp())
	cp().end_spawn_protection()

func heal() -> void:
	if cp().is_dead():
		await H.ask("respawn")
	cp().health.reset(cp().health.max_health)
	cp().end_spawn_protection()

## Quantas vezes tentar até o host ver a queda do cliente sem RPC por inteiro.
const SILENT_FALL_TRIES: int = 3

func t_fall() -> void:
	add_platform()
	await H.ask("platform")
	await heal()
	await H.ask("place", [spot + Vector3.UP * 0.3])
	await secs(2.0)
	var mx := cp().health.max_health
	var d: Dictionary = await H.ask("drop", [3.0])
	check(d.landed and is_equal_approx(hp(), mx), "3 m nao fere: host %.1f cliente %.1f" % [hp(), d.hp])
	d = await H.ask("drop", [8.0])
	var frac := (mx - hp()) / mx
	check(d.landed and absf(frac - 0.4) < 0.06 and is_equal_approx(hp(), d.hp), "8 m: perdeu %.0f%% (esperado 40) host %.1f cliente %.1f" % [frac * 100, hp(), d.hp])
	await heal()
	d = await H.ask("drop", [20.0])
	check(cp().is_dead() and d.dead and is_equal_approx(hp(), d.hp), "20 m mata: host %.1f cliente %.1f" % [hp(), d.hp])
	await heal()
	await H.ask("place", [spot + Vector3.UP * 0.3])
	await secs(2.0)
	for value in [INF, NAN, -50.0, 0.0]:
		var got: float = await H.ask("report", [value])
		check(is_equal_approx(hp(), mx), "velocidade invalida %s ignorada (%.1f)" % [value, hp()])
	var hostp := world().get_node("Players/1") as Player
	hostp.end_spawn_protection()
	var before := hostp.health.get_health()
	await H.ask("report_other", [50.0])
	check(is_equal_approx(hostp.health.get_health(), before), "cliente nao fere o jogador do host")
	# confianca no cliente: parado no chao, manda velocidade falsa
	await H.ask("report", [1.0e9])
	check(not cp().is_dead() and is_equal_approx(hp(), mx), "velocidade falsa 1e9 com o corpo parado nao fere (%.1f)" % hp())
	await heal()
	# cliente que nunca chama o RPC
	for case in [[3.0, 0.0, 0.0], [8.0, 0.3, 0.46], [20.0, 1.0, 1.0]]:
		# Com a máquina carregada as posições podem chegar aos saltos; sem ver o caminho e sem o
		# aviso do dono o host não fere (de propósito). Essa medição não vale: repete.
		for attempt in SILENT_FALL_TRIES:
			await heal()
			await H.ask("place", [spot + Vector3.UP * 0.3])
			await secs(2.0)
			await H.ask("silent_fall", [case[0]])
			await secs(0.3)
			if cp()._remote_fall.is_certain():
				break
			print("info: o host nao viu a queda de %.0f m inteira (tentativa %d)" % [case[0], attempt + 1])
		var lost := (mx - hp()) / mx
		check(lost >= case[1] - 0.001 and lost <= case[2] + 0.001, "cliente sem RPC cai %.0f m: perdeu %.0f%% (entre %.0f e %.0f)" % [case[0], lost * 100, case[1] * 100, case[2] * 100])

func t_slopes() -> void:
	await heal()
	for d: Dino in world().get_node("Dinos").get_children():
		d.free()
	var layout := MapLayout.load_default()
	var center: Vector2 = layout.relief.volcano_center
	var up: Vector2 = layout.relief.volcano_ramp_direction.normalized()
	var mx := cp().health.max_health
	for degrees: float in [0.0, 90.0, 180.0, 270.0]:
		var out := up.rotated(deg_to_rad(degrees))
		for run_it: bool in [false, true]:
			await heal()
			var at := center + out * (layout.relief.crater_radius + 2.0)
			var from := layout.ground_point(at.x, at.y) + Vector3.UP * 0.3
			var r: Dictionary = await H.ask("walk", [from, Vector3(out.x, 0.0, out.y), run_it, 6.0, false])
			check(is_equal_approx(hp(), mx), "vulcao a %d graus %s: desceu %.1f m sem dano (%.1f)" % [int(degrees), "correndo" if run_it else "andando", r.down, hp()])
	await heal()
	add_platform()
	await H.ask("platform")
	var r: Dictionary = await H.ask("walk", [spot + Vector3(-30, 0.3, 0), Vector3.RIGHT, true, 6.0, true])
	check(is_equal_approx(hp(), mx), "correndo e pulando no plano sem dano (%.1f)" % hp())

func t_mounted() -> void:
	add_platform()
	await H.ask("platform")
	await heal()
	await H.ask("place", [spot + Vector3.UP * 0.3])
	await secs(1.0)
	var mx := cp().health.max_health
	# nome, altura, altura em que o cliente desmonta (-1: fica montado).
	for case in [["8m", 8.0, -1.0], ["20m", 20.0, -1.0], ["parado", 0.0, 0.0], ["10m_desmonta_a_5m", 10.0, 5.0], ["20m_desmonta_a_5m", 20.0, 5.0], ["20m_desmonta_a_12m", 20.0, 12.0]]:
		await heal()
		await H.ask("place", [spot + Vector3.UP * 0.3])
		await secs(0.5)
		var dino: Dino = world().spawn_dino_by_id(&"parasaurolophus", 1, Transform3D(Basis.IDENTITY, spot + Vector3(2, 0.5, 0)))
		dino.taming.adopt(cp().player_name)
		dino.saddle_level = 1
		await secs(1.0)
		cp().rider.mount(dino)
		await secs(2.0)
		var v: Dictionary = await H.ask("view")
		check(cp().rider.is_mounted() and v.mounted, "[%s] montado nos dois" % case[0])
		var dmax := dino.health.max_health
		var seat := dino.get_seat_position().y - dino.global_position.y
		var res: Variant = null
		if case[0] == "parado":
			res = await H.ask("dismount", [-1000.0])
		elif case[2] > 0:
			_throw_later.call_deferred(dino, case[1])
			res = await H.ask("dismount", [FLOOR_Y + case[2]])
		else:
			_throw_later(dino, case[1])
			await secs(4.5)
		await secs(1.0)
		v = await H.ask("view")
		var dfrac := (dmax - dino.health.get_health()) / dmax
		var pfrac := (mx - hp()) / mx
		info("[%s] dino perdeu %.0f%% cavaleiro -%.0f%% (host %.1f cliente %.1f) assento %.1f res=%s" % [case[0], dfrac * 100, pfrac * 100, hp(), v.hp, seat, res])
		check(is_equal_approx(hp(), v.hp), "[%s] vida igual nos dois" % case[0])
		var dexpected := minf(FallRules.get_dino_fraction(case[1], dino.species), 1.0)
		check(absf(dfrac - dexpected) < 0.06, "[%s] dino perde %.0f%% (esperado %.0f)" % [case[0], dfrac * 100, dexpected * 100])
		if case[0] == "parado":
			check(pfrac < 0.001 and not v.mounted, "[parado] desmontar no chao nao fere")
		elif case[2] < 0:
			var expected: float = FallRules.get_player_fraction(case[1]) * 0.5
			check(absf(pfrac - expected) < 0.06, "[%s] cavaleiro perde %.0f%% (esperado %.0f)" % [case[0], pfrac * 100, expected * 100])
		else:
			# A pé, inteiro: a queda do dino mais a altura do assento.
			var low: float = minf(FallRules.get_player_fraction(case[1]), 1.0)
			var high: float = minf(FallRules.get_player_fraction(case[1] + seat + 0.7), 1.0)
			check(not v.mounted and pfrac >= low - 0.06 and pfrac <= high + 0.001, "[%s] desmontar no ar: perde %.0f%% (entre %.0f e %.0f)" % [case[0], pfrac * 100, low * 100, high * 100])
		if cp().rider.is_mounted(): cp().rider.dismount()
		dino.queue_free()
		await secs(2.0)

func _throw_later(dino: Dino, height: float) -> void:
	await secs(0.5)
	dino.velocity = Vector3.ZERO
	dino.global_position = spot + Vector3(2, height, 0)

## Rex selvagem correndo sobre o cliente parado: o host move o dino e dá o dano, e o computador
## do cliente deixa de colidir sozinho.
func t_overrun() -> void:
	add_platform()
	await H.ask("platform")
	await heal()
	await H.ask("place", [spot + Vector3.UP * 0.1])
	await secs(1.0)
	var rex: Dino = world().spawn_dino_by_id(&"tyrannosaurus", 1,
			Transform3D(Basis.IDENTITY, spot + Vector3(0, 0.1, 14)))
	rex.set_physics_process(false)
	await secs(1.0)
	var full := hp()
	var at := cp().global_position
	_charge(rex, spot.z - 14.0)
	var seen: Dictionary = await H.ask("watch", [String(rex.name), 6.0])
	var hits := (full - hp()) / (cp().health.max_health * DinoOverrun.TRAMPLE_FRACTION)
	check(rex.global_position.z <= spot.z - 13.0, "o Rex passou (z = %.1f)" % (rex.global_position.z - spot.z))
	check(hits > 0.99 and hits < 2.01, "host deu o dano do atropelamento (%.2f golpes)" % hits)
	check(is_equal_approx(seen.hp, hp()), "cliente ve a mesma vida: host %.1f cliente %.1f" % [hp(), seen.hp])
	check(seen.passed and seen.clean, "cliente deixou de colidir e voltou: %s" % [seen])
	check(seen.moved < 0.3 and cp().global_position.distance_to(at) < 0.3,
			"cliente não foi empurrado (%.2f m no cliente)" % seen.moved)
	rex.queue_free()
	await secs(0.5)

func _charge(dino: Dino, goal_z: float) -> void:
	var speed := dino.species.run_speed
	while is_instance_valid(dino) and dino.global_position.z > goal_z:
		await physics_frame
		dino.velocity = Vector3(0.0, -1.0, -speed)
		dino.move_and_slide()
		dino.call("_pass_over", speed)
		dino.call("_publish_motion")
	if is_instance_valid(dino):
		dino.velocity = Vector3.ZERO
		dino.call("_pass_over", 0.0)


## Baú e bolsa no co-op: o cliente abre pelo host, move e divide; os dois veem o mesmo.
func t_storage() -> void:
	var at := Vector3(-30, 0, 30)
	await heal()
	var kit := Catalog.get_item(&"kit_storage_chest")
	cp().place_at(at + Vector3(0, 0.1, 1.8))
	await H.ask("place", [at + Vector3(0, 0.1, 1.8)])
	var host_player := world().get_node("Players/1") as Player
	world().call("_on_structure_built", kit.placed_scene, at, 0.0, 0.0, {}, host_player)
	await secs(1.0)
	var chest := get_nodes_in_group(Durability.GROUP).filter(
		func(d: Node) -> bool: return d.get_parent() is StorageChest)[0].get_parent() as StorageChest
	cp().inventory.load_save_data({})
	give(&"wood", 30)
	await secs(0.5)
	chest.interact(cp())
	await secs(0.8)
	var seen: Dictionary = await H.ask("box")
	check(seen.open and seen.you.size() == 1 and seen.inside.is_empty(), "cliente abre o bau pelo host: %s" % [seen])
	await H.ask("box_move", ["wood", 15, true])
	seen = await H.ask("box")
	check(chest.stock == {"wood": 15} and seen.inside == PackedStringArray(["%s x15" % tr("ITEM_WOOD")]), "cliente poe metade: host=%s cliente=%s" % [chest.stock, seen.inside])
	# Pilhas por lugar (bloco 211): o cliente divide e junta; pedido forjado não muda nada.
	await H.ask("box_arrange", [0, 3, 5])
	seen = await H.ask("box")
	check(seen.inside == PackedStringArray(["%s x10" % tr("ITEM_WOOD"), "%s x5" % tr("ITEM_WOOD")]),
			"cliente divide no bau e ve duas pilhas: %s" % [seen.inside])
	for forged: Array in [[99, 0, 1], [0, 999, 1], [0, 1, -3], [-1, 2, 1]]:
		await H.ask("box_arrange", forged)
	check(chest.get_used_slots() == 2 and chest.stock == {"wood": 15}, "pedidos forjados sao descartados")
	await H.ask("box_arrange", [3, 0, 5])
	check(chest.get_used_slots() == 1 and chest.stock == {"wood": 15}, "cliente junta as pilhas")
	seen = await H.ask("box")
	var mine_stacks: Array = await H.ask("bag_arrange", [0, 4, 7])
	check(cp().inventory.get_slot_stack(4).get("amount") == 7 and mine_stacks == [[0, 8], [4, 7]],
			"cliente divide a mochila e os dois veem igual: %s" % [mine_stacks])
	# Organizar (bloco 225b): o cliente pede, o host reordena e junta, o cliente vê.
	await H.ask("box_arrange", [0, 3, 5])
	await H.ask("box_organize", [ItemSort.Mode.NAME])
	seen = await H.ask("box")
	check(chest.get_used_slots() == 1 and chest.stock == {"wood": 15} and seen.inside == PackedStringArray(["%s x15" % tr("ITEM_WOOD")]),
			"cliente organiza o bau e ve as pilhas juntas: %s" % [seen.inside])
	var bag_order: Array = await H.ask("bag_organize", [ItemSort.Mode.WEIGHT])
	check(bag_order == [["wood", 15]] and cp().inventory.get_slot_stack(0).get("amount") == 15,
			"cliente organiza a mochila: %s" % [bag_order])
	# O host abre o mesmo baú e mexe: o cliente vê.
	host_player.place_at(at + Vector3(1.8, 0.1, 0))
	await secs(0.3)
	chest.interact(host_player)
	await secs(0.3)
	var mine := get_first_node_in_group(StorageBox.PANEL_GROUP) as StoragePanel
	check(mine.visible and mine.get_rows("inside") == seen.inside, "host ve o mesmo bau: %s" % [mine.get_rows("inside")])
	chest.request_move.rpc_id(1, "wood", 5, false)
	await secs(0.8)
	seen = await H.ask("box")
	check(seen.inside == mine.get_rows("inside") and chest.stock == {"wood": 10}, "a retirada do host aparece no cliente: %s" % [seen.inside])
	mine.close()
	await H.ask("box_close")
	check(chest.stock == {"wood": 10}, "fechado o bau, o pedido do cliente e recusado")
	var spot_at := at + Vector3(10, 0.1, 0)
	var dino := world().call("spawn_dino_by_id", &"triceratops", 1, Transform3D(Basis.IDENTITY, spot_at)) as Dino
	await secs(1.0)
	check(dino != null and dino.bag != null and dino.is_adult(), "ha um dino com bolsa")
	if dino == null:
		return
	dino.set_physics_process(false)
	dino.taming.set("_owner_name", "Ana")
	cp().place_at(dino.global_position + Vector3(0, 0.1, 2.0))
	await H.ask("place", [dino.global_position + Vector3(0, 0.1, 2.0)])
	var cargo: ItemData = dino.species.get_carry_items()[0]
	cp().inventory.load_save_data({})
	cp().inventory.add_item(cargo, 8)
	await secs(1.0)
	var bag: Dictionary = await H.ask("bag", [String(dino.name), String(cargo.id), 4])
	check(dino.bag.get_amount(cargo) == 4 and bag.rows == PackedStringArray(["%s x4" % tr(cargo.name_key)]), "cliente divide a pilha com o dino: host=%d cliente=%s" % [dino.bag.get_amount(cargo), bag.rows])


## Bloco 230: o convidado abre a bancada, guarda, fabrica com o que está nela e os dois veem igual.
func t_bench() -> void:
	var at := Vector3(-30, 0, -30)
	await heal()
	var kit := Catalog.get_item(&"kit_rustic_workbench")
	cp().place_at(at + Vector3(0, 0.1, 1.8))
	await H.ask("place", [at + Vector3(0, 0.1, 1.8)])
	world().call("_on_structure_built", kit.placed_scene, at, 0.0, 0.0, {}, world().get_node("Players/1"))
	var bench := world().get_node("Structures").get_child(-1) as CraftingStation
	var recipe: RecipeData = Catalog.get_recipes().filter(
			func(r: RecipeData) -> bool: return r.requires_station == &"rustic_workbench")[0]
	var first: ItemData = recipe.ingredients.keys()[0]
	# Guardado antes de o cliente abrir: vai no nascimento ou na primeira sincronia.
	for item: ItemData in recipe.ingredients:
		bench.storage.deposit(item, recipe.ingredients[item])
	cp().inventory.load_save_data({})
	cp().inventory.add_item(first, 3)
	cp().progress.add_xp(1000000)
	await secs(1.0)
	bench.storage.interact(cp())
	await secs(0.8)
	var seen: Dictionary = await H.ask("bench")
	check(seen.open and seen.inside.size() == recipe.ingredients.size(), "cliente abre a bancada e ve o conteudo: %s" % [seen])
	await H.ask("bench_move", [String(first.id), 3, true])
	seen = await H.ask("bench")
	check(bench.storage.get_amount(first) == recipe.ingredients[first] + 3 and cp().inventory.get_amount(first) == 0,
			"cliente guarda na bancada: %d" % bench.storage.get_amount(first))
	await H.ask("bench_craft", [String(recipe.result_item.id)])
	seen = await H.ask("bench")
	check(cp().inventory.get_amount(recipe.result_item) == recipe.result_amount and bench.storage.get_amount(first) == 3
			and bench.storage.get_amount(recipe.result_item) == 0, "cliente fabrica com o que esta na bancada: %s" % [bench.storage.stock])
	await H.ask("bench_close", [String(first.id)])
	check(bench.storage.get_amount(first) == 3, "fechada a bancada, o pedido do cliente e recusado")
	bench.get_parent().remove_child(bench)
	bench.queue_free()
	await secs(0.8)


## Bloco 218: o convidado troca a sela pela tela do dino; o host decide e os dois veem os mesmos
## espaços.
func t_saddle() -> void:
	add_platform()
	await H.ask("platform")
	await heal()
	var spot_at := spot + Vector3(12, 0.2, 12)
	var dino := world().call("spawn_dino_by_id", &"triceratops", 1, Transform3D(Basis.IDENTITY, spot_at)) as Dino
	await secs(1.0)
	dino.set_physics_process(false)
	dino.taming.set("_owner_name", "Ana")
	await H.ask("place", [dino.global_position + Vector3(0, 0.1, 2.0)])
	cp().inventory.load_save_data({})
	give(&"saddle_triceratops", 1)
	give(&"saddle_cargo_triceratops", 1)
	await secs(1.0)
	var id := String(dino.name)
	var seen: Dictionary = await H.ask("saddle", [id, "saddle_triceratops"])
	check(seen.pressed and dino.saddle_level == 1 and seen.level == 1 and seen.slots == 8 and "0/8" in seen.weight,
			"cliente poe a sela de combate: %s" % [seen])
	dino.bag.add(Catalog.get_item(&"thatch"), 1)
	seen = await H.ask("saddle", [id, "saddle_cargo_triceratops"])
	check(dino.saddle_kind == ItemData.SaddleKind.COMBAT and seen.notice == tr("NOTICE_SADDLE_BAG_NOT_EMPTY") and "1/8" in seen.weight,
			"troca recusada com item na bolsa: %s" % [seen])
	dino.bag.remove(Catalog.get_item(&"thatch"), 1)
	seen = await H.ask("saddle", [id, "saddle_cargo_triceratops"])
	check(dino.saddle_kind == ItemData.SaddleKind.CARGO and seen.kind == ItemData.SaddleKind.CARGO and seen.slots == 48
			and "0/48" in seen.weight and "48" in seen.saddle, "troca para a de carga e o cliente ve 48: %s" % [seen])
	check(cp().inventory.get_amount(Catalog.get_item(&"saddle_triceratops")) == 1
			and cp().inventory.get_amount(Catalog.get_item(&"saddle_cargo_triceratops")) == 0, "a de combate voltou ao convidado")
	dino.queue_free()
	await secs(1.0)


## Bloco 214: o host tira um dino que o cliente está vendo no cartão e na tela do dino. O despawn
## chega no meio do quadro do cliente; qualquer consulta ao dino fora da árvore vira ERROR no log.
func t_release() -> void:
	add_platform()
	await H.ask("platform")
	await heal()
	for with_screen: bool in [false, true]:
		var at := spot + Vector3(0.0, 0.1, -3.0)
		var dino: Dino = world().spawn_dino_by_id(&"triceratops", 1, Transform3D(Basis.IDENTITY, at))
		dino.set_physics_process(false)
		dino.taming.set("_owner_name", cp().player_name)
		dino.taming.set("_is_tamed", true)
		cp().place_at(at + Vector3(0.0, 0.1, 2.0))
		await H.ask("place", [at + Vector3(0.0, 0.1, 2.0)])
		await secs(1.0)
		var shown: Variant = await H.ask("show_dino", [String(dino.name), with_screen])
		check(shown == [true, with_screen], "cliente mostra o dino (cartao, tela): %s" % [shown])
		free_later(dino, 0.5)
		var after: Variant = await H.ask("watch_release", [String(dino.name)])
		check(after == [true, false, false], "despawn: cliente solta o dino (sumiu, cartao, tela): %s" % [after])
	await secs(0.5)

func free_later(node: Node, seconds: float) -> void:
	create_timer(seconds).timeout.connect(node.queue_free)

func _hud() -> Node:
	return root.find_children("*", "PlayerHud", true, false)[0]

func c_show_dino(a: Array) -> Variant:
	var dino := world().get_node("Dinos/" + str(a[0])) as Dino
	_hud().call("_on_target_changed", dino.find_children("*", "DinoInteraction", true, false)[0])
	var screen := root.find_children("*", "DinoScreen", true, false)[0] as DinoScreen
	if a[1]:
		screen.open_for(dino)
		await secs(1.0)
	return [(_hud().call("get_dino_card") as DinoCard).get_dino() == dino, screen.visible]

func c_watch_release(a: Array) -> Variant:
	var card := _hud().call("get_dino_card") as DinoCard
	var screen := root.find_children("*", "DinoScreen", true, false)[0] as DinoScreen
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 10000:
		await process_frame
		# Depois da rede e antes do _process: no quadro do despawn o HUD e o cartão relêem o dino.
		_hud().set("_card_clock", 1.0)
		card.set("_clock", 1.0)
		if world().get_node_or_null("Dinos/" + str(a[0])) == null:
			break
	await secs(0.3)
	return [world().get_node_or_null("Dinos/" + str(a[0])) == null, card.get_dino() != null, screen.visible]


## Bloco 203: o cliente vê nas barrinhas os mesmos valores do host.
func t_egg_bars() -> void:
	var w := world()
	var at := cp().global_position + Vector3(1.5, 0.3, 0.0)
	w._on_egg_laid({"species": "tyrannosaurus", "owner": cp().player_name, "position": at,
			"age": 100.0, "integrity": 60.0, "incubation": 30.0})
	await secs(2.5)
	var egg := w.get_node("Eggs").get_child(w.get_node("Eggs").get_child_count() - 1) as FertileEgg
	var seen: Variant = await H.ask("egg_bars", [String(w.get_path_to(egg))])
	check(seen != null, "cliente ve o ovo posto")
	if seen == null:
		return
	# A integridade e o tempo andam: o cliente pode estar um envio atrasado.
	check(seen[0] == egg.heat and absf(seen[1] - egg.incubation) < 1.5 and absf(seen[2] - egg.integrity) < 1.5,
			"calor, choco e integridade iguais nos dois: %s x %.0f %.1f %.1f" % [seen, egg.heat, egg.incubation, egg.integrity])
	check(absf(seen[3] - egg.spoil_left) <= 5.0 and seen[4] == egg.spoil_by_integrity and seen[5] == egg.is_doomed,
			"tempo ate estragar e cor iguais nos dois: %.0f %s %s" % [egg.spoil_left, egg.spoil_by_integrity, egg.is_doomed])
	check(seen[6], "barrinhas ligadas no cliente, perto do ovo")
	egg.queue_free()
