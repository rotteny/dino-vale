class_name EquipSlotView
extends Button
## Um quadrado da faixa de equipamento: camisa, calça, botas, mão direita ou mão esquerda.
##
## Vazio, mostra um desenho cinza do que vai ali. Cheio, mostra o ícone da peça; escudo
## suspenso (arma de duas mãos na outra mão) aparece esmaecido. O clique pede para tirar
## o item (quem faz é o Equipment).

const SIZE: Vector2 = Vector2(64, 64)
const GHOST_COLOR: Color = Color(0.62, 0.64, 0.68, 0.32)
const SLOT_TITLE_KEYS: Dictionary[EquipmentRules.Slot, String] = {
	EquipmentRules.Slot.CHEST: "INV_SLOT_CHEST",
	EquipmentRules.Slot.LEGS: "INV_SLOT_LEGS",
	EquipmentRules.Slot.FEET: "INV_SLOT_FEET",
	EquipmentRules.Slot.RIGHT_HAND: "INV_SLOT_RIGHT",
	EquipmentRules.Slot.OFF_HAND: "INV_SLOT_LEFT",
}

var slot: EquipmentRules.Slot = EquipmentRules.Slot.CHEST
var item: ItemData
var is_suspended: bool = false

var _icon: ItemIconView


func _init() -> void:
	custom_minimum_size = SIZE
	theme_type_variation = &"SlotButton"
	focus_mode = Control.FOCUS_ALL
	_icon = ItemIconView.new()
	_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	add_child(_icon)


func setup(new_slot: EquipmentRules.Slot) -> void:
	slot = new_slot
	name = "Slot_" + EquipmentRules.SLOT_KEYS[new_slot]
	set_item(null, false)


## Põe o item no quadrado (null esvazia). `suspended` esmaece o escudo que não vale agora.
func set_item(new_item: ItemData, suspended: bool) -> void:
	item = new_item
	is_suspended = suspended and new_item != null
	_icon.set_item(new_item)
	_icon.modulate.a = 0.35 if is_suspended else 1.0
	var title := tr(SLOT_TITLE_KEYS[slot])
	tooltip_text = title if item == null else "%s: %s" % [title, tr(item.name_key)]
	queue_redraw()


func _draw() -> void:
	if item != null:
		return
	var box := SIZE
	var center := box / 2.0
	match slot:
		EquipmentRules.Slot.CHEST:
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(-9, -16), center + Vector2(9, -16), center + Vector2(20, -8),
				center + Vector2(14, 0), center + Vector2(10, -3), center + Vector2(10, 16),
				center + Vector2(-10, 16), center + Vector2(-10, -3), center + Vector2(-14, 0),
				center + Vector2(-20, -8),
			]), GHOST_COLOR)
		EquipmentRules.Slot.LEGS:
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(-13, -17), center + Vector2(13, -17), center + Vector2(15, 17),
				center + Vector2(3, 17), center + Vector2(0, -4), center + Vector2(-3, 17),
				center + Vector2(-15, 17),
			]), GHOST_COLOR)
		EquipmentRules.Slot.FEET:
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(-12, -14), center + Vector2(2, -14), center + Vector2(2, 2),
				center + Vector2(16, 8), center + Vector2(16, 15), center + Vector2(-12, 15),
			]), GHOST_COLOR)
		EquipmentRules.Slot.RIGHT_HAND, EquipmentRules.Slot.OFF_HAND:
			if slot == EquipmentRules.Slot.OFF_HAND:
				draw_circle(center, 15.0, GHOST_COLOR)
				draw_circle(center, 7.0, Color(0.1, 0.1, 0.12, 0.5))
			else:
				draw_line(center + Vector2(-13, 13), center + Vector2(10, -10), GHOST_COLOR, 6.0)
				draw_colored_polygon(PackedVector2Array([
					center + Vector2(2, -16), center + Vector2(16, -2), center + Vector2(10, 4), center + Vector2(-4, -10),
				]), GHOST_COLOR)
