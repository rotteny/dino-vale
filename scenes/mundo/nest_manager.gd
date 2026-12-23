class_name NestManager
extends Node
## Os ninhos selvagens do mundo (docs/specs/ovo-selvagem.md). Criado por código em todo
## computador, para o MultiplayerSpawner daqui repetir os ninhos nos clientes; a lógica
## (quem bota, quanto dura, recarga e save) roda só no host.

const NEST_SCENE: PackedScene = preload("res://scenes/mundo/nest.tscn")
## Folga do ninho a árvore, rocha, veio e pedregulho, em metros.
const OBSTACLE_CLEARANCE: float = 1.2
## Distância entre o corpo da mãe e o ninho, em metros.
const SIDE_GAP: float = 0.9
const MAX_SLOPE: float = 30.0
const SPOT_ANGLES: int = 8
## Estados em que a fêmea está fora de briga e pode botar.
const PEACEFUL_STATES: Array[Dino.State] = [Dino.State.IDLE, Dino.State.WANDER, Dino.State.EAT]

var config: NestConfig
var book: NestBook
var layout: MapLayout

var _nests: Node3D
var _spawner: MultiplayerSpawner
var _check_left: float = 0.0
var _next_name: int = 1


func _init() -> void:
	name = "NestManager"
	config = NestConfig.load_default()
	book = NestBook.new(config)
	_nests = Node3D.new()
	_nests.name = "Nests"
	add_child(_nests)
	_spawner = MultiplayerSpawner.new()
	_spawner.name = "NestSpawner"
	_spawner.spawn_path = NodePath("../Nests")
	_spawner.spawn_function = _create_nest
	add_child(_spawner)


func _physics_process(delta: float) -> void:
	if multiplayer.is_server() and layout != null:
		tick(delta)


## Avança recargas e durações e, de tempos em tempos, procura quem bote. Público para os testes.
func tick(delta: float) -> void:
	book.tick(delta)
	for nest in get_nests():
		nest.left -= delta
		if nest.left <= 0.0:
			remove(nest)
	_check_left -= delta
	if _check_left <= 0.0:
		_check_left = config.check_seconds
		check()


func get_nests() -> Array[Nest]:
	var result: Array[Nest] = []
	for node: Node in _nests.get_children():
		var nest := node as Nest
		if nest != null and not nest.is_queued_for_deletion():
			result.append(nest)
	return result


## Só no host, na abertura do mundo: a espera das zonas conta desde já.
func prepare(map_layout: MapLayout) -> void:
	layout = map_layout
	for key in _get_keys():
		book.ensure(key)


## Só no host: cada zona e espécie com macho e fêmea em condição e sem recarga ganha um ninho.
func check() -> void:
	var candidates: Array[Dictionary] = []
	for being: Node in get_tree().get_nodes_in_group(Dino.BEINGS_GROUP):
		var dino := being as Dino
		if dino == null or dino.is_queued_for_deletion() or not dino.species.tameable:
			continue
		if dino.herd == null or dino.herd.zone_id.is_empty():
			continue
		candidates.append({
			"key": NestRules.key_of(dino.herd.zone_id, dino.species.id),
			"species": dino.species,
			"sex": dino.genes.sex,
			"adult": dino.is_adult(),
			"dead": dino.health.is_dead(),
			"asleep": dino.taming.is_asleep(),
			"tamed": dino.taming.is_tamed(),
			"fighting": not dino.get_state() in PEACEFUL_STATES,
			"dino": dino,
		})
	for entry in book.pick_mothers(candidates):
		var mother := entry["dino"] as Dino
		var spot := find_spot(mother)
		if not spot.is_finite():
			continue
		var genes := NestRules.roll_egg_genes(mother.genes.get_level(), book.rng)
		place(mother.species.id, mother.herd.zone_id, spot, genes, config.nest_seconds, mother)


## Só no host: põe um ninho no mundo. Null se a zona já tem um desta espécie.
func place(species_id: StringName, zone_id: StringName, spot: Vector3, genes: DinoGenes,
		seconds: float, mother: Dino = null) -> Nest:
	var key := NestRules.key_of(zone_id, species_id)
	if book.is_open(key):
		return null
	var nest := _spawner.spawn({"name": "Nest%d" % _next_name, "species": species_id, "position": spot}) as Nest
	_next_name += 1
	if nest == null:
		return null
	nest.zone_id = zone_id
	nest.genes = genes
	nest.left = clampf(seconds, 0.0, config.nest_seconds)
	if mother != null:
		nest.bind_mother(mother, config.mother_radius)
	nest.egg_taken.connect(_on_egg_taken.bind(nest))
	book.open(key)
	return nest


## Só no host: o ninho sai do mundo e a recarga começa.
func remove(nest: Nest) -> void:
	book.close(nest.get_key())
	nest.release_mother()
	nest.queue_free()


func _on_egg_taken(player: Player, nest: Nest) -> void:
	var species_id := nest.species_id
	var center := nest.global_position
	remove(nest)
	anger(species_id, center, player)


## Só no host: os adultos da espécie perto do ninho, e o bando deles, se voltam contra o ladrão.
func anger(species_id: StringName, center: Vector3, thief: Player) -> void:
	var angry: Array[Dino] = []
	for being: Node in get_tree().get_nodes_in_group(Dino.BEINGS_GROUP):
		var dino := being as Dino
		if dino != null and dino.species.id == species_id and dino.can_defend_egg() \
				and dino.global_position.distance_to(center) <= config.anger_radius:
			angry.append(dino)
	for near: Dino in angry.duplicate():
		if near.herd == null:
			continue
		for member in near.herd.get_members():
			if not angry.has(member) and member.can_defend_egg() \
					and member.global_position.distance_to(near.global_position) <= Herd.ALERT_RANGE:
				angry.append(member)
	for dino in angry:
		dino.defend_egg(thief, center, config.anger_seconds)


## Um lugar livre ao lado da fêmea. Vetor não finito se não há.
func find_spot(mother: Dino) -> Vector3:
	var near := mother.species.body_radius + SIDE_GAP
	var side := mother.global_basis.x
	side.y = 0.0
	side = side.normalized() if not side.is_zero_approx() else Vector3.RIGHT
	for distance: float in [near, near + 1.5]:
		for i in SPOT_ANGLES:
			var at := mother.global_position + side.rotated(Vector3.UP, TAU * i / SPOT_ANGLES) * distance
			var spot := layout.ground_point(at.x, at.z)
			if is_spot_free(spot):
				return spot
	return Vector3.INF


## Chão livre e longe das bases (a mesma folga do renascimento). Jogador perto não impede.
func is_spot_free(spot: Vector3) -> bool:
	if absf(spot.x) > layout.half_size - 20.0 or absf(spot.z) > layout.half_size - 20.0:
		return false
	if layout.slope_at(spot.x, spot.z) > MAX_SLOPE:
		return false
	var tree := get_tree()
	for node: Node in tree.get_nodes_in_group(Bush.STRUCTURES_GROUP):
		var piece := node as Structure
		if piece != null and piece.is_foundation() and not piece.is_queued_for_deletion() \
				and piece.global_position.distance_to(spot) < config.foundation_clearance:
			return false
	for node: Node in tree.get_nodes_in_group(Boulder.GROUP):
		var boulder := node as Boulder
		if boulder.global_position.distance_to(spot) < OBSTACLE_CLEARANCE + boulder.size * WorldScatter.BOULDER_HALF_WIDTH:
			return false
	for group in [&"trees", &"rocks", &"ore_veins"]:
		for node: Node in tree.get_nodes_in_group(group):
			if (node as Node3D).global_position.distance_to(spot) < OBSTACLE_CLEARANCE:
				return false
	return true


## Mundo de teste: um casal de Trike perto do ponto de início, com o ninho ao lado.
func place_test_nest(world: Node3D, population: WildPopulation, center: Vector3) -> Nest:
	var species := Catalog.get_species(&"triceratops")
	var at := layout.ground_point(center.x, center.z - 30.0)
	var zone := layout.find_zone_for(species.id, at)
	if zone == null:
		return null
	# Bando sem zona: some como qualquer selvagem, sem contar nos bandos da zona.
	var herd := population.create_loose_herd(species.id)
	var mother: Dino = null
	for index in 2:
		var spot := at + Vector3(index * 6.0, 0.3, 0.0)
		var dino := world.spawn_dino(species, 10, Transform3D(Basis.IDENTITY, spot)) as Dino
		dino.genes.sex = DinoGenes.Sex.FEMALE if index == 0 else DinoGenes.Sex.MALE
		dino.join_herd(herd)
		if index == 0:
			mother = dino
	var nest_at := layout.ground_point(at.x - species.body_radius - SIDE_GAP, at.z)
	return place(species.id, zone.id, nest_at, NestRules.roll_egg_genes(10, book.rng), config.nest_seconds, mother)


## O que o save guarda: ninhos (com a mãe, pelo nome do nó) e as recargas.
func get_save_data() -> Array:
	var result: Array = []
	for nest in get_nests():
		var entry := {
			"species": String(nest.species_id),
			"zone": String(nest.zone_id),
			"position": SaveGame.from_vector(nest.global_position),
			"genes": nest.genes.to_dict(),
			"left": nest.left,
		}
		if is_instance_valid(nest.mother):
			entry["mother"] = String(nest.mother.name)
		result.append(entry)
	return result


## Devolve ninhos e recargas, com os dinos já no mundo. Save antigo não tem as chaves: sem
## ninho, e as esperas são sorteadas. O que vier malformado é ignorado.
func load_save_data(saved_nests: Variant, saved_cooldowns: Variant, dinos: Node) -> void:
	var keys := _get_keys()
	book.load_save_data(saved_cooldowns, keys)
	for key in keys:
		book.ensure(key)
	if not saved_nests is Array:
		return
	for data: Variant in saved_nests:
		if not data is Dictionary:
			continue
		var entry := data as Dictionary
		var species_id := StringName(str(entry.get("species", "")))
		var zone_id := StringName(str(entry.get("zone", "")))
		var position: Variant = entry.get("position")
		var left: Variant = entry.get("left")
		if not keys.has(NestRules.key_of(zone_id, species_id)) or not _is_valid_position(position):
			continue
		if not (left is float or left is int) or not is_finite(float(left)) or float(left) <= 0.0:
			continue
		var genes := DinoGenes.from_dict(entry.get("genes", {}))
		var mother := _find_mother(dinos, str(entry.get("mother", "")), species_id)
		place(species_id, zone_id, SaveGame.to_vector(position), genes, float(left), mother)


func _find_mother(dinos: Node, wanted: String, species_id: StringName) -> Dino:
	for node: Node in dinos.get_children():
		var dino := node as Dino
		if dino != null and String(dino.name) == wanted and dino.species.id == species_id \
				and not dino.taming.is_tamed() and not dino.health.is_dead():
			return dino
	return null


## Todas as chaves possíveis: zona do mapa com espécie domável.
func _get_keys() -> Array[String]:
	var keys: Array[String] = []
	for zone in layout.zones:
		for entry in zone.spawns:
			if Catalog.has_species(entry.species_id) and Catalog.get_species(entry.species_id).tameable:
				keys.append(NestRules.key_of(zone.id, entry.species_id))
	return keys


func _is_valid_position(value: Variant) -> bool:
	if not value is Array or (value as Array).size() != 3:
		return false
	for part: Variant in value:
		if not (part is float or part is int) or not is_finite(float(part)):
			return false
	return true


func _create_nest(data: Dictionary) -> Node:
	var nest := NEST_SCENE.instantiate() as Nest
	nest.name = data["name"]
	nest.species_id = data["species"]
	nest.position = data["position"]
	return nest
