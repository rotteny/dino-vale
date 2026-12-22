class_name OrangeTreeMesh
extends ArrayMesh
## Malha da laranjeira silvestre (tronco e copa, sem as frutas): a mesma árvore do pomar.


func _init() -> void:
	var shape := VertexShape.new()
	GardenMesh.add_orange_tree(shape, Vector3.ZERO, 1.0, false)
	shape.fill(self, GardenMesh.get_material())
