class_name CameraShake
extends RefCounted
## Tremor curto da câmera no passo de um gigante. Só visual, neste computador: mexe no
## deslocamento da lente (v_offset), não na posição, e sempre volta a zero.

const MAX_OFFSET: float = 0.09
const META: StringName = &"step_shake"


## Quanto a câmera treme (metros) a `distance` do gigante que se sente até `reach`.
static func strength(distance: float, reach: float) -> float:
	if reach <= 0.0 or distance >= reach:
		return 0.0
	return MAX_OFFSET * (1.0 - distance / reach)


static func step(camera: Camera3D, source: Vector3, reach: float) -> void:
	if camera == null:
		return
	var amount := strength(camera.global_position.distance_to(source), reach)
	if amount <= 0.0:
		return
	var old: Tween = camera.get_meta(META) if camera.has_meta(META) else null
	if old != null and old.is_valid():
		old.kill()
	var tween := camera.create_tween()
	camera.set_meta(META, tween)
	tween.tween_property(camera, "v_offset", -amount, 0.05)
	tween.tween_property(camera, "v_offset", amount * 0.5, 0.07)
	tween.tween_property(camera, "v_offset", 0.0, 0.1)
