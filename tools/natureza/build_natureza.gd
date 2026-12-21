extends SceneTree
## Gera os modelos de natureza do jogo a partir do pacote Stylized Nature MegaKit (Quaternius, CC0),
## versão Standard, já extraído numa pasta fora do projeto. Nada do pacote é copiado inteiro: o
## script reduz as texturas e grava só as malhas escolhidas, com LOD automático.
##
## Duas etapas, porque a Godot precisa importar as texturas antes de as malhas as usarem:
##   NATURE_PACK=<pasta do pacote extraído> NATURE_STEP=textures \
##     godot --headless --path . --script tools/natureza/build_natureza.gd
##   godot --headless --path . --import
##   NATURE_PACK=<pasta do pacote extraído> NATURE_STEP=meshes \
##     godot --headless --path . --script tools/natureza/build_natureza.gd
## Saída: assets/models/world/natureza/ (texturas e malhas .res).

const OUT_DIR: String = "res://assets/models/world/natureza/"
## Textura de origem -> lado máximo em pixels (as de casca e pedra vêm com 2048 ou mais).
const TEXTURES: Dictionary = {
	"Bark_NormalTree": 1024,
	"Leaf_Pine_C": 1024,
	"Rocks_Diffuse": 512,
	"Leaves_TwistedTree": 512,
}
## Modelo -> escala embutida (o pinheiro vem com 7 a 10 m; a árvore antiga tinha cerca de 5 m).
const TREES: Dictionary = {"Pine_5": 0.7, "Pine_4": 0.6, "Pine_2": 0.75}
const ROCKS: Dictionary = {"Rock_Medium_1": 0.5, "Rock_Medium_2": 0.5, "Rock_Medium_3": 0.45}
const BUSHES: Dictionary = {"Bush_Common": 0.8}
## Ângulos de fusão e de divisão de normais usados na geração de LOD (os mesmos do importador).
const BUSH_COLOR: Color = Color(0.3, 0.52, 0.24)
const LOD_MERGE_ANGLE: float = 25.0
const LOD_SPLIT_ANGLE: float = 60.0


func _initialize() -> void:
	var pack := OS.get_environment("NATURE_PACK")
	var step := OS.get_environment("NATURE_STEP")
	if pack == "" or step == "":
		printerr("Defina NATURE_PACK e NATURE_STEP (textures ou meshes).")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR + "textures"))
	if step == "textures":
		_build_textures(pack)
	else:
		_build_meshes(pack)
	quit()


func _build_textures(pack: String) -> void:
	for name: String in TEXTURES:
		var image := Image.load_from_file(pack + "/Textures/" + name + ".png")
		var limit: int = TEXTURES[name]
		var before := image.get_size()
		if maxi(image.get_width(), image.get_height()) > limit:
			image.resize(limit, limit, Image.INTERPOLATE_LANCZOS)
		image.save_png(ProjectSettings.globalize_path(OUT_DIR + "textures/" + name + ".png"))
		print("texture ", name, " ", before, " -> ", image.get_size())


func _build_meshes(pack: String) -> void:
	for model: String in TREES:
		var surfaces := _read_surfaces(pack, model)
		var scale: float = TREES[model]
		_save_mesh(_make_mesh(surfaces[0], scale, false), model + "_trunk")
		var crown := _make_mesh(surfaces[1], scale, true)
		_save_mesh(crown, model + "_crown")
	for model: String in ROCKS:
		var surfaces := _read_surfaces(pack, model)
		_save_mesh(_make_mesh(surfaces[0], ROCKS[model], false), model)
	for model: String in BUSHES:
		var surfaces := _read_surfaces(pack, model)
		_save_mesh(_make_mesh(surfaces[0], BUSHES[model], false, true), model)


## Lê o glTF do pacote e devolve as superfícies como {arrays, material}.
func _read_surfaces(pack: String, model: String) -> Array:
	var state := GLTFState.new()
	var err := GLTFDocument.new().append_from_file(pack + "/glTF/" + model + ".gltf", state)
	if err != OK:
		printerr("Falha ao ler ", model)
		return []
	var source: ImporterMesh = state.get_meshes()[0].mesh
	var result: Array = []
	for i in source.get_surface_count():
		result.append({"arrays": source.get_surface_arrays(i), "material": source.get_surface_material(i)})
	return result


## Monta uma malha de uma superfície: troca a textura pela reduzida, embute a escala e,
## se pedido, recentraliza (copa: o centro vira a origem; arbusto: a base vai para o chão).
func _make_mesh(surface: Dictionary, scale: float, recenter: bool, ground: bool = false) -> ArrayMesh:
	var arrays: Array = (surface["arrays"] as Array).duplicate()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bounds := AABB(vertices[0], Vector3.ZERO)
	for v in vertices:
		bounds = bounds.expand(v)
	var shift := Vector3.ZERO
	if recenter:
		shift = bounds.get_center()
	elif ground:
		shift = Vector3(0.0, bounds.position.y, 0.0)
	var moved := PackedVector3Array()
	for v in vertices:
		moved.append((v - shift) * scale)
	arrays[Mesh.ARRAY_VERTEX] = moved
	var material := (surface["material"] as BaseMaterial3D).duplicate() as BaseMaterial3D
	var texture_name := _texture_for(material.resource_name)
	material.albedo_texture = load(OUT_DIR + "textures/" + texture_name + ".png")
	material.normal_enabled = false
	material.normal_texture = null
	material.roughness = 1.0
	if material.resource_name == "Leaves_TwistedTree":
		# A textura do pacote é branca e a cor vem de fora: verde de arbusto (o antigo do jogo).
		material.albedo_color = BUSH_COLOR
	var importer := ImporterMesh.new()
	importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, material, material.resource_name)
	importer.generate_lods(LOD_MERGE_ANGLE, LOD_SPLIT_ANGLE, [])
	var mesh := importer.get_mesh()
	if recenter:
		# A cena ajusta a posição do nó da copa com este valor.
		mesh.set_meta("crown_center", shift * scale)
	print(material.resource_name, " tris=", (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3, " size=", bounds.size * scale)
	return mesh


func _texture_for(material_name: String) -> String:
	match material_name:
		"Bark_NormalTree": return "Bark_NormalTree"
		"Leaves_Pine": return "Leaf_Pine_C"
		"Rocks": return "Rocks_Diffuse"
		"Leaves_TwistedTree": return "Leaves_TwistedTree"
	printerr("Material sem textura mapeada: ", material_name)
	return ""


func _save_mesh(mesh: ArrayMesh, name: String) -> void:
	var err := ResourceSaver.save(mesh, OUT_DIR + name.to_lower() + ".res")
	print("salvo ", name.to_lower(), ".res (erro ", err, ")")
