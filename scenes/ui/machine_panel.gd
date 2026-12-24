class_name MachinePanel
extends ScreenPanel
## Tela das máquinas (fogueira, forja, serraria, composteira, galinheiro, panela e pilão): a
## mochila à esquerda; à direita a entrada, o que é próprio da máquina (barras, estado, modo) e a
## saída. Panela e pilão têm ainda a escolha da receita, embaixo do detalhe. Os pedidos vão ao host
## (Machine), que confere tudo; aqui só se mostra.
##
## Abre quando o jogador aperta E na máquina (ela chama `open_for` pelo grupo).

var _machine: Machine
var _bars: VBoxContainer
var _state_label: Label
var _modes: HBoxContainer
var _mode_buttons: Array[Button] = []
var _actions: HBoxContainer
var _take_all_button: Button
var _put_all_button: Button
var _recipe_grid: GridContainer
## Por receita: o botão de 1 lote e, no pilão, o de vários.
var _recipe_buttons: Dictionary[String, Button] = {}
var _many_buttons: Dictionary[String, Button] = {}


func _init() -> void:
	super()
	var extra := _view.get_extra()
	_modes = HBoxContainer.new()
	extra.add_child(_modes)
	for mode: Forge.Mode in [Forge.Mode.SMELT, Forge.Mode.CHARCOAL]:
		var button := _make_button(_modes, "FORGE_MODE_SMELT" if mode == Forge.Mode.SMELT else "FORGE_MODE_CHARCOAL")
		button.toggle_mode = true
		button.pressed.connect(_request_mode.bind(mode))
		_mode_buttons.append(button)
	_bars = VBoxContainer.new()
	_bars.add_theme_constant_override("separation", 2)
	extra.add_child(_bars)
	_state_label = Label.new()
	_state_label.add_theme_font_size_override("font_size", 13)
	_state_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	extra.add_child(_state_label)
	_actions = HBoxContainer.new()
	_rows.add_child(_actions)
	_rows.move_child(_actions, _notice_label.get_index())
	_take_all_button = _make_button(_actions, "BTN_TAKE_ALL")
	_take_all_button.pressed.connect(_request_all.bind(false))
	_put_all_button = _make_button(_actions, "BTN_PUT_ALL_MACHINE")
	_put_all_button.pressed.connect(_request_all.bind(true))
	_recipe_grid = GridContainer.new()
	_recipe_grid.columns = 2
	_recipe_grid.add_theme_constant_override("h_separation", 14)
	_rows.add_child(_recipe_grid)
	_rows.move_child(_recipe_grid, _notice_label.get_index())


func _ready() -> void:
	add_to_group(Machine.PANEL_GROUP)


func get_machine() -> Machine:
	return _machine


func get_state_text() -> String:
	return _state_label.text


func get_take_all_button() -> Button:
	return _take_all_button


func get_put_all_button() -> Button:
	return _put_all_button


func get_mode_button(mode: Forge.Mode) -> Button:
	return _mode_buttons[mode]


## O botão de fazer a receita (`many`: o de vários lotes do pilão), ou null.
func get_recipe_button(key: String, many: bool = false) -> Button:
	return (_many_buttons if many else _recipe_buttons).get(key)


## Chamado pela máquina (grupo `machine_panels`) quando o jogador deste computador aperta E.
func open_for(machine: Machine) -> void:
	if machine == null or _player == null or visible:
		return
	if not _can_open():
		# O host já marcou este computador com a máquina aberta: desfaz.
		machine.request_close.rpc_id(1)
		return
	_machine = machine
	machine.changed.connect(_refresh)
	machine.notice.connect(_on_notice)
	var has_input := machine.has_input_grid()
	_view.set_input_visible(has_input)
	_view.set_target_rows(1, 1 if machine is Sawmill or machine is RecipeMachine else 2)
	_modes.visible = machine is Forge
	_put_all_button.visible = machine.has_put_all()
	_build_bars()
	_build_recipes()
	_show_screen(tr(machine.get_title_key()))


func _release_target() -> void:
	if _machine != null and is_instance_valid(_machine):
		_machine.changed.disconnect(_refresh)
		_machine.notice.disconnect(_on_notice)
		if _machine.is_inside_tree() and _player != null and _player.is_inside_tree():
			_machine.request_close.rpc_id(1)
	_machine = null


func _is_target_valid() -> bool:
	return _machine != null and is_instance_valid(_machine) and _machine.is_inside_tree() \
			and not _machine.is_queued_for_deletion() and _player.is_near(_machine)


func _refresh() -> void:
	if _machine == null or not is_instance_valid(_machine) or not visible:
		return
	_view.set_content(_bag_stacks(_machine.can_store), _machine.get_input_stacks(), _machine.get_input_title())
	_view.set_output(_machine.get_output_stacks(), _machine.get_output_title())


func _update_live() -> void:
	var bars := _machine.get_bars()
	for i in mini(bars.size(), _bars.get_child_count() / 2):
		var label := _bars.get_child(i * 2) as Label
		var bar := _bars.get_child(i * 2 + 1) as ProgressBar
		label.text = bars[i][0]
		label.visible = not label.text.is_empty()
		bar.max_value = bars[i][2]
		bar.value = bars[i][1]
	_state_label.text = _machine.get_state_text()
	_state_label.visible = not _state_label.text.is_empty()
	_take_all_button.disabled = _machine.get_output_stacks().is_empty()
	if _machine is Forge:
		var mode := (_machine as Forge).mode
		for i in _mode_buttons.size():
			_mode_buttons[i].set_pressed_no_signal(i == mode)
	_update_recipes()


func _on_move_requested(item: ItemData, amount: int, from_target: bool, _slot: int) -> void:
	if _machine != null and is_instance_valid(_machine):
		_machine.request_move.rpc_id(1, String(item.id), amount, not from_target)


func _on_output_move_requested(item: ItemData, amount: int) -> void:
	_on_move_requested(item, amount, true, -1)


func _request_all(into: bool) -> void:
	if _machine != null and is_instance_valid(_machine):
		_machine.request_all.rpc_id(1, into)


func _request_mode(mode: Forge.Mode) -> void:
	if _machine is Forge and is_instance_valid(_machine):
		(_machine as Forge).request_mode.rpc_id(1, mode)
		# O botão só muda quando o host confirmar.
		_update_live()


func _request_start(key: String, lots: int) -> void:
	if _machine is RecipeMachine and is_instance_valid(_machine):
		(_machine as RecipeMachine).request_start.rpc_id(1, key, lots)


func _build_bars() -> void:
	for child in _bars.get_children():
		_bars.remove_child(child)
		child.queue_free()
	for entry: Array in _machine.get_bars():
		var label := Label.new()
		label.add_theme_font_size_override("font_size", 13)
		_bars.add_child(label)
		var bar := ProgressBar.new()
		bar.custom_minimum_size.y = 9.0
		bar.show_percentage = false
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bars.add_child(bar)


func _build_recipes() -> void:
	for child in _recipe_grid.get_children():
		_recipe_grid.remove_child(child)
		child.queue_free()
	_recipe_buttons.clear()
	_many_buttons.clear()
	var station := _machine as RecipeMachine
	_recipe_grid.visible = station != null
	if station == null:
		return
	for recipe in station.get_recipes():
		var key := station.key_of(recipe)
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation", 0)
		_recipe_grid.add_child(cell)
		var line := HBoxContainer.new()
		cell.add_child(line)
		var button := _make_button(line, "")
		button.text = tr(recipe.result_item.name_key)
		if recipe.result_amount > 1:
			button.text += " x%d" % recipe.result_amount
		button.pressed.connect(_request_start.bind(key, 1))
		_recipe_buttons[key] = button
		if station.get_max_lots() > 1:
			var many := _make_button(line, "")
			many.pressed.connect(_request_start.bind(key, station.get_max_lots()))
			_many_buttons[key] = many
		var parts: PackedStringArray = []
		var cost := station.get_cost(recipe)
		for item: ItemData in cost:
			parts.append("%d %s" % [cost[item], tr(item.name_key)])
		if recipe.water_sips > 0:
			parts.append(tr("POT_WATER_SIPS").format({"count": recipe.water_sips}))
		var label := Label.new()
		label.text = ", ".join(parts)
		label.add_theme_font_size_override("font_size", 11)
		label.modulate.a = 0.75
		cell.add_child(label)


func _update_recipes() -> void:
	var station := _machine as RecipeMachine
	if station == null:
		return
	var idle := not station.is_busy() and not station.has_ready_batch()
	for recipe in station.get_recipes():
		var key := station.key_of(recipe)
		var lots := station.lots_for(recipe, _player) if idle else 0
		if _recipe_buttons.has(key):
			_recipe_buttons[key].disabled = lots < 1
		if _many_buttons.has(key):
			_many_buttons[key].disabled = lots < 2
			_many_buttons[key].text = "x%d" % maxi(lots, 1)


func _make_button(parent: Node, text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", 13)
	parent.add_child(button)
	return button
