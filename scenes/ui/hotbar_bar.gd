class_name HotbarBar
extends HBoxContainer
## Barra rápida sempre visível embaixo da tela: 9 quadrados (HotbarSlotView).
##
## Só mostra o que o Hotbar do jogador informa. Soltar um item da mochila num
## quadrado pede para pôr o item ali; clique direito esvazia o quadrado.

## Pedidos do jogador à barra; quem os executa é o Hotbar (ligado no HUD).
signal assign_requested(index: int, item: ItemData)
signal clear_requested(index: int)

var _hotbar: Hotbar
var _views: Array[HotbarSlotView] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 4)
	for index in Hotbar.SLOT_COUNT:
		var view := HotbarSlotView.new()
		view.setup(index)
		view.item_dropped.connect(assign_requested.emit)
		view.clear_requested.connect(clear_requested.emit)
		add_child(view)
		_views.append(view)


func bind_hotbar(hotbar: Hotbar) -> void:
	_hotbar = hotbar
	hotbar.changed.connect(_refresh)
	hotbar.player.equipment.changed.connect(_refresh)
	_refresh()


func get_views() -> Array[HotbarSlotView]:
	return _views


func _refresh() -> void:
	if _hotbar == null:
		return
	# Com o arco na mão, a flecha ativa também fica destacada.
	var bow := _hotbar.get_equipped_tool()
	var active_ammo: ItemData = _hotbar.get_active_ammo() if bow != null and bow.tool_kind == &"bow" else null
	# O cursor do controle só aparece quando há um controle ligado.
	var show_cursor := not Input.get_connected_joypads().is_empty()
	for index in _views.size():
		var item := _hotbar.get_slot_item(index)
		var amount := _hotbar.inventory.get_amount(item) if item else 0
		var equipped := item != null and (item.id == _hotbar.equipped_id or item == active_ammo or _hotbar.player.equipment.is_equipped(item))
		_views[index].show_state(item, amount, equipped, show_cursor and index == _hotbar.selected_slot)
