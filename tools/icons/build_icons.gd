extends SceneTree
## Gera os ícones dos itens em assets/ui/icons/items/<id>.png. Arte própria, desenhada por código.
##
## Rodar na raiz do projeto:  godot --headless --script tools/icons/build_icons.gd
## Para refazer só alguns:    godot --headless --script tools/icons/build_icons.gd -- meat hide
## Depois: godot --headless --import

const Canvas := preload("res://tools/icons/icon_canvas.gd")
const OUT_DIR: String = "res://assets/ui/icons/items/"

const WOOD := Color("9a6a3c")
const WOOD_LIGHT := Color("c79a5e")
const BARK := Color("6e4a2c")
const STRAW := Color("d9b04c")
const STRAW_DARK := Color("a87f2c")
const LEAF := Color("5e8a34")
const LEAF_LIGHT := Color("8db04a")
const STONE := Color("8d8a82")
const IRON := Color("767d84")
const LEATHER := Color("8a5a36")
const HIDE := Color("b88a5a")
const CLOTH := Color("cbb78a")
const BONE := Color("e8dfc6")
const CLAY := Color("b0643c")
const WATER := Color("5fa8d0")
const FLAME := Color("e8702a")
const FLAME_CORE := Color("f8d34a")
const RED := Color("c23a30")
const ORANGE := Color("ee8a1e")
const SOIL := Color("4e3521")

var c: Canvas


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var only := OS.get_cmdline_user_args()
	var count := 0
	for item in Catalog.get_items():
		var id := String(item.id)
		if not only.is_empty() and not only.has(id):
			continue
		count += _save(id)
	if only.is_empty() or only.has("dodo"):
		_save_dodo_portrait()
	print(count, " ícones gerados em ", OUT_DIR)
	quit()


## Desenha e grava o ícone `id`. Devolve 1 se gravou (para a contagem).
func _save(id: String) -> int:
	c = Canvas.new()
	var method := "_icon_" + id
	if not has_method(method):
		print("sem desenho (fica a malha): ", id)
		return 0
	call(method)
	var error := c.finish().save_png(OUT_DIR + id + ".png")
	if error != OK:
		push_error("Não salvou %s: %s" % [id, error_string(error)])
		return 0
	return 1


## Retrato do dodô (espécie, não item): fica ao lado dos ícones de item.
func _save_dodo_portrait() -> void:
	var folder := "res://assets/ui/icons/species/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	c = Canvas.new()
	var blue := Color("5a6c80")
	# Cauda enrolada.
	for at: Vector3 in [Vector3(54, 30, 6.5), Vector3(57, 23, 5.5), Vector3(52, 20, 4.5)]:
		c.part(c.oval(at.x, at.y, at.z, at.z), Color("ded6bd"))
	for x in [28, 42]:
		c.group(c.path([x, 46, x - 1, 57, x - 8, 59], 4.0), Color("dba828"))
	c.part(c.oval(37, 38, 19, 16, -12), blue)
	c.part(c.seg(27, 34, 25, 19, 12), blue)
	c.part(c.oval(42, 37, 10, 7, 20), Color("3d4c5e"))
	c.part(c.oval(25, 16, 10, 10), blue)
	c.part(c.oval(19, 18, 6, 7), Color("a8a194"))
	c.part(c.pts([19, 13, 11, 15, 5, 18, 5, 26, 8, 24, 10, 23, 19, 23]), Color("9ea854"))
	c.part(c.pts([11, 15, 6, 17, 5, 26, 8, 24, 11, 21]), Color("4c3d24"))
	c.dot(25, 13, 3.4, Color("e6b838"))
	c.dot(25, 13, 2.0, Color("0a0808"))
	var error := c.finish().save_png(folder + "dodo.png")
	if error != OK:
		push_error("Não salvou o retrato do dodô: %s" % error_string(error))


# --- Peças repetidas ---

func _leaf(x: float, y: float, length: float, degrees: float, color: Color = LEAF) -> void:
	var turn := Transform2D(deg_to_rad(degrees), Vector2(x, y))
	var shape := PackedVector2Array()
	for p: Vector2 in [Vector2(0, 0), Vector2(0.25, -0.22), Vector2(0.6, -0.24), Vector2(1, 0), Vector2(0.6, 0.24), Vector2(0.25, 0.22)]:
		shape.append(turn * (p * length))
	c.part(shape, color)
	var tip := turn * Vector2(length * 0.75, 0)
	c.line([x, y, tip.x, tip.y], 1.0, color.darkened(0.4))


## Tora deitada, com o topo cortado à esquerda.
func _log(x0: float, y0: float, x1: float, y1: float, width: float) -> void:
	c.part(c.seg(x0, y0, x1, y1, width), BARK)
	var across := width * 0.5
	var angle := rad_to_deg(Vector2(x1 - x0, y1 - y0).angle())
	c.part(c.oval(x0, y0, across * 0.66, across, angle), WOOD_LIGHT)
	c.flat(c.oval(x0, y0, across * 0.3, across * 0.5, angle), WOOD)


func _board(values: Array, color: Color = WOOD_LIGHT) -> void:
	c.part(c.pts(values), color)


## Feixe de talos amarrado no meio.
func _sheaf(stalk: Color, tie: Color, heads: bool) -> void:
	var tops := [Vector2(10, 10), Vector2(20, 7), Vector2(31, 5), Vector2(43, 7), Vector2(54, 11)]
	var bottoms := [Vector2(48, 56), Vector2(40, 58), Vector2(32, 59), Vector2(23, 58), Vector2(15, 56)]
	for i in 5:
		var mid := Vector2(26 + i * 3, 34)
		c.group([c.seg(tops[i].x, tops[i].y, mid.x, mid.y, 5.5), c.seg(mid.x, mid.y, bottoms[4 - i].x, bottoms[4 - i].y, 5.5)], stalk.darkened(0.08 * (i % 2)))
		if heads:
			c.part(c.oval(tops[i].x, tops[i].y + 1, 3.4, 6.0, -30 + i * 15), stalk.lightened(0.15))
	c.part(c.seg(23, 34, 41, 34, 8.0), tie)


## Cabeça de ferramenta com cabo em diagonal.
func _handle() -> void:
	c.part(c.seg(14, 55, 44, 20, 7.0), WOOD)
	c.line([17, 51, 23, 45], 2.0, LEATHER)


func _round_fruit(x: float, y: float, r: float, color: Color) -> void:
	c.part(c.oval(x, y, r, r), color)
	c.flat(c.oval(x - r * 0.35, y - r * 0.4, r * 0.22, r * 0.16, -30), color.lightened(0.55))


func _bowl(color: Color, content: Color) -> void:
	c.part(c.pts([6, 32, 58, 32, 52, 49, 42, 57, 22, 57, 12, 49]), color)
	c.part(c.oval(32, 32, 26, 8), color.lightened(0.12))
	c.flat(c.oval(32, 32, 21, 5.5), content)


func _bottle(liquid: Color, cork: Color) -> void:
	var glass := Color("c8dccf")
	c.part(c.pts([26, 12, 38, 12, 38, 24, 50, 34, 52, 50, 45, 58, 19, 58, 12, 50, 14, 34, 26, 24]), glass)
	c.flat(c.pts([15, 37, 49, 37, 49, 50, 44, 55, 20, 55, 15, 50]), liquid)
	c.line([15, 37, 49, 37], 1.6, liquid.lightened(0.35))
	c.line([19, 40, 19, 49], 2.6, Color(1, 1, 1, 0.65))
	c.part(c.pts([24, 5, 40, 5, 38, 14, 26, 14]), cork)


## Pedaço de carne com osso, na cor do ponto.
func _meat(flesh: Color, fat: Color) -> void:
	c.group([c.seg(40, 24, 52, 12, 7.0), c.oval(55, 14, 4.6, 4.6), c.oval(50, 9, 4.6, 4.6)], BONE)
	c.part(c.pts([8, 38, 14, 24, 28, 17, 42, 22, 49, 32, 44, 47, 32, 56, 18, 55, 9, 49]), flesh)
	c.line([15, 33, 22, 25, 33, 23], 3.0, fat)


func _potato_shape(skin: Color) -> void:
	c.part(c.pts([9, 36, 13, 24, 25, 16, 40, 16, 52, 24, 56, 37, 49, 49, 35, 54, 20, 51]), skin)
	for at: Vector2 in [Vector2(21, 29), Vector2(38, 24), Vector2(45, 38), Vector2(28, 43)]:
		c.flat(c.oval(at.x, at.y, 2.6, 1.6, -20), skin.darkened(0.42))


func _turnip_shape() -> void:
	_leaf(32, 22, 20, -125)
	_leaf(32, 22, 20, -55, LEAF_LIGHT)
	_leaf(32, 22, 17, -90)
	c.part(c.pts([14, 30, 20, 21, 32, 18, 44, 21, 50, 30, 47, 43, 37, 50, 33, 61, 29, 50, 17, 43]), Color("ece6da"))
	c.flat(c.pts([17, 31, 21, 24, 32, 21, 43, 24, 47, 31, 40, 34, 32, 31, 23, 35]), Color("8e418f"))


func _corn_shape(kernel: Color) -> void:
	c.part(c.pts([32, 4, 41, 12, 44, 28, 41, 46, 32, 54, 23, 46, 20, 28, 23, 12]), kernel)
	for y in [15, 23, 31, 39]:
		c.line([23, y, 32, y + 2, 41, y], 1.2, kernel.darkened(0.35))
	c.line([27, 10, 27, 44], 1.2, kernel.darkened(0.35))
	c.line([36, 10, 36, 44], 1.2, kernel.darkened(0.35))
	c.part(c.pts([30, 60, 18, 50, 12, 34, 13, 22, 22, 34, 28, 48]), LEAF_LIGHT)
	c.part(c.pts([34, 60, 46, 50, 52, 34, 51, 22, 42, 34, 36, 48]), LEAF)
	c.part(c.seg(32, 52, 32, 60, 6.0), LEAF)


func _orange_shape() -> void:
	_round_fruit(32, 36, 22, ORANGE)
	for at: Vector2 in [Vector2(40, 42), Vector2(33, 47), Vector2(45, 33), Vector2(25, 41)]:
		c.dot(at.x, at.y, 1.2, ORANGE.darkened(0.25))
	c.part(c.seg(32, 16, 31, 9, 4.0), BARK)
	_leaf(33, 13, 21, -12)


# --- Matérias-primas ---

func _icon_club() -> void:
	c.part(c.seg(13, 56, 34, 33, 7.0), WOOD)
	c.line([16, 52, 22, 46], 2.0, LEATHER)
	c.part(c.seg(33, 34, 49, 16, 18.0), BARK)
	c.part(c.oval(49, 16, 9.0, 9.0), BARK)
	c.flat(c.oval(47, 13, 4.0, 3.0, -45), WOOD_LIGHT)
	c.part(c.seg(30, 29, 39, 38, 4.0), LEAF)


func _icon_wood() -> void:
	_log(15, 25, 51, 15, 15)
	_log(13, 43, 52, 36, 16)
	_log(19, 54, 50, 52, 10)


func _icon_plank() -> void:
	for i in 3:
		var y := 8 + i * 17
		var x := 4 + (i % 2) * 5
		_board([x, y + 4, x + 50, y, x + 52, y + 13, x + 2, y + 17], WOOD_LIGHT.darkened(0.06 * i))
		c.line([x + 8, y + 10, x + 30, y + 8], 1.2, WOOD)
		c.dot(x + 43, y + 6, 1.8, BARK)


func _icon_stone() -> void:
	c.part(c.pts([6, 44, 10, 30, 22, 22, 35, 27, 39, 45, 29, 55, 13, 53]), STONE.darkened(0.1))
	c.part(c.pts([24, 26, 33, 12, 48, 11, 58, 24, 55, 42, 42, 48, 28, 40]), STONE.lightened(0.08))
	c.line([36, 18, 43, 27, 41, 34], 1.4, STONE.darkened(0.4))
	c.part(c.pts([34, 50, 40, 42, 52, 44, 55, 53, 45, 58, 36, 57]), STONE)


func _icon_flint() -> void:
	var color := Color("4a5058")
	c.part(c.pts([46, 5, 53, 22, 47, 40, 34, 58, 18, 49, 12, 34, 22, 20]), color)
	c.flat(c.pts([46, 8, 38, 28, 22, 23]), color.lightened(0.32))
	c.flat(c.pts([38, 28, 47, 39, 34, 55]), color.lightened(0.14))
	c.line([46, 7, 38, 28, 22, 22], 1.2, Color("c9d4dc"))
	c.line([38, 28, 34, 55], 1.2, Color("aab6c0"))


func _icon_fiber() -> void:
	var green := Color("7ea03c")
	for blade: Array in [[20, 46, 9, 26, 7, 10], [27, 46, 22, 24, 24, 5], [34, 46, 36, 22, 43, 5], [40, 46, 49, 28, 58, 16], [30, 46, 30, 28, 33, 14]]:
		c.group(c.path(blade, 5.0), green)
		green = green.lightened(0.06)
	for blade: Array in [[30, 46, 20, 58], [34, 46, 34, 59], [37, 46, 47, 57]]:
		c.group(c.path(blade, 5.0), Color("6b8a34"))
	c.part(c.seg(22, 45, 42, 45, 8.0), HIDE)


func _icon_thatch() -> void:
	_sheaf(STRAW, LEATHER, false)


func _icon_hide() -> void:
	c.part(c.pts([10, 8, 21, 14, 32, 10, 43, 14, 54, 8, 57, 20, 50, 27, 51, 39, 59, 51, 50, 57, 40, 51, 32, 55, 24, 51, 14, 57, 5, 51, 13, 39, 14, 27, 7, 20]), HIDE)
	c.flat(c.pts([21, 22, 32, 19, 43, 22, 42, 40, 32, 45, 22, 40]), HIDE.lightened(0.14))
	for at: Vector2 in [Vector2(26, 27), Vector2(37, 31), Vector2(30, 38)]:
		c.flat(c.oval(at.x, at.y, 3, 2, 25), HIDE.darkened(0.22))


func _icon_charcoal() -> void:
	# Clara o bastante para não sumir no couro escuro do HUD, com a face de cima em cinza.
	var coal := Color("645c57")
	var face := Color("a39b94")
	c.part(c.pts([4, 43, 10, 30, 24, 26, 34, 38, 31, 55, 14, 59]), coal)
	c.part(c.pts([19, 24, 29, 6, 47, 8, 54, 28, 40, 38, 27, 34]), coal.lightened(0.1))
	c.part(c.pts([31, 40, 44, 29, 60, 37, 59, 54, 44, 61, 32, 54]), coal)
	for facet: Array in [[30, 9, 44, 10, 40, 18, 28, 18], [11, 32, 23, 29, 27, 36, 15, 39], [44, 33, 56, 38, 49, 43, 39, 39]]:
		c.flat(c.pts(facet), face)
	c.dot(30, 47, 3.6, FLAME)
	c.dot(30, 47, 1.6, FLAME_CORE)
	c.dot(40, 28, 3.0, FLAME)
	c.dot(40, 28, 1.3, FLAME_CORE)


func _icon_dung() -> void:
	var brown := Color("6b4520")
	c.part(c.oval(32, 47, 25, 10), brown)
	c.part(c.oval(31, 36, 18, 9), brown.lightened(0.07))
	c.part(c.oval(33, 26, 12, 8), brown.lightened(0.12))
	c.part(c.pts([27, 22, 33, 10, 41, 16, 36, 23]), brown.lightened(0.16))
	for x in [14, 46]:
		c.line([x, 24, x - 3, 18, x + 1, 13, x - 2, 7], 2.2, Color("a9b85a"))


func _icon_fertilizer() -> void:
	c.part(c.pts([17, 20, 47, 20, 55, 48, 49, 58, 15, 58, 9, 48]), CLOTH.darkened(0.12))
	c.part(c.oval(32, 20, 17, 6), CLOTH)
	c.part(c.pts([18, 20, 25, 12, 33, 10, 42, 13, 46, 20, 32, 23]), SOIL)
	c.part(c.seg(32, 45, 32, 33, 3.5), LEAF)
	_leaf(32, 36, 13, -158, LEAF_LIGHT)
	_leaf(32, 34, 13, -28, LEAF_LIGHT)
	c.line([22, 49, 42, 49], 2.0, SOIL)


func _icon_herb() -> void:
	c.group(c.path([32, 59, 31, 38, 34, 20], 3.6), Color("3f6630"))
	var sick := Color("4f7a3a")
	_leaf(31, 49, 23, -160, sick)
	_leaf(31, 41, 23, -22, sick.lightened(0.1))
	_leaf(31, 31, 20, -152, sick.lightened(0.05))
	_leaf(32, 27, 18, -35, sick)
	for at: Vector2 in [Vector2(34, 15), Vector2(27, 12), Vector2(40, 10)]:
		_round_fruit(at.x, at.y, 5, Color("6b2a70"))


func _icon_gunpowder() -> void:
	c.part(c.pts([9, 54, 20, 42, 32, 36, 44, 42, 55, 54, 44, 59, 20, 59]), Color("4a474a"))
	for at: Vector2 in [Vector2(22, 51), Vector2(31, 44), Vector2(38, 52), Vector2(45, 50), Vector2(29, 55)]:
		c.dot(at.x, at.y, 1.6, Color("9a9498"))
	c.part(c.pts([32, 5, 36, 18, 48, 12, 41, 24, 51, 29, 38, 29, 32, 34, 27, 27, 14, 30, 23, 22, 17, 12, 28, 18]), FLAME)
	c.flat(c.pts([32, 15, 35, 22, 41, 24, 35, 27, 32, 30, 29, 25, 23, 25, 29, 22]), FLAME_CORE)


func _icon_cement_paste() -> void:
	c.part(c.pts([13, 26, 51, 26, 47, 58, 17, 58]), WOOD)
	c.line([15, 44, 49, 44], 3.0, IRON)
	c.part(c.oval(32, 26, 19, 7), Color("b9b4aa"))
	c.part(c.pts([22, 25, 27, 17, 38, 16, 43, 24, 33, 28]), Color("c6c1b6"))
	c.part(c.seg(36, 22, 51, 7, 5.0), WOOD_LIGHT)


func _icon_match() -> void:
	# Um fósforo apagado atrás e um aceso na frente.
	c.part(c.seg(20, 58, 52, 36, 6.0), WOOD_LIGHT)
	c.part(c.oval(52, 36, 8.0, 6.0, -35), RED)
	c.part(c.seg(9, 55, 33, 27, 6.5), WOOD_LIGHT)
	c.part(c.pts([36, 2, 44, 12, 46, 22, 40, 30, 31, 29, 27, 21, 31, 17, 32, 9]), FLAME)
	c.flat(c.pts([37, 13, 41, 21, 37, 27, 32, 23]), FLAME_CORE)
	c.part(c.oval(34, 27, 6.0, 8.0, 40), Color("5a1e16"))


func _icon_narcotic() -> void:
	_bottle(Color("7a3f8f"), WOOD)
	c.part(c.oval(32, 46, 9, 9), BONE)
	c.line([28, 42, 36, 42, 28, 50, 36, 50], 2.2, Color("4a2358"))


func _icon_memory_tea() -> void:
	c.group(c.path([47, 34, 56, 36, 55, 46, 45, 49], 5.0), CLAY)
	c.part(c.pts([9, 30, 49, 30, 45, 50, 37, 58, 21, 58, 13, 50]), CLAY)
	c.part(c.oval(29, 30, 20, 6), CLAY.lightened(0.15))
	c.flat(c.oval(29, 30, 15.5, 4), Color("4fae9a"))
	for x in [22, 36]:
		c.line([x, 22, x + 4, 17, x, 11, x + 4, 5], 2.6, Color("bfe8da"))
	_leaf(22, 45, 14, -10, LEAF_LIGHT)


## Ovo fértil: casca na cor da espécie, manchas escuras e o anel quente do embrião
## (o que o separa do ovo de comida).
func _fertile_egg(species_id: StringName) -> void:
	var shell: Color = Catalog.get_species(species_id).egg_color
	c.part(c.pts([32, 4, 42, 9, 50, 21, 54, 36, 52, 48, 43, 58, 32, 61, 21, 58, 12, 48, 10, 36, 14, 21, 22, 9]), shell)
	for at: Vector3 in [Vector3(24, 18, 3.0), Vector3(43, 26, 3.6), Vector3(19, 46, 3.4), Vector3(45, 49, 2.8)]:
		c.dot(at.x, at.y, at.z, shell.darkened(0.4))
	c.dot(32, 37, 11, ORANGE)
	c.dot(32, 37, 7, shell.lightened(0.2))
	c.dot(32, 37, 3.5, RED)


func _icon_egg_triceratops() -> void:
	_fertile_egg(&"triceratops")


func _icon_egg_deinonychus() -> void:
	_fertile_egg(&"deinonychus")


func _icon_egg_compsognathus() -> void:
	_fertile_egg(&"compsognathus")


func _icon_egg_stegosaurus() -> void:
	_fertile_egg(&"stegosaurus")


func _icon_egg_parasaurolophus() -> void:
	_fertile_egg(&"parasaurolophus")


func _icon_egg_carnotaurus() -> void:
	_fertile_egg(&"carnotaurus")


func _icon_egg_tyrannosaurus() -> void:
	_fertile_egg(&"tyrannosaurus")


func _icon_egg_brontosaurus() -> void:
	_fertile_egg(&"brontosaurus")


func _icon_egg_ankylosaurus() -> void:
	_fertile_egg(&"ankylosaurus")


func _icon_egg_citipati() -> void:
	_fertile_egg(&"citipati")


func _icon_egg_doedicurus() -> void:
	_fertile_egg(&"doedicurus")


## Ovo de comida do dodô: liso, creme, com poucas pintas cinza-azuladas.
func _icon_egg_dodo() -> void:
	c.part(c.pts([32, 5, 41, 9, 49, 20, 54, 35, 53, 47, 45, 57, 32, 61, 19, 57, 11, 47, 10, 35, 15, 20, 23, 9]), Color("e8e0c8"))
	for at: Vector3 in [Vector3(25, 24, 2.4), Vector3(42, 38, 3.0), Vector3(21, 45, 2.0), Vector3(36, 51, 2.2)]:
		c.dot(at.x, at.y, at.z, Color("7d8c9c"))


## Ovo fértil do dodô: a mesma casca, com o anel quente dos ovos férteis.
func _icon_egg_dodo_fertile() -> void:
	_icon_egg_dodo()
	c.dot(32, 37, 11, ORANGE)
	c.dot(32, 37, 7, Color("f2ead2"))
	c.dot(32, 37, 3.5, RED)


# --- Comida ---

func _icon_red_berry() -> void:
	_leaf(32, 16, 22, -160)
	_leaf(32, 16, 22, -15)
	c.line([32, 16, 20, 34], 2.0, BARK)
	c.line([32, 16, 44, 33], 2.0, BARK)
	_round_fruit(20, 39, 13, RED)
	_round_fruit(44, 38, 13, RED)
	_round_fruit(33, 48, 13, RED.lightened(0.06))


func _icon_lilac_berry() -> void:
	var lilac := Color("9566c4")
	c.part(c.seg(32, 14, 34, 5, 3.5), BARK)
	_leaf(33, 9, 19, -8)
	for at: Vector2 in [Vector2(21, 21), Vector2(33, 19), Vector2(45, 22), Vector2(26, 32), Vector2(39, 32), Vector2(21, 37), Vector2(32, 43), Vector2(44, 40), Vector2(33, 54)]:
		_round_fruit(at.x, at.y, 8, lilac)


func _icon_yellow_berry() -> void:
	var gold := Color("e6b81e")
	c.group(c.path([20, 22, 32, 10, 46, 24], 3.0), BARK)
	_leaf(32, 10, 22, 8)
	c.part(c.oval(20, 39, 10.5, 18, 15), gold)
	c.flat(c.oval(16, 32, 2.4, 4, 15), gold.lightened(0.55))
	c.part(c.oval(45, 40, 10.5, 18, -15), gold.lightened(0.08))
	c.flat(c.oval(41, 33, 2.4, 4, -15), gold.lightened(0.6))


func _icon_meat() -> void:
	_meat(Color("c4453f"), Color("f0d9cc"))


func _icon_meat_cooked() -> void:
	_meat(Color("96511f"), Color("d99a4a"))
	for l: Array in [[18, 49, 36, 31], [27, 53, 43, 37], [13, 42, 24, 31]]:
		c.line(l, 3.0, Color("47230d"))


func _icon_food_rotten() -> void:
	var mold := Color("6f7a3a")
	c.part(c.oval(32, 46, 24, 11), Color("5a4a2a"))
	c.part(c.oval(22, 38, 11, 10, -20), Color("7a5a2c"))
	c.part(c.oval(40, 36, 13, 11, 25), mold)
	c.part(c.oval(31, 27, 8, 8), Color("6a3f46"))
	for at: Vector3 in [Vector3(20, 36, 3.0), Vector3(43, 33, 3.5), Vector3(33, 47, 3.0), Vector3(30, 25, 2.5)]:
		c.dot(at.x, at.y, at.z, Color("b5ad7a"))
	c.part(c.oval(51, 15, 5, 3.4, -20), Color("33332e"))
	c.flat(c.oval(49, 10, 3, 2, 40), Color("dfe6e4"))
	c.flat(c.oval(55, 10, 3, 2, -40), Color("dfe6e4"))


func _icon_meat_rotten() -> void:
	_meat(Color("7d8248"), Color("b5ad7a"))
	for at: Vector3 in [Vector3(20, 40, 4.5), Vector3(36, 32, 3.5), Vector3(31, 48, 3.0)]:
		c.dot(at.x, at.y, at.z, Color("44502a"))
	c.part(c.oval(11, 13, 5, 3.4, -20), Color("33332e"))
	c.flat(c.oval(9, 8, 3, 2, 40), Color("dfe6e4"))
	c.flat(c.oval(15, 8, 3, 2, -40), Color("dfe6e4"))


func _icon_turnip() -> void:
	_turnip_shape()


func _icon_potato() -> void:
	_potato_shape(Color("c49656"))


func _icon_potato_baked() -> void:
	_potato_shape(Color("8a5426"))
	c.part(c.pts([17, 30, 26, 24, 33, 29, 41, 23, 49, 31, 40, 38, 32, 35, 24, 38]), Color("f4d67c"))
	c.part(c.pts([28, 28, 36, 26, 38, 32, 30, 34]), Color("fbe9a0"))
	for x in [23, 41]:
		c.line([x, 17, x + 4, 12, x, 6], 2.4, BONE)


func _icon_corn_ear() -> void:
	_corn_shape(Color("f4c828"))


func _icon_corn_roasted() -> void:
	_corn_shape(Color("c98a1c"))
	for at: Vector3 in [Vector3(28, 18, 3.2), Vector3(37, 27, 3.6), Vector3(29, 36, 3.0), Vector3(36, 42, 2.6)]:
		c.dot(at.x, at.y, at.z, Color("4c2a0e"))
	c.line([48, 17, 52, 12, 48, 6], 2.4, BONE)


func _icon_orange() -> void:
	_orange_shape()


func _icon_stew() -> void:
	for x in [22, 40]:
		c.line([x, 23, x + 4, 17, x, 11, x + 4, 5], 2.6, BONE)
	_bowl(WOOD, Color("a85a22"))
	c.part(c.oval(22, 30, 6, 4), Color("e8c060"))
	c.part(c.oval(35, 31, 6, 4), Color("7c3018"))
	c.part(c.oval(45, 29, 4.5, 3.5), LEAF_LIGHT)


func _icon_ration_herbivore() -> void:
	_leaf(30, 34, 28, -140)
	_leaf(32, 32, 28, -92, LEAF_LIGHT)
	_leaf(34, 34, 28, -40)
	_bowl(Color("5c7c3a"), Color("3f5a22"))
	_leaf(32, 47, 16, -150, LEAF_LIGHT)
	_leaf(32, 47, 16, -30, LEAF_LIGHT)


func _icon_ration_carnivore() -> void:
	c.group([c.seg(36, 26, 50, 10, 6.0), c.oval(52, 12, 4, 4), c.oval(48, 7, 4, 4)], BONE)
	c.part(c.oval(27, 26, 16, 11, -15), Color("c4453f"))
	c.line([17, 25, 26, 20, 35, 21], 2.4, Color("f0d9cc"))
	_bowl(Color("8c3a2c"), Color("5a1e16"))
	c.part(c.pts([22, 42, 27, 52, 30, 43]), BONE)
	c.part(c.pts([34, 43, 37, 52, 42, 42]), BONE)


# --- Sementes: saquinho com o desenho da planta na frente ---

func _seed_bag(crop: Callable, seed_color: Color, tie: Color) -> void:
	c.part(c.pts([17, 17, 39, 17, 49, 34, 50, 50, 43, 57, 13, 57, 6, 50, 7, 34]), CLOTH)
	c.part(c.pts([15, 4, 22, 8, 28, 3, 35, 8, 41, 4, 38, 18, 18, 18]), CLOTH.darkened(0.1))
	c.part(c.seg(17, 17, 39, 17, 5.0), tie)
	c.xf = Transform2D(0.0, Vector2(0.54, 0.54), 0.0, Vector2(29, 24))
	crop.call()
	c.xf = Transform2D.IDENTITY
	for at: Vector2 in [Vector2(10, 58), Vector2(19, 59), Vector2(14, 53)]:
		c.part(c.oval(at.x, at.y, 5, 3.6, -30), seed_color)


func _icon_seed_potato() -> void:
	_seed_bag(_potato_shape.bind(Color("b9813f")), Color("d8ab6a"), BARK)


func _icon_seed_turnip() -> void:
	_seed_bag(_turnip_shape, Color("a860b0"), Color("8e418f"))


func _icon_seed_corn() -> void:
	_seed_bag(_corn_shape.bind(Color("f4c828")), Color("f4c828"), LEAF)


func _icon_seed_orange() -> void:
	_seed_bag(_orange_shape, Color("f3e2a8"), ORANGE)


# --- Ferramentas, armas e equipamento ---

func _icon_axe() -> void:
	_handle()
	c.part(c.pts([30, 17, 38, 8, 46, 7, 49, 18, 58, 24, 56, 34, 46, 39, 43, 29, 36, 24]), IRON)
	c.line([56, 26, 54, 33, 47, 37], 2.0, Color("dce3e8"))
	c.part(c.seg(36, 17, 46, 27, 5.0), LEATHER)


func _icon_pickaxe() -> void:
	_pick_head(Color("b9b4a8"), Color("e6e2d8"))
	c.part(c.seg(37, 17, 47, 27, 8.0), LEATHER)


## Cabo e cabeça de picareta: cabo grosso e claro e cabeça em meia-lua larga, que ainda se lê a
## 32 px na barra rápida.
func _pick_head(metal: Color, edge: Color) -> void:
	c.part(c.seg(12, 55, 42, 23, 10.0), WOOD_LIGHT)
	c.line([14, 49, 21, 56], 3.0, BARK)
	c.part(c.pts([6, 15, 17, 6, 32, 4, 47, 10, 56, 20, 61, 34, 59, 56, 49, 43, 43, 33, 33, 24, 22, 18]), metal)
	c.line([13, 14, 24, 9, 34, 9, 46, 15], 3.0, edge)


func _icon_bow() -> void:
	c.line([13, 9, 55, 53], 3.6, Color("f4eedb"))
	c.group(c.path([11, 9, 28, 6, 44, 13, 53, 24, 58, 40, 55, 55], 9.5), Color("c4813f"))
	c.line([17, 7, 29, 7, 42, 13], 2.2, Color("ecbd7c"))
	c.part(c.seg(42, 14, 52, 24, 12.0), RED)
	c.line([42, 21, 49, 14], 1.8, Color("6e1f1a"))
	c.line([46, 25, 53, 18], 1.8, Color("6e1f1a"))


func _arrow(head: Color, feather: Color, pointed: bool) -> void:
	c.part(c.seg(13, 51, 46, 18, 4.0), WOOD_LIGHT)
	c.part(c.pts([8, 45, 19, 42, 24, 40, 17, 49]), feather)
	c.part(c.pts([19, 56, 22, 45, 24, 40, 15, 47]), feather.darkened(0.15))
	if pointed:
		c.part(c.pts([59, 5, 53, 25, 47, 18, 39, 11]), head)
	else:
		c.part(c.oval(48, 16, 10, 7, -45), head)
		c.part(c.pts([52, 12, 60, 4, 55, 16]), IRON)


func _icon_arrow() -> void:
	_arrow(Color("7b838c"), RED, true)


func _icon_arrow_sleep() -> void:
	_arrow(Color("8a4aa8"), Color("9a62c4"), false)
	c.line([9, 9, 20, 9, 9, 20, 20, 20], 3.0, Color("cdb2f0"))
	c.line([24, 22, 31, 22, 24, 29, 31, 29], 2.4, Color("cdb2f0"))


func _icon_canteen() -> void:
	# Alça e couro claros: o couro escuro sumia no fundo do HUD.
	c.group(c.path([15, 32, 9, 16, 22, 6, 42, 6, 55, 16, 49, 32], 6.0), Color("d8b47e"))
	c.part(c.seg(32, 22, 32, 14, 14.0), WOOD_LIGHT)
	c.part(c.seg(27, 11, 37, 11, 7.0), Color("e8dfc6"))
	c.part(c.oval(32, 40, 23, 21), Color("c0773f"))
	c.part(c.oval(32, 40, 15, 14), Color("e3a869"))
	c.part(c.pts([32, 28, 41, 41, 38, 49, 32, 51, 26, 49, 23, 41]), Color("4fb4ee"))
	c.dot(29, 43, 2.4, Color("e4f5ff"))


func _icon_shirt_fiber() -> void:
	var cloth := Color("b9c078")
	c.part(c.pts([22, 8, 32, 14, 42, 8, 56, 17, 61, 31, 50, 36, 47, 29, 48, 57, 16, 57, 17, 29, 14, 36, 3, 31, 8, 17]), cloth)
	c.line([26, 11, 32, 24, 38, 11], 2.4, cloth.darkened(0.4))
	c.line([17, 46, 47, 46], 4.0, LEATHER)


func _icon_pants_fiber() -> void:
	var cloth := Color("a89464")
	c.part(c.pts([15, 6, 49, 6, 55, 56, 39, 59, 32, 28, 25, 59, 9, 56]), cloth)
	c.part(c.pts([15, 6, 49, 6, 50, 15, 14, 15]), LEATHER)
	c.line([32, 16, 32, 28], 1.8, cloth.darkened(0.4))
	c.line([12, 49, 24, 51], 2.0, cloth.darkened(0.35))
	c.line([40, 51, 52, 49], 2.0, cloth.darkened(0.35))


func _icon_boots_thatch() -> void:
	for offset: Vector2 in [Vector2(18, -5), Vector2(0, 5)]:
		c.xf = Transform2D(0.0, offset)
		c.part(c.pts([10, 12, 26, 12, 27, 36, 39, 41, 41, 52, 9, 52]), STRAW)
		c.part(c.pts([8, 50, 42, 50, 40, 56, 10, 56]), BARK)
		c.part(c.pts([8, 9, 28, 9, 28, 18, 8, 18]), STRAW_DARK)
		c.line([12, 27, 24, 31], 2.0, LEATHER)
		c.line([12, 37, 24, 33], 2.0, LEATHER)
	c.xf = Transform2D.IDENTITY


func _icon_shield_wood() -> void:
	c.part(c.pts([9, 9, 32, 5, 55, 9, 54, 34, 45, 50, 32, 60, 19, 50, 10, 34]), IRON)
	c.part(c.pts([14, 13, 32, 10, 50, 13, 49, 33, 42, 46, 32, 54, 22, 46, 15, 33]), WOOD)
	c.line([24, 13, 24, 45], 1.6, BARK)
	c.line([40, 13, 40, 45], 1.6, BARK)
	c.part(c.oval(32, 29, 8, 8), IRON.lightened(0.1))


# --- Selas: a mesma sela, manta e marca de cada espécie ---

func _saddle(blanket: Color) -> void:
	c.part(c.pts([7, 34, 57, 34, 60, 52, 45, 49, 32, 54, 19, 49, 4, 52]), blanket)
	c.part(c.pts([9, 20, 18, 18, 25, 29, 40, 29, 48, 15, 56, 19, 52, 37, 41, 43, 22, 43, 12, 36]), LEATHER)
	c.group(c.path([32, 42, 32, 56], 4.0), BARK)
	c.part(c.oval(32, 57, 6, 4.5), IRON)


func _icon_saddle_triceratops() -> void:
	_saddle(Color("5f7f3a"))
	c.part(c.pts([20, 26, 23, 6, 28, 25]), BONE)
	c.part(c.pts([36, 25, 41, 6, 44, 26]), BONE)
	c.part(c.pts([28, 27, 32, 15, 36, 27]), BONE)


func _icon_saddle_stegosaurus() -> void:
	_saddle(Color("8c5a2a"))
	for plate: Array in [[18, 26, 15, 13, 23, 8, 28, 24], [27, 27, 26, 9, 35, 3, 39, 25], [38, 26, 40, 14, 47, 10, 46, 26]]:
		c.part(c.pts(plate), Color("d9702c"))


func _icon_saddle_parasaurolophus() -> void:
	_saddle(Color("3d7f8c"))
	c.group(c.path([37, 27, 33, 16, 24, 9, 11, 7], 6.5), Color("5fb0b8"))


func _icon_saddle_carnotaurus() -> void:
	_saddle(Color("8c332a"))
	c.group(c.path([28, 27, 22, 19, 19, 7], 6.0), BONE)
	c.group(c.path([37, 27, 43, 19, 46, 7], 6.0), BONE)


func _icon_saddle_deinonychus() -> void:
	_saddle(Color("4f5d3a"))
	# A garra em foice da pata.
	c.part(c.pts([22, 24, 24, 13, 32, 6, 43, 7, 49, 16, 41, 13, 34, 15, 32, 25]), BONE)


func _icon_saddle_ankylosaurus() -> void:
	_saddle(Color("9a7228"))
	for x: float in [20.0, 32.0, 44.0]:
		c.part(c.oval(x, 22, 6, 7, 0), Color("6b3814"))
	c.dot(54, 14, 6.5, BONE)


func _icon_saddle_ankylosaurus_2() -> void:
	_icon_saddle_ankylosaurus()
	_studs()


func _icon_saddle_ankylosaurus_3() -> void:
	_icon_saddle_ankylosaurus()
	_plates()


# --- Oficina de carpinteiro ---

func _icon_kit_carpenter_bench() -> void:
	c.part(c.seg(12, 36, 12, 58, 7.0), BARK)
	c.part(c.seg(52, 36, 52, 58, 7.0), BARK)
	c.part(c.pts([10, 45, 54, 45, 54, 51, 10, 51]), WOOD)
	c.part(c.pts([4, 26, 60, 26, 60, 38, 4, 38]), WOOD_LIGHT)
	# Serrote em pé, encostado no tampo.
	c.part(c.pts([14, 9, 46, 17, 45, 25, 15, 22]), IRON.lightened(0.2))
	c.line([17, 23, 21, 20, 25, 24, 29, 21, 33, 25, 37, 22, 41, 25], 1.4, BARK)
	c.part(c.pts([44, 12, 57, 14, 56, 26, 45, 25]), WOOD)
	c.dot(51, 19, 2.6, BARK)


func _icon_tanned_hide() -> void:
	var color := Color("7a4220")
	c.part(c.pts([8, 20, 50, 12, 58, 40, 16, 52]), color)
	c.part(c.oval(13, 36, 8, 17, -12), color.lightened(0.18))
	c.flat(c.oval(13, 36, 3, 8, -12), color.darkened(0.3))
	c.line([24, 23, 48, 19], 1.6, color.lightened(0.35))
	c.line([29, 46, 53, 39], 1.6, color.lightened(0.35))
	c.line([36, 15, 44, 46], 3.4, BONE)


func _icon_axe_hardened() -> void:
	var flint := Color("4a5058")
	_handle()
	c.part(c.pts([28, 17, 37, 6, 47, 5, 51, 17, 61, 23, 58, 35, 47, 42, 43, 29, 36, 24]), flint)
	c.line([58, 25, 56, 34, 48, 39], 2.2, Color("c9d4dc"))
	c.line([33, 14, 46, 29], 3.0, BONE)
	c.line([38, 11, 50, 25], 3.0, BONE)


func _icon_pickaxe_hardened() -> void:
	_pick_head(Color("5f7f9e"), Color("c4dcee"))
	c.line([32, 17, 46, 31], 4.0, BONE)
	c.line([39, 12, 52, 26], 4.0, BONE)


## A sela de couro: a mesma da espécie, com tachas de couro claro na manta.
func _studs() -> void:
	for x: float in [13.0, 22.0, 42.0, 51.0]:
		c.dot(x, 46, 2.8, Color("e8c060"))


func _icon_saddle_triceratops_2() -> void:
	_icon_saddle_triceratops()
	_studs()


func _icon_saddle_stegosaurus_2() -> void:
	_icon_saddle_stegosaurus()
	_studs()


func _icon_saddle_parasaurolophus_2() -> void:
	_icon_saddle_parasaurolophus()
	_studs()


func _icon_saddle_deinonychus_2() -> void:
	_icon_saddle_deinonychus()
	_studs()


func _icon_saddle_carnotaurus_2() -> void:
	_icon_saddle_carnotaurus()
	_studs()


# --- Peças da grade: mesma silhueta geral, material diferente ---
# Palha: feixes em pé, bordas desfiadas e cordas. Madeira: tábuas largas, frestas escuras e
# pregos. A 32 px a diferença está no contorno e na direção das linhas, não só na cor.

const BOARD := Color("a96f3d")
const BOARD_GAP := Color("3a2414")
const NAIL := Color("e6e2d8")


## Feixe em pé com as duas pontas desfiadas.
func _tuft(x: float, top: float, bottom: float, width: float, color: Color) -> void:
	var half := width / 2.0
	c.part(c.pts([
		x - half, top + 6, x - half * 0.6, top, x - half * 0.15, top + 5, x + half * 0.35, top - 2, x + half * 0.6, top + 5,
		x + half, top + 1, x + half, bottom - 5, x + half * 0.5, bottom + 1, x + half * 0.1, bottom - 5,
		x - half * 0.4, bottom, x - half * 0.65, bottom - 5, x - half, bottom - 1,
	]), color)
	c.line([x, top + 9, x - 0.5, bottom - 8], 1.6, STRAW_DARK)


func _floor(thatch: bool) -> void:
	var color := Color("edc55a") if thatch else BOARD
	c.part(c.pts([4, 32, 32, 46, 32, 56, 4, 42]), color.darkened(0.3))
	c.part(c.pts([60, 32, 32, 46, 32, 56, 60, 42]), color.darkened(0.42))
	if thatch:
		# Esteira trançada: quatro quadros com os talos cruzados, e talos soltos na beira.
		c.part(c.pts([4, 32, 32, 16, 60, 32, 32, 46]), color)
		c.part(c.pts([32, 16, 46, 24, 32, 31, 18, 24]), color.darkened(0.2))
		c.part(c.pts([32, 31, 46, 39, 32, 46, 18, 39]), color.darkened(0.2))
		for l: Array in [[13, 29, 23, 35], [18, 26, 28, 32], [42, 29, 52, 35], [37, 32, 47, 38]]:
			c.line(l, 1.8, STRAW_DARK)
		# Pontas desfiadas curtas na beira: serrilham o contorno sem parecer patas.
		for x: float in [6.0, 13.0, 20.0, 27.0]:
			for at: Vector2 in [Vector2(x, 42.0 + (x - 4.0) * 0.5 - 2.0), Vector2(64.0 - x, 42.0 + (x - 4.0) * 0.5 - 2.0)]:
				c.part(c.pts([at.x - 3, at.y - 1, at.x + 3, at.y + 1, at.x, at.y + 8]), color.darkened(0.12))
		for x: float in [11.0, 20.0, 44.0, 53.0]:
			var y := 32.0 - (28.0 - absf(x - 32.0)) * 0.57
			c.part(c.pts([x - 3, y + 2, x, y - 5, x + 3, y + 2]), color)
	else:
		for i in 4:
			var from := Vector2(4, 32).lerp(Vector2(32, 16), i / 4.0)
			var to := Vector2(4, 32).lerp(Vector2(32, 16), (i + 1) / 4.0)
			var across := Vector2(28, 14)
			c.part(c.pts([from.x, from.y, to.x, to.y, to.x + across.x, to.y + across.y, from.x + across.x, from.y + across.y]), BOARD.lightened(0.22 if i % 2 == 0 else 0.02))
		for i in range(1, 4):
			var from := Vector2(4, 32).lerp(Vector2(32, 16), i / 4.0)
			c.line([from.x, from.y, from.x + 28, from.y + 14], 2.4, BOARD_GAP)


func _wall_panel(thatch: bool) -> void:
	if thatch:
		for i in 5:
			_tuft(11.0 + i * 10.5, 7.0 + 2.0 * (i % 2), 60.0, 12.0, Color("edc55a").darkened(0.1 * (i % 2)))
		c.line([5, 23, 59, 23], 3.6, LEATHER)
		c.line([5, 45, 59, 45], 3.6, LEATHER)
	else:
		for i in 4:
			var y := 9.0 + i * 12.0
			c.part(c.pts([7, y, 57, y, 57, y + 11, 7, y + 11]), BOARD.lightened(0.2 if i % 2 == 0 else 0.02))
		for i in range(1, 4):
			c.line([8, 8.5 + i * 12, 56, 8.5 + i * 12], 2.6, BOARD_GAP)
		for x: float in [9.0, 55.0]:
			c.part(c.seg(x, 9, x, 57, 8.0), BARK)
			for y: float in [15.0, 27.0, 39.0, 51.0]:
				c.dot(x, y, 1.7, NAIL)


func _door(thatch: bool) -> void:
	_wall_panel(thatch)
	# Vão escuro em volta, para a porta se destacar da parede.
	c.part(c.pts([18, 60, 18, 23, 25, 17, 39, 17, 46, 23, 46, 60]), BOARD_GAP)
	if thatch:
		# Cortina de palha amarrada no alto, desfiada embaixo.
		for i in 3:
			_tuft(25.0 + i * 7.0, 23.0, 58.0, 8.0, STRAW.darkened(0.12 * (i % 2)))
		c.line([21, 31, 43, 31], 3.6, LEATHER)
	else:
		c.part(c.pts([23, 58, 23, 23, 41, 23, 41, 58]), BOARD.lightened(0.2))
		c.line([29, 25, 29, 56], 1.8, BOARD_GAP)
		c.line([35, 25, 35, 56], 1.8, BOARD_GAP)
		c.line([25, 31, 39, 31, 25, 50, 39, 50], 3.4, BARK)
		c.dot(37, 41, 2.8, Color("f2d06a"))


func _roof(thatch: bool) -> void:
	c.part(c.pts([15, 36, 49, 36, 49, 58, 15, 58]), Color("6a5240"))
	if thatch:
		# Cobertura fofa, de cume redondo e beiral desfiado.
		var color := Color("edc55a")
		c.part(c.pts([25, 9, 32, 5, 39, 9, 56, 30, 63, 46, 57, 42, 55, 51, 50, 42, 45, 46, 40, 36, 32, 27, 24, 36, 19, 46, 14, 42, 9, 51, 7, 42, 1, 46, 8, 30]), color)
		for l: Array in [[29, 11, 10, 37], [35, 11, 54, 37], [30, 18, 18, 36], [34, 18, 46, 36]]:
			c.line(l, 1.8, STRAW_DARK)
		c.line([22, 17, 42, 17], 3.6, LEATHER)
	else:
		# Duas águas de tábuas, com quinas retas e os degraus das fiadas.
		c.part(c.pts([32, 19, 52, 39, 12, 39]), BOARD.darkened(0.2))
		for i in 3:
			var near := i / 3.0
			var far := (i + 1) / 3.0
			for side: float in [-1.0, 1.0]:
				var a := Vector2(32, 5).lerp(Vector2(32 + 30 * side, 34), near)
				var b := Vector2(32, 5).lerp(Vector2(32 + 30 * side, 34), far)
				c.part(c.pts([a.x, a.y, b.x + 2 * side, b.y, b.x - 2 * side, b.y + 11, a.x, a.y + 12]), BOARD.lightened(0.2 if i % 2 == 0 else 0.0))
		for l: Array in [[22, 14, 24, 25], [12, 24, 15, 34], [42, 14, 40, 25], [52, 24, 49, 34]]:
			c.line(l, 2.6, BOARD_GAP)


func _icon_kit_thatch_floor() -> void:
	_floor(true)


func _icon_kit_thatch_wall() -> void:
	_wall_panel(true)


func _icon_kit_thatch_door() -> void:
	_door(true)


func _icon_kit_thatch_roof() -> void:
	_roof(true)


func _icon_kit_wood_floor() -> void:
	_floor(false)


func _icon_kit_wood_wall() -> void:
	_wall_panel(false)


func _icon_kit_wood_door() -> void:
	_door(false)


func _icon_kit_wood_roof() -> void:
	_roof(false)


func _icon_kit_wood_column() -> void:
	c.part(c.pts([24, 12, 40, 12, 40, 52, 24, 52]), WOOD_LIGHT)
	c.line([29, 16, 29, 48], 1.4, WOOD)
	c.line([35, 22, 35, 50], 1.4, WOOD)
	c.part(c.pts([16, 4, 48, 4, 48, 14, 16, 14]), WOOD)
	c.part(c.pts([16, 50, 48, 50, 48, 60, 16, 60]), WOOD)


func _icon_kit_wood_fence() -> void:
	for x in [10, 25, 40, 55]:
		c.part(c.pts([x - 5, 56, x - 5, 20, x, 11, x + 5, 20, x + 5, 56]), WOOD_LIGHT)
	c.part(c.seg(4, 29, 60, 29, 6.0), BARK)
	c.part(c.seg(4, 45, 60, 45, 6.0), BARK)


## Portão de duas folhas: o médio é baixo; o gigante ocupa o ícone todo e tem torres.
func _gate(top: float, left: float) -> void:
	var right := 64.0 - left
	c.part(c.pts([left, top + 6, 31, top, 31, 56, left, 56]), WOOD_LIGHT)
	c.part(c.pts([33, top, right, top + 6, right, 56, 33, 56]), WOOD_LIGHT.darkened(0.08))
	c.line([left + 3, 52, 28, top + 9], 3.4, BARK)
	c.line([right - 3, 52, 36, top + 9], 3.4, BARK)
	c.dot(28, (top + 56) / 2.0, 2.2, IRON)
	c.dot(36, (top + 56) / 2.0, 2.2, IRON)


func _icon_kit_wood_gate() -> void:
	_gate(24, 9)
	c.part(c.pts([3, 24, 11, 24, 11, 58, 3, 58]), BARK)
	c.part(c.pts([53, 24, 61, 24, 61, 58, 53, 58]), BARK)


func _icon_kit_wood_gate_giant() -> void:
	_gate(14, 11)
	c.part(c.pts([3, 8, 13, 8, 13, 60, 3, 60]), STONE)
	c.part(c.pts([51, 8, 61, 8, 61, 60, 51, 60]), STONE)
	c.part(c.seg(5, 9, 59, 9, 8.0), BARK)
	c.part(c.pts([28, 8, 26, 2, 32, 5, 38, 2, 36, 8]), BONE)


func _icon_kit_wood_stairs() -> void:
	c.part(c.pts([8, 56, 8, 45, 19, 45, 19, 34, 30, 34, 30, 23, 41, 23, 41, 12, 56, 12, 56, 56]), WOOD)
	for step: Array in [[8, 45, 19], [19, 34, 30], [30, 23, 41], [41, 12, 56]]:
		c.part(c.seg(step[0], step[1], step[2], step[1], 6.0), WOOD_LIGHT)


func _icon_kit_wood_stairs_wide() -> void:
	for i in 4:
		var y := 12 + i * 12
		var half := 14 + i * 5
		c.part(c.pts([32 - half, y, 32 + half, y, 32 + half, y + 6, 32 - half, y + 6]), WOOD_LIGHT)
		c.part(c.pts([32 - half, y + 6, 32 + half, y + 6, 32 + half, y + 12, 32 - half, y + 12]), BARK)


# --- Estações e móveis ---

func _icon_kit_campfire() -> void:
	c.part(c.pts([32, 4, 40, 17, 46, 14, 50, 30, 45, 45, 32, 50, 19, 45, 14, 31, 21, 19, 25, 26]), FLAME)
	c.part(c.pts([32, 22, 39, 34, 38, 44, 32, 47, 25, 43, 26, 33]), FLAME_CORE)
	_log(9, 46, 52, 57, 9)
	_log(55, 46, 12, 57, 9)


func _icon_kit_feeder() -> void:
	for blade: Array in [[20, 34, 12, 16], [27, 34, 26, 10], [34, 34, 36, 8], [41, 34, 46, 12], [46, 34, 55, 20]]:
		c.group(c.path(blade, 5.0), LEAF_LIGHT)
	c.part(c.pts([4, 30, 60, 30, 52, 49, 12, 49]), WOOD)
	c.part(c.seg(5, 30, 59, 30, 6.0), WOOD_LIGHT)
	c.part(c.seg(15, 46, 11, 58, 6.0), BARK)
	c.part(c.seg(49, 46, 53, 58, 6.0), BARK)


func _icon_ore() -> void:
	var rock := STONE.darkened(0.3)
	var metal := Color("b8765a")
	c.part(c.pts([8, 44, 14, 24, 30, 12, 46, 16, 58, 34, 52, 54, 28, 58, 12, 56]), rock)
	c.flat(c.pts([14, 26, 29, 15, 33, 30, 20, 37]), rock.lightened(0.2))
	for l: Array in [[18, 48, 30, 38, 36, 24], [34, 52, 44, 40, 52, 36]]:
		c.line(l, 4.0, metal)
	c.dot(42, 24, 3.6, metal.lightened(0.25))
	c.dot(24, 30, 2.4, metal)


func _icon_iron_ingot() -> void:
	var iron := IRON.lightened(0.18)
	c.part(c.pts([6, 40, 18, 26, 50, 26, 58, 40]), iron.lightened(0.18))
	c.part(c.pts([6, 40, 58, 40, 54, 52, 10, 52]), iron.darkened(0.18))
	c.line([20, 30, 44, 30], 2.0, iron.lightened(0.45))


func _icon_kit_stone_floor() -> void:
	c.part(c.pts([4, 32, 32, 46, 32, 56, 4, 42]), STONE.darkened(0.3))
	c.part(c.pts([60, 32, 32, 46, 32, 56, 60, 42]), STONE.darkened(0.42))
	c.part(c.pts([4, 32, 32, 16, 60, 32, 32, 46]), STONE.lightened(0.1))
	c.line([18, 25, 46, 39], 1.6, STONE.darkened(0.35))
	c.line([46, 25, 18, 39], 1.6, STONE.darkened(0.35))


func _icon_kit_stone_wall() -> void:
	c.part(c.pts([6, 8, 58, 8, 58, 58, 6, 58]), STONE.darkened(0.35))
	_stone_blocks(8, 10, 56, 56, 4)


func _icon_kit_stone_door() -> void:
	c.part(c.pts([8, 4, 56, 4, 56, 60, 8, 60]), STONE.darkened(0.35))
	_stone_blocks(11, 6, 53, 14, 1)
	c.part(c.pts([18, 16, 46, 16, 46, 60, 18, 60]), STONE.lightened(0.1))
	c.part(c.seg(19, 26, 45, 26, 5.0), BARK)
	c.part(c.seg(19, 48, 45, 48, 5.0), BARK)
	c.dot(40, 37, 2.4, IRON)


func _icon_kit_stone_roof() -> void:
	c.part(c.pts([4, 34, 32, 48, 32, 56, 4, 42]), STONE.darkened(0.3))
	c.part(c.pts([60, 34, 32, 48, 32, 56, 60, 42]), STONE.darkened(0.42))
	c.part(c.pts([4, 34, 32, 12, 60, 34, 32, 48]), STONE.darkened(0.05))
	c.line([14, 26, 43, 42], 1.6, STONE.darkened(0.4))
	c.line([23, 19, 52, 35], 1.6, STONE.darkened(0.4))


func _icon_kit_stone_column() -> void:
	_stone_blocks(24, 12, 40, 52, 4)
	c.part(c.pts([16, 4, 48, 4, 48, 14, 16, 14]), STONE.darkened(0.2))
	c.part(c.pts([16, 50, 48, 50, 48, 60, 16, 60]), STONE.darkened(0.2))


func _icon_kit_stone_fence() -> void:
	_stone_blocks(4, 30, 60, 56, 2)
	c.part(c.seg(4, 27, 60, 27, 6.0), STONE.lightened(0.15))


func _icon_kit_stone_gate() -> void:
	_stone_gate(24, 9)


func _icon_kit_stone_gate_giant() -> void:
	_stone_gate(12, 11)
	c.part(c.seg(5, 9, 59, 9, 8.0), STONE.darkened(0.25))


func _icon_kit_stone_stairs() -> void:
	c.part(c.pts([8, 56, 8, 45, 19, 45, 19, 34, 30, 34, 30, 23, 41, 23, 41, 12, 56, 12, 56, 56]), STONE.darkened(0.3))
	for step: Array in [[8, 45, 19], [19, 34, 30], [30, 23, 41], [41, 12, 56]]:
		c.part(c.seg(step[0], step[1], step[2], step[1], 6.0), STONE.lightened(0.1))


func _icon_kit_stone_stairs_wide() -> void:
	for i in 4:
		var y := 12 + i * 12
		var half := 14 + i * 5
		c.part(c.pts([32 - half, y, 32 + half, y, 32 + half, y + 6, 32 - half, y + 6]), STONE.lightened(0.1))
		c.part(c.pts([32 - half, y + 6, 32 + half, y + 6, 32 + half, y + 12, 32 - half, y + 12]), STONE.darkened(0.35))


## Fiadas de blocos desencontrados dentro do retângulo.
func _stone_blocks(left: float, top: float, right: float, bottom: float, rows: int) -> void:
	var height := (bottom - top) / rows
	for row in rows:
		var y := top + height * row
		var middle := left + (right - left) * (0.4 if row % 2 == 0 else 0.6)
		for span: Array in [[left, middle], [middle, right]]:
			c.part(c.pts([span[0], y, span[1], y, span[1], y + height, span[0], y + height]), STONE)


## Esteios e verga de pedra com duas folhas de laje presas por travas de madeira.
func _stone_gate(top: float, left: float) -> void:
	var right := 64.0 - left
	for x: Array in [[left, 31.0], [33.0, right]]:
		c.part(c.pts([x[0], top + 4, x[1], top + 4, x[1], 58, x[0], 58]), STONE.lightened(0.1))
		c.part(c.seg(x[0] + 2, top + 14, x[1] - 2, top + 14, 4.0), BARK)
		c.part(c.seg(x[0] + 2, 46, x[1] - 2, 46, 4.0), BARK)
	_stone_blocks(left - 7, top, left, 58, 4)
	_stone_blocks(right, top, right + 7, 58, 4)


func _icon_kit_forge() -> void:
	c.part(c.pts([38, 6, 48, 6, 48, 28, 38, 28]), STONE.darkened(0.45))
	c.part(c.pts([8, 56, 8, 34, 18, 22, 46, 22, 56, 34, 56, 56]), STONE)
	c.part(c.pts([20, 56, 20, 42, 26, 35, 38, 35, 44, 42, 44, 56]), SOIL.darkened(0.4))
	c.flat(c.pts([24, 55, 27, 45, 31, 50, 35, 41, 40, 55]), FLAME)
	c.dot(32, 52, 3.0, FLAME_CORE)


func _icon_kit_storage_chest() -> void:
	c.part(c.pts([8, 30, 56, 30, 56, 54, 8, 54]), WOOD)
	c.part(c.pts([8, 16, 14, 11, 50, 11, 56, 16, 56, 29, 8, 29]), BARK)
	c.part(c.pts([15, 11, 21, 11, 21, 54, 15, 54]), IRON)
	c.part(c.pts([43, 11, 49, 11, 49, 54, 43, 54]), IRON)
	c.part(c.pts([28, 25, 36, 25, 36, 36, 28, 36]), Color("d8a840"))


func _icon_kit_wardrobe() -> void:
	c.part(c.pts([14, 56, 19, 56, 19, 60, 14, 60]), BARK)
	c.part(c.pts([45, 56, 50, 56, 50, 60, 45, 60]), BARK)
	c.part(c.pts([12, 8, 52, 8, 52, 56, 12, 56]), WOOD)
	c.part(c.pts([9, 4, 55, 4, 55, 10, 9, 10]), BARK)
	c.part(c.pts([16, 14, 31, 14, 31, 52, 16, 52]), BARK.lightened(0.15))
	c.part(c.pts([33, 14, 48, 14, 48, 52, 33, 52]), BARK.lightened(0.15))
	c.line([28, 30, 28, 38], 3.0, Color("d8a840"))
	c.line([36, 30, 36, 38], 3.0, Color("d8a840"))


func _icon_kit_fridge() -> void:
	c.part(c.pts([12, 56, 18, 56, 18, 60, 12, 60]), IRON)
	c.part(c.pts([46, 56, 52, 56, 52, 60, 46, 60]), IRON)
	c.part(c.pts([10, 12, 54, 12, 54, 56, 10, 56]), BARK)
	c.part(c.pts([8, 6, 56, 6, 56, 13, 8, 13]), IRON)
	c.part(c.pts([15, 18, 41, 18, 41, 51, 15, 51]), IRON.lightened(0.2))
	c.part(c.pts([19, 22, 37, 22, 37, 47, 19, 47]), WATER.lightened(0.35))
	c.line([33, 30, 33, 40], 3.0, IRON.darkened(0.4))
	c.line([48, 16, 48, 52], 4.0, Color("c07038"))
	c.part(c.oval(48, 28, 6, 6), Color("d8a840"))
	c.dot(48, 28, 2.0, Color("6b4a1c"))


func _icon_kit_sawmill() -> void:
	var teeth := PackedVector2Array()
	for i in 24:
		var radius := 24.0 if i % 2 == 0 else 18.0
		teeth.append(Vector2(32, 27) + Vector2.from_angle(TAU * i / 24.0) * radius)
	c.part(teeth, IRON.lightened(0.15))
	c.part(c.oval(32, 27, 6, 6), BARK)
	_log(11, 49, 53, 49, 17)


func _icon_kit_henhouse() -> void:
	c.part(c.oval(32, 43, 29, 15), STRAW_DARK)
	c.part(c.oval(32, 38, 21, 7), SOIL)
	for at: Vector3 in [Vector3(22, 30, -15), Vector3(42, 30, 15), Vector3(32, 27, 0)]:
		c.part(c.oval(at.x, at.y, 8, 11, at.z), BONE)
	c.group(c.path([4, 39, 14, 49, 32, 52, 50, 49, 60, 39], 7.0), STRAW)
	for l: Array in [[9, 44, 20, 55], [24, 54, 36, 47], [40, 55, 52, 45], [16, 48, 30, 56]]:
		c.line(l, 1.8, STRAW_DARK)


func _icon_kit_cooking_pot() -> void:
	var pot := Color("4a4c52")
	c.group(c.path([12, 27, 14, 8, 32, 4, 50, 8, 52, 27], 3.4), IRON)
	c.part(c.pts([9, 27, 55, 27, 58, 40, 50, 53, 38, 57, 26, 57, 14, 53, 6, 40]), pot)
	c.part(c.oval(32, 27, 25, 7.5), pot.lightened(0.2))
	c.flat(c.oval(32, 27, 19, 4.6), Color("a85a22"))
	c.dot(25, 25, 3.2, Color("e8c060"))
	c.dot(38, 27, 2.6, LEAF_LIGHT)
	c.part(c.seg(16, 53, 12, 60, 5.0), pot)
	c.part(c.seg(48, 53, 52, 60, 5.0), pot)


func _icon_kit_pestle() -> void:
	c.part(c.seg(30, 34, 52, 8, 10.0), WOOD_LIGHT)
	c.part(c.pts([8, 30, 56, 30, 50, 47, 41, 52, 43, 59, 21, 59, 23, 52, 14, 47]), STONE)
	c.part(c.oval(32, 30, 24, 7), STONE.lightened(0.15))
	c.flat(c.oval(32, 30, 18, 4.4), STONE.darkened(0.4))
	c.part(c.seg(31, 31, 37, 24, 10.0), WOOD_LIGHT)


func _icon_kit_rustic_workbench() -> void:
	c.part(c.seg(14, 36, 11, 58, 7.0), BARK)
	c.part(c.seg(50, 36, 53, 58, 7.0), BARK)
	c.part(c.seg(13, 49, 51, 49, 4.0), BARK)
	c.part(c.pts([4, 28, 60, 28, 60, 39, 4, 39]), WOOD_LIGHT)
	c.part(c.seg(14, 26, 28, 9, 4.5), WOOD)
	c.part(c.pts([21, 6, 32, 7, 37, 17, 31, 19]), IRON)
	c.part(c.pts([38, 19, 56, 19, 56, 28, 38, 28]), STONE)


func _icon_kit_sleeping_bag() -> void:
	c.part(c.pts([8, 26, 44, 9, 57, 33, 21, 53]), Color("6e7f48"))
	c.part(c.pts([40, 11, 44, 9, 57, 33, 53, 35]), Color("a89464"))
	c.part(c.oval(47, 20, 7.5, 12, -27), CLOTH.lightened(0.15))
	c.line([18, 22, 31, 46], 3.4, LEATHER)
	c.line([29, 17, 42, 41], 3.4, LEATHER)
	c.part(c.oval(15, 40, 10, 14, -27), Color("8a9a5c"))
	c.line([15, 40, 18, 36, 14, 33, 9, 38, 13, 47, 20, 45], 1.6, Color("4d5a30"))


func _icon_kit_wood_bed() -> void:
	c.part(c.seg(8, 14, 8, 56, 8.0), BARK)
	c.part(c.seg(57, 32, 57, 56, 7.0), BARK)
	c.part(c.pts([8, 38, 58, 38, 58, 49, 8, 49]), WOOD)
	c.part(c.pts([11, 29, 56, 31, 57, 40, 11, 40]), CLOTH)
	c.part(c.oval(19, 28, 9, 6), BONE)
	c.part(c.pts([29, 29, 56, 31, 57, 42, 29, 42]), Color("a84a36"))


func _icon_kit_well() -> void:
	c.part(c.seg(14, 16, 14, 40, 5.0), WOOD)
	c.part(c.seg(50, 16, 50, 40, 5.0), WOOD)
	c.part(c.pts([32, 3, 58, 17, 54, 22, 10, 22, 6, 17]), STRAW)
	c.line([32, 20, 32, 30], 1.8, BONE)
	c.part(c.pts([26, 28, 38, 28, 36, 38, 28, 38]), WOOD_LIGHT)
	c.part(c.pts([9, 39, 55, 39, 53, 59, 11, 59]), STONE)
	for l: Array in [[10, 49, 54, 49], [24, 40, 24, 48], [42, 40, 42, 48], [33, 50, 33, 58]]:
		c.line(l, 1.4, STONE.darkened(0.45))
	c.part(c.oval(32, 39, 23, 5.5), STONE.lightened(0.14))
	c.flat(c.oval(32, 39, 17, 3.4), WATER)


func _icon_kit_garden_bed() -> void:
	c.part(c.pts([4, 40, 60, 40, 58, 56, 6, 56]), WOOD)
	c.line([8, 48, 56, 48], 1.6, BARK)
	c.part(c.pts([7, 40, 14, 33, 24, 37, 32, 33, 42, 37, 51, 33, 57, 40]), SOIL)
	for x in [16, 32, 48]:
		c.part(c.seg(x, 35, x, 24, 3.2), LEAF)
		_leaf(x, 26, 12, -148, LEAF_LIGHT)
		_leaf(x, 24, 12, -35, LEAF_LIGHT)


func _icon_kit_composter() -> void:
	c.part(c.pts([11, 24, 53, 24, 50, 58, 14, 58]), SOIL)
	for y in [27, 38, 49]:
		c.part(c.pts([10, y, 54, y, 54, y + 7, 10, y + 7]), WOOD)
	c.part(c.seg(11, 22, 14, 59, 5.0), BARK)
	c.part(c.seg(53, 22, 50, 59, 5.0), BARK)
	c.part(c.pts([13, 24, 20, 17, 30, 19, 38, 14, 51, 24]), SOIL.lightened(0.1))
	_leaf(22, 19, 16, -125, LEAF_LIGHT)
	_leaf(38, 17, 17, -45, LEAF)
	c.part(c.oval(31, 16, 6, 5), ORANGE)


# --- Ferro (mesa de ferreiro) ---

const IRON_BRIGHT := Color("b4c0cc")


func _icon_kit_smith_table() -> void:
	# Bigorna sobre um toco, com o martelo.
	c.part(c.pts([20, 42, 44, 42, 46, 60, 18, 60]), BARK)
	c.part(c.pts([4, 24, 18, 22, 54, 22, 54, 30, 42, 33, 40, 38, 46, 44, 18, 44, 24, 38, 22, 32, 12, 30]), IRON)
	c.line([20, 25, 50, 25], 2.0, IRON_BRIGHT)
	c.part(c.seg(30, 20, 50, 12, 4.0), WOOD)
	c.part(c.seg(45, 9, 54, 19, 9.0), IRON.darkened(0.2))


func _icon_axe_iron() -> void:
	_handle()
	c.part(c.pts([28, 17, 37, 6, 47, 5, 51, 17, 61, 23, 58, 35, 47, 42, 43, 29, 36, 24]), IRON_BRIGHT)
	c.line([58, 25, 56, 34, 48, 39], 2.4, Color("f0f5f8"))
	c.part(c.seg(36, 17, 46, 27, 5.0), IRON.darkened(0.3))


func _icon_pickaxe_iron() -> void:
	_pick_head(IRON_BRIGHT, Color("ffffff"))
	c.part(c.seg(37, 17, 47, 27, 8.0), IRON.darkened(0.3))


func _icon_arrow_iron() -> void:
	_arrow(IRON_BRIGHT, Color("3b5f86"), true)
	c.line([52, 11, 46, 17], 2.0, Color("f0f5f8"))


func _icon_chest_iron() -> void:
	c.part(c.pts([20, 8, 26, 8, 32, 14, 38, 8, 44, 8, 58, 18, 54, 30, 47, 28, 46, 56, 18, 56, 17, 28, 10, 30, 6, 18]), IRON_BRIGHT)
	c.line([32, 16, 32, 54], 2.0, IRON.darkened(0.3))
	c.line([19, 44, 45, 44], 4.0, LEATHER)
	for x: float in [22.0, 42.0]:
		c.dot(x, 22, 2.4, IRON.darkened(0.3))


func _icon_legs_iron() -> void:
	c.part(c.pts([15, 6, 49, 6, 53, 56, 39, 58, 32, 28, 25, 58, 11, 56]), IRON_BRIGHT)
	c.part(c.pts([15, 6, 49, 6, 50, 15, 14, 15]), LEATHER)
	c.part(c.oval(20, 37, 7, 6), IRON)
	c.part(c.oval(44, 37, 7, 6), IRON)


func _icon_boots_iron() -> void:
	for offset: Vector2 in [Vector2(18, -5), Vector2(0, 5)]:
		c.xf = Transform2D(0.0, offset)
		c.part(c.pts([10, 12, 26, 12, 27, 36, 39, 41, 41, 52, 9, 52]), IRON_BRIGHT)
		c.part(c.pts([8, 50, 42, 50, 40, 56, 10, 56]), BARK)
		c.part(c.pts([8, 9, 28, 9, 28, 18, 8, 18]), LEATHER)
		c.line([12, 30, 25, 30], 2.0, IRON.darkened(0.3))
		c.line([29, 43, 28, 51], 2.0, IRON.darkened(0.3))
	c.xf = Transform2D.IDENTITY


## A sela reforçada: a da espécie com placas de ferro na manta.
func _plates() -> void:
	for x: float in [13.0, 23.0, 41.0, 51.0]:
		c.part(c.oval(x, 45, 4.6, 4.6), IRON_BRIGHT)
		c.dot(x, 45, 1.4, IRON.darkened(0.4))


func _icon_saddle_triceratops_3() -> void:
	_icon_saddle_triceratops()
	_plates()


func _icon_saddle_stegosaurus_3() -> void:
	_icon_saddle_stegosaurus()
	_plates()


func _icon_saddle_parasaurolophus_3() -> void:
	_icon_saddle_parasaurolophus()
	_plates()


func _icon_saddle_deinonychus_3() -> void:
	_icon_saddle_deinonychus()
	_plates()


func _icon_saddle_carnotaurus_3() -> void:
	_icon_saddle_carnotaurus()
	_plates()


# --- Selas de carga: a da espécie com um fardo (um laço por nível) ---

func _cargo_pack(level: int) -> void:
	c.part(c.pts([36, 36, 60, 36, 61, 60, 35, 60]), STRAW_DARK)
	for i in level:
		c.line([36, 41 + i * 7, 60, 41 + i * 7], 2.5, LEATHER)


func _icon_saddle_cargo_triceratops() -> void:
	_icon_saddle_triceratops()
	_cargo_pack(1)


func _icon_saddle_cargo_triceratops_2() -> void:
	_icon_saddle_triceratops()
	_cargo_pack(2)


func _icon_saddle_cargo_triceratops_3() -> void:
	_icon_saddle_triceratops()
	_cargo_pack(3)


func _icon_saddle_cargo_stegosaurus() -> void:
	_icon_saddle_stegosaurus()
	_cargo_pack(1)


func _icon_saddle_cargo_stegosaurus_2() -> void:
	_icon_saddle_stegosaurus()
	_cargo_pack(2)


func _icon_saddle_cargo_stegosaurus_3() -> void:
	_icon_saddle_stegosaurus()
	_cargo_pack(3)


func _icon_saddle_cargo_ankylosaurus() -> void:
	_icon_saddle_ankylosaurus()
	_cargo_pack(1)


func _icon_saddle_cargo_ankylosaurus_2() -> void:
	_icon_saddle_ankylosaurus()
	_cargo_pack(2)


func _icon_saddle_cargo_ankylosaurus_3() -> void:
	_icon_saddle_ankylosaurus()
	_cargo_pack(3)


func _icon_saddle_cargo_parasaurolophus() -> void:
	_icon_saddle_parasaurolophus()
	_cargo_pack(1)


func _icon_saddle_cargo_parasaurolophus_2() -> void:
	_icon_saddle_parasaurolophus()
	_cargo_pack(2)


func _icon_saddle_cargo_parasaurolophus_3() -> void:
	_icon_saddle_parasaurolophus()
	_cargo_pack(3)


func _icon_saddle_cargo_carnotaurus() -> void:
	_icon_saddle_carnotaurus()
	_cargo_pack(1)


func _icon_saddle_cargo_carnotaurus_2() -> void:
	_icon_saddle_carnotaurus()
	_cargo_pack(2)


func _icon_saddle_cargo_carnotaurus_3() -> void:
	_icon_saddle_carnotaurus()
	_cargo_pack(3)


func _icon_saddle_cargo_deinonychus() -> void:
	_icon_saddle_deinonychus()
	_cargo_pack(1)


func _icon_saddle_cargo_deinonychus_2() -> void:
	_icon_saddle_deinonychus()
	_cargo_pack(2)


func _icon_saddle_cargo_deinonychus_3() -> void:
	_icon_saddle_deinonychus()
	_cargo_pack(3)
