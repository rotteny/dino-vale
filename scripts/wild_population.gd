class_name WildPopulation
extends RefCounted
## População de selvagens por zona, em bandos: semeia o que falta e escolhe onde cada vaga
## reabre. Só quem hospeda usa. A lista de vagas (`pending_respawns`) continua sendo do mundo:
## aqui ficam os bandos, as contas e a escolha do lugar, sem nó, para testar sem esperar quadros.
##
## Regras (docs/specs/para-rex-bronto.md, seções 9 e 10): a vaga é de um bando inteiro, abre
## quando o último membro some e reabre dentro da zona da espécie, a >= 50 m de fundação e
## >= 40 m de qualquer jogador, adultos e com os dois sexos. Zona sem lugar que sirva (base em
## cima, jogador perto): a vaga espera e tenta de novo. Não há teto para o mundo todo.
##
## Nenhum selvagem vem posto na cena: todos nascem aqui, em pontos sorteados na zona, com os
## bandos afastados uns dos outros, longe do ponto de início e sem passar do perigo da zona.

## Distância mínima de um jogador e de uma fundação para um selvagem nascer, em metros.
const PLAYER_CLEARANCE: float = 40.0
const FOUNDATION_CLEARANCE: float = 50.0
## Distância mínima do ponto de início para um carnívoro (o Comp também) nascer, em metros.
## Os outros seguem `PLAYER_CLEARANCE`.
const PREDATOR_START_CLEARANCE: float = 50.0
## Fração do raio da zona em que os bandos são sorteados.
const SPAWN_RADIUS_FRACTION: float = 0.97
## Espaçamento entre bandos, como fração de sqrt(área da zona / total de bandos da zona):
## maior entre bandos da mesma espécie, menor entre espécies diferentes. Se não couber, cede
## a cada tentativa (`HERD_TRIES`) até zero.
const SAME_SPECIES_SPACING: float = 0.7
const OTHER_SPECIES_SPACING: float = 0.35
## Folga de árvore, rocha, veio e pedregulho, para o bicho não nascer encaixado nela.
const OBSTACLE_CLEARANCE: float = 3.5
## Segundos de espera quando a zona não tem lugar que sirva agora.
const RETRY_SECONDS: float = 60.0
const SPOT_TRIES: int = 40
## Quanto além do raio da zona um selvagem ainda conta como "da zona" (eles passeiam).
const ZONE_MARGIN: float = 25.0
## Tentativas de achar um lugar onde o bando inteiro caiba.
const HERD_TRIES: int = 5
## Selvagem solto (save antigo, cena) entra no bando da mesma espécie que está a esta distância.
const JOIN_RANGE: float = 20.0
## Limite do id de bando que um save pode trazer.
const MAX_HERD_ID: int = 1000000000

var layout: MapLayout
## Chamada para criar o dino: (species_id: StringName, level: int, at: Transform3D) -> Dino.
var spawn_dino: Callable
## Raiz dos jogadores (os filhos são Player).
var players_root: Node
var rng := RandomNumberGenerator.new()
## Onde o jogador nasce e renasce: nada nasce perto, mesmo sem jogador no mundo ainda.
var start_point := Vector3.INF
## Outros pontos a evitar (onde os jogadores do save vão voltar), só na primeira semeadura.
var keep_away: Array[Vector3] = []
## Bandos do mundo, por id. Bando sem ninguém sai na próxima contagem.
var herds: Dictionary[int, Herd] = {}
## Quantos bandos cada zona mantém neste mundo: "zona/espécie" -> número sorteado. Vai no save.
var herd_targets: Dictionary = {}

var _next_herd_id: int = 1


func _init(map_layout: MapLayout, spawner: Callable, players: Node) -> void:
	layout = map_layout
	spawn_dino = spawner
	players_root = players
	rng.randomize()


## Selvagens vivos desta espécie que moram na zona: {"total", "female", "male"}.
func count_wild(tree: SceneTree, zone: ZoneData, species_id: StringName) -> Dictionary:
	var result := {"total": 0, "female": 0, "male": 0, "corpses": 0}
	for being: Node in tree.get_nodes_in_group(Dino.BEINGS_GROUP):
		var dino := being as Dino
		if dino == null or dino.species.id != species_id or dino.is_queued_for_deletion():
			continue
		if dino.taming.is_tamed() or not zone.contains(dino.global_position, ZONE_MARGIN):
			continue
		if dino.health.is_dead():
			result["corpses"] += 1
			continue
		result["total"] += 1
		result["female" if dino.genes.sex == DinoGenes.Sex.FEMALE else "male"] += 1
	return result


## A zona que cuida desta vaga: a que contém o ponto e mantém a espécie; senão a mais perto.
func zone_for_vacancy(species_id: StringName, position: Vector3) -> ZoneData:
	var zone := layout.zone_at(position)
	if zone != null and zone.get_spawn(species_id) != null:
		return zone
	return layout.find_zone_for(species_id, position)


## Vagas pendentes desta espécie que pertencem à zona.
func count_pending(zone: ZoneData, species_id: StringName, pending: Array[Dictionary]) -> int:
	var amount := 0
	for entry in pending:
		if StringName(entry["species"]) == species_id and zone_for_vacancy(species_id, entry["position"] as Vector3) == zone:
			amount += 1
	return amount


## A zona aceita uma espécie deste perigo?
static func is_allowed(zone: ZoneData, species: DinoSpecies) -> bool:
	return species.danger <= zone.max_danger


## Semeia os bandos que faltam em todas as zonas. Devolve quantos selvagens criou.
func seed_zones(tree: SceneTree, pending: Array[Dictionary]) -> int:
	var created := 0
	for zone in layout.zones:
		for entry in zone.spawns:
			if not _check_allowed(zone, Catalog.get_species(entry.species_id)):
				continue
			var missing := get_herd_target(zone, entry) - count_herds(zone, entry.species_id) \
					- count_pending(zone, entry.species_id, pending)
			for index in maxi(missing, 0):
				var herd := spawn_herd(tree, zone, entry)
				if herd != null:
					created += herd.size()
				else:
					pending.append(_vacancy(entry.species_id, zone, RETRY_SECONDS))
	return created


## Uma vaga que reabre `seconds` depois, no centro da zona (o ponto só indica a zona).
func _vacancy(species_id: StringName, zone: ZoneData, seconds: float) -> Dictionary:
	return {"species": String(species_id), "position": Vector3(zone.center.x, 0.0, zone.center.y), "left": seconds}


## Quantos bandos a zona mantém neste mundo. Sorteado uma vez por zona e espécie.
func get_herd_target(zone: ZoneData, entry: ZoneSpawn) -> int:
	var key := "%s/%s" % [zone.id, entry.species_id]
	var highest := maxi(entry.herds_min, entry.herds_max)
	if not herd_targets.has(key):
		herd_targets[key] = rng.randi_range(entry.herds_min, highest)
	return clampi(int(herd_targets[key]), entry.herds_min, highest)


## Devolve os sorteios do save. Save antigo não tem: sorteia de novo. Lixo é ignorado.
func load_herd_targets(saved: Variant) -> void:
	herd_targets.clear()
	if not saved is Dictionary:
		return
	for zone in layout.zones:
		for entry in zone.spawns:
			var key := "%s/%s" % [zone.id, entry.species_id]
			var value: Variant = (saved as Dictionary).get(key)
			if (value is int or value is float) and is_finite(float(value)):
				herd_targets[key] = clampi(int(value), entry.herds_min, maxi(entry.herds_min, entry.herds_max))


## Bandos desta espécie que a zona tem, com algum selvagem (vivo ou corpo). Vale o bando,
## não onde os bichos estão: quem passeia para fora continua sendo da zona.
func count_herds(zone: ZoneData, species_id: StringName) -> int:
	var amount := 0
	for id: int in herds.keys():
		var herd := herds[id]
		if herd.is_empty():
			herds.erase(id)
			continue
		if herd.zone_id != zone.id or herd.species_id != species_id:
			continue
		for member in herd.get_members():
			if not member.taming.is_tamed():
				amount += 1
				break
	return amount


## Cria um bando adulto na zona, com os membros juntos. Null se não cabe em lugar nenhum agora.
func spawn_herd(tree: SceneTree, zone: ZoneData, entry: ZoneSpawn) -> Herd:
	var species := Catalog.get_species(entry.species_id)
	if not _check_allowed(zone, species):
		return null
	var amount := rng.randi_range(species.herd_size_min, maxi(species.herd_size_min, species.herd_size_max))
	var spots := pick_herd_spots(tree, zone, species, amount)
	if spots.is_empty():
		return null
	var wild := count_wild(tree, zone, entry.species_id)
	var first_sex := _missing_sex(int(wild["female"]), int(wild["male"]))
	var herd := _create_herd(entry.species_id, zone)
	for index in spots.size():
		# Os dois primeiros formam casal; o resto é sorteado.
		var sex := first_sex
		if index == 1:
			sex = _other_sex(first_sex)
		elif index > 1:
			sex = _missing_sex(0, 0)
		_spawn_member(herd, entry, spots[index], sex)
	return herd


func _spawn_member(herd: Herd, entry: ZoneSpawn, spot: Vector3, sex: DinoGenes.Sex) -> void:
	var level := rng.randi_range(entry.level_min, maxi(entry.level_min, entry.level_max))
	var dino := spawn_dino.call(entry.species_id, level, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), spot)) as Dino
	if dino != null:
		dino.genes.sex = sex
		dino.join_herd(herd)


## O sexo que falta (menos representado); empate sorteia.
func _missing_sex(females: int, males: int) -> DinoGenes.Sex:
	if females == males:
		return DinoGenes.Sex.MALE if rng.randf() < 0.5 else DinoGenes.Sex.FEMALE
	return DinoGenes.Sex.FEMALE if females < males else DinoGenes.Sex.MALE


func _other_sex(sex: DinoGenes.Sex) -> DinoGenes.Sex:
	return DinoGenes.Sex.MALE if sex == DinoGenes.Sex.FEMALE else DinoGenes.Sex.FEMALE


## Reabre uma vaga do mundo. Devolve true se a vaga some (o bando nasceu, ou a zona já tem
## os bandos dela: save antigo tinha uma vaga por bicho) e false se não há lugar agora.
## Vaga sem zona que a mantenha (save de outra versão): um selvagem no ponto guardado.
func fill_vacancy(tree: SceneTree, entry: Dictionary) -> bool:
	var species_id := StringName(entry["species"])
	var position := entry["position"] as Vector3
	var zone := zone_for_vacancy(species_id, position)
	if zone == null:
		var at := layout.ground_point(position.x, position.z)
		var dino := spawn_dino.call(species_id, 0, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), at)) as Dino
		if dino != null:
			dino.join_herd(_create_herd(species_id, null))
		return true
	var spawn := zone.get_spawn(species_id)
	if not _check_allowed(zone, Catalog.get_species(species_id)):
		return true
	if count_herds(zone, species_id) >= get_herd_target(zone, spawn):
		return true
	return spawn_herd(tree, zone, spawn) != null


## Recoloca um dino carregado no bando que o save guardou. Domado, save antigo ou dado
## inválido ficam sem bando (os selvagens são agrupados depois por `adopt_strays`).
func join_saved(dino: Dino, data: Variant) -> void:
	if dino == null or dino.taming.is_tamed() or not data is Dictionary:
		return
	var raw: Variant = (data as Dictionary).get("id")
	if not (raw is int or raw is float) or not is_finite(float(raw)) or float(raw) < 1.0 or float(raw) > MAX_HERD_ID:
		return
	var id := int(raw)
	var herd: Herd = herds.get(id)
	if herd == null:
		var zone := layout.get_zone(StringName(str((data as Dictionary).get("zone", ""))))
		herd = _create_herd(dino.species.id, zone, id)
	elif herd.species_id != dino.species.id or herd.size() >= dino.species.herd_size_max:
		return
	dino.join_herd(herd)


## Agrupa os selvagens sem bando (cena do mapa, save antigo): cada um entra no bando vizinho da
## mesma espécie que tenha vaga, ou abre um bando. Com `complete` (mundo novo), bando menor que
## o mínimo da espécie ganha os companheiros que faltam.
func adopt_strays(tree: SceneTree, complete: bool) -> void:
	var created: Array[Herd] = []
	for being: Node in tree.get_nodes_in_group(Dino.BEINGS_GROUP):
		var dino := being as Dino
		if dino == null or dino.herd != null or dino.taming.is_tamed() or dino.health.is_dead() \
				or dino.is_queued_for_deletion():
			continue
		var herd := _find_neighbor_herd(dino)
		if herd == null:
			herd = _create_herd(dino.species.id, zone_for_vacancy(dino.species.id, dino.global_position))
			created.append(herd)
		dino.join_herd(herd)
	if complete:
		for herd in created:
			_complete_herd(tree, herd)


func _find_neighbor_herd(dino: Dino) -> Herd:
	for herd: Herd in herds.values():
		if herd.species_id != dino.species.id or herd.size() >= dino.species.herd_size_max:
			continue
		for member in herd.get_members():
			if member.global_position.distance_to(dino.global_position) <= JOIN_RANGE:
				return herd
	return null


func _complete_herd(tree: SceneTree, herd: Herd) -> void:
	var zone := layout.get_zone(herd.zone_id)
	if zone == null or herd.is_empty():
		return
	var first := herd.get_members()[0]
	var size := herd.size()
	if size >= first.species.herd_size_min:
		return
	var sex := _other_sex(first.genes.sex)
	var spots: Array[Vector3] = [first.global_position]
	_fill_spots(tree, spots, first.species, 1 + first.species.herd_size_min - size)
	for index in range(1, spots.size()):
		_spawn_member(herd, zone.get_spawn(herd.species_id), spots[index], sex)


## Bando fora de zona (mundo de teste).
func create_loose_herd(species_id: StringName) -> Herd:
	return _create_herd(species_id, null)


func _create_herd(species_id: StringName, zone: ZoneData, id: int = 0) -> Herd:
	var herd := Herd.new()
	herd.id = id if id > 0 else _next_herd_id
	_next_herd_id = maxi(_next_herd_id, herd.id + 1)
	herd.species_id = species_id
	if zone != null:
		herd.zone_id = zone.id
		herd.home = layout.ground_point(zone.center.x, zone.center.y)
	herds[herd.id] = herd
	return herd


func _check_allowed(zone: ZoneData, species: DinoSpecies) -> bool:
	if is_allowed(zone, species):
		return true
	push_warning("%s (perigo %d) recusado na zona %s (máximo %d)." % [species.id, species.danger, zone.id, zone.max_danger])
	return false


## Espaçamento pedido entre um bando novo e outro da mesma espécie, em metros.
func get_herd_spacing(zone: ZoneData) -> float:
	var total := 0
	for entry in zone.spawns:
		total += get_herd_target(zone, entry)
	var radius := zone.radius * SPAWN_RADIUS_FRACTION
	return SAME_SPECIES_SPACING * sqrt(PI * radius * radius / maxi(total, 1))


## Nenhum selvagem de outro bando perto demais? `spacing` é a da mesma espécie.
func _is_spaced(spot: Vector3, species_id: StringName, spacing: float) -> bool:
	if spacing <= 0.0:
		return true
	var other := spacing * OTHER_SPECIES_SPACING / SAME_SPECIES_SPACING
	for herd: Herd in herds.values():
		var needed := spacing if herd.species_id == species_id else other
		for member in herd.get_members():
			if not member.taming.is_tamed() and _flat_distance(member.global_position, spot) < needed:
				return false
	return true


## Lugares para um bando inteiro, a poucos metros um do outro. Vazio se não couber.
func pick_herd_spots(tree: SceneTree, zone: ZoneData, species: DinoSpecies, amount: int) -> Array[Vector3]:
	for attempt in HERD_TRIES:
		var spawn := zone.get_spawn(species.id)
		var max_slope := spawn.max_slope if spawn != null else 90.0
		# A última tentativa já não pede espaçamento: melhor bandos vizinhos que bando nenhum.
		var spacing := get_herd_spacing(zone) * (1.0 - float(attempt) / float(HERD_TRIES - 1))
		var anchor := pick_spot(tree, zone, _clearance(species), max_slope, species, spacing)
		if not anchor.is_finite():
			continue
		var spots: Array[Vector3] = [anchor]
		_fill_spots(tree, spots, species, amount)
		if spots.size() == amount:
			return spots
	return [] as Array[Vector3]


## Junta lugares em volta do primeiro até `amount`, já com o espaço pessoal da espécie entre eles.
func _fill_spots(tree: SceneTree, spots: Array[Vector3], species: DinoSpecies, amount: int) -> void:
	var gap := maxf(1.5, species.herd_spacing)
	for attempt in SPOT_TRIES:
		if spots.size() >= amount:
			return
		var offset := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(gap, gap * 1.8)
		var x := spots[0].x + offset.x
		var z := spots[0].z + offset.y
		if absf(x) > layout.half_size - 20.0 or absf(z) > layout.half_size - 20.0:
			continue
		var spot := layout.ground_point(x, z) + Vector3.UP * 0.15
		var is_clear := is_spot_free(tree, spot, _clearance(species), _is_predator(species))
		for other in spots:
			is_clear = is_clear and other.distance_to(spot) >= gap * 0.8
		if is_clear:
			spots.append(spot)


## Um ponto da zona que serve para nascer. Vetor não finito se nenhum das tentativas serviu.
func pick_spot(tree: SceneTree, zone: ZoneData, clearance: float = OBSTACLE_CLEARANCE,
		max_slope: float = 90.0, species: DinoSpecies = null, spacing: float = 0.0) -> Vector3:
	for attempt in SPOT_TRIES:
		var angle := rng.randf() * TAU
		var distance := sqrt(rng.randf()) * zone.radius * SPAWN_RADIUS_FRACTION
		var x := zone.center.x + cos(angle) * distance
		var z := zone.center.y + sin(angle) * distance
		if absf(x) > layout.half_size - 20.0 or absf(z) > layout.half_size - 20.0:
			continue
		var spot := layout.ground_point(x, z) + Vector3.UP * 0.15
		if layout.slope_at(x, z) > max_slope or not is_spot_free(tree, spot, clearance, _is_predator(species)):
			continue
		if species == null or _is_spaced(spot, species.id, spacing):
			return spot
	return Vector3(INF, INF, INF)


## Folga de árvore e rocha conforme o tamanho: o gigante precisa de meio corpo.
func _clearance(species: DinoSpecies) -> float:
	return maxf(OBSTACLE_CLEARANCE, species.body_length * 0.5)


func is_spot_free(tree: SceneTree, spot: Vector3, clearance: float = OBSTACLE_CLEARANCE,
		predator: bool = false) -> bool:
	var start_clearance := PREDATOR_START_CLEARANCE if predator else PLAYER_CLEARANCE
	if start_point.is_finite() and _flat_distance(start_point, spot) < start_clearance:
		return false
	for point in keep_away:
		if _flat_distance(point, spot) < PLAYER_CLEARANCE:
			return false
	for player in players_root.get_children():
		if (player as Node3D).global_position.distance_to(spot) < PLAYER_CLEARANCE:
			return false
	# Cama e saco de dormir: é lá que o jogador renasce.
	for node: Node in tree.get_nodes_in_group(RespawnRules.GROUP):
		if (node as Node3D).global_position.distance_to(spot) < PLAYER_CLEARANCE:
			return false
	for node: Node in tree.get_nodes_in_group(Bush.STRUCTURES_GROUP):
		var piece := node as Structure
		if piece != null and piece.is_foundation() and not piece.is_queued_for_deletion() \
				and piece.global_position.distance_to(spot) < FOUNDATION_CLEARANCE:
			return false
	for node: Node in tree.get_nodes_in_group(Boulder.GROUP):
		var boulder := node as Boulder
		if boulder.global_position.distance_to(spot) < clearance + boulder.size * WorldScatter.BOULDER_HALF_WIDTH:
			return false
	for group in [&"trees", &"rocks", &"ore_veins"]:
		for node: Node in tree.get_nodes_in_group(group):
			if (node as Node3D).global_position.distance_to(spot) < clearance:
				return false
	return true


func _is_predator(species: DinoSpecies) -> bool:
	return species != null and species.diet == &"carnivore"


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
