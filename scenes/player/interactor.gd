class_name Interactor
extends Area3D
## Acha o Interactable mais próximo do jogador e aciona ele.

## Emitido quando o alvo muda. O alvo é null quando não há nada por perto.
signal target_changed(target: Interactable)

@export var player: Player

var _target: Interactable


func _ready() -> void:
	if not is_multiplayer_authority():
		set_physics_process(false)
		set_process_unhandled_input(false)


func _physics_process(_delta: float) -> void:
	_update_target()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and is_instance_valid(_target):
		_target.interact(player)
		_update_target()


func _update_target() -> void:
	var nearest := _find_nearest()
	if nearest == _target:
		return
	_target = nearest
	target_changed.emit(_target)


func _find_nearest() -> Interactable:
	var nearest: Interactable = null
	var nearest_distance := INF
	for area in get_overlapping_areas():
		# Um item recém-coletado ainda existe até o fim do quadro.
		if not area is Interactable or area.is_queued_for_deletion():
			continue
		var distance := global_position.distance_squared_to(area.global_position)
		if distance < nearest_distance:
			nearest = area
			nearest_distance = distance
	return nearest
