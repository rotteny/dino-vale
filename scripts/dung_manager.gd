class_name DungManager
extends Node
## Esterco (spec docs/specs/horta.md, 3.4): o host conta, uma vez por segundo, o tempo de cada
## dino alimentado e solta um item no chão. Montes perto se juntam, somem com o tempo e há um
## teto de montes no mundo. Um só gerente, sem relógio nem processo por dino ou por monte; o
## monte é um Pickup comum (rede e save saem de graça, com a idade no campo `age`).
## Números em data/horta/horta.tres.

const TICK_SECONDS: float = 1.0
const DUNG_ID: StringName = &"dung"
## Diferença de altura que ainda junta dois montes (andares diferentes não juntam).
const MERGE_HEIGHT: float = 2.0

## Semeável nos testes.
var rng := RandomNumberGenerator.new()
## Nós onde estão os dinos e os itens no chão.
var dinos: Node
var pickups: Node
## `func(item: ItemData, amount: int, at: Transform3D) -> Pickup` do mundo.
var spawn_pickup: Callable

## Segundos contados de cada dino, pelo id da instância. Fora do save: recarregar só atrasa.
var _timers: Dictionary[int, float] = {}
var _accumulated: float = 0.0


func _ready() -> void:
	rng.randomize()


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	_accumulated += delta
	while _accumulated >= TICK_SECONDS:
		_accumulated -= TICK_SECONDS
		tick(TICK_SECONDS)


## Público para os testes não esperarem quadros.
func tick(seconds: float) -> void:
	if not multiplayer.is_server() or dinos == null or pickups == null:
		return
	var config := GardenConfig.get_default()
	_age_piles(seconds, config)
	var players := get_tree().get_nodes_in_group(Player.PLAYERS_GROUP)
	var seen: Dictionary[int, float] = {}
	for node: Node in dinos.get_children():
		var dino := node as Dino
		if dino == null or dino.is_queued_for_deletion():
			continue
		var key := dino.get_instance_id()
		var tamed := dino.taming.is_tamed()
		var interval := config.dung_seconds_tamed if tamed else config.dung_seconds_wild
		# A fase sorteada evita que todos os dinos soltem no mesmo segundo.
		var elapsed: float = _timers[key] if _timers.has(key) else rng.randf() * interval * 0.5
		if _is_producing(dino, tamed, players, config):
			elapsed += seconds
		while elapsed >= interval and interval > 0.0:
			elapsed -= interval
			drop(dino.global_position)
		seen[key] = elapsed
	# Quem saiu do mundo não fica na tabela.
	_timers = seen


## Um esterco no ponto: junta no monte mais perto que tenha lugar; se todos os de perto estão
## cheios, se perde. Sem monte perto, cria um (e tira o mais velho se passar do teto).
func drop(at: Vector3) -> void:
	var config := GardenConfig.get_default()
	var piles := get_piles()
	var nearest: Pickup = null
	var best := config.dung_merge_radius
	var full_nearby := false
	for pile in piles:
		var offset := pile.global_position - at
		if absf(offset.y) > MERGE_HEIGHT:
			continue
		var distance := Vector2(offset.x, offset.z).length()
		if distance >= config.dung_merge_radius:
			continue
		if pile.amount >= config.dung_max_pile:
			full_nearby = true
		elif distance < best:
			nearest = pile
			best = distance
	if nearest != null:
		nearest.amount += 1
		nearest.age = 0.0
		nearest.prompt_changed.emit()
		return
	if full_nearby:
		return
	while piles.size() >= config.dung_max_piles and not piles.is_empty():
		var oldest := piles[0]
		for pile in piles:
			if pile.age > oldest.age:
				oldest = pile
		piles.erase(oldest)
		_remove(oldest)
	spawn_pickup.call(Catalog.get_item(DUNG_ID), 1, Transform3D(Basis.IDENTITY, at))


func get_piles() -> Array[Pickup]:
	var found: Array[Pickup] = []
	for node: Node in pickups.get_children():
		var pickup := node as Pickup
		if pickup != null and not pickup.is_queued_for_deletion() and pickup.item.id == DUNG_ID and pickup.amount > 0:
			found.append(pickup)
	return found


## Domado: só com a barriga não vazia. Selvagem (não passa fome): só com um jogador por perto.
func _is_producing(dino: Dino, tamed: bool, players: Array[Node], config: GardenConfig) -> bool:
	if dino.health.is_dead():
		return false
	if tamed:
		return dino.food > 0.0
	var range_squared := config.dung_wild_player_range * config.dung_wild_player_range
	for node: Node in players:
		if (node as Node3D).global_position.distance_squared_to(dino.global_position) <= range_squared:
			return true
	return false


func _age_piles(seconds: float, config: GardenConfig) -> void:
	for pile in get_piles():
		pile.age += seconds
		if pile.age >= config.dung_lifetime_seconds:
			_remove(pile)


func _remove(pile: Pickup) -> void:
	pile.amount = 0
	pile.queue_free()
