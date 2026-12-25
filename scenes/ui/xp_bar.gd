class_name XpBar
extends Control
## Linha de experiência do bloco central: "NV. 12", "XP", uma barra fina e o percentual.
## Ligada ao PlayerProgress do jogador local; só mostra o que ele informa.

## Largura da linha e altura, na referência do HUD (a barra rápida tem 518).
const ROW_WIDTH: float = 518.0
const ROW_HEIGHT: float = 14.0
const LEVEL_WIDTH: float = 58.0
const XP_LABEL_WIDTH: float = 24.0
const PERCENT_WIDTH: float = 40.0

var _progress: PlayerProgress
var _bar: HudBar
var _level_label: Label
var _xp_label: Label
var _percent_label: Label
var _points_label: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(HudStyle.px(ROW_WIDTH), HudStyle.px(ROW_HEIGHT))
	size = custom_minimum_size
	_level_label = HudStyle.make_label(12)
	_level_label.size = Vector2(HudStyle.px(LEVEL_WIDTH), size.y)
	add_child(_level_label)
	_xp_label = HudStyle.make_label(11)
	_xp_label.text = tr("HUD_XP_LABEL")
	_xp_label.position = Vector2(HudStyle.px(LEVEL_WIDTH + 5.0), 0.0)
	_xp_label.size = Vector2(HudStyle.px(XP_LABEL_WIDTH), size.y)
	add_child(_xp_label)
	_bar = HudBar.new()
	var bar_left := HudStyle.px(LEVEL_WIDTH + XP_LABEL_WIDTH + 8.0)
	_bar.position = Vector2(bar_left, 0.0)
	_bar.size = Vector2(size.x - bar_left - HudStyle.px(PERCENT_WIDTH), size.y)
	add_child(_bar)
	_bar.setup("", HudStyle.XP_COLOR, false)
	_percent_label = HudStyle.make_label(10, HORIZONTAL_ALIGNMENT_RIGHT)
	_percent_label.position = Vector2(size.x - HudStyle.px(PERCENT_WIDTH) + 4.0, 0.0)
	_percent_label.size = Vector2(HudStyle.px(PERCENT_WIDTH) - 4.0, size.y)
	add_child(_percent_label)
	# Sinal discreto, depois da barra: só aparece com ponto para gastar.
	_points_label = HudStyle.make_label(11)
	_points_label.position = Vector2(size.x + HudStyle.px(6.0), 0.0)
	_points_label.size = Vector2(HudStyle.px(60.0), size.y)
	_points_label.add_theme_color_override("font_color", Color("f3d8a5"))
	_points_label.visible = false
	add_child(_points_label)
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
	if _bar == null or _progress == null:
		return
	var fraction := get_fraction(_progress)
	_bar.set_amount(fraction, 1.0)
	_level_label.text = tr("HUD_XP_LEVEL").format({"level": _progress.level})
	_percent_label.text = tr("HUD_XP_MAX") if _progress.is_max_level() else "%d%%" % floori(fraction * 100.0)
	_points_label.visible = _progress.free_points > 0
	_points_label.text = tr("HUD_FREE_POINTS").format({"n": _progress.free_points, "key": _get_bag_key()})


## O texto do aviso de pontos livres, ou "" se escondido.
func get_points_text() -> String:
	return _points_label.text if _points_label.visible else ""


static func _get_bag_key() -> String:
	for event in InputMap.action_get_events(&"toggle_inventory"):
		var key := event as InputEventKey
		if key != null:
			var code := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
			return OS.get_keycode_string(code)
	return "Tab"


func get_bar() -> HudBar:
	return _bar


func get_level_text() -> String:
	return _level_label.text


func get_percent_text() -> String:
	return _percent_label.text
