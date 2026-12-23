class_name HotbarSlotView
extends PanelContainer
## Um quadrado da barra rápida no HUD: número, ícone e quantidade.
##
## Aceita um item arrastado da mochila (`item_dropped`) e esvazia com o clique direito
## (`clear_requested`). Só mostra; quem guarda os slots é o Hotbar.

signal item_dropped(index: int, item: ItemData)
signal clear_requested(index: int)

## Tamanho do espaço (54x51 na referência do HUD Couro).
static var SIZE: Vector2 = Vector2(HudStyle.px(54.0), HudStyle.px(51.0))
const COLOR_NORMAL: Color = HudStyle.SLOT_FILL
const COLOR_BORDER: Color = HudStyle.SLOT_BORDER
const COLOR_EQUIPPED_FILL: Color = Color("3a2e1fe6")
const COLOR_EQUIPPED_BORDER: Color = HudStyle.SELECT_COLOR
const COLOR_CURSOR_BORDER: Color = Color(0.9, 0.95, 1.0, 1.0)
## Transparência do slot cujo item acabou (apagado).
const DIM_ALPHA: float = 0.3

var index: int = 0
var item: ItemData

var _icon: ItemIconView
var _number_label: Label
var _amount_label: Label
var _normal_style: StyleBoxFlat
var _equipped_style: StyleBoxFlat
var _cursor_style: StyleBoxFlat
var _equipped_cursor_style: StyleBoxFlat
var _is_equipped: bool = false
var _is_dimmed: bool = false


func _init() -> void:
	custom_minimum_size = SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	_normal_style = _make_style(COLOR_NORMAL, COLOR_BORDER, 1)
	_equipped_style = _make_style(COLOR_EQUIPPED_FILL, COLOR_EQUIPPED_BORDER, 2)
	_cursor_style = _make_style(COLOR_NORMAL, COLOR_CURSOR_BORDER, 2)
	_equipped_cursor_style = _make_style(COLOR_EQUIPPED_FILL, COLOR_CURSOR_BORDER, 2)
	add_theme_stylebox_override("panel", _normal_style)
	_icon = ItemIconView.new()
	_icon.custom_minimum_size = SIZE - Vector2(8, 8)
	_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(_icon)
	_number_label = _make_label(HudStyle.font_size(11), HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP)
	_number_label.add_theme_color_override("font_color", HudStyle.TEXT_COLOR)
	_amount_label = _make_label(HudStyle.font_size(13), HORIZONTAL_ALIGNMENT_RIGHT, VERTICAL_ALIGNMENT_BOTTOM)


## Configura o slot de número `slot_index` (0 a 8; o número mostrado é +1).
func setup(slot_index: int) -> void:
	index = slot_index
	_number_label.text = str(slot_index + 1)


## Atualiza o que o slot mostra. `is_cursor` é o slot apontado pelo controle.
func show_state(new_item: ItemData, amount: int, equipped: bool, is_cursor: bool) -> void:
	item = new_item
	_icon.set_item(new_item)
	_amount_label.text = str(amount) if new_item != null and amount > 1 else ""
	_is_equipped = equipped
	queue_redraw()
	_is_dimmed = new_item != null and amount <= 0
	var style := _cursor_style if is_cursor else _normal_style
	if equipped:
		# O cursor precisa aparecer também sobre o item na mão (é onde o controle vai pôr).
		style = _equipped_cursor_style if is_cursor else _equipped_style
	add_theme_stylebox_override("panel", style)
	var alpha := DIM_ALPHA if _is_dimmed else 1.0
	_icon.modulate.a = alpha
	_amount_label.modulate.a = alpha
	tooltip_text = tr(new_item.name_key) if new_item else ""


func is_equipped_style() -> bool:
	return _is_equipped


## O item existe no slot mas o jogador não o tem mais (aparece apagado).
func is_dimmed() -> bool:
	return _is_dimmed


func get_amount_text() -> String:
	return _amount_label.text


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click and click.pressed and click.button_index == MOUSE_BUTTON_RIGHT:
		clear_requested.emit(index)
		accept_event()


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and (data as Dictionary).get("item") is ItemData


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	item_dropped.emit(index, (data as Dictionary)["item"])


func _make_label(font_size: int, horizontal: HorizontalAlignment, vertical: VerticalAlignment) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_constant_override("outline_size", 4)
	label.horizontal_alignment = horizontal
	label.vertical_alignment = vertical
	add_child(label)
	return label


func _make_style(fill: Color, border: Color, width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(int(HudStyle.px(6.0)))
	return box


## Setas do espaço escolhido, em cima e embaixo, como na referência.
func _draw() -> void:
	if not _is_equipped:
		return
	var arrow := HudStyle.px(7.0)
	var mid := size.x / 2.0
	draw_colored_polygon(PackedVector2Array([Vector2(mid - arrow, 0.0), Vector2(mid + arrow, 0.0), Vector2(mid, arrow)]), HudStyle.SELECT_COLOR)
	draw_colored_polygon(PackedVector2Array([Vector2(mid - arrow, size.y), Vector2(mid + arrow, size.y), Vector2(mid, size.y - arrow)]), HudStyle.SELECT_COLOR)
