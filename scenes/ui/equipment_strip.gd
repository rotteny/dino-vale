class_name EquipmentStrip
extends VBoxContainer
## Faixa de equipamento da mochila: camisa, calça, botas | mão direita, mão esquerda,
## com a proteção total embaixo. Só mostra o que o Equipment informa e avisa o clique
## (`slot_pressed`) para o painel pedir a retirada.

signal slot_pressed(slot: EquipmentRules.Slot)

const SEPARATION: int = 4

var _equipment: Equipment
var _views: Dictionary[EquipmentRules.Slot, EquipSlotView] = {}
var _total_label: Label


func _init() -> void:
	name = "EquipmentStrip"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 2)
	var title := Label.new()
	title.name = "Title"
	title.text = tr("INV_EQUIP_TITLE")
	title.add_theme_color_override("font_color", Color(0.6, 0.62, 0.65))
	add_child(title)
	var row := HBoxContainer.new()
	row.name = "Row"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", SEPARATION)
	add_child(row)
	for slot: EquipmentRules.Slot in [EquipmentRules.Slot.CHEST, EquipmentRules.Slot.LEGS, EquipmentRules.Slot.FEET]:
		row.add_child(_make_view(slot))
	row.add_child(VSeparator.new())
	for slot: EquipmentRules.Slot in [EquipmentRules.Slot.RIGHT_HAND, EquipmentRules.Slot.OFF_HAND]:
		row.add_child(_make_view(slot))
	_total_label = Label.new()
	_total_label.name = "Total"
	_total_label.add_theme_font_size_override("font_size", 14)
	_total_label.add_theme_color_override("font_color", Color(0.6, 0.78, 0.95))
	add_child(_total_label)


## Liga a faixa ao equipamento do jogador.
func bind_equipment(equipment: Equipment) -> void:
	_equipment = equipment
	if not equipment.changed.is_connected(refresh):
		equipment.changed.connect(refresh)
	refresh()


func get_view(slot: EquipmentRules.Slot) -> EquipSlotView:
	return _views[slot]


func get_total_text() -> String:
	return _total_label.text


## Redesenha os cinco quadrados e o total.
func refresh() -> void:
	if _equipment == null:
		return
	for slot: EquipmentRules.Slot in _views:
		var item := _equipment.get_in_slot(slot)
		var suspended := slot == EquipmentRules.Slot.OFF_HAND and _equipment.is_shield_suspended()
		_views[slot].set_item(item, suspended)
	var text := tr("INV_EQUIP_TOTAL").format({"percent": roundi(_equipment.get_armor_reduction() * 100.0)})
	var shield := _equipment.get_shield()
	if shield != null:
		text += "   " + tr("INV_EQUIP_SHIELD_TOTAL").format({"percent": roundi(shield.block_reduction * 100.0)})
	_total_label.text = text


func _make_view(slot: EquipmentRules.Slot) -> EquipSlotView:
	var view := EquipSlotView.new()
	view.setup(slot)
	view.pressed.connect(func() -> void: slot_pressed.emit(slot))
	_views[slot] = view
	return view
