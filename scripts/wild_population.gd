class_name WildPopulation
extends RefCounted
## População de selvagens por zona: semeia o que falta e escolhe onde cada vaga reabre.
## Só quem hospeda usa. A lista de vagas (`pending_respawns`) continua sendo do mundo: aqui
## ficam as contas e a escolha do lugar, sem nó nenhum, para testar sem esperar quadros.
##
## Regras (docs/specs/para-rex-bronto.md, seções 9 e 10): a vaga reabre dentro da zona da
## espécie, a >= 50 m de fundação e >= 40 m de qualquer jogador, adulto e no sexo que falta.
## Zona sem lugar que sirva (base em cima, jogador perto): a vaga espera e tenta de novo.

## Distância mínima de um jogador e de uma fundação para um selvagem nascer, em metros.
const PLAYER_CLEARANCE: float = 40.0
const FOUNDATION_CLEARANCE: float = 50.0
## Folga de uma árvore ou rocha, para o bicho não nascer encaixado nela.
const OBSTACLE_CLEARANCE: float = 3.5
## Segundos de espera quando a zona não tem lugar que sirva agora.
const RETRY_SECONDS: float = 60.0
const SPOT_TRIES: int = 40
## Quanto além do raio da zona um selvagem ainda conta como "da zona" (eles passeiam).
const ZONE_MARGIN: float = 25.0

var layout: MapLayout
## Chamada para criar o dino: (species_id: StringName, level: int, at: Transform3D) -> Dino.
var spawn_dino: Callable
## Raiz dos jogadores (os filhos são Player).
var players_root: Node
var rng := RandomNumberGenerator.new()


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


## Semeia o que falta nas zonas que a cena não povoou. Devolve quantos selvagens criou.
func seed_zones(tree: SceneTree, pending: Array[Dictionary]) -> int:
	var created := 0
	for zone in layout.zones:
		if zone.scene_seeded:
			continue
		for entry in zone.spawns:
			var wild := count_wild(tree, zone, entry.species_id)
			var missing := entry.target - int(wild["total"]) - int(wild["corpses"]) - count_pending(zone, entry.species_id, pending)
			for index in maxi(missing, 0):
				if spawn_in_zone(tree, zone, entry) != null:
					created += 1
				else:
					pending.append(_vacancy(entry.species_id, zone, RETRY_SECONDS))
	return created


## Uma vaga que reabre `seconds` depois, no centro da zona (o ponto só indica a zona).
func _vacancy(species_id: StringName, zone: ZoneData, seconds: float) -> Dictionary:
	return {"species": String(species_id), "position": Vector3(zone.center.x, 0.0, zone.center.y), "left": seconds}


## Cria um selvagem adulto na zona. Null se não há lugar que sirva agora.
func spawn_in_zone(tree: SceneTree, zone: ZoneData, entry: ZoneSpawn) -> Dino:
	var spot := pick_spot(tree, zone)
	if not spot.is_finite():
		return null
	var level := rng.randi_range(entry.level_min, maxi(entry.level_min, entry.level_max))
	var dino := spawn_dino.call(entry.species_id, level, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), spot)) as Dino
	if dino != null:
		var wild := count_wild(tree, zone, entry.species_id)
		var wanted := _missing_sex(int(wild["female"]) - (1 if dino.genes.sex == DinoGenes.Sex.FEMALE else 0),
				int(wild["male"]) - (1 if dino.genes.sex == DinoGenes.Sex.MALE else 0))
		dino.genes.sex = wanted
	return dino


## O sexo que falta (menos representado); empate sorteia.
func _missing_sex(females: int, males: int) -> DinoGenes.Sex:
	if females == males:
		return DinoGenes.Sex.MALE if rng.randf() < 0.5 else DinoGenes.Sex.FEMALE
	return DinoGenes.Sex.FEMALE if females < males else DinoGenes.Sex.MALE


## Reabre uma vaga do mundo. Devolve true se criou o selvagem (a vaga some) e false se
## a zona não tem lugar agora (a vaga espera). Vaga sem zona que a mantenha (save de
## outra versão): nasce no ponto guardado, como antes.
func fill_vacancy(tree: SceneTree, entry: Dictionary) -> bool:
	var species_id := StringName(entry["species"])
	var position := entry["position"] as Vector3
	var zone := zone_for_vacancy(species_id, position)
	if zone == null:
		var at := layout.ground_point(position.x, position.z)
		spawn_dino.call(species_id, 0, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), at))
		return true
	return spawn_in_zone(tree, zone, zone.get_spawn(species_id)) != null


## Um ponto da zona que serve para nascer. Vetor não finito se nenhum das tentativas serviu.
func pick_spot(tree: SceneTree, zone: ZoneData) -> Vector3:
	for attempt in SPOT_TRIES:
		var angle := rng.randf() * TAU
		var distance := sqrt(rng.randf()) * zone.radius * 0.9
		var x := zone.center.x + cos(angle) * distance
		var z := zone.center.y + sin(angle) * distance
		if absf(x) > layout.half_size - 20.0 or absf(z) > layout.half_size - 20.0:
			continue
		var spot := layout.ground_point(x, z) + Vector3.UP * 0.15
		if is_spot_free(tree, spot):
			return spot
	return Vector3(INF, INF, INF)


func is_spot_free(tree: SceneTree, spot: Vector3) -> bool:
	for player in players_root.get_children():
		if (player as Node3D).global_position.distance_to(spot) < PLAYER_CLEARANCE:
			return false
	for node: Node in tree.get_nodes_in_group(Bush.STRUCTURES_GROUP):
		var piece := node as Structure
		if piece != null and piece.is_foundation() and not piece.is_queued_for_deletion() \
				and piece.global_position.distance_to(spot) < FOUNDATION_CLEARANCE:
			return false
	for group in [&"trees", &"rocks"]:
		for node: Node in tree.get_nodes_in_group(group):
			if (node as Node3D).global_position.distance_to(spot) < OBSTACLE_CLEARANCE:
				return false
	return true
