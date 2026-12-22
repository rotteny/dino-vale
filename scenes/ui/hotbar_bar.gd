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
	add_theme_constant_override("separation", int(HudStyle.px(4.0)))
	for index in Hotbar.SLOT_COUNT:
		var view := HotbarSlotView.new()
		view.setup(index)
		view.item_dropped.connect(assign_requested.emit)
		view.clear_requested.connect(clear_requested.emit)
		add_child(view)
		_views.append(view)
	sort_children.connect(queue_redraw)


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


## Costura de couro entre os espaços, como na faixa da referência.
func _draw() -> void:
	for index in range(_views.size() - 1):
		var left := _views[index]
		var gap_left := left.position.x + left.size.x
		var gap := _views[index + 1].position.x - gap_left
		var mid_y := left.position.y + left.size.y / 2.0
		for offset: float in [-4.0, 0.0, 4.0]:
			draw_line(Vector2(gap_left - 1.0, mid_y + HudStyle.px(offset)), Vector2(gap_left + gap + 1.0, mid_y + HudStyle.px(offset)), HudStyle.SLOT_STITCH, 1.0)
