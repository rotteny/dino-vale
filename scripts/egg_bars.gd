class_name EggBars
extends RefCounted
## Desenho das barrinhas do ovo (bloco 191b): temperatura, choco e tempo até estragar.
## Só monta imagens por código, sem saber de nós: serve ao ovo no chão, à prévia de colocação
## e ao painel do inventário, e roda em headless.

## Escala fixa da barra de temperatura, igual para todas as espécies.
const HEAT_SCALE: float = 300.0
const WIDTH: int = 240
## Alturas em pixels: 2,5 mm cada, ou seja, 7 cm e 5 cm no mundo.
const HEAT_HEIGHT: int = 28
const FILL_HEIGHT: int = 20
const GAP: int = 4
const PIXEL_SIZE: float = 0.0025
## Onde a escala começa e acaba; dos lados ficam o floco e a chama.
const SCALE_LEFT: int = 26
const SCALE_WIDTH: int = WIDTH - SCALE_LEFT * 2
const RANGE_TICK_WIDTH: int = 4
const POINTER_WIDTH: int = 6

const BACK_COLOR := Color(0.08, 0.08, 0.08, 0.85)
const COLD_COLOR := Color(0.25, 0.45, 0.85)
const HOT_COLOR := Color(0.75, 0.25, 0.2)
const RANGE_COLOR := Color(0.3, 0.8, 0.35)
## Traço em cada ponta da faixa: ela não depende só de cor.
const TICK_COLOR := Color(0.05, 0.05, 0.05)
const POINTER_COLOR := Color.WHITE
const FLAKE_COLOR := Color(0.8, 0.92, 1.0)
const FLAME_COLOR := Color(1.0, 0.65, 0.15)
const HATCH_COLOR := Color(0.8, 0.72, 0.45)
const HATCH_GLOW_COLOR := Color(1.0, 0.95, 0.55)
const STORED_HATCH_COLOR := Color(0.6, 0.6, 0.6)
## Tempo até estragar: cinza (idade), laranja (integridade) e vermelho (não vai nascer).
const AGE_COLOR := Color(0.72, 0.72, 0.72)
const INTEGRITY_COLOR := Color(1.0, 0.55, 0.0)
const DOOMED_COLOR := Color(0.9, 0.1, 0.1)

const _FLAKE: Array[String] = [
	"....#....", ".#..#..#.", "..#.#.#..", "...###...", "#########",
	"...###...", "..#.#.#..", ".#..#..#.", "....#....",
]
const _FLAME: Array[String] = [
	"....#....", "...##....", "...###...", "..####.#.", ".#####.##",
	".##.#####", "###..####", ".##...##.", "..#####..",
]


static func spoil_color(is_doomed: bool, by_integrity: bool) -> Color:
	if is_doomed:
		return DOOMED_COLOR
	return INTEGRITY_COLOR if by_integrity else AGE_COLOR


## Coluna da escala onde fica este calor (fora da escala, encosta na ponta).
static func heat_x(heat: float) -> int:
	return SCALE_LEFT + roundi(clampf(heat / HEAT_SCALE, 0.0, 1.0) * (SCALE_WIDTH - 1))


## Azul antes da faixa, verde nela e vermelho depois. Sem calor (NAN), não há ponteiro.
static func temperature_bar(low: float, high: float, heat: float = NAN) -> Image:
	var image := _blank(HEAT_HEIGHT)
	var from := heat_x(low)
	var to := heat_x(high)
	var end := SCALE_LEFT + SCALE_WIDTH
	image.fill_rect(Rect2i(SCALE_LEFT, 6, from - SCALE_LEFT, HEAT_HEIGHT - 12), COLD_COLOR)
	image.fill_rect(Rect2i(from, 6, to - from + 1, HEAT_HEIGHT - 12), RANGE_COLOR)
	image.fill_rect(Rect2i(to + 1, 6, end - to - 1, HEAT_HEIGHT - 12), HOT_COLOR)
	for x: int in [from, to]:
		image.fill_rect(Rect2i(x - RANGE_TICK_WIDTH / 2, 3, RANGE_TICK_WIDTH, HEAT_HEIGHT - 6), TICK_COLOR)
	_draw_icon(image, _FLAKE, Vector2i(4, 5), FLAKE_COLOR)
	_draw_icon(image, _FLAME, Vector2i(WIDTH - 22, 5), FLAME_COLOR)
	if is_finite(heat):
		var x := heat_x(heat) - POINTER_WIDTH / 2
		image.fill_rect(Rect2i(x - 1, 0, POINTER_WIDTH + 2, HEAT_HEIGHT), TICK_COLOR)
		image.fill_rect(Rect2i(x, 1, POINTER_WIDTH, HEAT_HEIGHT - 2), POINTER_COLOR)
	return image


## Barra cheia da esquerda para a direita, de 0 a 1.
static func fill_bar(fraction: float, color: Color) -> Image:
	var image := _blank(FILL_HEIGHT)
	var width := roundi(clampf(fraction, 0.0, 1.0) * SCALE_WIDTH)
	image.fill_rect(Rect2i(SCALE_LEFT, 3, width, FILL_HEIGHT - 6), color)
	return image


## As três empilhadas, como ficam sobre o ovo.
static func stack(heat_image: Image, hatch_image: Image, spoil_image: Image) -> Image:
	var image := Image.create_empty(WIDTH, HEAT_HEIGHT + FILL_HEIGHT * 2 + GAP * 2, false, Image.FORMAT_RGBA8)
	var y := 0
	for part: Image in [heat_image, hatch_image, spoil_image]:
		image.blit_rect(part, Rect2i(Vector2i.ZERO, part.get_size()), Vector2i(0, y))
		y += part.get_height() + GAP
	return image


## "m:ss", arredondando para cima.
static func format_time(seconds: float) -> String:
	var whole := maxi(ceili(seconds), 0)
	return "%d:%02d" % [whole / 60, whole % 60]


## O Sprite3D que mostra as barrinhas no mundo, sempre virado para a câmera.
static func make_sprite() -> Sprite3D:
	var sprite := Sprite3D.new()
	sprite.name = "Bars"
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.no_depth_test = true
	sprite.pixel_size = PIXEL_SIZE
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.render_priority = 2
	return sprite


static func _blank(height: int) -> Image:
	var image := Image.create_empty(WIDTH, height, false, Image.FORMAT_RGBA8)
	image.fill(BACK_COLOR)
	return image


## Desenho de 9x9 em pontos de 2 pixels.
static func _draw_icon(image: Image, pattern: Array[String], at: Vector2i, color: Color) -> void:
	for row in pattern.size():
		for column in pattern[row].length():
			if pattern[row][column] == "#":
				image.fill_rect(Rect2i(at + Vector2i(column, row) * 2, Vector2i(2, 2)), color)
