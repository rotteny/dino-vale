class_name TransferView
extends VBoxContainer
## A troca de itens em dois lados: a grade do jogador à esquerda e a do alvo (dino, cocho,
## geladeira, baú) à direita, as duas iguais à da mochila (ItemGrid). Só mostra e pede: quem
## move é o host. O dono do painel entrega as pilhas (`set_content`) e escuta `move_requested`.
##
## Gestos (bloco 195): arrastar move a pilha toda; Shift+arrastar, a metade; Ctrl+arrastar ou
## botão direito abre a escolha da quantidade. Duplo clique ou Y do controle movem a pilha; X do
## controle move 1; os botões do detalhe fazem tudo isso com foco, para o teclado e o controle.

## Pedido de mover: `from_other` verdadeiro leva do alvo para o jogador.
signal move_requested(item: ItemData, amount: int, from_other: bool)

## Altura reservada ao detalhe, para a tela não pular ao escolher um item.
const DETAIL_HEIGHT: float = 128.0
const HEAVY_COLOR: Color = Color(1.0, 0.7, 0.3)
const STUCK_COLOR: Color = Color(1.0, 0.45, 0.4)

var _inventory: Inventory
var _you_grid: ItemGrid
var _other_grid: ItemGrid
var _you_column: VBoxContainer
var _other_column: VBoxContainer
var _other_title: Label
var _weight_label: Label
## O item escolhido, de que lado e em que slot (o baú repete o item em várias pilhas).
var _selected: ItemData
var _is_selected_other: bool = false
var _selected_index: int = -1
var _detail_icon: ItemIconView
var _detail_name: Label
var _detail_info: Label
var _detail_weight: Label
var _detail_effect: Label
var _buttons: HBoxContainer
var _one_button: Button
var _half_button: Button
var _all_button: Button
var _choose_button: Button
var _chooser: HBoxContainer
var _slider: HSlider
var _chosen_label: Label
var _confirm_button: Button
var _mouse_hint: Label
var _pad_hint: Label
## Já chegou algum botão de controle (vale como controle ligado).
var _pad_seen: bool = false


func _init() -> void:
	add_theme_constant_override("separation", 6)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 14)
	add_child(columns)
	_you_column = _make_column(columns)
	var you_title := _make_label(_you_column, 18)
	you_title.text = "BAG_YOU_TITLE"
	_you_grid = ItemGrid.new()
	_you_column.add_child(_you_grid)
	_weight_label = _make_label(_you_column, 12)
	columns.add_child(VSeparator.new())
	_other_column = _make_column(columns)
	_other_title = _make_label(_other_column, 18)
	_other_grid = ItemGrid.new()
	_other_column.add_child(_other_grid)
	_build_detail()
	_mouse_hint = _make_label(self, 12)
	_mouse_hint.text = "TRANSFER_HINT"
	_mouse_hint.modulate.a = 0.6
	_pad_hint = _make_label(self, 12)
	_pad_hint.text = "BAG_PAD_HINT"
	_pad_hint.modulate.a = 0.7
	_pad_hint.visible = false


func _ready() -> void:
	var group := ButtonGroup.new()
	for other: bool in [false, true]:
		var grid := get_grid(other)
		grid.setup(group, _can_drop.bind(grid), _on_drop)
		grid.slot_pressed.connect(_on_slot_pressed.bind(other))
		grid.slot_activated.connect(_on_slot_activated.bind(other))
		grid.slot_context.connect(_on_slot_context.bind(other))
	_update_detail()


## Metade de uma pilha, arredondada para cima (de 1 sai 1).
static func half_of(amount: int) -> int:
	return ceili(amount / 2.0)


## De onde vêm o peso do jogador e a idade da comida dele.
func bind_inventory(inventory: Inventory) -> void:
	_inventory = inventory


## Largura mínima de cada grade (a tela do dino divide o espaço com os atributos).
func set_column_width(width: float) -> void:
	_you_column.custom_minimum_size.x = width
	_other_column.custom_minimum_size.x = width


## As pilhas [item, quantidade] de cada lado. `other_slots`: lugares fixos do alvo (0 = sem limite).
func set_content(you: Array, other: Array, other_title: String, other_slots: int = 0) -> void:
	_other_title.text = other_title
	_you_grid.set_stacks(you)
	_other_grid.set_stacks(other, other_slots)
	_refresh_weight()
	_refresh_selection()


func clear_selection() -> void:
	_selected = null
	_selected_index = -1
	_chooser.visible = false
	_refresh_selection()


func get_grid(other_side: bool) -> ItemGrid:
	return _other_grid if other_side else _you_grid


func get_selected() -> ItemData:
	return _selected


func get_move_button(all: bool) -> Button:
	return _all_button if all else _one_button


func get_half_button() -> Button:
	return _half_button


func get_choose_button() -> Button:
	return _choose_button


func is_choosing() -> bool:
	return _chooser.visible


func get_slider() -> HSlider:
	return _slider


func get_confirm_button() -> Button:
	return _confirm_button


## Os textos do detalhe: nome, tipo e quantidade, peso e efeito (para os testes).
func get_detail_texts() -> Dictionary[String, String]:
	return {
		"name": _detail_name.text, "info": _detail_info.text,
		"weight": _detail_weight.text, "effect": _detail_effect.text,
	}


## Foco no primeiro item (do jogador; sem nada, o do alvo), para o teclado e o controle.
func focus_start() -> void:
	_pad_hint.visible = _pad_seen or not Input.get_connected_joypads().is_empty()
	for grid: ItemGrid in [_you_grid, _other_grid]:
		if grid.get_slots()[0].item != null:
			grid.get_slots()[0].grab_focus()
			return
	_you_grid.get_slots()[0].grab_focus()


## Teclas do painel aberto: X do controle num slot focado move 1 e o cancelar fecha a escolha de
## quantidade. Devolve true se consumiu o toque.
func handle_input(event: InputEvent) -> bool:
	if _chooser.visible and event.is_action_pressed(&"ui_cancel"):
		_close_chooser()
		return true
	if not event is InputEventJoypadButton or not event.is_pressed():
		return false
	_pad_seen = true
	_pad_hint.visible = true
	if not event.is_action_pressed(&"interact"):
		return false
	var slot := get_viewport().gui_get_focus_owner() as InventorySlot
	if slot == null:
		return false
	for other: bool in [false, true]:
		if get_grid(other).get_slots().has(slot):
			if slot.item != null:
				_request(slot.item, 1, other)
			return true
	return false


func _request(item: ItemData, amount: int, from_other: bool) -> void:
	if item != null and amount > 0:
		move_requested.emit(item, mini(amount, StorageBox.MAX_REQUEST_AMOUNT), from_other)


func _selected_amount() -> int:
	var slot := _find_selected_slot()
	return slot.amount if slot != null else 0


## O slot escolhido: o mesmo lugar, se ainda tem o item; senão o primeiro que o tiver.
func _find_selected_slot() -> InventorySlot:
	if _selected == null:
		return null
	var slots := get_grid(_is_selected_other).get_slots()
	if _selected_index >= 0 and _selected_index < slots.size() and slots[_selected_index].item == _selected:
		return slots[_selected_index]
	return get_grid(_is_selected_other).get_slot_for(_selected)


func _select(slot: InventorySlot, other: bool) -> void:
	_selected = slot.item
	_is_selected_other = other
	_selected_index = get_grid(other).get_slots().find(slot)
	_chooser.visible = false
	_refresh_selection()


func _on_slot_pressed(slot: InventorySlot, other: bool) -> void:
	_select(slot, other)


func _on_slot_activated(slot: InventorySlot, other: bool) -> void:
	_request(slot.item, slot.amount, other)


func _on_slot_context(slot: InventorySlot, other: bool) -> void:
	_select(slot, other)
	_open_chooser()


## Marca o slot escolhido e refaz o detalhe (o item pode ter acabado daquele lado).
func _refresh_selection() -> void:
	var slot := _find_selected_slot()
	if slot == null:
		_selected = null
		_chooser.visible = false
	for grid: ItemGrid in [_you_grid, _other_grid]:
		for other in grid.get_slots():
			other.set_pressed_no_signal(other == slot)
	var focused := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var had_button_focus := focused != null and (_buttons.is_ancestor_of(focused) or _chooser.is_ancestor_of(focused))
	_update_detail()
	# Os botões sumiram com o foco neles: o controle volta para a grade.
	if had_button_focus and _selected == null and is_visible_in_tree():
		focus_start()


func _update_detail() -> void:
	var amount := _selected_amount()
	_buttons.visible = _selected != null and not _chooser.visible
	_detail_icon.set_item(_selected)
	if _selected == null:
		_detail_name.text = tr("BAG_DETAIL_EMPTY")
		_detail_info.text = ""
		_detail_weight.text = ""
		_detail_effect.text = ""
		return
	_detail_name.text = tr(_selected.name_key)
	_detail_info.text = "%s · %s" % [
		tr(ItemText.KIND_KEYS[_selected.get_kind()]), tr("INV_DETAIL_AMOUNT").format({"amount": amount}),
	]
	_detail_weight.text = ItemText.weight_line(_selected, amount)
	_detail_effect.text = ItemText.describe(_selected, _inventory, null)
	# A idade só é conhecida do lado do jogador (o host não manda a do alvo).
	if not _is_selected_other and _selected.is_perishable() and _inventory != null:
		var old_amount := _inventory.get_old_amount(_selected)
		_detail_effect.text += "\n" + tr("INV_AGING").format({
			"fresh": amount - old_amount, "old": old_amount,
			"min": ceili(_selected.spoil_epoch_seconds / 60.0),
		})
	_one_button.text = tr("BAG_TAKE_ONE" if _is_selected_other else "BAG_PUT_ONE")
	_half_button.text = tr("BAG_TAKE_HALF" if _is_selected_other else "BAG_PUT_HALF")
	_all_button.text = tr("BAG_TAKE_ALL" if _is_selected_other else "BAG_PUT_ALL")
	_half_button.visible = amount > 1
	_choose_button.visible = amount > 1
	if _chooser.visible:
		_slider.max_value = amount
		_update_chosen()


## O peso do jogador, na cor da faixa (pesado aos 80%, parado aos 100%).
func _refresh_weight() -> void:
	if _inventory == null:
		return
	_weight_label.text = tr("INVENTORY_WEIGHT").format(
		{"current": "%.1f" % _inventory.get_weight(), "max": "%.0f" % _inventory.max_weight}
	)
	var band := _inventory.get_load_band()
	_weight_label.modulate = Color.WHITE
	if band != CarryRules.Band.NORMAL:
		_weight_label.modulate = HEAVY_COLOR if band == CarryRules.Band.HEAVY else STUCK_COLOR


func _open_chooser() -> void:
	var amount := _selected_amount()
	if amount <= 0:
		return
	_chooser.visible = true
	_slider.max_value = amount
	_slider.value = half_of(amount)
	_update_chosen()
	_buttons.visible = false
	_slider.grab_focus()


func _close_chooser() -> void:
	_chooser.visible = false
	_buttons.visible = _selected != null
	var slot := _find_selected_slot()
	if slot != null:
		slot.grab_focus()


func _update_chosen() -> void:
	_chosen_label.text = "%d/%d" % [int(_slider.value), int(_slider.max_value)]
	_confirm_button.text = tr("BAG_TAKE_N" if _is_selected_other else "BAG_PUT_N").format({"n": int(_slider.value)})


func _confirm_choice() -> void:
	var amount := int(_slider.value)
	var item := _selected
	_close_chooser()
	_request(item, amount, _is_selected_other)


func _move_selected(portion: StringName) -> void:
	var amount := _selected_amount()
	match portion:
		&"one":
			_request(_selected, mini(1, amount), _is_selected_other)
		&"half":
			_request(_selected, half_of(amount), _is_selected_other)
		&"all":
			_request(_selected, amount, _is_selected_other)


## Arrasto aceito só de um slot da outra grade.
func _can_drop(data: Variant, grid: ItemGrid) -> bool:
	if not data is Dictionary or not (data as Dictionary).get("source") is InventorySlot:
		return false
	var other := _you_grid if grid == _other_grid else _other_grid
	return other.get_slots().has((data as Dictionary)["source"])


## O modificador vale na hora de soltar.
func _on_drop(data: Variant) -> void:
	var source: InventorySlot = (data as Dictionary)["source"]
	if source.item == null:
		return
	var from_other := _other_grid.get_slots().has(source)
	if Input.is_key_pressed(KEY_CTRL) and source.amount > 1:
		_select(source, from_other)
		_open_chooser()
	elif Input.is_key_pressed(KEY_SHIFT):
		_request(source.item, half_of(source.amount), from_other)
	else:
		_request(source.item, source.amount, from_other)


## Detalhe do item (embaixo das grades).
func _build_detail() -> void:
	var box := HBoxContainer.new()
	box.custom_minimum_size.y = DETAIL_HEIGHT
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	_detail_icon = ItemIconView.new()
	_detail_icon.custom_minimum_size = InventorySlot.SLOT_SIZE
	_detail_icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	box.add_child(_detail_icon)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", 1)
	box.add_child(texts)
	_detail_name = _make_label(texts, 16)
	# Tipo, quantidade e peso dividem a linha: a altura fica para o efeito (e a idade da comida).
	var facts := HBoxContainer.new()
	facts.add_theme_constant_override("separation", 12)
	texts.add_child(facts)
	_detail_info = _make_label(facts, 12)
	_detail_weight = _make_label(facts, 12)
	_detail_effect = _make_label(texts, 12)
	_detail_effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_effect.max_lines_visible = 3
	_buttons = HBoxContainer.new()
	texts.add_child(_buttons)
	_one_button = _make_button(_buttons, _move_selected.bind(&"one"))
	_half_button = _make_button(_buttons, _move_selected.bind(&"half"))
	_all_button = _make_button(_buttons, _move_selected.bind(&"all"))
	_choose_button = _make_button(_buttons, _open_chooser)
	_choose_button.text = "BAG_CHOOSE"
	_chooser = HBoxContainer.new()
	_chooser.visible = false
	_chooser.add_theme_constant_override("separation", 8)
	texts.add_child(_chooser)
	_slider = HSlider.new()
	_slider.min_value = 1
	_slider.step = 1
	_slider.custom_minimum_size.x = 150.0
	_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_slider.value_changed.connect(func(_value: float) -> void: _update_chosen())
	_chooser.add_child(_slider)
	_chosen_label = _make_label(_chooser, 13)
	_confirm_button = _make_button(_chooser, _confirm_choice)
	var cancel := _make_button(_chooser, _close_chooser)
	cancel.text = "INV_MENU_CANCEL"


func _make_column(parent: Node) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 6)
	parent.add_child(column)
	return column


func _make_label(parent: Node, font_size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label


func _make_button(parent: Node, action: Callable) -> Button:
	var button := Button.new()
	button.add_theme_font_size_override("font_size", 13)
	button.pressed.connect(action)
	parent.add_child(button)
	return button
