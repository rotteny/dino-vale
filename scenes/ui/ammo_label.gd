class_name AmmoLabel
extends Label
## Mostra, acima da barra rápida, a munição ativa do arco e quanto o jogador tem dela.
##
## Só aparece com o arco equipado. Sem nenhuma flecha, mostra o aviso "Sem flechas".
## Se a munição está na barra, a tecla dela vem discreta no fim ("[2]").

var _hotbar: Hotbar


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_theme_color_override("font_color", Color(1, 0.95, 0.7))
	add_theme_color_override("font_outline_color", Color.BLACK)
	add_theme_constant_override("outline_size", 6)
	add_theme_font_size_override("font_size", 15)
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE)
	anchor_left = 0.0
	anchor_right = 1.0
	offset_left = 0.0
	offset_right = 0.0
	offset_top = -150.0
	offset_bottom = -126.0
	visible = false


func bind_hotbar(hotbar: Hotbar) -> void:
	_hotbar = hotbar
	hotbar.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	var bow := _hotbar.get_equipped_tool()
	visible = bow != null and bow.tool_kind == &"bow"
	if not visible:
		return
	var ammo := _hotbar.get_active_ammo()
	if ammo == null:
		text = tr("NOTICE_NO_ARROWS")
	else:
		text = tr("HUD_AMMO").format({"item": tr(ammo.name_key), "amount": _hotbar.inventory.get_amount(ammo)})
		var slot := _hotbar.find_slot_of(ammo)
		if slot >= 0:
			text += "  [%d]" % (slot + 1)
