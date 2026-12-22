class_name HudStyle
extends RefCounted
## Medidas, cores e ícones do HUD "Couro" (feito pelo autor para a referência de 1600x900).
##
## Todo o layout é escrito nas medidas da referência e passa por `px()`, que aplica `SCALE`
## (a janela já estica o resto: o projeto usa canvas_items, então 1280x720 e 1920x1080 ficam iguais).

## Fator da referência 1600x900 para o espaço virtual do jogo.
const SCALE: float = 0.76

const ICON_DIR: String = "res://assets/ui/hud/icons/"
const SHADE_CENTER: Texture2D = preload("res://assets/ui/hud/shade2.png")
const SHADE_CARD: Texture2D = preload("res://assets/ui/hud/shade.png")

const TEXT_COLOR: Color = Color("f2ebd9")
const LIFE_COLOR: Color = Color("db8b79")
const STAMINA_COLOR: Color = Color("9abca4")
const FOOD_COLOR: Color = Color("dec296")
const NEUTRAL_COLOR: Color = Color("c8b992")
const XP_COLOR: Color = Color("e6c06a")
const BAR_BACK_COLOR: Color = Color("ffffff42")
const SELECT_COLOR: Color = Color("f3d49b")
const GOOD_COLOR: Color = Color("d5e6d7")
const BAD_COLOR: Color = Color("ed9e87")
const WARN_COLOR: Color = Color("f0d060")
const DANGER_COLOR: Color = Color("e5503f")
const THIRST_COLOR: Color = Color("9cc4dc")
const CARD_ICON_COLOR: Color = Color("dfd1af")
## Couro dos espaços da barra rápida (fundo, borda e costura).
const SLOT_FILL: Color = Color("2a221bd9")
const SLOT_BORDER: Color = Color("6b5236")
const SLOT_STITCH: Color = Color("9c7a50")

static var _icons: Dictionary[String, Texture2D] = {}


## Medida da referência no espaço do jogo (arredondada, para as linhas não borrarem).
static func px(value: float) -> float:
	return roundf(value * SCALE)


static func font_size(value: int) -> int:
	return maxi(roundi(value * SCALE), 8)


## Ícone branco do HUD (`vida`, `stamina`, `fome`...). Devolve null se o nome não existe.
static func get_icon(icon_name: String) -> Texture2D:
	if not _icons.has(icon_name):
		var path := ICON_DIR + icon_name + ".png"
		_icons[icon_name] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _icons[icon_name]


## Rótulo pequeno, creme e com sombra, como no protótipo.
static func make_label(size_ref: int, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size(size_ref))
	label.add_theme_color_override("font_color", TEXT_COLOR)
	label.add_theme_color_override("font_shadow_color", Color.BLACK)
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	return label


## Ícone colorido por `modulate`, com mipmaps de filtro (a imagem é 96x96 e sai bem menor).
static func make_icon(size: float) -> TextureRect:
	var rect := TextureRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rect.custom_minimum_size = Vector2(size, size)
	rect.size = Vector2(size, size)
	return rect


## Cor de um valor que acaba (fome, sede): normal, amarelo abaixo de 25% e vermelho em 0.
static func need_color(normal: Color, fraction: float) -> Color:
	if fraction <= 0.0:
		return DANGER_COLOR
	return WARN_COLOR if fraction < 0.25 else normal


## Cor da carga do dino (CarryRules): amarela a partir de 80%, vermelha a partir de 100%.
static func carry_color(weight: float, capacity: float) -> Color:
	match CarryRules.band_for(weight, capacity):
		CarryRules.Band.OVERLOADED:
			return DANGER_COLOR
		CarryRules.Band.HEAVY:
			return WARN_COLOR
	return NEUTRAL_COLOR
