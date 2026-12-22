class_name XpBar
extends Control
## Barra fina de experiência no pé da tela: quanto falta para o próximo nível, em %.
## Criada em código pelo HUD (sem cena própria) e ligada ao PlayerProgress do jogador local.

## Altura da barra, em pixels: fina, para não poluir a tela.
const BAR_HEIGHT: float = 4.0
## Tamanho do texto "Nv 3 · 42%" acima da barra.
const TEXT_SIZE: int = 11
const FILL_COLOR: Color = Color(0.95, 0.78, 0.3)
const BACK_COLOR: Color = Color(0, 0, 0, 0.45)

var _progress: PlayerProgress
var _bar: ProgressBar
var _label: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_set_anchors(self, 0.0, 1.0, 1.0, 1.0)
	offset_top = -BAR_HEIGHT - 16.0
	offset_bottom = 0.0
	offset_left = 0.0
	offset_right = 0.0
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_set_anchors(_bar, 0.0, 1.0, 1.0, 1.0)
	_bar.offset_left = 0.0
	_bar.offset_right = 0.0
	_bar.offset_bottom = 0.0
	_bar.offset_top = -BAR_HEIGHT
	_bar.add_theme_stylebox_override("background", _flat(BACK_COLOR))
	_bar.add_theme_stylebox_override("fill", _flat(FILL_COLOR))
	add_child(_bar)
	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override("font_size", TEXT_SIZE)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 3)
	_label.modulate.a = 0.8
	_set_anchors(_label, 1.0, 1.0, 1.0, 1.0)
	_label.offset_left = -120.0
	_label.offset_right = -8.0
	_label.offset_top = -BAR_HEIGHT - 16.0
	_label.offset_bottom = -BAR_HEIGHT - 1.0
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_label)
	refresh()


func bind_progress(progress: PlayerProgress) -> void:
	_progress = progress
	progress.changed.connect(refresh)
	refresh()


## Fração do nível atual já feita (0 a 1); no nível máximo, cheia.
static func get_fraction(progress: PlayerProgress) -> float:
	if progress == null:
		return 0.0
	if progress.is_max_level():
		return 1.0
	var needed := progress.get_xp_needed()
	return clampf(float(progress.xp) / float(needed), 0.0, 1.0) if needed > 0 else 0.0


func refresh() -> void:
	if _bar == null:
		return
	visible = _progress != null
	if _progress == null:
		return
	var fraction := get_fraction(_progress)
	_bar.value = fraction * 100.0
	var shown := tr("HUD_XP_MAX") if _progress.is_max_level() else "%d%%" % floori(fraction * 100.0)
	_label.text = tr("HUD_XP_BAR").format({"level": _progress.level, "percent": shown})


func _flat(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	return box


## Âncoras explícitas (o preset, chamado no _ready dentro de um CanvasLayer, deixava a
## largura zerada).
static func _set_anchors(control: Control, left: float, right: float, top: float, bottom: float) -> void:
	control.anchor_left = left
	control.anchor_right = right
	control.anchor_top = top
	control.anchor_bottom = bottom
