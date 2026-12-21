class_name ItemIcons
extends RefCounted
## Ícones dos itens, gerados em tempo de execução (o projeto não tem arte de ícone).
##
## Para cada item com `world_mesh`, um SubViewport pequeno desenha a malha com câmera
## e luz fixas, uma única vez. O resultado vira uma textura guardada em cache e o
## viewport é descartado. Item sem malha não tem ícone (devolve null): a interface
## desenha um quadrado colorido com as iniciais (veja get_fallback_color/get_initials).

## Lado do ícone, em pixels.
const ICON_SIZE: int = 96

## Uma textura por item. Começa transparente e é preenchida quando o quadro é desenhado.
static var _cache: Dictionary[ItemData, ImageTexture] = {}


## O ícone do item, ou null se ele não tem malha. A mesma textura volta nas próximas vezes.
static func get_icon(item: ItemData) -> Texture2D:
	if item == null or item.world_mesh == null:
		return null
	if _cache.has(item):
		return _cache[item]
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	var blank := Image.create(ICON_SIZE, ICON_SIZE, false, Image.FORMAT_RGBA8)
	var texture := ImageTexture.create_from_image(blank)
	_cache[item] = texture
	_bake(tree, item.world_mesh, texture)
	return texture


## Cor estável para o quadrado do item sem malha (sai do id).
static func get_fallback_color(item: ItemData) -> Color:
	return Color.from_hsv(float(String(item.id).hash() % 360) / 360.0, 0.45, 0.55)


## Até duas iniciais do nome ("Ração herbívora" vira "RH").
static func get_initials(display_name: String) -> String:
	var initials := ""
	for word in display_name.split(" ", false):
		initials += word.substr(0, 1).to_upper()
		if initials.length() >= 2:
			break
	return initials


## Esquece os ícones guardados (para os testes).
static func clear_cache() -> void:
	_cache.clear()


## Desenha a malha num viewport e copia o resultado para a textura.
static func _bake(tree: SceneTree, mesh: Mesh, texture: ImageTexture) -> void:
	var viewport := _make_viewport(mesh)
	# Deferido: quem pediu o ícone pode estar no meio de um _ready, e a raiz ainda "ocupada".
	tree.root.add_child.call_deferred(viewport)
	# Dois quadros: um para o viewport entrar na árvore, outro para ser desenhado.
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image() if is_instance_valid(viewport) else null
	# Sem renderizador (--headless) a imagem vem vazia: o ícone fica transparente.
	if image != null and not image.is_empty() and image.get_size() == Vector2i(ICON_SIZE, ICON_SIZE):
		image.convert(Image.FORMAT_RGBA8)
		texture.update(image)
	if is_instance_valid(viewport):
		viewport.queue_free()


static func _make_viewport(mesh: Mesh) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(ICON_SIZE, ICON_SIZE)
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

	var mesh_node := MeshInstance3D.new()
	mesh_node.mesh = mesh
	mesh_node.rotation_degrees = Vector3(0.0, 25.0, 0.0)
	viewport.add_child(mesh_node)

	# Luz ambiente (o mundo do viewport é só dele) e uma luz direcional fixa.
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.7, 0.7, 0.75)
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	viewport.add_child(world_environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-50.0, -30.0, 0.0)
	viewport.add_child(light)

	# Câmera ortogonal olhando o centro da malha, com enquadramento pelo tamanho dela.
	var bounds := mesh.get_aabb()
	var center := bounds.get_center()
	var extent := maxf(bounds.size.length(), 0.01)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = extent * 1.1
	camera.near = 0.05
	camera.far = extent * 4.0 + 10.0
	viewport.add_child(camera)
	var from := center + Vector3(1.0, 0.9, 1.0).normalized() * (extent * 2.0 + 1.0)
	camera.look_at_from_position(from, center, Vector3.UP)
	return viewport
