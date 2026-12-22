class_name GardenManager
extends Node
## Gerente único da horta: é ele (no host) que faz todos os canteiros crescerem, uma vez por
## segundo, e que manda pela rede só o que mudou. Não há processo nem sincronizador por canteiro.
## Também sorteia as sementes (flores e frutas), pois o sorteio é sempre do host.
## Fica no mundo, com o mesmo nome em todos os computadores (o RPC depende disso).

const GROUP: StringName = &"garden_manager"
const TICK_SECONDS: float = 1.0
## Limite de jogadores lembrados na contagem de falhas das flores.
const MAX_TRACKED_PLAYERS: int = 256

## Sorteio das sementes. Semeável nos testes.
var rng := RandomNumberGenerator.new()

var _beds: Dictionary[Vector2i, GardenBed] = {}
## Falhas seguidas de cada jogador nas flores (só no host).
var _misses: Dictionary[String, int] = {}
## Nos outros computadores: o último estado recebido de cada canteiro, pelo nome do nó.
var _remote: Dictionary[String, Array] = {}
var _dirty: Dictionary[GardenBed, bool] = {}
var _accumulated: float = 0.0
var _flush_queued: bool = false


static func find(tree: SceneTree) -> GardenManager:
	return tree.get_first_node_in_group(GROUP) as GardenManager if tree != null else null


func _ready() -> void:
	add_to_group(GROUP)
	rng.randomize()


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	_accumulated += delta
	while _accumulated >= TICK_SECONDS:
		_accumulated -= TICK_SECONDS
		tick(TICK_SECONDS)


## Faz todos os canteiros crescerem `seconds` segundos. Público para os testes.
func tick(seconds: float) -> void:
	var config := GardenConfig.get_default()
	for bed: GardenBed in _beds.values():
		if bed.grow(seconds, config):
			_dirty[bed] = true
	_flush()


func get_bed(cell: Vector2i) -> GardenBed:
	return _beds.get(cell)


func get_bed_count() -> int:
	return _beds.size()


## O canteiro entrou no mundo.
func register(bed: GardenBed) -> void:
	_beds[bed.cell] = bed
	if multiplayer.is_server():
		mark(bed)
	elif _remote.has(String(bed.name)):
		bed.apply_remote(_remote[String(bed.name)])


func unregister(bed: GardenBed) -> void:
	if _beds.get(bed.cell) == bed:
		_beds.erase(bed.cell)
	_dirty.erase(bed)
	_remote.erase(String(bed.name))


## Algo visível mudou (plantio, colheita, água): vai na próxima leva, ainda neste quadro.
func mark(bed: GardenBed) -> void:
	if not multiplayer.is_server():
		return
	_dirty[bed] = true
	if not _flush_queued:
		_flush_queued = true
		_flush.call_deferred()


## Rega o canteiro e os 4 encostados (cruz), por um ciclo. A rega com o cantil (bloco H3) chama
## aqui. Devolve quantos canteiros ficaram molhados.
func water_cross(bed: GardenBed) -> int:
	var count := 0
	var cells: Array[Vector2i] = [bed.cell]
	cells.append_array(StructureRules.cell_neighbors(bed.cell))
	for cell in cells:
		var other := get_bed(cell)
		if other != null and other.water():
			count += 1
	return count


## A flor deste jogador dá semente? Depois de `flower_pity` falhas seguidas, sempre dá.
func roll_flower_seed(player_name: String) -> bool:
	var config := GardenConfig.get_default()
	var misses: int = _misses.get(player_name, 0)
	var success := misses >= config.flower_pity or rng.randf() < config.flower_seed_chance * config.seed_chance_mult
	if success:
		_misses.erase(player_name)
	elif _misses.size() < MAX_TRACKED_PLAYERS or _misses.has(player_name):
		_misses[player_name] = misses + 1
	return success


## Cada fruta colhida tem uma chance de dar semente. `give` guarda 1 semente e devolve quantas
## entraram (0 = sem espaço: a semente se perde, o aviso vem de quem recusou). Devolve as que entraram.
func roll_fruit_seeds(fruit: ItemData, amount: int, give: Callable) -> int:
	var config := GardenConfig.get_default()
	var seed_item: ItemData = config.fruit_seeds.get(fruit.id)
	if seed_item == null:
		return 0
	var given := 0
	for i in amount:
		if rng.randf() < config.get_fruit_seed_chance(fruit.id) * config.seed_chance_mult:
			given += int(give.call(seed_item))
	return given


## Manda o estado de todos os canteiros a quem acabou de entrar.
func send_full(peer_id: int) -> void:
	var states := {}
	for bed: GardenBed in _beds.values():
		states[String(bed.name)] = bed.get_net_state()
	if not states.is_empty():
		_receive_states.rpc_id(peer_id, states)


func _flush() -> void:
	_flush_queued = false
	if _dirty.is_empty() or not is_inside_tree():
		return
	var states := {}
	for bed: GardenBed in _dirty:
		if is_instance_valid(bed) and bed.is_inside_tree():
			states[String(bed.name)] = bed.get_net_state()
	_dirty.clear()
	if states.is_empty():
		return
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		var peer_id := node.get_multiplayer_authority()
		if peer_id != 1 and peer_id in multiplayer.get_peers():
			_receive_states.rpc_id(peer_id, states)


@rpc("authority", "call_remote", "reliable")
func _receive_states(states: Dictionary) -> void:
	for key: Variant in states:
		var state: Variant = states[key]
		if key is String and state is Array:
			_remote[key] = state
	for bed: GardenBed in _beds.values():
		if states.has(String(bed.name)) and _remote.has(String(bed.name)):
			bed.apply_remote(_remote[String(bed.name)])
