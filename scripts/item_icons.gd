class_name ItemIcons
extends RefCounted
## Ícones dos itens.
##
## Vale a arte desenhada: o campo `icon` do item ou o PNG com o id dele em ICON_DIR
## (gerado por tools/icons/build_icons.gd). Item sem arte usa a reserva: a malha
## renderizada em tempo de execução.
##
## Na reserva, para cada item com `world_mesh`, um SubViewport pequeno desenha a malha
## com câmera e luz fixas, uma única vez. Kit de construção (`placed_scene`) é desenhado
## como a miniatura da construção pronta: só as malhas da cena, sem scripts nem colisão.
## O resultado vira uma textura guardada em cache e o viewport é descartado. Item sem
## nada para desenhar não tem ícone (devolve null): a interface desenha um quadrado
## colorido com as iniciais (veja get_fallback_color/get_initials).

## Pasta dos ícones desenhados.
const ICON_DIR: String = "res://assets/ui/icons/items/"
## Lado do ícone, em pixels.
const ICON_SIZE: int = 96
## Quantas vezes tenta desenhar um ícone que saiu vazio antes de desistir.
const MAX_BAKE_ATTEMPTS: int = 10

## Uma textura por item. A da malha começa transparente e é preenchida quando o quadro é desenhado.
static var _cache: Dictionary[ItemData, Texture2D] = {}


## O ícone do item, ou null se ele não tem o que desenhar. A mesma textura volta nas próximas vezes.
static func get_icon(item: ItemData) -> Texture2D:
	if item == null:
		return null
	if _cache.has(item):
		return _cache[item]
	var art := get_art(item)
	if art != null:
		_cache[item] = art
		return art
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	var content := _make_content(item)
	if content == null:
		return null
	var blank := Image.create(ICON_SIZE, ICON_SIZE, false, Image.FORMAT_RGBA8)
	var texture := ImageTexture.create_from_image(blank)
	_cache[item] = texture
	_bake(tree, content, texture)
	return texture


## A arte desenhada do item, ou null (aí vale a malha renderizada).
static func get_art(item: ItemData) -> Texture2D:
	if item.icon != null:
		return item.icon
	var path := ICON_DIR + String(item.id) + ".png"
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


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
static func _bake(tree: SceneTree, content: Node3D, texture: ImageTexture) -> void:
	var viewport := _make_viewport(content)
	# Deferido: quem pediu o ícone pode estar no meio de um _ready, e a raiz ainda "ocupada".
	tree.root.add_child.call_deferred(viewport)
	# Sem renderizador (--headless) não há o que desenhar: o ícone fica transparente.
	var attempts := 1 if DisplayServer.get_name() == "headless" else MAX_BAKE_ATTEMPTS
	for attempt in attempts:
		# Dois quadros: um para o viewport entrar na árvore, outro para ser desenhado.
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		if not is_instance_valid(viewport):
			return
		var image := viewport.get_texture().get_image()
		# O primeiro desenho pode sair com a câmera ainda fora do lugar (a sela saiu de lado,
		# só com as bordas): o ícone só vale a partir do segundo desenho.
		if attempt >= 1 and _has_pixels(image):
			image.convert(Image.FORMAT_RGBA8)
			texture.update(image)
			break
		# Pede para desenhar de novo e confere no próximo quadro.
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	viewport.queue_free()


## A imagem tem o tamanho certo e algum pixel visível.
static func _has_pixels(image: Image) -> bool:
	if image == null or image.is_empty() or image.get_size() != Vector2i(ICON_SIZE, ICON_SIZE):
		return false
	return image.get_used_rect().size != Vector2i.ZERO


## O que será desenhado: a miniatura da construção (kit) ou a malha do item no mundo.
## Devolve null se não há nada para desenhar. Quem chama é dono do nó.
static func _make_content(item: ItemData) -> Node3D:
	var content := Node3D.new()
	if item.placed_scene != null:
		var source := item.placed_scene.instantiate() as Node3D
		if source != null:
			_copy_meshes(source, source, content)
			source.free()
	elif item.world_mesh != null:
		var mesh_node := MeshInstance3D.new()
		mesh_node.mesh = item.world_mesh
		content.add_child(mesh_node)
	if content.get_child_count() == 0:
		content.free()
		return null
	return content


## Copia as malhas (com os materiais) para "target", na posição relativa à raiz da cena.
static func _copy_meshes(node: Node, root: Node3D, target: Node3D) -> void:
	for child in node.get_children():
		var mesh_node := child as MeshInstance3D
		if mesh_node and mesh_node.mesh:
			var copy := MeshInstance3D.new()
			copy.mesh = mesh_node.mesh
			copy.material_override = mesh_node.material_override
			copy.transform = _get_transform_in(mesh_node, root)
			target.add_child(copy)
		_copy_meshes(child, root, target)


static func _get_transform_in(node: Node3D, root: Node3D) -> Transform3D:
	var result := Transform3D.IDENTITY
	var current := node
	while current != root and current != null:
		result = current.transform * result
		current = current.get_parent() as Node3D
	return result


## A caixa que envolve todas as malhas do conteúdo.
static func _get_bounds(content: Node3D) -> AABB:
	var bounds := AABB()
	var first := true
	for child in content.get_children():
		var mesh_node := child as MeshInstance3D
		var box := mesh_node.transform * mesh_node.mesh.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	return bounds


static func _make_viewport(content: Node3D) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(ICON_SIZE, ICON_SIZE)
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

	var bounds := _get_bounds(content)
	content.rotation_degrees = Vector3(0.0, 25.0, 0.0)
	viewport.add_child(content)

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
	var center := content.basis * bounds.get_center()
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
