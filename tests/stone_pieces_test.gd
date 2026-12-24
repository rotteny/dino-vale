extends SceneTree
## Peças de pedra (bloco 216): dados e malhas; construção pelo pedido de verdade ao host, no encaixe
## da grade; troca de madeira por pedra; dano só de Rex e Therizino (fator 0,25); reparo; save e
## desmonte.
## godot --headless --fixed-fps 60 --path <worktree> -s tests/stone_pieces_test.gd
## (use APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados.)

const ErrorCounter = preload("res://tests/error_counter.gd")

const NAMES: Array[String] = ["wall", "door", "roof", "fence", "gate", "gate_giant", "column", "stairs", "stairs_wide"]
## Cota das fundações: dá para a escada curta (até 1,8 m) e para a escadaria (a partir de 1,8 m).
const RISE: float = 1.7
const WIDE_RISE: float = 1.8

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


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _open_world(fresh: bool) -> void:
	change_scene_to_file("res://scenes/ui/main_menu.tscn")
	for i in 20:
		await process_frame
	current_scene.get_node("%TestWorldCheck").button_pressed = fresh
	current_scene.get_node("%AloneButton").pressed.emit()
	await _frames(30)
	_world = current_scene as Node3D
	for node: Node in _world.get_node("Dinos").get_children():
		node.free()
	_player = get_first_node_in_group(&"players") as Player
	await _frames(3)


func _close_world() -> void:
	root.get_node("Network").leave()
	for i in 20:
		await process_frame


func _item(id: String) -> ItemData:
	return Catalog.find_item(StringName(id))


func _have(id: String) -> int:
	return _player.inventory.get_amount(_item(id))


func _pieces(kit_id: String) -> Array[Structure]:
	var found: Array[Structure] = []
	for piece: Structure in get_nodes_in_group(StructureRules.GROUP):
		if not piece.is_queued_for_deletion() and String(piece.kit_id) == kit_id:
			found.append(piece)
	return found


func _stand_near(spot: Vector3) -> void:
	_player.global_position = Vector3(spot.x, 0.1, spot.z + 4.0)
	_player.velocity = Vector3.ZERO


## Pede a peça ao host como o construtor faz. Devolve a peça nova (null se foi recusada).
func _build(kit_id: String, spot: Vector3, yaw: float = 0.0, replace: bool = false, rise: float = RISE) -> Structure:
	_stand_near(spot)
	_player.inventory.add_item(_item(kit_id), 1)
	var before := _pieces(kit_id)
	_player.builder.call("_request_build", StringName(kit_id), spot, yaw, rise, replace)
	await _frames(3)
	for piece in _pieces(kit_id):
		if not piece in before:
			return piece
	return null


func _dino(species: StringName, at: Vector3) -> Dino:
	var dino := load("res://scenes/dinos/dino.tscn").instantiate() as Dino
	dino.species = load("res://data/especies/%s.tres" % species)
	dino.wild_level = 1
	dino.position = at + Vector3(0.0, 0.05, 1.8)
	_world.get_node("Dinos").add_child(dino)
	dino.set_physics_process(false)
	return dino


func _run() -> void:
	await process_frame
	await _open_world(true)
	_data()
	var built := await _build_all()
	await _replace_wood()
	await _damage()
	await _repair()
	await _save_load(built)
	await _dismantle()
	_close_world()
	_check(_errors.count == 0, "sem erros de script (%d)" % _errors.count)
	print("FINAL checks=%d fails=%d" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)


func _data() -> void:
	print("-- dados")
	for piece_name in NAMES:
		var kit := _item("kit_stone_" + piece_name)
		var wood_kit := _item("kit_wood_" + piece_name)
		var recipe := Catalog.find_recipe_for(kit)
		var weight := 0.0
		for ingredient in recipe.ingredients:
			weight += ingredient.weight * recipe.ingredients[ingredient]
		var stone := kit.placed_scene.instantiate() as Structure
		var wood := wood_kit.placed_scene.instantiate() as Structure
		_check(recipe.requires_station == &"carpenter_bench" and recipe.required_level >= 12 \
				and recipe.result_amount == 1 and recipe.ingredients.get(_item("stone"), 0) > 0 \
				and is_equal_approx(weight, kit.weight) and kit.grid_tier == 2 and kit.grid_piece == wood_kit.grid_piece,
				"%s: receita na bancada de carpinteiro e peso do kit %.1f" % [piece_name, kit.weight])
		_check(stone.tier == 2 and stone.kind == wood.kind and stone.max_health > wood.max_health \
				and stone.kit_id == kit.id, "%s: pedra, %d de vida (madeira %d)" % [piece_name, stone.max_health, wood.max_health])
		var meshes := 0
		for node_name: String in ["Mesh", "Frame", "Leaf", "LeafLeft"]:
			var node := stone.get_node_or_null(node_name) as MeshInstance3D
			if node == null:
				continue
			var size := node.mesh.get_aabb().size
			var wood_size := (wood.get_node(node_name) as MeshInstance3D).mesh.get_aabb().size
			if node.mesh is StonePieceMesh and node.mesh.get_surface_count() == 1 and (size - wood_size).abs().length() < 0.35:
				meshes += 1
			else:
				print("     malha ", node_name, " pedra ", size, " madeira ", wood_size)
				meshes -= 100
		_check(meshes > 0, "%s: malha de pedra do mesmo volume da de madeira" % piece_name)
		stone.free()
		wood.free()
	_check(WoodFence.make_mesh(WoodPieceMesh.Part.FENCE, 0.3, 2) is StonePieceMesh \
			and not WoodFence.make_mesh(WoodPieceMesh.Part.FENCE, 0.3, 1) is StonePieceMesh \
			and WoodStairs.make_mesh(1, 1, 1.0, 2) is StonePieceMesh \
			and not WoodStairs.make_mesh(1, 1, 1.0, 1) is StonePieceMesh, "cache de malhas separa o material")


func _build_all() -> Array[String]:
	print("-- construção na grade")
	for cell: Vector2i in [Vector2i(10, 10), Vector2i(11, 10), Vector2i(10, 11), Vector2i(11, 11)]:
		await _build("kit_stone_floor", StructureRules.cell_center(cell))
	_check(_pieces("kit_stone_floor").size() == 4, "4 fundações de pedra (%d)" % _pieces("kit_stone_floor").size())
	# A escadaria chega a 1,8 m ou mais: pede fundações um pouco mais altas, à parte.
	for cell: Vector2i in [Vector2i(20, 10), Vector2i(21, 10)]:
		await _build("kit_stone_floor", StructureRules.cell_center(cell), 0.0, false, WIDE_RISE)
	# [kit, ponto pedido, giro, onde a peça tem de parar (x, z), bordas ou célula].
	var plan: Array = [
		["kit_stone_wall", Vector3(21.3, 0, 20.2), 0.0, Vector2(21, 20)],
		["kit_stone_wall", Vector3(23, 0, 19.8), 0.0, Vector2(23, 20)],
		["kit_stone_wall", Vector3(20.2, 0, 21.1), PI / 2.0, Vector2(20, 21)],
		["kit_stone_door", Vector3(20.1, 0, 23.2), PI / 2.0, Vector2(20, 23)],
		["kit_stone_roof", Vector3(21.4, 0, 20.7), 0.0, Vector2(21, 21)],
		["kit_stone_column", Vector3(23.8, 0, 24.2), 0.0, Vector2(24, 24)],
		["kit_stone_stairs", Vector3(25, 0, 21), PI / 2.0, Vector2(25, 21)],
		["kit_stone_stairs_wide", Vector3(41, 0, 25), 0.0, Vector2(41, 25)],
		["kit_stone_fence", Vector3(34.6, 0, 30.2), 0.0, Vector2(35, 30)],
		["kit_stone_gate", Vector3(41, 0, 30), 0.0, Vector2(42, 30)],
		["kit_stone_gate_giant", Vector3(33, 0, 42), 0.0, Vector2(35, 42)],
	]
	var built: Array[String] = []
	for entry: Array in plan:
		var piece := await _build(entry[0], entry[1], entry[2])
		var at := Vector2.INF if piece == null else Vector2(piece.position.x, piece.position.z)
		_check(piece != null and at.is_equal_approx(entry[3]) and piece.health == piece.max_health \
				and piece.built_by == _player.player_name and _have(entry[0]) == 0,
				"%s instalada em %s, kit gasto" % [entry[0], at])
		if piece != null:
			built.append(entry[0])
		else:
			_player.inventory.spend({_item(entry[0]): 1} as Dictionary[ItemData, int])
	var again := await _build("kit_stone_wall", Vector3(21, 0, 20))
	_check(again == null and _have("kit_stone_wall") == 1, "lugar ocupado: recusa sem gastar o kit")
	_player.inventory.spend({_item("kit_stone_wall"): 1} as Dictionary[ItemData, int])
	return built


func _replace_wood() -> void:
	print("-- madeira para pedra")
	var wood := await _build("kit_wood_wall", Vector3(24, 0, 23), PI / 2.0)
	_check(wood != null, "parede de madeira sobre fundação de pedra")
	var stone := await _build("kit_stone_wall", Vector3(24, 0, 23), PI / 2.0, true)
	_check(stone != null and stone.tier == 2 and _pieces("kit_wood_wall").is_empty(), "a de pedra substitui a de madeira")
	_check(_have("kit_wood_wall") == 1, "o kit de madeira volta")
	var down := await _build("kit_wood_wall", Vector3(24, 0, 23), PI / 2.0, true)
	_check(down == null and stone.tier == 2, "madeira não substitui pedra")
	_player.inventory.spend({_item("kit_wood_wall"): 2} as Dictionary[ItemData, int])


func _damage() -> void:
	print("-- dano: só Rex e Therizino")
	var wall := _pieces("kit_stone_gate_giant")[0]
	for species: StringName in [&"carnotaurus", &"triceratops", &"doedicurus", &"deinonychus"]:
		var dino := _dino(species, wall.position)
		await _frames(1)
		_check(StructureDamage.strike(dino, wall, wall.position) == 0.0 and wall.health == wall.max_health,
				"%s não fere a pedra" % species)
		dino.free()
	for species: StringName in [&"tyrannosaurus", &"therizinosaurus"]:
		var dino := _dino(species, wall.position)
		await _frames(1)
		var before := wall.health
		var dealt := StructureDamage.strike(dino, wall, wall.position)
		var power := dino.get_strike_power()
		_check(dealt > 0.0 and is_equal_approx(dealt, power * 0.25) and is_equal_approx(before - wall.health, dealt),
				"%s fere com fator 0,25 (poder %.0f, dano %.1f)" % [species, power, dealt])
		dino.taming.set("_owner_name", _player.player_name)
		before = wall.health
		_check(StructureDamage.strike(dino, wall, wall.position) == 0.0 and wall.health == before, "%s domado não fere" % species)
		dino.free()
	wall.health = wall.max_health


func _repair() -> void:
	print("-- reparo")
	for piece_name in NAMES:
		var piece := _pieces("kit_stone_" + piece_name)[0]
		var recipe := Catalog.find_recipe_for(piece.get_kit())
		piece.health = piece.max_health * 0.5
		var cost := piece.get_repair_cost()
		var expected := {}
		for ingredient in recipe.ingredients:
			expected[ingredient] = maxi(ceili(recipe.ingredients[ingredient] * 0.5 - 0.0001), 1)
			_player.inventory.add_item(ingredient, int(expected[ingredient]))
		_stand_near(piece.position)
		# Quem apanhou há pouco não aceita reparo: passa o tempo de combate.
		piece.set("_damaged_frame", -1)
		_player.dismantler.call("_request_repair", piece.get_path(), 2)
		_check(Dictionary(cost) == expected and piece.health == piece.max_health and _have("stone") == 0 and _have("plank") == 0,
				"%s: reparo da metade cobra metade da receita" % piece_name)


func _save_load(built: Array[String]) -> void:
	print("-- save e load")
	var gate := _pieces("kit_stone_gate")[0] as WoodGate
	_stand_near(gate.position)
	gate.toggle(_player)
	gate.health = 123.0
	var expected := {}
	for piece: Structure in get_nodes_in_group(StructureRules.GROUP):
		expected[String(piece.name)] = [String(piece.kit_id), piece.tier, roundi(piece.health), piece.position.snapped(Vector3.ONE * 0.01)]
	_close_world()
	await _frames(1)
	await _open_world(false)
	var found := {}
	for piece: Structure in get_nodes_in_group(StructureRules.GROUP):
		found[String(piece.name)] = [String(piece.kit_id), piece.tier, roundi(piece.health), piece.position.snapped(Vector3.ONE * 0.01)]
	for piece_name: String in expected:
		if found.get(piece_name) != expected[piece_name]:
			print("     ", piece_name, " antes ", expected[piece_name], " depois ", found.get(piece_name))
	_check(built.size() == 11 and found == expected, "as %d peças voltam iguais (%d)" % [expected.size(), found.size()])
	var gates := _pieces("kit_stone_gate")
	_check(gates.size() == 1 and (gates[0] as WoodGate).open and is_equal_approx(gates[0].health, 123.0), "portão volta aberto e ferido")
	if gates.size() == 1:
		gates[0].health = gates[0].max_health


func _dismantle() -> void:
	print("-- desmonte")
	for piece_name: String in ["stairs", "stairs_wide", "roof", "door", "wall", "column", "fence", "gate", "gate_giant", "floor"]:
		var kit_id := "kit_stone_" + piece_name
		var total := _pieces(kit_id).size()
		var returned := 0
		for piece in _pieces(kit_id):
			var had := _have(kit_id)
			_stand_near(piece.position)
			_player.dismantler.call("_request_dismantle", piece.get_path(), 2)
			await _frames(3)
			if _have(kit_id) == had + 1:
				returned += 1
				_player.inventory.spend({_item(kit_id): 1} as Dictionary[ItemData, int])
		_check(total > 0 and returned == total and _pieces(kit_id).is_empty(), "%s: desmontada e kit devolvido (%d/%d)" % [piece_name, returned, total])
