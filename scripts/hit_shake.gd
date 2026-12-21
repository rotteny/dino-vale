class_name HitShake
extends RefCounted
## Tremida curta de um nó atingido (árvore ou rocha), só para dar retorno ao golpe.


## Empurra o nó um pouquinho na direção do golpe e devolve. Golpes seguidos
## não acumulam deslocamento, porque sempre voltam à posição original.
static func play(node: Node3D, direction: Vector3) -> void:
	if not node.has_meta(&"shake_base"):
		node.set_meta(&"shake_base", node.position)
	var base: Vector3 = node.get_meta(&"shake_base")
	if node.has_meta(&"shake_tween"):
		var old: Tween = node.get_meta(&"shake_tween")
		if old and old.is_valid():
			old.kill()
	var flat := Vector3(direction.x, 0.0, direction.z).normalized() * 0.07
	var tween := node.create_tween()
	node.set_meta(&"shake_tween", tween)
	tween.tween_property(node, "position", base + flat, 0.05)
	tween.tween_property(node, "position", base, 0.12)
