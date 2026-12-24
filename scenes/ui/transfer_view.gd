class_name TransferView
extends VBoxContainer
## A troca de itens em dois lados: a grade do jogador à esquerda e a do alvo (dino, cocho,
## geladeira, baú) à direita, as duas iguais à da mochila (ItemGrid). Só mostra e pede: quem
## move é o host. O dono do painel entrega as pilhas (`set_content`) e escuta `move_requested`.
## As máquinas usam ainda a grade de saída (`set_output`), que só devolve; as bancadas trocam o
## lado do alvo pela lista de receitas (`set_other_control`).
##
## Gestos (bloco 195): arrastar move a pilha toda; Shift+arrastar, a metade; Ctrl+arrastar ou
## botão direito abre a escolha da quantidade. Duplo clique ou Y do controle movem a pilha; X do
## controle move 1; os botões do detalhe fazem tudo isso com foco, para o teclado e o controle.

## Pedido de mover: `from_other` verdadeiro leva do alvo para o jogador; `slot` é o lugar de onde
## sai, no dono daquele lado.
signal move_requested(item: ItemData, amount: int, from_other: bool, slot: int)
## Pedido de arrastar uma pilha para outro lugar da mesma grade do alvo.
signal arrange_requested(from: int, to: int, amount: int)
## Pedido de tirar da grade de saída para o jogador.
signal output_move_requested(item: ItemData, amount: int)

## Pedido de organizar o lado do alvo (só nas caixas).
signal organize_other_requested(mode: ItemSort.Mode)

## As três grades.
enum Column { YOU, OTHER, OUTPUT }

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
## A saída das máquinas, embaixo da entrada.
var _output_box: VBoxContainer
var _output_title: Label
var _output_grid: ItemGrid
## O que a máquina mostra entre a entrada e a saída (barras, estado, botões).
var _extra: VBoxContainer
## Os itens se movem? (A bancada só mostra a mochila.)
var _is_movable: bool = true
## O alvo deixa arrumar as pilhas entre os lugares dele (as caixas de guardar).
var arrangeable: bool = false:
	set(value):
		arrangeable = value
		_other_bar.visible = value
var _you_bar: OrganizeBar
var _other_bar: OrganizeBar
## O alvo aceita uma unidade só (a semente do canteiro).
var _is_single_unit: bool = false
## O item escolhido, de que lado e em que slot (o baú repete o item em várias pilhas).
var _selected: ItemData
var _selected_side: Column = Column.YOU
var _selected_index: int = -1
var _detail_icon: ItemIconView
var _detail_name: Label
var _detail_info: Label
var _detail_weight: Label
var _detail_effect: Label
## Choco e tempo de cada ovo fértil (bloco 203); só do lado do jogador.
var _egg_info := EggItemInfo.new()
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
	var you_head := HBoxContainer.new()
	_you_column.add_child(you_head)
	var you_title := _make_label(you_head, 18)
	you_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_you_bar = OrganizeBar.new()
	_you_bar.organize_requested.connect(_organize_bag)
	you_head.add_child(_you_bar)
	you_title.text = "BAG_YOU_TITLE"
	_you_grid = ItemGrid.new()
	_you_column.add_child(_you_grid)
	_weight_label = _make_label(_you_column, 12)
	columns.add_child(VSeparator.new())
	_other_column = _make_column(columns)
	var other_head := HBoxContainer.new()
	_other_column.add_child(other_head)
	_other_title = _make_label(other_head, 18)
	_other_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_other_bar = OrganizeBar.new()
	_other_bar.visible = false
	_other_bar.organize_requested.connect(organize_other_requested.emit)
	other_head.add_child(_other_bar)
	_other_grid = ItemGrid.new()
	_other_column.add_child(_other_grid)
	_extra = VBoxContainer.new()
	_extra.add_theme_constant_override("separation", 3)
	_other_column.add_child(_extra)
	_output_box = VBoxContainer.new()
	_output_box.add_theme_constant_override("separation", 3)
	_output_box.visible = false
	_other_column.add_child(_output_box)
	_output_title = _make_label(_output_box, 15)
	_output_grid = ItemGrid.new()
	_output_box.add_child(_output_grid)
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
	for side: Column in [Column.YOU, Column.OTHER, Column.OUTPUT]:
		var grid := _grid_of(side)
		grid.setup(group, _can_drop.bind(grid), _on_drop)
		grid.slot_pressed.connect(_on_slot_pressed.bind(side))
		grid.slot_activated.connect(_on_slot_activated.bind(side))
		grid.slot_context.connect(_on_slot_context.bind(side))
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


## A grade de saída, com as suas pilhas.
func set_output(stacks: Array, title: String) -> void:
	_output_box.visible = true
	_output_title.text = title
	_output_grid.set_stacks(stacks)
	_refresh_selection()


## Mostra ou esconde a entrada (o galinheiro só devolve).
func set_input_visible(on: bool) -> void:
	_other_title.visible = on
	_other_grid.visible = on


## Esconde a saída (alvo sem ela).
func hide_output() -> void:
	_output_box.visible = false


## Linhas à vista nas grades do alvo.
func set_target_rows(input_rows: int, output_rows: int) -> void:
	_other_grid.set_visible_rows(input_rows)
	_output_grid.set_visible_rows(output_rows)


## Onde a máquina põe barras, estado e botões (entre a entrada e a saída).
func get_extra() -> VBoxContainer:
	return _extra


## Troca o lado do alvo por outra coisa (as receitas da bancada). Os itens deixam de se mover.
func set_other_control(control: Control) -> void:
	set_input_visible(false)
	hide_output()
	_is_movable = false
	_other_column.add_child(control)
	_mouse_hint.visible = false
	_update_detail()


## O alvo aceita uma unidade por vez: só o botão "Pôr 1".
func set_single_unit(on: bool) -> void:
	_is_single_unit = on
	_update_detail()


func get_output_grid() -> ItemGrid:
	return _output_grid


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


func get_organize_bar(other_side: bool) -> OrganizeBar:
	return _other_bar if other_side else _you_bar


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
	_pad_hint.visible = _is_movable and (_pad_seen or not Input.get_connected_joypads().is_empty())
	for grid: ItemGrid in [_you_grid, _other_grid, _output_grid]:
		if grid.is_visible_in_tree() and grid.get_slots()[0].item != null:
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
	_pad_hint.visible = _is_movable
	if not event.is_action_pressed(&"interact"):
		return false
	var slot := get_viewport().gui_get_focus_owner() as InventorySlot
	if slot == null:
		return false
	for side: Column in [Column.YOU, Column.OTHER, Column.OUTPUT]:
		if _grid_of(side).get_slots().has(slot):
			if slot.item != null:
				_request(slot.item, 1, side, slot.stack_index)
			return true
	return false


func _organize_bag(mode: ItemSort.Mode) -> void:
	if _inventory != null:
		_inventory.request_organize(mode)


func _grid_of(side: Column) -> ItemGrid:
	match side:
		Column.YOU:
			return _you_grid
		Column.OTHER:
			return _other_grid
	return _output_grid


func _side_of(slot: InventorySlot) -> Column:
	if _you_grid.get_slots().has(slot):
		return Column.YOU
	return Column.OTHER if _other_grid.get_slots().has(slot) else Column.OUTPUT


func _request(item: ItemData, amount: int, side: Column, slot: int = -1) -> void:
	if item == null or amount <= 0 or not _is_movable:
		return
	var count := mini(amount, StorageBox.MAX_REQUEST_AMOUNT)
	if side == Column.OUTPUT:
		output_move_requested.emit(item, count)
	else:
		move_requested.emit(item, 1 if _is_single_unit else count, side == Column.OTHER, slot)


func _selected_amount() -> int:
	var slot := _find_selected_slot()
	return slot.amount if slot != null else 0


## O slot escolhido: o mesmo lugar, se ainda tem o item; senão o primeiro que o tiver.
func _find_selected_slot() -> InventorySlot:
	if _selected == null:
		return null
	var grid := _grid_of(_selected_side)
	var slots := grid.get_slots()
	if _selected_index >= 0 and _selected_index < slots.size() and slots[_selected_index].item == _selected:
		return slots[_selected_index]
	return grid.get_slot_for(_selected)


func _select(slot: InventorySlot, side: Column) -> void:
	_selected = slot.item
	_selected_side = side
	_selected_index = _grid_of(side).get_slots().find(slot)
	_chooser.visible = false
	_refresh_selection()


func _on_slot_pressed(slot: InventorySlot, side: Column) -> void:
	_select(slot, side)


func _on_slot_activated(slot: InventorySlot, side: Column) -> void:
	_request(slot.item, slot.amount, side, slot.stack_index)


func _on_slot_context(slot: InventorySlot, side: Column) -> void:
	_select(slot, side)
	_open_chooser()


## Marca o slot escolhido e refaz o detalhe (o item pode ter acabado daquele lado).
func _refresh_selection() -> void:
	var slot := _find_selected_slot()
	if slot == null:
		_selected = null
		_chooser.visible = false
	for grid: ItemGrid in [_you_grid, _other_grid, _output_grid]:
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
	var from_target := _selected_side != Column.YOU
	_buttons.visible = _selected != null and not _chooser.visible and _is_movable
	_detail_icon.set_item(_selected)
	_egg_info.show_item(_selected if not from_target else null, _inventory if _selected != null else null)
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
	var slot := _find_selected_slot()
	if not from_target and _selected.is_perishable() and _inventory != null and slot != null:
		var left := float(_inventory.get_slot_stack(slot.stack_index).get("left", _selected.spoil_epoch_seconds))
		_detail_effect.text += "\n" + ItemText.spoil_line(_selected, left)
	_one_button.text = tr("BAG_TAKE_ONE" if from_target else "BAG_PUT_ONE")
	_half_button.text = tr("BAG_TAKE_HALF" if from_target else "BAG_PUT_HALF")
	_all_button.text = tr("BAG_TAKE_ALL" if from_target else "BAG_PUT_ALL")
	_half_button.visible = amount > 1 and not _is_single_unit
	_choose_button.visible = amount > 1 and not _is_single_unit
	_all_button.visible = not _is_single_unit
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
	if amount <= 0 or not _is_movable or _is_single_unit:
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
	_confirm_button.text = tr("BAG_TAKE_N" if _selected_side != Column.YOU else "BAG_PUT_N").format({"n": int(_slider.value)})


func _confirm_choice() -> void:
	var amount := int(_slider.value)
	var item := _selected
	var slot := _find_selected_slot()
	var index := slot.stack_index if slot != null else -1
	_close_chooser()
	_request(item, amount, _selected_side, index)


func _move_selected(portion: StringName) -> void:
	var amount := _selected_amount()
	var slot := _find_selected_slot()
	var index := slot.stack_index if slot != null else -1
	match portion:
		&"one":
			_request(_selected, mini(1, amount), _selected_side, index)
		&"half":
			_request(_selected, half_of(amount), _selected_side, index)
		&"all":
			_request(_selected, amount, _selected_side, index)


## Arrasto aceito de um slot do outro lado (da mochila para a entrada, da entrada ou da saída
## para a mochila; a saída não recebe) e, nas caixas, de um lugar para outro delas.
func _can_drop(data: Variant, grid: ItemGrid) -> bool:
	if not _is_movable or not data is Dictionary or not (data as Dictionary).get("source") is InventorySlot:
		return false
	var source: InventorySlot = (data as Dictionary)["source"]
	if grid == _you_grid:
		return _other_grid.get_slots().has(source) or _output_grid.get_slots().has(source)
	if grid == _other_grid and arrangeable and _other_grid.get_slots().has(source):
		return true
	return grid == _other_grid and _you_grid.get_slots().has(source)


## O modificador vale na hora de soltar. Dentro da caixa, Shift leva a metade e Ctrl 1 unidade.
func _on_drop(data: Variant, target: InventorySlot) -> void:
	var source: InventorySlot = (data as Dictionary)["source"]
	if source.item == null:
		return
	var side := _side_of(source)
	if side == Column.OTHER and _other_grid.get_slots().has(target):
		if target != source:
			var count := source.amount
			if Input.is_key_pressed(KEY_CTRL):
				count = 1
			elif Input.is_key_pressed(KEY_SHIFT):
				count = half_of(source.amount)
			arrange_requested.emit(source.stack_index, target.stack_index, count)
		return
	if Input.is_key_pressed(KEY_CTRL) and source.amount > 1 and not _is_single_unit:
		_select(source, side)
		_open_chooser()
	elif Input.is_key_pressed(KEY_SHIFT):
		_request(source.item, half_of(source.amount), side, source.stack_index)
	else:
		_request(source.item, source.amount, side, source.stack_index)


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
	_detail_effect.add_sibling(_egg_info)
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
