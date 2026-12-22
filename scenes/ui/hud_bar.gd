class_name HudBar
extends Control
## Barra fina do HUD Couro: ícone à esquerda, trilho de 4 px e valor à direita.
##
## Só mostra o que recebe (`set_amount`); não conhece jogador nem dino.

const BAR_HEIGHT: float = 4.0
const ICON_SIZE: float = 15.0
## Espaço do ícone antes do trilho e do valor depois dele, na referência.
const ICON_SLOT: float = 21.0
const VALUE_SLOT: float = 36.0

var _fraction: float = 0.0
var _color: Color = HudStyle.NEUTRAL_COLOR
var _icon: TextureRect
var _value_label: Label
var _show_value: bool = true


## `icon_name` vazio: sem ícone (a barra começa na borda). `show_value` false: sem número.
func setup(icon_name: String, color: Color, show_value: bool = true) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_color = color
	_show_value = show_value
	if not icon_name.is_empty():
		_icon = HudStyle.make_icon(HudStyle.px(ICON_SIZE))
		_icon.texture = HudStyle.get_icon(icon_name)
		_icon.modulate = color
		add_child(_icon)
	if show_value:
		_value_label = HudStyle.make_label(12, HORIZONTAL_ALIGNMENT_RIGHT)
		add_child(_value_label)
	resized.connect(_layout)
	_layout()


## Valor e máximo do que a barra mostra. `text` vazio usa o valor arredondado.
func set_amount(value: float, maximum: float, text: String = "") -> void:
	_fraction = clampf(value / maximum, 0.0, 1.0) if maximum > 0.0 and is_finite(value) else 0.0
	if _value_label != null:
		_value_label.text = text if not text.is_empty() else str(roundi(value))
	queue_redraw()


func set_color(color: Color) -> void:
	_color = color
	if _icon != null:
		_icon.modulate = color
	queue_redraw()


func get_fraction() -> float:
	return _fraction


func get_color() -> Color:
	return _color


func get_value_text() -> String:
	return _value_label.text if _value_label != null else ""


func _track_rect() -> Rect2:
	var left := HudStyle.px(ICON_SLOT) if _icon != null else 0.0
	var right := HudStyle.px(VALUE_SLOT) if _show_value else 0.0
	var height := maxf(HudStyle.px(BAR_HEIGHT), 3.0)
	return Rect2(left, roundf((size.y - height) / 2.0), maxf(size.x - left - right, 0.0), height)


func _layout() -> void:
	if _icon != null:
		var icon_size := HudStyle.px(ICON_SIZE)
		_icon.position = Vector2(0.0, roundf((size.y - icon_size) / 2.0))
	if _value_label != null:
		_value_label.position = Vector2(size.x - HudStyle.px(VALUE_SLOT) + 2.0, 0.0)
		_value_label.size = Vector2(HudStyle.px(VALUE_SLOT) - 2.0, size.y)
	queue_redraw()


func _draw() -> void:
	var track := _track_rect()
	draw_rect(track, HudStyle.BAR_BACK_COLOR)
	if _fraction > 0.0:
		draw_rect(Rect2(track.position, Vector2(track.size.x * _fraction, track.size.y)), _color)
