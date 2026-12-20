class_name Interactor
extends Area3D
## Acha o Interactable mais próximo do jogador e aciona ele.

## Emitido quando o alvo muda. O alvo é null quando não há nada por perto.
signal target_changed(target: Interactable)

@export var player: Player

var _target: Interactable
## O alvo pode sumir do mundo sem aviso, quando outro jogador o pega.
var _had_target: bool = false


func _ready() -> void:
	if not is_multiplayer_authority():
		set_physics_process(false)
		set_process_unhandled_input(false)


func _physics_process(_delta: float) -> void:
	_update_target()


func _unhandled_input(event: InputEvent) -> void:
	if player.is_ui_busy():
		return
	if event.is_action_pressed("interact") and is_instance_valid(_target):
		_request_interact.rpc_id(1, _target.get_path())
		_update_target()


func get_target() -> Interactable:
	return _target


## Desligado, ele esquece o alvo e para de procurar.
func set_enabled(enabled: bool) -> void:
	set_physics_process(enabled)
	set_process_unhandled_input(enabled)
	if not enabled:
		_target = null
		_had_target = false
		target_changed.emit(null)


func _update_target() -> void:
	var nearest := _find_nearest()
	var has_vanished := _had_target and not is_instance_valid(_target)
	if not has_vanished and nearest == _target:
		return
	_target = nearest
	_had_target = nearest != null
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


## Quem hospeda confere a distância e faz a interação acontecer.
@rpc("authority", "call_local", "reliable")
func _request_interact(target_path: NodePath) -> void:
	var target := get_node_or_null(target_path) as Interactable
	if multiplayer.is_server() and target and player.is_near(target):
		target.interact(player)
