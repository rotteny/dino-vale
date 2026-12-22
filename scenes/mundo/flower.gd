class_name Flower
extends ResourceNode
## Flor silvestre: uma fonte de reserva 1, sem colisão, colhida à mão (FlowerPicker) para tentar
## tirar uma semente. Some e renasce. Só fundação impede a volta, e um canteiro a faz esperar.

const FLOWERS_GROUP: StringName = &"flowers"
## Longe disto a flor não é desenhada.
const DRAW_DISTANCE: float = 90.0

## Cor ("red", "yellow" ou "lilac"), posta pelo mundo antes de entrar na árvore.
@export var kind: StringName = &"red"


func _ready() -> void:
	add_to_group(FLOWERS_GROUP)
	var bloom := $Visual/Bloom as MeshInstance3D
	bloom.mesh = FlowerMesh.get_mesh(kind)
	bloom.visibility_range_end = DRAW_DISTANCE
	super()


func _is_blocked() -> bool:
	return super() or GardenRules.bed_at(get_tree(), global_position) != null
