class_name InventorySlot
extends Button
## Um quadrado da grade do inventário: ícone, quantidade no canto inferior direito e o peso da
## pilha, pequeno, no inferior esquerdo. A dica mostra o nome, o peso de cada um e o total.
##
## Slot vazio continua visível (e focável). Clique seleciona; duplo clique (ou Y do controle) pede
## a ação principal do item (instalar, se for um kit); clique direito pede o menu do item.
## Kit ganha um selo de martelo no canto superior esquerdo; item na barra rápida mostra
## o número dela no canto superior direito, na plaquinha da barra. Dá para arrastar o item para a barra.

## Duplo clique num slot com item.
signal activated(item: ItemData)
## Clique direito num item: onde abrir o menu (posição global do mouse).
signal context_requested(item: ItemData, at: Vector2)

const SLOT_SIZE: Vector2 = Vector2(64, 64)

## O que o slot guarda agora (null se vazio) e quantas unidades.
var item: ItemData
var amount: int = 0
## O lugar que este quadrado mostra no dono das pilhas (-1: lista sem lugar).
var stack_index: int = -1
## Y do controle pede a ação principal de qualquer item (a carga do dino), não só de kit e roupa.
var always_activates: bool = false

var _icon: ItemIconView
var _amount_label: Label
var _badge: KitBadge
var _equip_badge: EquipBadge
var _hotbar_label: Label
var _weight_label: Label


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
	_weight_label = Label.new()
	_weight_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_weight_label.add_theme_font_size_override("font_size", 10)
	_weight_label.add_theme_color_override("font_color", Color(0.78, 0.8, 0.82))
	_weight_label.add_theme_constant_override("outline_size", 4)
	_weight_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
	_weight_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	add_child(_weight_label)
	_badge = KitBadge.new()
	_badge.position = Vector2(3, 3)
	_badge.visible = false
	add_child(_badge)
	_equip_badge = EquipBadge.new()
	_equip_badge.position = Vector2(3, 3)
	_equip_badge.visible = false
	add_child(_equip_badge)
	_hotbar_label = Label.new()
	_hotbar_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hotbar_label.add_theme_font_size_override("font_size", 10)
	HotbarSlotView.style_key_tag(_hotbar_label)
	# Preso ao canto pelos offsets: o tamanho fica o mínimo do texto, crescendo para a esquerda.
	_hotbar_label.anchor_left = 1.0
	_hotbar_label.anchor_right = 1.0
	_hotbar_label.offset_left = -3.0
	_hotbar_label.offset_right = -3.0
	_hotbar_label.offset_top = 3.0
	_hotbar_label.offset_bottom = 3.0
	_hotbar_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_hotbar_label.visible = false
	add_child(_hotbar_label)


## Põe um item no slot (null esvazia). A dica ao passar o mouse mostra o nome.
func set_content(new_item: ItemData, new_amount: int) -> void:
	item = new_item if new_amount > 0 else null
	amount = new_amount if item else 0
	_icon.set_item(item)
	_amount_label.text = str(amount) if item and amount > 1 else ""
	_badge.visible = item != null and item.is_kit()
	if item == null:
		_equip_badge.visible = false
	_weight_label.text = tr("SLOT_WEIGHT").format({"weight": ItemText.format_kg(item.weight * amount)}) if item else ""
	tooltip_text = "%s\n%s" % [tr(item.name_key), ItemText.weight_line(item, amount)] if item else ""


func get_icon_view() -> ItemIconView:
	return _icon


func _gui_input(event: InputEvent) -> void:
	if item == null:
		return
	var click := event as InputEventMouseButton
	if click and click.pressed and click.button_index == MOUSE_BUTTON_RIGHT:
		context_requested.emit(item, get_global_mouse_position())
		accept_event()
	elif click and click.double_click and click.button_index == MOUSE_BUTTON_LEFT:
		activated.emit(item)
	var pad := event as InputEventJoypadButton
	# Y do controle no kit focado: instala (o X/A já são de interagir e confirmar).
	if pad and pad.pressed and pad.button_index == JOY_BUTTON_Y and (always_activates or item.is_placeable() or item.is_equippable()):
		activated.emit(item)
		accept_event()


## Mostra no canto superior direito o número da barra rápida em que o item está (0 = nenhum).
func set_hotbar_number(number: int) -> void:
	_hotbar_label.visible = number > 0 and item != null
	_hotbar_label.text = str(number) if number > 0 else ""


## O número da barra rápida escrito no slot (vazio se não há).
func get_hotbar_text() -> String:
	return _hotbar_label.text if _hotbar_label.visible else ""


## Começar a arrastar o item (para soltar na barra rápida).
func _get_drag_data(_at_position: Vector2) -> Variant:
	if item == null:
		return null
	var preview := ItemIconView.new()
	preview.custom_minimum_size = Vector2(48, 48)
	preview.size = Vector2(48, 48)
	preview.set_item(item)
	var holder := Control.new()
	holder.add_child(preview)
	preview.position = -preview.size / 2.0
	set_drag_preview(holder)
	return {"item": item, "source": self}


## O selo de construção está aparecendo?
func is_kit_badge_visible() -> bool:
	return _badge.visible


## O número escrito no canto do slot (vazio se for 1 unidade ou nenhuma).
func get_amount_text() -> String:
	return _amount_label.text


## O peso da pilha escrito no canto do slot (vazio se o slot está vazio).
func get_weight_text() -> String:
	return _weight_label.text


## Mostra o selo "E" quando o item do slot está equipado.
func set_equipped(on: bool) -> void:
	_equip_badge.visible = on and item != null


func is_equipped_badge_visible() -> bool:
	return _equip_badge.visible
