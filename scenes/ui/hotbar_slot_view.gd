class_name HotbarSlotView
extends PanelContainer
## Um quadrado da barra rápida no HUD: número, ícone e quantidade.
##
## Aceita um item arrastado da mochila (`item_dropped`) e esvazia com o clique direito
## (`clear_requested`). Só mostra; quem guarda os slots é o Hotbar.

signal item_dropped(index: int, item: ItemData)
signal clear_requested(index: int)

const SIZE: Vector2 = Vector2(52, 52)
const COLOR_NORMAL: Color = Color(0.07, 0.08, 0.09, 0.5)
const COLOR_BORDER: Color = Color(0.32, 0.3, 0.26, 0.9)
const COLOR_EQUIPPED_FILL: Color = Color(0.22, 0.18, 0.1, 0.75)
const COLOR_EQUIPPED_BORDER: Color = Color(0.95, 0.78, 0.35, 1.0)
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
var _is_equipped: bool = false
var _is_dimmed: bool = false


func _init() -> void:
	custom_minimum_size = SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	_normal_style = _make_style(COLOR_NORMAL, COLOR_BORDER, 2)
	_equipped_style = _make_style(COLOR_EQUIPPED_FILL, COLOR_EQUIPPED_BORDER, 3)
	_cursor_style = _make_style(COLOR_NORMAL, COLOR_CURSOR_BORDER, 2)
	add_theme_stylebox_override("panel", _normal_style)
	_icon = ItemIconView.new()
	_icon.custom_minimum_size = SIZE - Vector2(10, 10)
	_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(_icon)
	_number_label = _make_label(12, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP)
	_number_label.add_theme_color_override("font_color", Color(0.85, 0.85, 0.8))
	_amount_label = _make_label(13, HORIZONTAL_ALIGNMENT_RIGHT, VERTICAL_ALIGNMENT_BOTTOM)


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
	_is_dimmed = new_item != null and amount <= 0
	add_theme_stylebox_override("panel", _equipped_style if equipped else (_cursor_style if is_cursor else _normal_style))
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
	label.add_theme_constant_override("outline_size", 5)
	label.horizontal_alignment = horizontal
	label.vertical_alignment = vertical
	add_child(label)
	return label


func _make_style(fill: Color, border: Color, width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(4)
	return box
