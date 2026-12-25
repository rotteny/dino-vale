class_name PickupReturns
extends Node
## Volta da madeira, pedra e erva soltas do mapa (bloco 174). Cada item posto no mapa é uma
## "vaga", com o nome do nó original. A vaga está no chão (um Pickup com `slot`) ou pendente,
## nunca as duas: por isso o total de cada tipo não passa do original. Coletada, a vaga espera
## um tempo sorteado de jogo e volta num ponto aleatório num anel em volta do lugar original do
## mapa (assim não se afasta com o tempo), nunca onde acabou de estar, longe de fundação e de jogador. Item largado no chão não tem vaga e não volta.
##
## Só quem hospeda usa. O relógio anda nos quadros de física: pausa e jogo fechado não contam.

## Espera de cada item coletado, em segundos de jogo (sorteio uniforme).
const MIN_WAIT_SECONDS: float = 1200.0
const MAX_WAIT_SECONDS: float = 2400.0
## Anel do lugar novo, em metros no plano, em volta do lugar original da vaga.
const RING_MIN: float = 8.0
const RING_MAX: float = 25.0
## Distância mínima do último lugar onde o item esteve, para não repetir.
const MIN_STEP: float = 3.0
## Distância mínima de qualquer jogador.
const PLAYER_CLEARANCE: float = 20.0
## Folga além da borda do piso (a mesma das rochas, ResourceNode.block_margin).
const FOUNDATION_MARGIN: float = 1.4
## Folga de árvore, rocha, veio e arbusto (mesmo sumido, que volta ali) e de pedregulho.
const OBSTACLE_CLEARANCE: float = 2.0
const BOULDER_MARGIN: float = 1.0
## Folga de outro item no chão e da borda do mapa.
const PICKUP_CLEARANCE: float = 1.0
const EDGE_MARGIN: float = 14.0
## Sem lugar válido, tenta de novo depois.
const RETRY_SECONDS: float = 60.0
const ATTEMPTS: int = 40
## O item volta de preferência num monte: tantas fontes ou itens a até esta distância.
const CLUMP_REACH: float = 7.0
const CLUMP_NEIGHBORS: int = 2
## Save antigo não diz a vaga: vale o item igual a até esta distância do ponto original.
const LEGACY_MATCH_DISTANCE: float = 0.5

var layout: MapLayout
var players: Node
var pickups: Node3D
## `func(item: ItemData, amount: int, at: Transform3D) -> Pickup` do mundo.
var spawn_pickup: Callable
## Containers cujos filhos são obstáculos (árvores, rochas, veios, arbustos).
var obstacles: Array[Node] = []
## Outros containers que contam como vizinhos de um monte (a grama).
var companions: Array[Node] = []
var rng := RandomNumberGenerator.new()

## Vagas pelo nome: {item: ItemData, amount: int, position: Vector3 (origem no mapa)}.
var _slots: Dictionary[StringName, Dictionary] = {}
var _alive: Dictionary[StringName, Pickup] = {}
## Vagas à espera: {position: Vector3 (último lugar), left: float}.
var _pending: Dictionary[StringName, Dictionary] = {}


func _init() -> void:
	name = "PickupReturns"
	rng.randomize()


func _ready() -> void:
	set_physics_process(multiplayer.is_server())


func _physics_process(delta: float) -> void:
	tick(delta)


## Anda o relógio e traz de volta quem chegou a vez. Público para os testes.
func tick(delta: float) -> void:
	if not multiplayer.is_server() or delta <= 0.0 or not is_finite(delta):
		return
	for slot: StringName in _pending.keys():
		var entry: Dictionary = _pending[slot]
		entry["left"] = float(entry["left"]) - delta
		if float(entry["left"]) > 0.0:
			continue
		var spot := pick_spot(_slots[slot]["position"], entry["position"])
		if not spot.is_finite():
			entry["left"] = RETRY_SECONDS
			continue
		var at := Transform3D(Basis(Vector3.UP, rng.randf() * TAU), spot)
		_pending.erase(slot)
		adopt(spawn_pickup.call(_slots[slot]["item"], _slots[slot]["amount"], at) as Pickup, slot)


## Registra um item do mapa. Chamar antes de `adopt` e de carregar o save.
func define_slot(slot: StringName, item: ItemData, amount: int, at: Vector3) -> void:
	_slots[slot] = {"item": item, "amount": amount, "position": at}


## Liga o item no chão à vaga. Falso se a vaga não existe, é de outro item ou já está ocupada.
func adopt(pickup: Pickup, slot: StringName) -> bool:
	if pickup == null or not _slots.has(slot) or _alive.has(slot) or _slots[slot]["item"] != pickup.item:
		return false
	pickup.slot = slot
	pickup.amount = clampi(pickup.amount, 1, int(_slots[slot]["amount"]))
	_alive[slot] = pickup
	pickup.emptied.connect(_on_emptied.bind(pickup))
	return true


## A vaga deste nome já tem item no chão?
func is_taken(slot: StringName) -> bool:
	return _alive.has(slot)


## Save de antes desta regra: reconhece, pelo item e pelo lugar, o que ainda está no chão.
func adopt_by_place(pickup: Pickup) -> void:
	for slot: StringName in _slots:
		var home: Vector3 = _slots[slot]["position"]
		if pickup.amount <= int(_slots[slot]["amount"]) \
				and _flat_distance(home, pickup.position) <= LEGACY_MATCH_DISTANCE and adopt(pickup, slot):
			return


## Toda vaga sem item no chão e sem espera entra na fila com sorteio novo (itens já coletados
## de um save antigo).
func schedule_missing() -> void:
	for slot: StringName in _slots:
		if not _alive.has(slot) and not _pending.has(slot):
			_schedule(slot, _slots[slot]["position"])


func get_pending() -> Dictionary[StringName, Dictionary]:
	return _pending


func get_slots() -> Dictionary[StringName, Dictionary]:
	return _slots


func get_save_data() -> Array:
	var result: Array = []
	for slot: StringName in _pending:
		result.append({
			"slot": String(slot),
			"position": SaveGame.from_vector(_pending[slot]["position"] as Vector3),
			"left": _pending[slot]["left"],
		})
	return result


## Save é dado não confiável: vaga desconhecida ou ocupada é ignorada, o tempo é limitado e
## posição ruim volta à original.
## A origem da vaga não vai no save: vem sempre da cena.
func load_save_data(data: Variant) -> void:
	_pending.clear()
	if not data is Array:
		return
	for entry: Variant in data:
		if not entry is Dictionary:
			continue
		var slot := StringName(str((entry as Dictionary).get("slot", "")))
		var left: Variant = (entry as Dictionary).get("left")
		if not _slots.has(slot) or _alive.has(slot) \
				or not (left is float or left is int) or not is_finite(float(left)):
			continue
		var at: Vector3 = _slots[slot]["position"]
		var saved: Variant = (entry as Dictionary).get("position")
		if saved is Array and (saved as Array).size() == 3 and (saved as Array).all(
				func(part: Variant) -> bool: return (part is float or part is int) and is_finite(float(part))):
			at = SaveGame.to_vector(saved)
		_pending[slot] = {"position": at, "left": clampf(float(left), 0.0, MAX_WAIT_SECONDS)}


## Um lugar válido no anel em volta de `origin`, a `MIN_STEP` ou mais de `last`, de preferência
## num monte. Vetor não finito se nenhuma tentativa serviu.
func pick_spot(origin: Vector3, last: Vector3) -> Vector3:
	var alone := Vector3(INF, INF, INF)
	for attempt in ATTEMPTS:
		# A raiz espalha por igual na área do anel.
		var distance := sqrt(rng.randf_range(RING_MIN * RING_MIN, RING_MAX * RING_MAX))
		var offset := Vector2.from_angle(rng.randf() * TAU) * distance
		var spot := check_spot(origin.x + offset.x, origin.z + offset.y)
		if not spot.is_finite() or _flat_distance(spot, last) < MIN_STEP:
			continue
		if _is_by_clump(spot):
			return spot
		if not alone.is_finite():
			alone = spot
	return alone


func _is_by_clump(spot: Vector3) -> bool:
	var found := 0
	for container: Node in obstacles + companions + [pickups]:
		for node: Node in container.get_children():
			if not node.is_queued_for_deletion() and _flat_distance((node as Node3D).global_position, spot) <= CLUMP_REACH:
				found += 1
				if found >= CLUMP_NEIGHBORS:
					return true
	return false


## O chão em (x, z) se um item pode voltar ali, ou um vetor não finito.
func check_spot(x: float, z: float) -> Vector3:
	var invalid := Vector3(INF, INF, INF)
	if absf(x) > layout.half_size - EDGE_MARGIN or absf(z) > layout.half_size - EDGE_MARGIN:
		return invalid
	var at := Vector3(x, 0.0, z)
	for player: Node in players.get_children():
		if _flat_distance((player as Node3D).global_position, at) < PLAYER_CLEARANCE:
			return invalid
	var half := StructureRules.CELL / 2.0 + FOUNDATION_MARGIN
	for node: Node in get_tree().get_nodes_in_group(Bush.STRUCTURES_GROUP):
		var piece := node as Structure
		if piece != null and piece.is_foundation() and not piece.is_queued_for_deletion() \
				and absf(piece.global_position.x - x) <= half and absf(piece.global_position.z - z) <= half:
			return invalid
	for node: Node in get_tree().get_nodes_in_group(Boulder.GROUP):
		var boulder := node as Boulder
		if _flat_distance(boulder.global_position, at) < boulder.size * WorldScatter.BOULDER_HALF_WIDTH + BOULDER_MARGIN:
			return invalid
	for container: Node in obstacles:
		for source: Node in container.get_children():
			if _flat_distance((source as Node3D).global_position, at) < OBSTACLE_CLEARANCE:
				return invalid
	for other: Node in pickups.get_children():
		if not other.is_queued_for_deletion() and _flat_distance((other as Node3D).global_position, at) < PICKUP_CLEARANCE:
			return invalid
	# Chão natural, plano e livre: recusa construção, pedregulho, rampa e dino.
	return GroundProbe.find_free_ground(pickups.get_world_3d().direct_space_state, layout.ground_point(x, z))


func _schedule(slot: StringName, at: Vector3) -> void:
	_pending[slot] = {"position": at, "left": rng.randf_range(MIN_WAIT_SECONDS, MAX_WAIT_SECONDS)}


func _on_emptied(pickup: Pickup) -> void:
	# Dois jogadores no mesmo quadro não agendam duas vezes.
	if _alive.get(pickup.slot) != pickup:
		return
	_alive.erase(pickup.slot)
	_schedule(pickup.slot, pickup.global_position)


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
