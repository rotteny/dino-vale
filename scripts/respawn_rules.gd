class_name RespawnRules
extends RefCounted
## Regras do renascimento: que pontos de renascimento existem para um jogador e onde cai
## o sorteio de um lugar aleatório. É genérico: qualquer nó no grupo `GROUP` que responda
## a `get_respawn_kind()`, `get_respawn_owner()` e `get_respawn_position()` vira uma opção
## da tela de morte, bastando listar o tipo em `POINT_KINDS` (saco de dormir e cama).
## Um ponto com mais de um dono (a cama) responde também a `is_respawn_owner(nome)`.

## Grupo dos nós que servem de ponto de renascimento.
const GROUP: StringName = &"respawn_points"
const KIND_SLEEPING_BAG: StringName = &"sleeping_bag"
const KIND_BED: StringName = &"bed"
const KIND_RANDOM: StringName = &"random"
## Tipos de ponto com dono, na ordem em que a tela os mostra: o tipo, a chave do texto do
## botão e a chave do motivo quando o jogador não tem um.
const POINT_KINDS: Array[Dictionary] = [
	{"kind": &"sleeping_bag", "label": "DEATH_OPT_BAG", "missing": "DEATH_NO_BAG"},
	{"kind": &"bed", "label": "DEATH_OPT_BED", "missing": "DEATH_NO_BED"},
]
## Tentativas do sorteio antes de ficar com o ponto mais longe dos predadores.
const MAX_ATTEMPTS: int = 80
## Um predador selvagem é um dino não domado, vivo, carnívoro (Comp incluído) ou que enxerga longe.
const HUNTER_MIN_SIGHT: float = 0.1


## Tipo pedido pela rede: só os conhecidos valem.
static func is_known_kind(kind: StringName) -> bool:
	if kind == KIND_RANDOM:
		return true
	for entry in POINT_KINDS:
		if entry["kind"] == kind:
			return true
	return false


## O ponto de renascimento deste tipo que pertence ao jogador, ou null. O primeiro válido vence.
static func find_point(tree: SceneTree, kind: StringName, owner_name: String) -> Node3D:
	if owner_name.is_empty():
		return null
	for node: Node in tree.get_nodes_in_group(GROUP):
		var point := node as Node3D
		if point == null or point.is_queued_for_deletion() or not point.has_method("get_respawn_kind"):
			continue
		if point.call("get_respawn_kind") != kind:
			continue
		var is_owner: bool = point.call("is_respawn_owner", owner_name) if point.has_method("is_respawn_owner") \
			else point.call("get_respawn_owner") == owner_name
		if is_owner:
			return point
	return null


## Os tipos de ponto que o jogador tem agora (a tela e o host perguntam a mesma coisa).
static func get_available_kinds(tree: SceneTree, owner_name: String) -> Array[StringName]:
	var kinds: Array[StringName] = []
	for entry in POINT_KINDS:
		if find_point(tree, entry["kind"], owner_name) != null:
			kinds.append(entry["kind"])
	return kinds


## Onde o jogador renasce neste tipo de ponto. Vetor não finito se não há.
static func get_point_position(tree: SceneTree, kind: StringName, owner_name: String) -> Vector3:
	var point := find_point(tree, kind, owner_name)
	if point == null:
		return Vector3(INF, INF, INF)
	return point.call("get_respawn_position")


## Algum predador selvagem a menos de `clearance` metros de `spot`?
static func has_hunter_near(tree: SceneTree, spot: Vector3, clearance: float) -> bool:
	return clearance > 0.0 and get_hunter_distance(tree, spot) < clearance


## Distância do predador selvagem mais perto de `spot` (INF sem nenhum).
static func get_hunter_distance(tree: SceneTree, spot: Vector3) -> float:
	var nearest := INF
	for being: Node in tree.get_nodes_in_group(Dino.BEINGS_GROUP):
		var dino := being as Dino
		if dino == null or dino.health.is_dead() or dino.taming.is_tamed():
			continue
		if dino.species.diet != &"carnivore" and dino.species.sight_range < HUNTER_MIN_SIGHT:
			continue
		nearest = minf(nearest, dino.global_position.distance_to(spot))
	return nearest


## Sorteia um lugar livre num círculo ao redor de `center`, longe dos predadores. Sem nenhum
## longe o bastante, fica com o mais longe deles; sem chão livre nenhum, devolve `fallback`.
static func pick_random_spot(
	space: PhysicsDirectSpaceState3D, tree: SceneTree, center: Vector3, radius: float,
	rng: RandomNumberGenerator, hunter_clearance: float, fallback: Vector3,
) -> Vector3:
	var safe_radius := clampf(radius, 0.0, 200.0) if is_finite(radius) else 0.0
	var best := fallback
	var best_distance := -1.0
	for attempt in MAX_ATTEMPTS:
		var angle := rng.randf() * TAU
		# A raiz quadrada espalha os pontos por igual na área, sem juntar no centro.
		var distance := sqrt(rng.randf()) * safe_radius
		var guess := center + Vector3(cos(angle) * distance, 0.0, sin(angle) * distance)
		var spot := GroundProbe.find_free_ground(space, guess)
		if not spot.is_finite():
			continue
		var hunter := get_hunter_distance(tree, spot)
		if hunter >= hunter_clearance:
			return spot
		if hunter > best_distance:
			best = spot
			best_distance = hunter
	return best
