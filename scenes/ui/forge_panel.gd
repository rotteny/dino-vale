class_name ForgePanel
extends PanelContainer
## Painel da forja: botões de modo, o que o jogador carrega, a entrada e a saída da máquina
## e a barra do lote. Os botões pedem ao host (Forge), que confere tudo; aqui só se mostra.
##
## Abre quando o jogador aperta E na forja (ela chama `open_for` pelo grupo).

## Aviso para o HUD mostrar (chave de texts.csv).
signal notice(text_key: String)

const ALL_AMOUNT: int = Forge.MAX_REQUEST_AMOUNT
## Material que o jogador pode pôr.
const PUT_KINDS: Array[String] = [Forge.KIND_ORE, Forge.KIND_COAL, Forge.KIND_WOOD]

var _player: Player
var _forge: Forge

@onready var _title_label: Label = %TitleLabel
@onready var _smelt_button: Button = %SmeltButton
@onready var _charcoal_button: Button = %CharcoalButton
@onready var _you_list: VBoxContainer = %YouList
@onready var _input_title: Label = %InputTitle
@onready var _input_list: VBoxContainer = %InputList
@onready var _output_title: Label = %OutputTitle
@onready var _output_list: VBoxContainer = %OutputList
@onready var _progress_bar: ProgressBar = %ProgressBar
@onready var _state_label: Label = %StateLabel
@onready var _notice_label: Label = %NoticeLabel


func _ready() -> void:
	add_to_group(Forge.PANEL_GROUP)
	_smelt_button.pressed.connect(_request_mode.bind(Forge.Mode.SMELT))
	_charcoal_button.pressed.connect(_request_mode.bind(Forge.Mode.CHARCOAL))
	hide()


func bind_player(player: Player) -> void:
	_player = player
	player.inventory.changed.connect(_refresh)


func get_forge() -> Forge:
	return _forge


func get_state_text() -> String:
	return _state_label.text


## Linhas de cada lista como "nome xN" (para os testes). `side`: "you", "input" ou "output".
func get_rows(side: String) -> PackedStringArray:
	var list := _you_list if side == "you" else (_input_list if side == "input" else _output_list)
	var rows: PackedStringArray = []
	for row: Node in list.get_children():
		if row is HBoxContainer:
			rows.append((row.get_child(0) as Label).text)
	return rows


func open_for(forge: Forge) -> void:
	if _player == null or forge == null or visible or _player.health.is_dead() or _player.is_ui_busy():
		return
	_forge = forge
	_notice_label.text = ""
	forge.changed.connect(_refresh)
	forge.notice.connect(_on_notice)
	show()
	_player.set_menu_open(true)
	_title_label.text = tr("FORGE_TITLE")
	_refresh()


func close() -> void:
	if _forge != null and is_instance_valid(_forge):
		_forge.changed.disconnect(_refresh)
		_forge.notice.disconnect(_on_notice)
	_forge = null
	if visible:
		hide()
		# Saiu da partida (o host fechou): o jogador já não está na árvore.
		if _player != null and _player.is_inside_tree():
			_player.set_menu_open(false)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("toggle_inventory") or event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


## Fecha se a forja sumiu ou o jogador morreu ou se afastou; anda a barra e o estado.
func _process(_delta: float) -> void:
	if not visible:
		return
	if _player == null or not _player.is_inside_tree() or _forge == null or not is_instance_valid(_forge) \
			or not _forge.is_inside_tree() or _forge.is_queued_for_deletion() \
			or _player.health.is_dead() or not _player.is_near(_forge):
		close()
		return
	_progress_bar.max_value = _forge.get_batch_seconds()
	_progress_bar.value = _forge.progress
	var missing := _forge.get_missing_item()
	if _forge.is_output_full():
		_state_label.text = tr("FORGE_FULL")
	elif missing != null:
		_state_label.text = tr("FORGE_NEEDS").format({"item": tr(missing.name_key)})
	else:
		_state_label.text = tr("FORGE_WORKING").format({"seconds": "%.0f" % ceilf(_forge.get_batch_seconds() - _forge.progress)})


func _on_notice(text_key: String) -> void:
	_notice_label.text = tr(text_key)
	notice.emit(text_key)


func _refresh() -> void:
	if _forge == null or not visible:
		return
	var smelting := _forge.mode == Forge.Mode.SMELT
	_smelt_button.set_pressed_no_signal(smelting)
	_charcoal_button.set_pressed_no_signal(not smelting)
	var inputs: Array[String] = []
	inputs.assign([Forge.KIND_ORE, Forge.KIND_COAL] if smelting else [Forge.KIND_WOOD])
	var output := Forge.KIND_INGOTS if smelting else Forge.KIND_COAL
	var parts: PackedStringArray = []
	for kind in inputs:
		parts.append("%s %d/%d" % [tr(_forge.get_item(kind).name_key), _forge.get_amount(kind), _forge.get_capacity(kind)])
	_input_title.text = tr("FORGE_INPUT_TITLE").format({"list": ", ".join(parts)})
	_output_title.text = tr("FORGE_OUTPUT_TITLE").format({
		"item": tr(_forge.get_item(output).name_key), "current": _forge.get_amount(output), "max": _forge.get_capacity(output),
	})
	_clear(_you_list)
	for kind in PUT_KINDS:
		_add_row(_you_list, kind, _player.inventory.get_amount(_forge.get_item(kind)), true)
	# Tudo o que está guardado fica à mão, mesmo o que o modo atual não usa.
	_clear(_input_list)
	_clear(_output_list)
	for kind: String in [Forge.KIND_ORE, Forge.KIND_COAL, Forge.KIND_WOOD, Forge.KIND_INGOTS]:
		var is_output := kind == output or kind == Forge.KIND_INGOTS
		_add_row(_output_list if is_output else _input_list, kind, _forge.get_amount(kind), false)
	for list: VBoxContainer in [_you_list, _input_list, _output_list]:
		if list.get_child_count() == 0:
			var empty := Label.new()
			empty.text = tr("BAG_EMPTY")
			empty.add_theme_color_override("font_color", Color(0.6, 0.62, 0.65))
			list.add_child(empty)


func _clear(list: VBoxContainer) -> void:
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()


func _add_row(list: VBoxContainer, kind: String, amount: int, into_forge: bool) -> void:
	if amount <= 0:
		return
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = "%s x%d" % [tr(_forge.get_item(kind).name_key), amount]
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	row.add_child(_make_button(tr("BAG_PUT_ONE" if into_forge else "BAG_TAKE_ONE"), kind, 1, into_forge))
	row.add_child(_make_button(tr("BAG_PUT_ALL" if into_forge else "BAG_TAKE_ALL"), kind, ALL_AMOUNT, into_forge))
	list.add_child(row)


func _make_button(text: String, kind: String, amount: int, into_forge: bool) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(_request_move.bind(kind, amount, into_forge))
	return button


func _request_move(kind: String, amount: int, into_forge: bool) -> void:
	if _forge != null and is_instance_valid(_forge):
		_forge.request_move.rpc_id(1, kind, amount, into_forge)


func _request_mode(mode: Forge.Mode) -> void:
	if _forge != null and is_instance_valid(_forge):
		_forge.request_mode.rpc_id(1, mode)
		# O botão só muda quando o host confirmar.
		_refresh()
