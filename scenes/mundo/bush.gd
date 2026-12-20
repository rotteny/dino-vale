class_name Bush
extends Interactable
## Arbusto: dá fibra e uma fruta. Colhido por inteiro, ele some e renasce cheio
## no mesmo lugar depois de um tempo. Se uma construção ocupar o lugar, não
## renasce mais.

## Camada de física "interactable".
const INTERACTABLE_LAYER: int = 4
const BUSHES_GROUP: StringName = &"bushes"
## Grupo das construções, posto pelo mundo ao criá-las.
const STRUCTURES_GROUP: StringName = &"structures"
## Distância em que uma construção ocupa o lugar do arbusto, em metros.
const BLOCK_RADIUS: float = 1.5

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
			bush._remove_for_good()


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
	set_physics_process(false)
	if _is_built_over():
		return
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


## Colhe tudo o que couber no inventário. Vazio, o arbusto some e espera.
func interact(player: Player) -> void:
	fiber_left -= player.inventory.add_item(fiber_item, fiber_left)
	fruit_left -= player.inventory.add_item(fruit_item, fruit_left)
	if fiber_left + fruit_left == 0:
		_regrow_time = 0.0
		set_physics_process(true)
	_refresh()


func is_harvested() -> bool:
	return fiber_left + fruit_left == 0


func _is_built_over() -> bool:
	for structure: Node3D in get_tree().get_nodes_in_group(STRUCTURES_GROUP):
		if structure.global_position.distance_to(global_position) <= BLOCK_RADIUS:
			return true
	return false


func _remove_for_good() -> void:
	fiber_left = 0
	fruit_left = 0
	set_physics_process(false)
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
	set_physics_process(data["regrowing"])
	_refresh()
