extends SceneTree
## Doedicurus, bloco D1 (docs/specs/doedicurus.md): 2 solitários na serra (mundo novo e save
## antigo) sem mudar árvores nem rochas, pacífico com quem passa, revida com a cauda só atrás e
## dos lados a cada 2 s, não fere pedra, e o ovo já tem item, peso e faixa de calor.
## godot --headless --fixed-fps 60 --path <worktree> -s tests/doedicurus_test.gd
## (exige APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados: o teste apaga o mundo salvo.)

const ErrorCounter = preload("res://tests/error_counter.gd")

const SPECIES_ID: StringName = &"doedicurus"
const ZONE_ID: StringName = &"z6_serra"

var _checks: int = 0
var _fails: int = 0
var _errors := ErrorCounter.new()
var _world: Node
var _player: Player
var _species: DinoSpecies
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
	_species = Catalog.get_species(SPECIES_ID)
	_check_data()
	_check_scatter()
	SaveGame.start_new()
	await _enter_world()
	_check_wild_spawn("mundo novo")
	await _check_old_save()
	await _clear_wild()
	_lab = _ground(-20.0, 60.0)
	await _check_peaceful()
	await _check_tail_arc()
	await _check_retaliation()
	await _check_stone()
	_check(_errors.count == 0, "sem erros em runtime (%d)" % _errors.count)
	print("FINAL checks=%d fails=%d" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)


func _check_data() -> void:
	for locale: String in ["pt_BR", "en"]:
		TranslationServer.set_locale(locale)
		_check(TranslationServer.translate(_species.name_key) == &"Doedi", "nome na tela em %s: Doedi" % locale)
	TranslationServer.set_locale("pt_BR")
	_check(not _species.tameable and not _species.wild_nest and not _species.is_rideable, "D1: só selvagem, sem criação nem montaria")
	_check(_species.strikes_behind and not _species.breaks_stone and not _species.flees_when_attacked, "cauda, não quebra pedra, não foge")
	var egg := Catalog.find_egg_item(SPECIES_ID)
	_check(egg != null and egg.id == &"egg_doedicurus" and egg.weight == 6.0, "tem o item do ovo, 6 kg")
	_check(egg != null and ResourceLoader.exists("res://assets/ui/icons/items/%s.png" % egg.id), "ovo tem ícone")
	_check(_species.egg_heat_min == 80.0 and _species.egg_heat_max == 170.0, "faixa de calor do ovo 80 a 170")
	_check(_species.cargo_weight_reduction.get(&"stone", 0.0) == 0.5, "dado: pedra pesa a metade no Doedi")
	var anky := Catalog.get_species(&"ankylosaurus")
	_check(anky.cargo_weight_reduction.get(&"ore", 0.0) == 0.5, "dado: minério pesa a metade no Anky")
	_check(Catalog.find_item(&"stone") != null and Catalog.find_item(&"ore") != null, "os itens dos dados existem")


## A entrada nova no mapa não pode mudar o lugar de árvore, rocha nem arbusto de save antigo.
func _check_scatter() -> void:
	var layout := MapLayout.load_default()
	var with_it := _scatter(layout)
	var without := layout.duplicate(true) as MapLayout
	var zone := without.get_zone(ZONE_ID)
	var entry := zone.get_spawn(SPECIES_ID)
	_check(entry != null and not entry.reserves_ground, "entrada na serra sem reservar chão")
	var spawns := zone.spawns.duplicate()
	spawns.erase(entry)
	zone.spawns = spawns
	var before := _scatter(without)
	_check(with_it == before and with_it.size() > 100, "árvores, rochas e arbustos no mesmo lugar (%d)" % with_it.size())


func _scatter(layout: MapLayout) -> Array:
	var containers: Array[Node3D] = [Node3D.new(), Node3D.new(), Node3D.new()]
	WorldScatter.new(layout).scatter_into(containers[0], containers[1], containers[2])
	var spots: Array = []
	for container in containers:
		for node: Node3D in container.get_children():
			spots.append([String(node.name), node.position])
		container.free()
	return spots


func _enter_world() -> void:
	change_scene_to_file("res://scenes/ui/main_menu.tscn")
	for i in 20:
		await process_frame
	current_scene.get_node("%AloneButton").pressed.emit()
	await _frames(150)
	_world = current_scene
	_player = get_first_node_in_group(&"players") as Player
	_player.needs.set_physics_process(false)


func _ground(x: float, z: float) -> Vector3:
	return _world.layout.ground_point(x, z) + Vector3.UP * 0.2


func _dinos() -> Array:
	return get_nodes_in_group(&"beings").filter(
		func(node: Node) -> bool: return node is Dino and not node.is_queued_for_deletion()
	)


func _clear_wild() -> void:
	for dino: Dino in _dinos():
		dino.queue_free()
	await _frames(3)


func _check_wild_spawn(label: String) -> void:
	var zone: ZoneData = _world.layout.get_zone(ZONE_ID)
	var found := _dinos().filter(func(d: Dino) -> bool: return d.species.id == SPECIES_ID)
	_check(found.size() == 2, "%s: 2 Doedis (%d)" % [label, found.size()])
	for dino: Dino in found:
		var level := dino.genes.get_level()
		_check(zone.contains(dino.global_position, _species.wander_radius), "%s: na serra" % label)
		_check(level >= 5 and level <= 20 and dino.herd != null and dino.herd.size() == 1, "%s: nível %d, sozinho" % [label, level])
	for other: ZoneData in _world.layout.zones:
		if other.id != ZONE_ID:
			_check(other.get_spawn(SPECIES_ID) == null, "%s: fora de %s" % [label, other.id])


## Save de antes do bloco: sem a espécie nos dinos, no mapa e nos alvos de bando.
func _check_old_save() -> void:
	_world.save_world()
	var saved := SaveGame.read()
	saved["dinos"] = (saved["dinos"] as Array).filter(
		func(d: Dictionary) -> bool: return str(d["species"]) != String(SPECIES_ID))
	saved["map_species"] = (saved["map_species"] as Array).filter(
		func(entry: Variant) -> bool: return not str(entry).contains(String(SPECIES_ID)))
	for key: String in (saved["herd_targets"] as Dictionary).keys():
		if key.contains(String(SPECIES_ID)):
			saved["herd_targets"].erase(key)
	_check(SaveGame.write(saved), "save antigo montado")
	# Sem salvar de novo ao sair: o mundo aberto escreveria a espécie de volta.
	await _enter_world()
	_check_wild_spawn("save antigo")


func _make(id: StringName, level: int, at: Vector3) -> Dino:
	var dino: Dino = _world.spawn_dino(Catalog.get_species(id), level, Transform3D(Basis.IDENTITY, at))
	dino.growth_age = Dino.ADULT_SECONDS
	# Pontos divididos por igual, com o ganho médio (70) em cada nível.
	var share := (level - 1) / 5
	for i in dino.genes.points.size():
		dino.genes.points[i] = share + int(i < (level - 1) % 5)
		dino.genes.values[i] = (level - 1) * 14
	dino.taming.setup(dino.species, dino.genes)
	dino._apply_genes()
	return dino


func _place_player(at: Vector3) -> void:
	_player.health.heal(9999.0)
	_player.global_position = at + Vector3.UP * 0.3
	_player.velocity = Vector3.ZERO


## Anda o mundo até `seconds` e devolve os estados por que o dino passou.
func _watch(dino: Dino, seconds: float) -> Dictionary:
	var seen := {}
	for i in int(seconds * 60.0):
		await physics_frame
		seen[dino.get_state()] = true
	return seen


func _near(dino: Dino, distance: float) -> Vector3:
	var at := dino.global_position + Vector3(0.0, 0.0, distance)
	return _ground(at.x, at.z)


## Um Doedi parado no lugar, pronto para o caso.
func _make_one() -> Dino:
	await _clear_wild()
	_place_player(_lab + Vector3(40.0, 0.0, 0.0))
	var dino := _make(SPECIES_ID, 1, _lab)
	await _frames(60)
	return dino


## Ponto no chão a `distance` m do dino, a `degrees` graus da frente dele (180 = atrás).
func _around(dino: Dino, degrees: float, distance: float) -> Vector3:
	var at := dino.global_position + (-dino.global_basis.z).rotated(Vector3.UP, deg_to_rad(degrees)) * distance
	return _ground(at.x, at.z)


func _check_peaceful() -> void:
	var dino := await _make_one()
	var health := _player.health.get_fraction()
	_place_player(_around(dino, 0.0, 4.0))
	var seen := await _watch(dino, 6.0)
	_check(not seen.has(Dino.State.CHASE) and not seen.has(Dino.State.ATTACK) and not seen.has(Dino.State.WARN),
			"jogador ao lado: não é atacado")
	_check(_player.health.get_fraction() >= health, "jogador inteiro")


## O golpe, direto: cone da frente livre, lados e costas acertam.
func _check_tail_arc() -> void:
	for case: Array in [[0.0, false], [30.0, false], [60.0, true], [90.0, true], [-90.0, true], [180.0, true]]:
		var dino := await _make_one()
		dino.set_physics_process(false)
		_place_player(_around(dino, case[0], 2.6))
		await _frames(3)
		var health := _player.health.get_fraction()
		dino._strike_area()
		var hurt := _player.health.get_fraction() < health
		_check(hurt == case[1], "golpe a %d graus da frente: acerta = %s" % [case[0], hurt])


## Ferido, ele vira as costas e bate; a cadência dos golpes é de 2 s.
func _check_retaliation() -> void:
	var dino := await _make_one()
	_place_player(_around(dino, 0.0, 3.0))
	await _frames(30)
	_player.health.heal(9999.0)
	dino.health.take_damage(5.0, _player)
	var hits: Array[float] = []
	var facings: Array[float] = []
	var health := _player.health.get_fraction()
	for i in 1200:
		await physics_frame
		if _player.health.get_fraction() < health:
			hits.append(i / 60.0)
			facings.append((-dino.global_basis.z).dot((_player.global_position - dino.global_position).slide(Vector3.UP).normalized()))
			_player.health.heal(9999.0)
		health = _player.health.get_fraction()
		if hits.size() == 3:
			break
	_check(hits.size() == 3, "ferido, revida (%d golpes)" % hits.size())
	_check(not facings.is_empty() and facings.max() < Dino.TAIL_BLIND_ARC, "bate de costas ou de lado (%s)" % [facings])
	if hits.size() == 3:
		var cycle := (hits[2] - hits[0]) * 0.5
		_check(absf(cycle - 2.0) <= 0.15, "ciclo do golpe %.2f s" % cycle)
	_check(dino.get_strike_power() > 17.0 and dino.get_strike_power() < 19.0, "golpe de nível 1: %.1f" % dino.get_strike_power())


func _check_stone() -> void:
	var dino := await _make_one()
	_check(StructureDamage.get_damage(dino, StructureRules.TIER_STONE) == 0.0, "selvagem não fere pedra")
	_check(StructureDamage.get_damage(dino, StructureRules.TIER_STONE - 1) > 0.0, "mas fere madeira")
