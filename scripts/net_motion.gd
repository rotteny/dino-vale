class_name NetMotion
extends RefCounted
## Suaviza o movimento de quem é controlado por outro computador.
##
## As posições chegam umas 20 vezes por segundo. Entre uma e outra, o corpo
## desliza até a última recebida, em vez de andar aos saltos.

const SMOOTHING: float = 15.0
## Acima desta distância é teleporte, e não movimento.
const SNAP_DISTANCE: float = 5.0


static func follow_position(node: Node3D, target: Vector3, delta: float) -> void:
	if node.global_position.distance_to(target) > SNAP_DISTANCE:
		node.global_position = target
		return
	node.global_position = node.global_position.lerp(target, 1.0 - exp(-SMOOTHING * delta))


static func follow_yaw(node: Node3D, target: float, delta: float) -> void:
	node.rotation.y = lerp_angle(node.rotation.y, target, 1.0 - exp(-SMOOTHING * delta))
