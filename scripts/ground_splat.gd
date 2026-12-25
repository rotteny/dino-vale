class_name GroundSplat
extends MeshInstance3D
## Pinta o mapa de misturas do chão: terra em volta das árvores e cascalho em volta das rochas,
## mais a cor de cada zona (floresta puxa para terra, serra para cascalho).
##
## Só desenho: lê as posições dos grupos "trees" e "rocks" e os marcadores de "zonas" quando o mundo
## abre e entrega ao shader do chão (ground_blend.gdshader) uma textura pequena, com um canal por
## material. Colisão e forma do terreno não mudam.

const GROUP: StringName = &"ground_splat"
## Metros por pixel do mapa (0,4 dá 1000 x 1000 para um chão de 400 m).
const METERS_PER_PIXEL: float = 0.4
const TREE_DIRT_RADIUS: float = 2.2
const ROCK_GRAVEL_RADIUS: float = 1.9
## A cor da zona fica cheia até esta fração do raio e some suave até a borda.
const ZONE_CORE: float = 0.55
const ROCK_TEXTURE: Texture2D = preload("res://assets/models/world/natureza/textures/Rocks_Diffuse.png")

## Lado do chão, em metros, centrado na origem do nó (o mesmo do mapa).
@export var ground_size: Vector2 = Vector2(80.0, 80.0)


func _ready() -> void:
	add_to_group(GROUP)
	paint()


## Pinta de novo (o mundo chama quando os recursos mudam de lugar).
func paint() -> void:
	var material := material_override as ShaderMaterial
	if material == null and mesh is PrimitiveMesh:
		material = (mesh as PrimitiveMesh).material as ShaderMaterial
	if material == null:
		return
	var width := int(ground_size.x / METERS_PER_PIXEL)
	var depth := int(ground_size.y / METERS_PER_PIXEL)
	var image := Image.create(width, depth, false, Image.FORMAT_RGB8)
	var origin := Vector2(global_position.x, global_position.z) - ground_size / 2.0
	_paint_zones(image, origin)
	_paint(image, origin, get_tree().get_nodes_in_group("trees"), TREE_DIRT_RADIUS, 0)
	_paint(image, origin, get_tree().get_nodes_in_group("rocks"), ROCK_GRAVEL_RADIUS, 1)
	material.set_shader_parameter("splat_map", ImageTexture.create_from_image(image))
	material.set_shader_parameter("splat_rect", Vector4(origin.x, origin.y, ground_size.x, ground_size.y))
	var relief := MapLayout.load_default().relief
	material.set_shader_parameter("rock_tex", ROCK_TEXTURE)
	material.set_shader_parameter("volcano",
			Vector3(relief.volcano_center.x, relief.volcano_center.y, relief.volcano_radius))


## Pinta, em cada zona que pede, um disco de terra e/ou cascalho de borda macia.
func _paint_zones(image: Image, origin: Vector2) -> void:
	for node: Node in get_tree().get_nodes_in_group(MapZone.GROUP):
		var zone := (node as MapZone).data
		if zone == null or (zone.ground_dirt <= 0.0 and zone.ground_gravel <= 0.0):
			continue
		var center := (zone.center - origin) / METERS_PER_PIXEL
		var pixels := int(ceil(zone.radius / METERS_PER_PIXEL))
		for dy in range(-pixels, pixels + 1):
			for dx in range(-pixels, pixels + 1):
				var x := int(center.x) + dx
				var y := int(center.y) + dy
				if x < 0 or y < 0 or x >= image.get_width() or y >= image.get_height():
					continue
				var edge := Vector2(dx, dy).length() / float(pixels)
				var strength := 1.0 - smoothstep(ZONE_CORE, 1.0, edge)
				if strength <= 0.0:
					continue
				var c := image.get_pixel(x, y)
				c.r = maxf(c.r, strength * zone.ground_dirt)
				c.g = maxf(c.g, strength * zone.ground_gravel)
				image.set_pixel(x, y, c)


## Pinta um círculo macio, de raio em metros, em volta de cada nó, no canal indicado (0 = R, 1 = G).
func _paint(image: Image, origin: Vector2, nodes: Array[Node], radius: float, channel: int) -> void:
	var pixels := int(ceil(radius / METERS_PER_PIXEL))
	for node: Node in nodes:
		var body := node as Node3D
		var center := (Vector2(body.global_position.x, body.global_position.z) - origin) / METERS_PER_PIXEL
		for dy in range(-pixels, pixels + 1):
			for dx in range(-pixels, pixels + 1):
				var x := int(center.x) + dx
				var y := int(center.y) + dy
				if x < 0 or y < 0 or x >= image.get_width() or y >= image.get_height():
					continue
				var strength := 1.0 - Vector2(dx, dy).length() / float(pixels)
				if strength <= 0.0:
					continue
				var c := image.get_pixel(x, y)
				c[channel] = maxf(c[channel], strength)
				image.set_pixel(x, y, c)
