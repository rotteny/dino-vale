extends RefCounted
## Tela de desenho dos ícones: formas preenchidas, sombreado em dois tons (luz de cima à
## esquerda) e contorno escuro. Desenha em 256×256 e reduz para 64×64 (suavização).
##
## As coordenadas são sempre em pixels do ícone final (0 a 64). `xf` move e escala o que vem depois.

## Lado do ícone final.
const SIZE: int = 64
## Superamostragem.
const SS: int = 4
const FULL: int = SIZE * SS
## Contorno externo (escuro, como o couro do HUD), em pixels da tela grande.
const OUTLINE_RADIUS: int = 8
const OUTLINE_COLOR: Color = Color("1c130c")
## Largura da borda interna de cada peça e deslocamento da sombra/luz, na tela grande.
const RIM: int = 3
const SHADE: int = 9

## Transformação aplicada aos pontos (para reaproveitar um desenho em tamanho menor).
var xf: Transform2D = Transform2D.IDENTITY

var _pixels := PackedByteArray()


func _init() -> void:
	_pixels.resize(FULL * FULL * 4)


# --- Formas (devolvem o polígono, para juntar várias numa peça só) ---

func oval(x: float, y: float, rx: float, ry: float, degrees: float = 0.0) -> PackedVector2Array:
	var points := PackedVector2Array()
	var turn := Transform2D(deg_to_rad(degrees), Vector2(x, y))
	for i in 40:
		var angle := TAU * i / 40.0
		points.append(turn * Vector2(cos(angle) * rx, sin(angle) * ry))
	return points


## Polígono a partir de [x0, y0, x1, y1, ...].
func pts(values: Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(0, values.size(), 2):
		points.append(Vector2(values[i], values[i + 1]))
	return points


## Traço grosso de pontas redondas.
func seg(x0: float, y0: float, x1: float, y1: float, width: float) -> PackedVector2Array:
	var a := Vector2(x0, y0)
	var b := Vector2(x1, y1)
	var points := PackedVector2Array()
	var base := (b - a).angle()
	for i in 9:
		points.append(b + Vector2.from_angle(base - PI / 2.0 + PI * i / 8.0) * width / 2.0)
	for i in 9:
		points.append(a + Vector2.from_angle(base + PI / 2.0 + PI * i / 8.0) * width / 2.0)
	return points


## Traços encadeados [x0, y0, x1, y1, ...] com a mesma largura.
func path(values: Array, width: float) -> Array[PackedVector2Array]:
	var list: Array[PackedVector2Array] = []
	for i in range(0, values.size() - 2, 2):
		list.append(seg(values[i], values[i + 1], values[i + 2], values[i + 3], width))
	return list


# --- Pintura ---

## Peça com volume: borda própria, luz em cima à esquerda e sombra embaixo à direita.
func part(polygon: PackedVector2Array, color: Color) -> void:
	_paint([polygon], color, true)


## Várias formas que viram uma peça só.
func group(polygons: Array[PackedVector2Array], color: Color) -> void:
	_paint(polygons, color, true)


## Detalhe chapado, sem borda nem sombra.
func flat(polygon: PackedVector2Array, color: Color) -> void:
	_paint([polygon], color, false)


## Risco fino de detalhe.
func line(values: Array, width: float, color: Color) -> void:
	_paint(path(values, width), color, false)


func dot(x: float, y: float, radius: float, color: Color) -> void:
	flat(oval(x, y, radius, radius), color)


## Contorna tudo o que foi desenhado e devolve o ícone em 64×64.
func finish() -> Image:
	_add_outline()
	var image := Image.create_from_data(FULL, FULL, false, Image.FORMAT_RGBA8, _pixels)
	image.shrink_x2()
	image.shrink_x2()
	return image


func _paint(polygons: Array[PackedVector2Array], color: Color, volume: bool) -> void:
	var mask := PackedByteArray()
	mask.resize(FULL * FULL)
	var area := Rect2i()
	for polygon in polygons:
		var big := PackedVector2Array()
		for point in polygon:
			big.append((xf * point) * SS)
		var filled := _fill(mask, big)
		area = filled if area.size == Vector2i.ZERO else area.merge(filled)
	var rim_color := color.darkened(0.58)
	var light := color.lightened(0.24)
	var dark := color.darkened(0.26)
	var diagonal := SHADE
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			if mask[y * FULL + x] == 0:
				continue
			var shade := color
			if volume:
				if not (_in(mask, x + RIM, y) and _in(mask, x - RIM, y) and _in(mask, x, y + RIM) and _in(mask, x, y - RIM)):
					shade = rim_color
				elif not _in(mask, x + diagonal, y + diagonal):
					shade = dark
				elif not _in(mask, x - diagonal, y - diagonal):
					shade = light
			_blend(y * FULL + x, shade)


func _in(mask: PackedByteArray, x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < FULL and y < FULL and mask[y * FULL + x] != 0


func _blend(index: int, color: Color) -> void:
	var at := index * 4
	var below := _pixels[at + 3] / 255.0
	var alpha := color.a + below * (1.0 - color.a)
	if alpha <= 0.0:
		return
	var keep := below * (1.0 - color.a)
	_pixels[at] = int((color.r * color.a * 255.0 + _pixels[at] * keep) / alpha)
	_pixels[at + 1] = int((color.g * color.a * 255.0 + _pixels[at + 1] * keep) / alpha)
	_pixels[at + 2] = int((color.b * color.a * 255.0 + _pixels[at + 2] * keep) / alpha)
	_pixels[at + 3] = int(alpha * 255.0)


## Preenche o polígono na máscara, linha a linha. Devolve a área tocada.
func _fill(mask: PackedByteArray, polygon: PackedVector2Array) -> Rect2i:
	var low := polygon[0]
	var high := polygon[0]
	for point in polygon:
		low = low.min(point)
		high = high.max(point)
	var from := Vector2i(low.floor()).clampi(0, FULL - 1)
	var to := Vector2i(high.ceil()).clampi(0, FULL - 1)
	for y in range(from.y, to.y + 1):
		var scan := y + 0.5
		var crossings := PackedFloat32Array()
		for i in polygon.size():
			var a := polygon[i]
			var b := polygon[(i + 1) % polygon.size()]
			if (a.y <= scan) != (b.y <= scan):
				crossings.append(a.x + (scan - a.y) / (b.y - a.y) * (b.x - a.x))
		crossings.sort()
		for i in range(0, crossings.size() - 1, 2):
			for x in range(maxi(ceili(crossings[i] - 0.5), 0), mini(floori(crossings[i + 1] - 0.5) + 1, FULL)):
				mask[y * FULL + x] = 1
	return Rect2i(from, to - from + Vector2i.ONE)


func _add_outline() -> void:
	var solid := PackedByteArray()
	solid.resize(FULL * FULL)
	for i in FULL * FULL:
		solid[i] = 1 if _pixels[i * 4 + 3] > 40 else 0
	var disk: Array[Vector2i] = []
	for dy in range(-OUTLINE_RADIUS, OUTLINE_RADIUS + 1):
		for dx in range(-OUTLINE_RADIUS, OUTLINE_RADIUS + 1):
			if dx * dx + dy * dy <= OUTLINE_RADIUS * OUTLINE_RADIUS:
				disk.append(Vector2i(dx, dy))
	var ring := PackedByteArray()
	ring.resize(FULL * FULL)
	for y in FULL:
		for x in FULL:
			if solid[y * FULL + x] == 0:
				continue
			if _in(solid, x + 1, y) and _in(solid, x - 1, y) and _in(solid, x, y + 1) and _in(solid, x, y - 1):
				continue
			for offset in disk:
				var px := x + offset.x
				var py := y + offset.y
				if px >= 0 and py >= 0 and px < FULL and py < FULL:
					ring[py * FULL + px] = 1
	for i in FULL * FULL:
		if ring[i] != 0 and solid[i] == 0:
			var at := i * 4
			_pixels[at] = OUTLINE_COLOR.r8
			_pixels[at + 1] = OUTLINE_COLOR.g8
			_pixels[at + 2] = OUTLINE_COLOR.b8
			_pixels[at + 3] = 255
