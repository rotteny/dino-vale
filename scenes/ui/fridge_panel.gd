class_name FridgePanel
extends PanelContainer
## Painel da geladeira: o que o jogador carrega de perecível e o que está guardado. Os botões
## pedem ao host (Fridge), que confere tudo; aqui só se mostra.
##
## Abre quando o jogador aperta E na geladeira (ela chama `open_for` pelo grupo).

## Aviso para o HUD mostrar (chave de texts.csv).
signal notice(text_key: String)

var _player: Player
var _fridge: Fridge

@onready var _title_label: Label = %TitleLabel
@onready var _you_list: VBoxContainer = %YouList
@onready var _inside_title: Label = %InsideTitle
@onready var _inside_list: VBoxContainer = %InsideList
@onready var _notice_label: Label = %NoticeLabel


func _ready() -> void:
	add_to_group(Fridge.PANEL_GROUP)
	hide()


func bind_player(player: Player) -> void:
	_player = player
	player.inventory.changed.connect(_refresh)


func get_fridge() -> Fridge:
	return _fridge


## Linhas de cada lista como "nome xN" (para os testes). `side`: "you" ou "inside".
func get_rows(side: String) -> PackedStringArray:
	var list := _you_list if side == "you" else _inside_list
	var rows: PackedStringArray = []
	for row: Node in list.get_children():
		if row is HBoxContainer:
			rows.append((row.get_child(0) as Label).text)
	return rows


func open_for(fridge: Fridge) -> void:
	if _player == null or fridge == null or visible or _player.health.is_dead() or _player.is_ui_busy():
		return
	_fridge = fridge
	_notice_label.text = ""
	fridge.changed.connect(_refresh)
	fridge.notice.connect(_on_notice)
	show()
	_player.set_menu_open(true)
	_title_label.text = tr("FRIDGE_TITLE")
	_refresh()


func close() -> void:
	if _fridge != null and is_instance_valid(_fridge):
		_fridge.changed.disconnect(_refresh)
		_fridge.notice.disconnect(_on_notice)
	_fridge = null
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


## Fecha se a geladeira sumiu ou o jogador morreu ou se afastou.
func _process(_delta: float) -> void:
	if not visible:
		return
	if _player == null or not _player.is_inside_tree() or _fridge == null or not is_instance_valid(_fridge) \
			or not _fridge.is_inside_tree() or _fridge.is_queued_for_deletion() \
			or _player.health.is_dead() or not _player.is_near(_fridge):
		close()


func _on_notice(text_key: String) -> void:
	_notice_label.text = tr(text_key)
	notice.emit(text_key)


func _refresh() -> void:
	if _fridge == null or not visible:
		return
	_inside_title.text = tr("FRIDGE_INSIDE_TITLE").format({"current": _fridge.get_total(), "max": _fridge.capacity})
	_clear(_you_list)
	_clear(_inside_list)
	for item in Catalog.get_items():
		if Fridge.accepts(item):
			_add_row(_you_list, item, _player.inventory.get_amount(item), true)
		_add_row(_inside_list, item, _fridge.get_amount(item), false)
	for list: VBoxContainer in [_you_list, _inside_list]:
		if list.get_child_count() == 0:
			var empty := Label.new()
			empty.text = tr("BAG_EMPTY")
			empty.add_theme_color_override("font_color", Color(0.6, 0.62, 0.65))
			list.add_child(empty)


func _clear(list: VBoxContainer) -> void:
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()


func _add_row(list: VBoxContainer, item: ItemData, amount: int, into_fridge: bool) -> void:
	if amount <= 0:
		return
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = "%s x%d" % [tr(item.name_key), amount]
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	row.add_child(_make_button(tr("BAG_PUT_ONE" if into_fridge else "BAG_TAKE_ONE"), item, 1, into_fridge))
	row.add_child(_make_button(tr("BAG_PUT_ALL" if into_fridge else "BAG_TAKE_ALL"), item, Fridge.MAX_REQUEST_AMOUNT, into_fridge))
	list.add_child(row)


func _make_button(text: String, item: ItemData, amount: int, into_fridge: bool) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(_request_move.bind(String(item.id), amount, into_fridge))
	return button


func _request_move(id: String, amount: int, into_fridge: bool) -> void:
	if _fridge != null and is_instance_valid(_fridge):
		_fridge.request_move.rpc_id(1, id, amount, into_fridge)
