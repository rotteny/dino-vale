class_name Bush
extends Interactable
## Arbusto: dá fibra e uma fruta. A planta fica no lugar e o que foi colhido
## cresce de novo com o tempo (GDD: colher sem destruir a planta).

## Camada de física "interactable".
const INTERACTABLE_LAYER: int = 4

@export var fiber_item: ItemData
## Vermelhona, lilosa ou amarola: cada arbusto dá uma só.
@export var fruit_item: ItemData
@export var max_fiber: int = 3
@export var max_fruit: int = 3
## Segundos para crescer mais uma fibra e mais uma fruta.
@export var regrow_seconds: float = 45.0

## Quanto ainda dá para colher. Só quem hospeda altera; os outros recebem.
var fiber_left: int = 0
var fruit_left: int = 0
var _regrow_time: float = 0.0

@onready var _fruits: Node3D = $Fruits


func _ready() -> void:
	# As frutas penduradas usam o mesmo desenho do item.
	for fruit: MeshInstance3D in _fruits.get_children():
		fruit.mesh = fruit_item.world_mesh
	$StateSync.synchronized.connect(_refresh)
	if is_multiplayer_authority():
		fiber_left = max_fiber
		fruit_left = max_fruit
	else:
		set_physics_process(false)
	_refresh()


func _physics_process(delta: float) -> void:
	if fiber_left >= max_fiber and fruit_left >= max_fruit:
		_regrow_time = 0.0
		return
	_regrow_time += delta
	if _regrow_time >= regrow_seconds:
		_regrow_time = 0.0
		fiber_left = mini(fiber_left + 1, max_fiber)
		fruit_left = mini(fruit_left + 1, max_fruit)
		_refresh()


func get_prompt() -> String:
	var parts: PackedStringArray = []
	if fiber_left > 0:
		parts.append("%s x%d" % [tr(fiber_item.name_key), fiber_left])
	if fruit_left > 0:
		parts.append("%s x%d" % [tr(fruit_item.name_key), fruit_left])
	return tr("PROMPT_PICK_BUSH").format({"items": ", ".join(parts)})


## Colhe tudo o que couber no inventário.
func interact(player: Player) -> void:
	fiber_left -= player.inventory.add_item(fiber_item, fiber_left)
	fruit_left -= player.inventory.add_item(fruit_item, fruit_left)
	_refresh()


func _refresh() -> void:
	# Sem nada para colher, o jogador nem vê o aviso.
	collision_layer = INTERACTABLE_LAYER if fiber_left + fruit_left > 0 else 0
	for i in _fruits.get_child_count():
		(_fruits.get_child(i) as Node3D).visible = i < fruit_left
	prompt_changed.emit()
