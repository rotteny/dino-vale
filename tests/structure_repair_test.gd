extends SceneTree
## Vida e reparo de móveis e peças (bloco 188): selvagem fere com a regra de material; jogador e
## domado não; custo proporcional; reparo; quebra com sacolinha; save/load.
## godot --headless --fixed-fps 60 --path <worktree> -s tests/structure_repair_test.gd
## (use APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados.)

const ErrorCounter = preload("res://tests/error_counter.gd")

## Canto plano e livre do mapa de teste, longe do jogador.
const BASE := Vector3(30.0, 0.0, 30.0)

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


func _place(kit_id: StringName, at: Vector3) -> Node3D:
	var kit := Catalog.find_item(kit_id)
	_world.call("_on_structure_built", kit.placed_scene, at, 0.0, 0.0, {}, _player)
	var structures := _world.get_node("Structures")
	return structures.get_child(structures.get_child_count() - 1) as Node3D


## Dino parado a `gap` metros ao sul do ponto, de frente para ele.
func _dino(species: StringName, at: Vector3, gap: float = 1.8) -> Dino:
	var dino := load("res://scenes/dinos/dino.tscn").instantiate() as Dino
	dino.species = load("res://data/especies/%s.tres" % species)
	dino.wild_level = 1
	dino.position = at + Vector3(0.0, 0.05, gap)
	_world.get_node("Dinos").add_child(dino)
	dino.set_physics_process(false)
	return dino


func _tame(dino: Dino) -> void:
	dino.taming.set("_owner_name", _player.player_name)


func _bags() -> Array[LootBag]:
	var found: Array[LootBag] = []
	for node: Node in get_nodes_in_group(LootBag.GROUP):
		if not node.is_queued_for_deletion() and (node as LootBag).debris_id != &"":
			found.append(node as LootBag)
	return found


func _give(id: StringName, amount: int) -> void:
	_player.inventory.add_item(Catalog.find_item(id), amount)


func _expected_cost(kit_id: StringName, lost: float) -> Dictionary:
	var recipe := Catalog.find_recipe_for(Catalog.find_item(kit_id))
	var cost := {}
	for item in recipe.ingredients:
		cost[item] = maxi(ceili(float(recipe.ingredients[item]) / maxi(recipe.result_amount, 1) * lost - 0.0001), 1)
	return cost


func _run() -> void:
	await process_frame
	await _open_world(true)
	_data()
	await _damage_and_immunity()
	await _repair()
	await _destroy()
	await _save_load()
	_close_world()
	_check(_errors.count == 0, "sem erros de script (%d)" % _errors.count)
	print("FINAL checks=%d fails=%d" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)


func _data() -> void:
	print("-- dados dos kits")
	var missing: Array[StringName] = []
	for item in Catalog.get_items():
		if item.is_kit() and not StructureRules.is_grid_kind(item.grid_piece) \
				and (item.durability <= 0.0 or Catalog.find_recipe_for(item) == null):
			missing.append(item.id)
	_check(missing.is_empty(), "todo móvel tem vida e receita %s" % [missing])


func _damage_and_immunity() -> void:
	print("-- dano do selvagem e imunidade")
	var bench := _place(&"kit_rustic_workbench", BASE)
	var forge := _place(&"kit_forge", BASE + Vector3(12.0, 0.0, 0.0))
	var bed := _place(&"kit_wood_bed", BASE + Vector3(24.0, 0.0, 0.0))
	await _frames(3)
	var life := Durability.of(bench)
	_check(life != null and life.health == 120.0 and life.tier == 1 and life.is_solid, "bancada com 120 de vida, madeira, sólida")
	_check(Durability.of(bed) != null and not Durability.of(bed).is_solid, "cama não barra o passo")
	_check(life.built_by == _player.player_name, "dono anotado")

	var wild := _dino(&"carnotaurus", bench.position)
	await _frames(2)
	wild.call("_strike_area")
	var expected := 120.0 - wild.get_strike_power() * 0.5
	_check(is_equal_approx(life.health, expected), "selvagem fere com fator de madeira (%.1f)" % life.health)
	wild.rotation.y = PI
	var before := life.health
	wild.call("_strike_area")
	_check(life.health == before, "de costas, o golpe não pega")
	wild.free()

	var tamed := _dino(&"carnotaurus", bench.position)
	_tame(tamed)
	await _frames(2)
	tamed.call("_strike_area")
	_check(life.health == before, "domado não fere o móvel")
	_check(StructureDamage.strike_furniture(tamed, life, bench.position) == 0.0, "nem chamando o golpe direto")
	tamed.free()

	print("  golpe do jogador e flecha")
	_give(&"axe", 1)
	_player.hotbar.equip_tool(Catalog.find_item(&"axe"))
	_player.global_position = bench.position + Vector3(0.0, 0.1, 1.6)
	await _frames(3)
	_player.melee_attack.call("_request_hit", Vector3.FORWARD)
	var ammo := Catalog.find_item(&"arrow")
	_world.call("_on_arrow_shot", load("res://scenes/mundo/arrow.tscn"), ammo,
			bench.position + Vector3(0.0, 0.5, 3.0), Vector3.FORWARD, _player)
	await _frames(40)
	_check(life.health == before, "jogador (golpe e flecha) não fere")

	var strong := _dino(&"carnotaurus", forge.position, 2.0)
	var rex := _dino(&"tyrannosaurus", forge.position + Vector3(0.0, 0.0, 0.0), 2.6)
	await _frames(2)
	strong.call("_strike_area")
	_check(Durability.of(forge).health == 400.0, "pedra: Carnotauro não fere a forja")
	rex.call("_strike_area")
	_check(Durability.of(forge).health < 400.0, "pedra: o Rex fere (%.1f)" % Durability.of(forge).health)
	strong.free()
	rex.free()

	print("  obstáculo na perseguição")
	_player.global_position = bench.position + Vector3(0.0, 0.1, -9.0)
	var hunter := _dino(&"carnotaurus", bench.position, 2.5)
	await _frames(3)
	var found := StructureDamage.find_obstacle(hunter, _player, 2.0)
	_check(found.get("piece") == life, "bancada entre o selvagem e o alvo vira obstáculo")
	_tame(hunter)
	_check(StructureDamage.find_obstacle(hunter, _player, 2.0).is_empty(), "domado não vê obstáculo")
	hunter.free()

	print("  peça da grade")
	var wall := _place(&"kit_wood_wall", BASE + Vector3(0.0, 0.0, 14.0)) as Structure
	await _frames(2)
	var tame_again := _dino(&"carnotaurus", wall.position)
	_tame(tame_again)
	_check(StructureDamage.strike(tame_again, wall, wall.position) == 0.0 and wall.health == wall.max_health,
			"domado não fere a parede")
	tame_again.free()


func _repair() -> void:
	print("-- custo e reparo")
	var bench := _place(&"kit_rustic_workbench", BASE + Vector3(0.0, 0.0, -14.0))
	await _frames(2)
	var life := Durability.of(bench)
	_check(life.get_repair_cost().is_empty(), "inteiro não custa nada")
	life.health = 60.0
	var half := life.get_repair_cost()
	_check(half.size() > 1 and Dictionary(half) == _expected_cost(&"kit_rustic_workbench", 0.5), "metade da vida: metade da receita %s" % [_names(half)])
	life.health = 119.0
	var tiny := life.get_repair_cost()
	_check(tiny.values().all(func(n: int) -> bool: return n == 1) and tiny.size() == half.size(), "arranhão: 1 de cada")
	var wall := _place(&"kit_wood_wall", BASE + Vector3(10.0, 0.0, -14.0)) as Structure
	wall.health = wall.max_health * 0.25
	_check(Dictionary(wall.get_repair_cost()) == _expected_cost(&"kit_wood_wall", 0.75), "parede também segue a receita %s" % [_names(wall.get_repair_cost())])

	life.health = 60.0
	_player.global_position = bench.position + Vector3(0.0, 0.1, 2.0)
	_player.inventory.load_save_data({})
	var dismantler := _player.dismantler
	dismantler.call("_request_repair", life.get_path(), life.tier)
	_check(life.health == 60.0, "sem material não repara")
	for item: ItemData in half:
		_give(item.id, half[item] + 1)
	life.set("_damaged_frame", Engine.get_physics_frames())
	dismantler.call("_request_repair", life.get_path(), life.tier)
	_check(life.health == 60.0, "sob ataque não repara")
	life.set("_damaged_frame", -1)
	_player.global_position = bench.position + Vector3(0.0, 0.1, 20.0)
	dismantler.call("_request_repair", life.get_path(), life.tier)
	_check(life.health == 60.0, "longe demais não repara")
	_player.global_position = bench.position + Vector3(0.0, 0.1, 2.0)
	dismantler.call("_request_repair", life.get_path(), life.tier)
	var left := half.keys().all(func(item: ItemData) -> bool: return _player.inventory.get_amount(item) == 1)
	_check(life.health == 120.0 and left, "repara, cobra o custo exato e sobra 1 de cada")

	# Mira: a caixa do móvel é o que o raio de áreas acha.
	var from := bench.global_position + Vector3(0.0, 0.5, 4.0)
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3(0.0, 0.0, -6.0), Durability.LAYER)
	query.collide_with_areas = true
	await _frames(2)
	_check(_world.get_world_3d().direct_space_state.intersect_ray(query).get("collider") == life, "o raio da mira acha o móvel")
	life.health = 60.0
	var hud := _world.get("_player_hud") as Node
	hud.call("_on_furniture_target", life)
	var label := hud.get("_dismantle_hint") as Label
	_check(label.visible and label.text.contains("[Z]") and label.text.contains("x2"), "dica com o custo: %s" % label.text)


func _names(cost: Dictionary) -> Array:
	return cost.keys().map(func(item: ItemData) -> String: return "%s x%d" % [item.id, cost[item]])


func _destroy() -> void:
	print("-- quebra com sacolinha")
	var fridge := _place(&"kit_fridge", BASE + Vector3(-14.0, 0.0, 0.0)) as Fridge
	await _frames(2)
	fridge.stock = {"meat": 7}
	fridge.stock_old = {"meat": 3}
	var at := fridge.global_position
	var wild := _dino(&"tyrannosaurus", at, 2.0)
	await _frames(2)
	for i in 40:
		if not is_instance_valid(fridge) or not fridge.is_inside_tree():
			break
		wild.call("_strike_area")
	await _frames(3)
	_check(not is_instance_valid(fridge) or not fridge.is_inside_tree(), "o selvagem destrói a geladeira")
	var bags := _bags()
	_check(bags.size() == 1 and bags[0].debris_id == &"kit_fridge", "uma sacolinha (%d)" % bags.size())
	if bags.size() == 1:
		var pack := bags[0].get_pack()
		_check(pack["items"] == {"meat": 7} and pack["old"] == {"meat": 3}, "conteúdo inteiro, velhas continuam velhas %s" % [pack["items"]])
		_check(bags[0].get_prompt().contains(tr("ITEM_KIT_FRIDGE")), "dica diz de onde veio: %s" % bags[0].get_prompt())
	wild.free()

	print("  fundação derrubada leva a bancada")
	var floor_piece := _place(&"kit_wood_floor", BASE + Vector3(-28.0, 0.0, 0.0)) as Structure
	await _frames(2)
	var mortar := _place(&"kit_feeder", floor_piece.position + Vector3(0.0, StructureRules.FLOOR_HEIGHT, 0.0)) as Feeder
	await _frames(2)
	mortar.stock = {"red_berry": 5}
	_world.call("destroy_structure", floor_piece)
	await _frames(3)
	bags = _bags()
	_check(bags.size() == 2 and bags.any(func(b: LootBag) -> bool: return b.debris_id == &"kit_feeder" and b.get_pack()["items"] == {"red_berry": 5}),
			"o cocho quebrado junto vira sacolinha")


func _save_load() -> void:
	print("-- save e load")
	var bench := _place(&"kit_carpenter_bench", BASE + Vector3(0.0, 0.0, 28.0))
	await _frames(2)
	Durability.of(bench).health = 73.0
	var at := bench.global_position
	_close_world()
	await _frames(1)
	await _open_world(false)
	var loaded: Durability = null
	for durability: Durability in get_nodes_in_group(Durability.GROUP):
		if durability.global_position.distance_to(at) < 0.5:
			loaded = durability
	_check(loaded != null and is_equal_approx(loaded.health, 73.0) and not loaded.built_by.is_empty(),
			"vida e dono voltam do save")
	_check(_bags().size() == 2, "sacolinhas de destroços voltam com o kit (%d)" % _bags().size())
	if loaded != null:
		loaded.load_save_data({"health": NAN})
		loaded.load_save_data({"health": -5.0})
		loaded.load_save_data("lixo")
		_check(is_equal_approx(loaded.health, 73.0), "save inválido é ignorado")
