class_name GardenMesh
extends RefCounted
## Malhas do canteiro, montadas no código (primitivas coloridas por vértice, um só material).
## Uma por combinação de cultura, estágio e terra molhada, guardada: os canteiros iguais dividem
## a malha e o PieceBatch os desenha juntos.

## Estágios: vazio, broto, planta e madura.
const EMPTY: int = 0
const SPROUT: int = 1
const PLANT: int = 2
const MATURE: int = 3

const SOIL := Color(0.36, 0.25, 0.15)
const SOIL_WET := Color(0.2, 0.14, 0.09)
const ORANGE := Color(0.98, 0.52, 0.08)
## Brilho de água nos sulcos regados.
const WATER := Color(0.25, 0.45, 0.75)
const FRAME := Color(0.55, 0.39, 0.22)
const LEAF := Color(0.3, 0.55, 0.16)
const LEAF_DARK := Color(0.19, 0.42, 0.12)
const PLANT_SPOTS: Array[Vector2] = [
	Vector2(-0.55, -0.55), Vector2(0.0, -0.55), Vector2(0.55, -0.55),
	Vector2(-0.55, 0.0), Vector2(0.0, 0.0), Vector2(0.55, 0.0),
	Vector2(-0.55, 0.55), Vector2(0.0, 0.55), Vector2(0.55, 0.55),
]

static var _cache: Dictionary[String, ArrayMesh] = {}
static var _material: StandardMaterial3D


## `formed`: laranjeira que já deu safra (a árvore não volta a ser muda).
static func get_bed(crop_id: StringName, stage: int, wet: bool, formed: bool = false) -> ArrayMesh:
	var key := "%s:%d:%s:%s" % [crop_id if stage != EMPTY else &"", stage, wet, formed]
	if not _cache.has(key):
		_cache[key] = _build_bed(crop_id, stage, wet, formed)
	return _cache[key]


static func get_material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.roughness = 1.0
		_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _material


static func _build_bed(crop_id: StringName, stage: int, wet: bool, formed: bool) -> ArrayMesh:
	var shape := VertexShape.new()
	# A terra desce um pouco para o desnível não deixar frestas; o topo fica em 0,12 m.
	shape.box(Vector3(0.0, -0.09, 0.0), Vector3(1.8, 0.42, 1.8), SOIL_WET if wet else SOIL)
	for side: float in [-0.94, 0.94]:
		shape.box(Vector3(side, 0.04, 0.0), Vector3(0.1, 0.24, 1.98), FRAME)
		shape.box(Vector3(0.0, 0.04, side), Vector3(1.78, 0.24, 0.1), FRAME)
	# Sulcos da terra.
	for z: float in [-0.55, 0.0, 0.55]:
		shape.box(Vector3(0.0, 0.13, z), Vector3(1.6, 0.04, 0.22), SOIL_WET.lerp(WATER, 0.35) if wet else SOIL.lightened(0.12))
	# A laranjeira é uma árvore só, no meio do canteiro (o broto segue como os outros).
	if crop_id == &"orange" and stage >= PLANT:
		add_orange_tree(shape, Vector3(0.0, 0.12, 0.0), 1.0 if formed or stage == MATURE else 0.6, stage == MATURE)
		return shape.to_mesh(get_material())
	for i in PLANT_SPOTS.size():
		var at := Vector3(PLANT_SPOTS[i].x, 0.14, PLANT_SPOTS[i].y)
		match stage:
			SPROUT:
				shape.blob(at + Vector3(0.05, 0.06, 0.0), Vector3(0.07, 0.04, 0.04), LEAF)
				shape.blob(at + Vector3(-0.05, 0.06, 0.0), Vector3(0.07, 0.04, 0.04), LEAF)
			PLANT, MATURE:
				_add_crop(shape, crop_id, at, stage == MATURE, i)
	return shape.to_mesh(get_material())


## Laranjeira (também a silvestre): tronco, copa e, com `fruit`, as laranjas.
static func add_orange_tree(shape: VertexShape, at: Vector3, size: float, fruit: bool) -> void:
	shape.box(at + Vector3(0.0, 0.7, 0.0) * size, Vector3(0.18, 1.4, 0.18) * size, Color(0.42, 0.29, 0.17))
	shape.blob(at + Vector3(0.0, 1.8, 0.0) * size, Vector3(0.85, 0.7, 0.85) * size, LEAF_DARK)
	shape.blob(at + Vector3(0.35, 2.05, 0.2) * size, Vector3(0.55, 0.45, 0.55) * size, LEAF)
	shape.blob(at + Vector3(-0.35, 1.75, -0.25) * size, Vector3(0.55, 0.45, 0.55) * size, LEAF)
	if fruit:
		for spot: Vector3 in [Vector3(0.78, 1.65, 0.3), Vector3(-0.7, 1.95, 0.35), Vector3(0.1, 1.55, -0.82)]:
			shape.blob(at + spot * size, Vector3.ONE * 0.14 * size, ORANGE)


static func _add_crop(shape: VertexShape, crop_id: StringName, at: Vector3, ripe: bool, index: int) -> void:
	var turn := float(index) * 1.3
	match crop_id:
		&"turnip":
			if ripe:
				shape.blob(at + Vector3(0.0, 0.07, 0.0), Vector3(0.14, 0.12, 0.14), Color(0.93, 0.9, 0.86))
				shape.blob(at + Vector3(0.0, 0.13, 0.0), Vector3(0.13, 0.07, 0.13), Color(0.62, 0.3, 0.66))
			for leaf in 3:
				var out := Vector3(cos(turn + leaf * TAU / 3.0), 0.0, sin(turn + leaf * TAU / 3.0))
				shape.blob(at + out * 0.09 + Vector3(0.0, 0.27 if ripe else 0.14, 0.0), Vector3(0.07, 0.14 if ripe else 0.1, 0.07), LEAF)
		&"potato":
			var size := 1.0 if ripe else 0.7
			for leaf in 4:
				var out := Vector3(cos(turn + leaf * TAU / 4.0), 0.0, sin(turn + leaf * TAU / 4.0))
				shape.blob(at + out * 0.11 * size + Vector3(0.0, 0.14 * size, 0.0), Vector3(0.14, 0.1, 0.14) * size, LEAF_DARK)
			shape.blob(at + Vector3(0.0, 0.25 * size, 0.0), Vector3(0.12, 0.1, 0.12) * size, LEAF)
			if ripe:
				shape.blob(at + Vector3(0.0, 0.37, 0.0), Vector3(0.05, 0.04, 0.05), Color(0.95, 0.93, 0.98))
				shape.blob(at + Vector3(0.18, 0.04, 0.08), Vector3(0.1, 0.07, 0.08), Color(0.78, 0.6, 0.33))
				shape.blob(at + Vector3(-0.12, 0.04, -0.16), Vector3(0.09, 0.06, 0.07), Color(0.72, 0.54, 0.29))
		&"corn":
			var height := 1.15 if ripe else 0.55
			shape.box(at + Vector3(0.0, height / 2.0, 0.0), Vector3(0.06, height, 0.06), LEAF_DARK)
			for leaf in 3:
				var out := Vector3(cos(turn + leaf * TAU / 3.0), 0.0, sin(turn + leaf * TAU / 3.0))
				shape.blob(at + out * 0.13 + Vector3(0.0, height * (0.3 + 0.2 * leaf), 0.0), Vector3(0.15, 0.03, 0.15), LEAF)
			if ripe:
				shape.blob(at + Vector3(0.08, 0.7, 0.0), Vector3(0.07, 0.17, 0.07), Color(0.98, 0.8, 0.2))
				shape.blob(at + Vector3(0.0, height + 0.06, 0.0), Vector3(0.07, 0.1, 0.07), Color(0.88, 0.72, 0.45))
