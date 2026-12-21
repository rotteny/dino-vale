class_name InventorySlot
extends Button
## Um quadrado da grade do inventário: ícone e quantidade no canto inferior direito.
##
## Slot vazio continua visível (e focável). Clique seleciona; duplo clique (ou Y do controle) pede
## a ação principal do item (instalar, se for um kit); clique direito num kit pede o menu.
## Kit ganha um selo de martelo no canto superior esquerdo.

## Duplo clique num slot com item.
signal activated(item: ItemData)
## Clique direito num kit: onde abrir o menu (posição global do mouse).
signal context_requested(item: ItemData, at: Vector2)

const SLOT_SIZE: Vector2 = Vector2(64, 64)

## O que o slot guarda agora (null se vazio) e quantas unidades.
var item: ItemData
var amount: int = 0

var _icon: ItemIconView
var _amount_label: Label
var _badge: KitBadge


func _init() -> void:
	custom_minimum_size = SLOT_SIZE
	theme_type_variation = &"SlotButton"
	toggle_mode = true
	focus_mode = Control.FOCUS_ALL
	_icon = ItemIconView.new()
	_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	add_child(_icon)
	_amount_label = Label.new()
	_amount_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_amount_label.add_theme_font_size_override("font_size", 14)
	_amount_label.add_theme_constant_override("outline_size", 5)
	_amount_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
	_amount_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_amount_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	add_child(_amount_label)
	_badge = KitBadge.new()
	_badge.position = Vector2(3, 3)
	_badge.visible = false
	add_child(_badge)


## Põe um item no slot (null esvazia). A dica ao passar o mouse mostra o nome.
func set_content(new_item: ItemData, new_amount: int) -> void:
	item = new_item if new_amount > 0 else null
	amount = new_amount if item else 0
	_icon.set_item(item)
	_amount_label.text = str(amount) if item and amount > 1 else ""
	_badge.visible = item != null and item.is_kit()
	tooltip_text = tr(item.name_key) if item else ""


func get_icon_view() -> ItemIconView:
	return _icon


func _gui_input(event: InputEvent) -> void:
	if item == null:
		return
	var click := event as InputEventMouseButton
	if click and click.pressed and click.button_index == MOUSE_BUTTON_RIGHT and item.is_kit():
		context_requested.emit(item, get_global_mouse_position())
		accept_event()
	elif click and click.double_click and click.button_index == MOUSE_BUTTON_LEFT:
		activated.emit(item)
	var pad := event as InputEventJoypadButton
	# Y do controle no kit focado: instala (o X/A já são de interagir e confirmar).
	if pad and pad.pressed and pad.button_index == JOY_BUTTON_Y and item.is_kit():
		activated.emit(item)
		accept_event()


## O selo de construção está aparecendo?
func is_kit_badge_visible() -> bool:
	return _badge.visible


## O número escrito no canto do slot (vazio se for 1 unidade ou nenhuma).
func get_amount_text() -> String:
	return _amount_label.text
