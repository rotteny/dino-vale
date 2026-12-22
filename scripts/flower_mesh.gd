class_name FlowerMesh
extends RefCounted
## Malha de um tufo de flores silvestres, por cor, montada no código e compartilhada.

const COLORS: Dictionary[StringName, Color] = {
	&"red": Color(0.9, 0.16, 0.14),
	&"yellow": Color(0.98, 0.82, 0.12),
	&"lilac": Color(0.66, 0.4, 0.92),
}
const STEM := Color(0.24, 0.48, 0.16)
## Onde fica cada haste do tufo e a altura dela.
const STEMS: Array[Vector3] = [Vector3(0.0, 0.5, 0.0), Vector3(0.18, 0.38, 0.1), Vector3(-0.16, 0.42, 0.12), Vector3(0.05, 0.32, -0.18)]

static var _cache: Dictionary[StringName, ArrayMesh] = {}


static func get_mesh(kind: StringName) -> ArrayMesh:
	if not _cache.has(kind):
		_cache[kind] = _build(COLORS.get(kind, Color.WHITE))
	return _cache[kind]


static func _build(color: Color) -> ArrayMesh:
	var shape := VertexShape.new()
	for stem in STEMS:
		var top := Vector3(stem.x, stem.y, stem.z)
		shape.box(Vector3(stem.x, stem.y / 2.0, stem.z), Vector3(0.025, stem.y, 0.025), STEM)
		shape.blob(Vector3(stem.x + 0.06, stem.y * 0.4, stem.z), Vector3(0.07, 0.015, 0.035), STEM)
		for petal in 5:
			var out := Vector3(cos(petal * TAU / 5.0), 0.0, sin(petal * TAU / 5.0))
			shape.blob(top + out * 0.065, Vector3(0.055, 0.025, 0.055), color)
		shape.blob(top + Vector3.UP * 0.02, Vector3(0.035, 0.028, 0.035), Color(0.99, 0.9, 0.5))
	return shape.to_mesh(GardenMesh.get_material())
