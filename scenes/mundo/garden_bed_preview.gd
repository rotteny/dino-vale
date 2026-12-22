extends ArrayMesh
## A terra vazia na cena do canteiro: usada pela prévia de posicionamento e pelo ícone do kit
## (que copiam as malhas sem rodar os scripts dos nós).


func _init() -> void:
	var source := GardenMesh.get_bed(&"", GardenMesh.EMPTY, false)
	add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, source.surface_get_arrays(0))
	surface_set_material(0, GardenMesh.get_material())
