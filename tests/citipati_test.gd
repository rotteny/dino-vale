extends SceneTree
## Citipati de ponta a ponta: nasce na campina, foge, é domado, bota ovo, choca e volta do save.
## Os números vêm da ficha (data/especies/citipati.tres), para o teste não envelhecer.
## godot --headless --fixed-fps 60 --path <worktree> -s tests/citipati_test.gd
## (exige APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados: o teste apaga o mundo salvo.)

const ErrorCounter = preload("res://tests/error_counter.gd")

const SPECIES_ID: StringName = &"citipati"
const ZONE_ID: StringName = &"z1_campina"

var _checks: int = 0
var _fails: int = 0
var _errors := ErrorCounter.new()
var _world: Node
var _player: Player
var _species: DinoSpecies
## Lugar plano da campina onde os casos acontecem.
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
	_lab = _ground(-20.0, 60.0)
	_check_wild_spawn()
	_clear_wild()
	await _check_flees()
	await _check_taming(&"yellow_berry", _species.taming_food_amount)
	await _check_taming(&"ration_herbivore", ceili(_species.taming_food_amount / 2.0))
	var mother := await _check_laying()
	await _check_hatching()
	await _check_save_and_load(mother)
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
	_player.inventory.max_weight = 9999.0
	_player.needs.set_physics_process(false)


func _ground(x: float, z: float) -> Vector3:
	return _world.layout.ground_point(x, z) + Vector3.UP * 0.2


func _item(id: StringName) -> ItemData:
	return Catalog.get_item(id)


func _clear_inventory() -> void:
	var items := _player.inventory.get_items()
	if not items.is_empty():
		_player.inventory.spend(items)


func _citipatis(tamed: bool) -> Array:
	return get_nodes_in_group(&"beings").filter(
		func(node: Node) -> bool:
			var dino := node as Dino
			return dino != null and dino.species.id == SPECIES_ID and dino.taming.is_tamed() == tamed and not dino.is_queued_for_deletion()
	)


func _make(at: Vector3) -> Dino:
	var dino: Dino = _world.spawn_dino(_species, 1, Transform3D(Basis.IDENTITY, at))
	dino.growth_age = Dino.ADULT_SECONDS
	return dino


func _check_wild_spawn() -> void:
	var wild := _citipatis(false)
	var zone: ZoneData = _world.layout.get_zone(ZONE_ID)
	_check(not wild.is_empty(), "há Citi selvagem no mundo (%d)" % wild.size())
	_check(wild.all(func(d: Dino) -> bool: return zone.contains(d.global_position, 3.0)), "todos na campina")
	_check(
		wild.all(func(d: Dino) -> bool: return d.herd != null and d.herd.size() <= _species.herd_size_max),
		"bando de até %d" % _species.herd_size_max
	)


## Tira os selvagens do mundo: um vizinho sorteado perto do laboratório feria o jogador e
## quebrava o "não revida" de vez em quando.
func _clear_wild() -> void:
	for node in get_nodes_in_group(&"beings"):
		var dino := node as Dino
		if dino != null and not dino.taming.is_tamed():
			dino.free()


func _check_flees() -> void:
	var dino := _make(_lab)
	await _frames(120)
	_player.global_position = dino.global_position + Vector3(0.0, 0.5, 2.5)
	_player.velocity = Vector3.ZERO
	await _frames(5)
	var start_distance := dino.global_position.distance_to(_player.global_position)
	var health := _player.health.get_fraction()
	dino.health.take_damage(5.0, _player)
	var fled := false
	for i in 240:
		await physics_frame
		fled = fled or dino.get_state() == Dino.State.FLEE
	_check(fled and dino.global_position.distance_to(_player.global_position) > start_distance + 4.0, "atacado, foge")
	_check(_player.health.get_fraction() >= health, "não revida")
	dino.queue_free()
	await _frames(3)


func _check_taming(food: StringName, expected_meals: int) -> void:
	var dino := _make(_lab)
	dino.set_physics_process(false)
	await _frames(3)
	dino.taming.add_torpor(200.0)
	dino.receive_torpor(100.0, _player)
	await _frames(3)
	_check(dino.taming.is_asleep(), "nocauteado com torpor")
	dino.set_physics_process(true)
	_clear_inventory()
	_player.inventory.add_item(_item(food), 10)
	var meals := 0
	for i in 10:
		if dino.taming.is_tamed():
			break
		meals += 1 if dino.taming.feed(_player) else 0
		dino.taming._digestion_left = 0.0
		dino.taming.add_torpor(10.0)
		await _frames(1)
	_check(dino.taming.is_tamed() and meals == expected_meals, "doma com %d de %s (%d)" % [expected_meals, food, meals])
	_check(not dino.can_be_ridden(), "domado, não monta")
	_check_bag(dino)
	dino.queue_free()
	await _frames(3)


func _check_bag(dino: Dino) -> void:
	var expected := DinoStats.get_bag_capacity(_species, dino.genes)
	_check(expected > 0.0 and is_equal_approx(dino.bag.get_capacity(), expected), "bolsa de %.1f da ficha" % expected)


func _make_couple() -> Array[Dino]:
	var female := _make(_lab)
	var male := _make(_lab + Vector3(2.5, 0.0, 0.0))
	female.genes.sex = DinoGenes.Sex.FEMALE
	male.genes.sex = DinoGenes.Sex.MALE
	for dino: Dino in [female, male]:
		dino.taming.adopt(_player.player_name)
		dino.change_order()
		dino.food = dino.species.max_food
	return [female, male]


func _last_egg() -> FertileEgg:
	var eggs := _world.get_node("Eggs")
	return eggs.get_child(eggs.get_child_count() - 1) as FertileEgg


func _check_laying() -> Dino:
	_player.health.heal(9999.0)
	_player.global_position = _ground(0.0, 0.0)
	var couple := _make_couple()
	var female := couple[0]
	await _frames(120)
	var before := _world.get_node("Eggs").get_child_count()
	_check(female.breeding.can_mate_with(couple[1]), "casal pode acasalar")
	female.breeding.start_mating(couple[1])
	await _frames(int((_species.mate_seconds + 1.0) * 60.0))
	_check(female.breeding.status == Breeding.Status.PREGNANT, "grávida")
	female.breeding._gestation_left = 0.2
	await _frames(60)
	_check(_world.get_node("Eggs").get_child_count() == before + 1, "ovo botado")
	_check(_last_egg().species_id == SPECIES_ID, "ovo de Citi")
	return female


func _check_hatching() -> void:
	var egg := _last_egg()
	egg.set_physics_process(false)
	var heat := HeatSource.new()
	heat.reach = 7.0
	_world.add_child(heat)
	var ideal := EggRules.ideal_heat(_species)
	var around := Climate.ambient_at(egg.global_position)
	for case: Array in [[_species.egg_heat_min - 5.0, false], [ideal, true], [_species.egg_heat_max + 5.0, false]]:
		heat.intensity = case[0] - around
		heat.global_position = egg.global_position
		heat.force_update_transform()
		_check((egg.read_temperature() == EggRules.Temperature.IDEAL) == case[1], "calor %.0f" % case[0])
	heat.intensity = ideal - around
	var young := _citipatis(true).size()
	egg.tick(egg.hatch_seconds - 1.0)
	_check(egg.get_incubation_fraction() > 0.99, "quase chocando")
	egg.tick(2.0)
	await _frames(5)
	_check(_citipatis(true).size() == young + 1, "filhote nasce domado")
	heat.queue_free()


func _check_save_and_load(mother: Dino) -> void:
	_world._on_egg_laid({"species": String(SPECIES_ID), "genes": mother.genes.to_dict(), "owner": _player.player_name, "position": _lab + Vector3(0.0, 0.0, 6.0)})
	await _frames(3)
	var kept := _last_egg()
	kept.incubation = 42.0
	kept.set_physics_process(false)
	await _frames(60)
	var tamed := _citipatis(true).size()
	var wild := _citipatis(false).size()
	_world.save_world()
	await _enter_world()
	_check(_citipatis(true).size() == tamed, "domados voltam do save (%d)" % tamed)
	_check(_citipatis(false).size() == wild, "mesma contagem de selvagens (%d)" % wild)
	var eggs := _world.get_node("Eggs").get_children()
	_check(eggs.any(func(e: FertileEgg) -> bool: return e.species_id == SPECIES_ID and e.incubation >= 42.0 and e.incubation < 50.0), "ovo salvo com a incubação")
