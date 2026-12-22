class_name GardenItemMesh
extends ArrayMesh
## Malha simples dos itens da horta (sementes, legumes, esterco, adubo e ensopado), usada no chão e no ícone.

enum Shape { SEEDS, TURNIP, POTATO, CORN, BAKED_POTATO, ROASTED_CORN, ORANGE, DUNG, FERTILIZER, STEW }

@export var shape: Shape = Shape.SEEDS:
	set(value):
		shape = value
		_build()
## Cor das sementes (a mesma da flor que as dá).
@export var color: Color = Color(0.9, 0.2, 0.2):
	set(value):
		color = value
		_build()


func _init() -> void:
	_build()


func _build() -> void:
	var builder := VertexShape.new()
	match shape:
		Shape.SEEDS:
			# Um montinho de sementes sobre uma folha.
			builder.blob(Vector3(0.0, -0.04, 0.0), Vector3(0.16, 0.025, 0.13), Color(0.3, 0.5, 0.18))
			for at: Vector3 in [Vector3(-0.06, 0.02, -0.02), Vector3(0.05, 0.02, -0.04), Vector3(0.0, 0.02, 0.06), Vector3(0.0, 0.07, 0.0)]:
				builder.blob(at, Vector3(0.05, 0.035, 0.04), color)
		Shape.TURNIP:
			builder.blob(Vector3.ZERO, Vector3(0.14, 0.12, 0.14), Color(0.93, 0.9, 0.86))
			builder.blob(Vector3(0.0, 0.06, 0.0), Vector3(0.13, 0.07, 0.13), Color(0.62, 0.3, 0.66))
			builder.blob(Vector3(0.04, 0.17, 0.0), Vector3(0.03, 0.09, 0.03), Color(0.3, 0.55, 0.16))
			builder.blob(Vector3(-0.04, 0.16, 0.02), Vector3(0.03, 0.08, 0.03), Color(0.3, 0.55, 0.16))
		Shape.POTATO:
			builder.blob(Vector3.ZERO, Vector3(0.17, 0.11, 0.12), Color(0.76, 0.58, 0.32))
			builder.blob(Vector3(0.07, 0.085, 0.04), Vector3(0.02, 0.015, 0.02), Color(0.45, 0.32, 0.17))
			builder.blob(Vector3(-0.06, 0.09, -0.03), Vector3(0.02, 0.015, 0.02), Color(0.45, 0.32, 0.17))
		Shape.CORN:
			builder.blob(Vector3.ZERO, Vector3(0.08, 0.2, 0.08), Color(0.98, 0.8, 0.2))
			builder.blob(Vector3(0.06, -0.08, 0.0), Vector3(0.05, 0.14, 0.07), Color(0.45, 0.62, 0.2))
			builder.blob(Vector3(-0.06, -0.08, 0.0), Vector3(0.05, 0.14, 0.07), Color(0.45, 0.62, 0.2))
		Shape.BAKED_POTATO:
			# Casca tostada, aberta por cima.
			builder.blob(Vector3.ZERO, Vector3(0.17, 0.11, 0.12), Color(0.55, 0.35, 0.16))
			builder.blob(Vector3(0.0, 0.085, 0.0), Vector3(0.1, 0.04, 0.05), Color(0.98, 0.88, 0.55))
		Shape.ROASTED_CORN:
			builder.blob(Vector3.ZERO, Vector3(0.08, 0.2, 0.08), Color(0.86, 0.6, 0.12))
			for at: Vector3 in [Vector3(0.07, 0.07, 0.02), Vector3(-0.06, -0.02, 0.04), Vector3(0.02, -0.1, -0.06)]:
				builder.blob(at, Vector3(0.03, 0.04, 0.03), Color(0.35, 0.2, 0.08))
		Shape.ORANGE:
			builder.blob(Vector3.ZERO, Vector3(0.14, 0.13, 0.14), GardenMesh.ORANGE)
			builder.blob(Vector3(0.04, 0.14, 0.0), Vector3(0.07, 0.02, 0.04), GardenMesh.LEAF)
		Shape.DUNG:
			var brown := Color(0.3, 0.19, 0.08)
			builder.blob(Vector3(0.0, -0.03, 0.0), Vector3(0.2, 0.08, 0.18), brown)
			builder.blob(Vector3(0.02, 0.06, -0.01), Vector3(0.13, 0.07, 0.12), brown.lightened(0.08))
			builder.blob(Vector3(0.0, 0.13, 0.0), Vector3(0.07, 0.05, 0.07), brown)
		Shape.FERTILIZER:
			# Saco de fibra com terra escura na boca.
			builder.blob(Vector3.ZERO, Vector3(0.14, 0.16, 0.11), Color(0.72, 0.6, 0.38))
			builder.blob(Vector3(0.0, 0.14, 0.0), Vector3(0.1, 0.05, 0.08), Color(0.2, 0.13, 0.07))
			builder.blob(Vector3(0.03, 0.2, 0.0), Vector3(0.025, 0.05, 0.02), GardenMesh.LEAF)
		Shape.STEW:
			builder.blob(Vector3.ZERO, Vector3(0.19, 0.1, 0.19), Color(0.42, 0.27, 0.14))
			builder.blob(Vector3(0.0, 0.07, 0.0), Vector3(0.16, 0.04, 0.16), Color(0.75, 0.42, 0.12))
			builder.blob(Vector3(0.05, 0.11, 0.02), Vector3(0.04, 0.03, 0.04), Color(0.98, 0.88, 0.55))
			builder.blob(Vector3(-0.05, 0.11, -0.03), Vector3(0.04, 0.03, 0.04), Color(0.93, 0.9, 0.86))
	builder.fill(self, GardenMesh.get_material())
