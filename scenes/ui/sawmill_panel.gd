class_name SawmillPanel
extends PanelContainer
## Painel da serraria: à esquerda a madeira que o jogador carrega, à direita a entrada
## (madeira) e a saída (tábuas) da máquina, e a barra da tábua em andamento. Os botões
## pedem ao host (Sawmill), que confere tudo; aqui só se mostra o que ele replicou.
##
## Abre quando o jogador aperta E na serraria (ela chama `open_for` pelo grupo).

## Aviso para o HUD mostrar (chave de texts.csv).
signal notice(text_key: String)

## Quantas unidades o botão "tudo" pede, no máximo (o host limita de novo).
const ALL_AMOUNT: int = Sawmill.MAX_REQUEST_AMOUNT

var _player: Player
var _sawmill: Sawmill

@onready var _title_label: Label = %TitleLabel
@onready var _you_list: VBoxContainer = %YouList
@onready var _input_title: Label = %InputTitle
@onready var _input_list: VBoxContainer = %InputList
@onready var _output_title: Label = %OutputTitle
@onready var _output_list: VBoxContainer = %OutputList
@onready var _progress_bar: ProgressBar = %ProgressBar
@onready var _state_label: Label = %StateLabel
@onready var _notice_label: Label = %NoticeLabel


func _ready() -> void:
	add_to_group(Sawmill.PANEL_GROUP)
	hide()


## Liga o painel ao jogador local. Só quem controla um jogador usa.
func bind_player(player: Player) -> void:
	_player = player
	player.inventory.changed.connect(_refresh)


func get_sawmill() -> Sawmill:
	return _sawmill


func get_notice_text() -> String:
	return _notice_label.text


## Linhas de cada lista como "nome xN" (para os testes). `side`: "you", "input" ou "output".
func get_rows(side: String) -> PackedStringArray:
	var list := _you_list if side == "you" else (_input_list if side == "input" else _output_list)
	var rows: PackedStringArray = []
	for row: Node in list.get_children():
		if row is HBoxContainer:
			rows.append((row.get_child(0) as Label).text)
	return rows


func get_state_text() -> String:
	return _state_label.text


## Chamado pela serraria (grupo `sawmill_panels`) quando o jogador deste computador aperta E.
func open_for(sawmill: Sawmill) -> void:
	if _player == null or sawmill == null or visible or _player.health.is_dead() or _player.is_ui_busy():
		return
	_sawmill = sawmill
	_notice_label.text = ""
	sawmill.changed.connect(_refresh)
	sawmill.notice.connect(_on_notice)
	show()
	_player.set_menu_open(true)
	_title_label.text = tr("SAWMILL_TITLE")
	_refresh()


func close() -> void:
	if _sawmill != null and is_instance_valid(_sawmill):
		_sawmill.changed.disconnect(_refresh)
		_sawmill.notice.disconnect(_on_notice)
	_sawmill = null
	if visible:
		hide()
		# Saiu da partida (o host fechou): o jogador já não está na árvore.
		if _player != null and _player.is_inside_tree():
			_player.set_menu_open(false)


## Aberto, E, Tab e Esc fecham (antes do inventário e da pausa, que também ouvem estas teclas).
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("toggle_inventory") or event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


## Fecha se a serraria sumiu (o piso quebrou) ou o jogador morreu ou se afastou; e anda a barra.
func _process(_delta: float) -> void:
	if not visible:
		return
	if _player == null or not _player.is_inside_tree() or _sawmill == null or not is_instance_valid(_sawmill) \
			or not _sawmill.is_inside_tree() or _sawmill.is_queued_for_deletion() \
			or _player.health.is_dead() or not _player.is_near(_sawmill):
		close()
		return
	_progress_bar.max_value = _sawmill.seconds_per_plank
	_progress_bar.value = _sawmill.progress
	if _sawmill.is_output_full():
		_state_label.text = tr("SAWMILL_STATE_FULL")
	elif _sawmill.is_working():
		_state_label.text = tr("SAWMILL_STATE_WORKING").format({"seconds": "%.0f" % ceilf(_sawmill.seconds_per_plank - _sawmill.progress)})
	else:
		_state_label.text = tr("SAWMILL_STATE_IDLE").format({"wood": _sawmill.wood_per_plank})


func _on_notice(text_key: String) -> void:
	_notice_label.text = tr(text_key)
	notice.emit(text_key)


func _refresh() -> void:
	if _sawmill == null or not visible:
		return
	_input_title.text = tr("SAWMILL_INPUT_TITLE").format({"current": _sawmill.wood, "max": _sawmill.input_capacity})
	_output_title.text = tr("SAWMILL_OUTPUT_TITLE").format({"current": _sawmill.planks, "max": _sawmill.output_capacity})
	_fill(_you_list, _sawmill.wood_item, _player.inventory.get_amount(_sawmill.wood_item), Sawmill.KIND_WOOD, true)
	_fill(_input_list, _sawmill.wood_item, _sawmill.wood, Sawmill.KIND_WOOD, false)
	_fill(_output_list, _sawmill.plank_item, _sawmill.planks, Sawmill.KIND_PLANKS, false)


## Uma linha com o item, se existe aquele tanto naquele lado; senão "Vazio".
func _fill(list: VBoxContainer, item: ItemData, amount: int, kind: String, into_sawmill: bool) -> void:
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	if amount > 0:
		list.add_child(_make_row(item, amount, kind, into_sawmill))
	else:
		var empty := Label.new()
		empty.text = tr("BAG_EMPTY")
		empty.add_theme_color_override("font_color", Color(0.6, 0.62, 0.65))
		list.add_child(empty)


func _make_row(item: ItemData, amount: int, kind: String, into_sawmill: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = "%s x%d" % [tr(item.name_key), amount]
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	row.add_child(_make_button(tr("BAG_PUT_ONE" if into_sawmill else "BAG_TAKE_ONE"), kind, 1, into_sawmill))
	row.add_child(_make_button(tr("BAG_PUT_ALL" if into_sawmill else "BAG_TAKE_ALL"), kind, ALL_AMOUNT, into_sawmill))
	return row


func _make_button(text: String, kind: String, amount: int, into_sawmill: bool) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(_request_move.bind(kind, amount, into_sawmill))
	return button


func _request_move(kind: String, amount: int, into_sawmill: bool) -> void:
	if _sawmill != null and is_instance_valid(_sawmill):
		_sawmill.request_move.rpc_id(1, kind, amount, into_sawmill)
