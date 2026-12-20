class_name Pickup
extends Interactable
## Item no chão, pronto para ser coletado. A forma vem do ItemData.

@export var item: ItemData
@export var amount: int = 1

@onready var _mesh: MeshInstance3D = $Mesh


func _ready() -> void:
	_mesh.mesh = item.world_mesh
	$StateSync.delta_synchronized.connect(prompt_changed.emit)


func get_prompt() -> String:
	return tr("PROMPT_PICK_UP").format({"item": tr(item.name_key), "amount": amount})


func interact(player: Player) -> void:
	# Só sai do chão o que coube no inventário.
	amount -= player.inventory.add_item(item, amount)
	if amount == 0:
		queue_free()
	else:
		prompt_changed.emit()
