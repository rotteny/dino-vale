class_name Bush
extends Interactable
## Arbusto: dá fibra e uma fruta. Colhido por inteiro, ele some e renasce cheio
## no mesmo lugar depois de um tempo. Instalar uma construção em cima faz o arbusto
## sumir, mas só uma fundação (piso) impede que ele renasça; se algo estiver
## fisicamente no lugar, ele só espera. Fogueira, saco de dormir etc. não interferem.

## Camada de física "interactable".
const INTERACTABLE_LAYER: int = 4
const BUSHES_GROUP: StringName = &"bushes"
## Grupo das construções, posto pelo mundo ao criá-las.
const STRUCTURES_GROUP: StringName = &"structures"
## Distância em que uma construção nova faz o arbusto sumir, em metros.
const BLOCK_RADIUS: float = 1.5
## Quanto a fundação pode passar da borda e ainda cobrir o arbusto, em metros.
const FOUNDATION_MARGIN: float = 0.5
## Segundos entre uma tentativa de renascer e outra enquanto o lugar está ocupado.
const RETRY_SECONDS: float = 1.0
## Camadas "world", "player", "dino" e "structure": o que ocupa o lugar do arbusto.
const OCCUPIED_MASK: int = 43
## Raio que o golpe de dino soma ao alcance para pegar o arbusto, em metros.
const HIT_RADIUS: float = 0.5

@export var fiber_item: ItemData
## Vermelhona, lilosa ou amarola: cada arbusto dá uma só.
@export var fruit_item: ItemData
@export var max_fiber: int = 3
@export var max_fruit: int = 3
## Segundos para renascer depois de colhido por inteiro.
@export var regrow_seconds: float = 120.0

## Quanto ainda dá para colher. Só quem hospeda altera; os outros recebem.
var fiber_left: int = 0
var fruit_left: int = 0
var _regrow_time: float = 0.0

@onready var _fruits: Node3D = $Fruits


## Some de vez com os arbustos em volta de uma construção nova.
static func clear_around(tree: SceneTree, spot: Vector3) -> void:
	for bush: Bush in tree.get_nodes_in_group(BUSHES_GROUP):
		if bush.global_position.distance_to(spot) <= BLOCK_RADIUS:
			bush._vanish()


func _ready() -> void:
	add_to_group(BUSHES_GROUP)
	# As frutas penduradas usam o mesmo desenho do item.
	for fruit: MeshInstance3D in _fruits.get_children():
		fruit.mesh = fruit_item.world_mesh
	$StateSync.synchronized.connect(_refresh)
	if is_multiplayer_authority():
		fiber_left = max_fiber
		fruit_left = max_fruit
	set_physics_process(false)
	_refresh()


## Só roda em quem hospeda, enquanto o arbusto espera para renascer.
func _physics_process(delta: float) -> void:
	_regrow_time += delta
	if _regrow_time < regrow_seconds:
		return
	if not is_harvested():
		# Só as frutas tinham acabado: elas voltam e a fibra continua como estava.
		set_physics_process(false)
		fruit_left = max_fruit
		_refresh()
		return
	if _is_blocked():
		_regrow_time = regrow_seconds - RETRY_SECONDS
		return
	set_physics_process(false)
	fiber_left = max_fiber
	fruit_left = max_fruit
	_refresh()


func get_prompt() -> String:
	var parts: PackedStringArray = []
	if fiber_left > 0:
		parts.append("%s x%d" % [tr(fiber_item.name_key), fiber_left])
	if fruit_left > 0:
		parts.append("%s x%d" % [tr(fruit_item.name_key), fruit_left])
	return tr("PROMPT_PICK_BUSH").format({"items": ", ".join(parts)})


func is_gathering() -> bool:
	return true


## Colhe tudo o que couber no inventário. Vazio, o arbusto some e espera.
func interact(player: Player) -> void:
	var fibers := player.inventory.add_item(fiber_item, fiber_left)
	var fruits := player.inventory.add_item(fruit_item, fruit_left)
	fiber_left -= fibers
	fruit_left -= fruits
	var manager := GardenManager.find(get_tree())
	if manager != null:
		manager.roll_fruit_seeds(fruit_item, fruits, func(seed_item: ItemData) -> int: return player.inventory.add_item(seed_item, 1))
	player.progress.award_gather(fiber_item, fibers, false)
	player.progress.award_gather(fruit_item, fruits, false)
	_wait_if_empty()
	_refresh()


## Colhe só frutas, sem jogador (o Parasauro, ver Forager). Devolve quantas saíram.
## A fibra fica para o jogador e as frutas voltam sozinhas; o arbusto só some sem nada.
## Com `seed_bag` (golpe de dino), a fruta pode dar semente para a carga; `gained` soma o que veio.
func harvest_fruit(amount: int, seed_bag: DinoBag = null, gained: Dictionary = {}) -> int:
	var taken := clampi(amount, 0, fruit_left)
	if taken == 0 or not is_multiplayer_authority():
		return 0
	fruit_left -= taken
	var manager := GardenManager.find(get_tree())
	if seed_bag != null and manager != null:
		manager.roll_fruit_seeds(fruit_item, taken, func(seed_item: ItemData) -> int:
			var added := seed_bag.add(seed_item, 1)
			if added == 0:
				seed_bag.notify_full()
			else:
				gained[seed_item] = int(gained.get(seed_item, 0)) + added
			return added)
	_wait_if_empty()
	_refresh()
	return taken


## Colhe só fibra, sem jogador (golpe de dino, ver StrikeGatherer). Devolve quantas saíram.
## Sem frutas, o arbusto começa a contar o tempo; com fibra e frutas zeradas ele some.
func harvest_fiber(amount: int) -> int:
	var taken := clampi(amount, 0, fiber_left)
	if taken == 0 or not is_multiplayer_authority():
		return 0
	fiber_left -= taken
	_wait_if_empty()
	_refresh()
	return taken


## Só quem hospeda: o golpe de um dino levou o que coletava; o arbusto sai inteiro (a fibra
## que sobrar vai junto) e renasce como o colhido por completo.
func remove_harvested() -> void:
	if is_multiplayer_authority():
		_vanish()


## Sem frutas, o arbusto começa a contar o tempo. Se a fibra também acabar no meio da
## espera, ele some e a conta recomeça do zero.
func _wait_if_empty() -> void:
	if fruit_left > 0:
		return
	if is_harvested() or not is_physics_processing():
		_regrow_time = 0.0
	set_physics_process(true)


func is_harvested() -> bool:
	return fiber_left + fruit_left == 0


## Não pode renascer agora: tem fundação por cima ou algo ocupa o lugar.
func _is_blocked() -> bool:
	var half := StructureRules.CELL / 2.0 + FOUNDATION_MARGIN
	for node: Node in get_tree().get_nodes_in_group(STRUCTURES_GROUP):
		var piece := node as Structure
		if piece == null or not piece.is_foundation() or piece.is_queued_for_deletion():
			continue
		var offset := piece.global_position - global_position
		if absf(offset.x) <= half and absf(offset.z) <= half:
			return true
	# Canteiro em cima (ou na borda): o arbusto também espera.
	for x: float in [-FOUNDATION_MARGIN, FOUNDATION_MARGIN]:
		for z: float in [-FOUNDATION_MARGIN, FOUNDATION_MARGIN]:
			if GardenRules.bed_at(get_tree(), global_position + Vector3(x, 0.0, z)) != null:
				return true
	var shape := SphereShape3D.new()
	shape.radius = 0.4
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform.origin = global_position + Vector3.UP * 0.6
	query.collision_mask = OCCUPIED_MASK
	return not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## Uma construção nova ocupou o lugar, ou um dino o arrancou: o arbusto some e começa a esperar para renascer.
func _vanish() -> void:
	fiber_left = 0
	fruit_left = 0
	_regrow_time = 0.0
	set_physics_process(true)
	_refresh()


func _refresh() -> void:
	# Colhido, o arbusto some: nem desenho nem aviso.
	visible = not is_harvested()
	collision_layer = 0 if is_harvested() else INTERACTABLE_LAYER
	for i in _fruits.get_child_count():
		(_fruits.get_child(i) as Node3D).visible = i < fruit_left
	prompt_changed.emit()


func get_save_data() -> Dictionary:
	return {
		"fiber": fiber_left,
		"fruit": fruit_left,
		"regrowing": is_physics_processing(),
		"regrow_time": _regrow_time,
	}


func load_save_data(data: Dictionary) -> void:
	fiber_left = data["fiber"]
	fruit_left = data["fruit"]
	_regrow_time = data["regrow_time"]
	# Arbusto que um save antigo deixou vazio e parado volta a esperar para renascer.
	set_physics_process(data["regrowing"] or fruit_left <= 0)
	_refresh()
