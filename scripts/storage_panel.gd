class_name StoragePanel
extends PanelContainer
## Painel de uma caixa de guardar comida (geladeira, comedouro): à esquerda o que o jogador
## carrega e a caixa aceita, à direita o que está guardado. Os botões pedem ao host
## (StorageBox), que confere tudo; aqui só se mostra. As subclasses dizem o grupo e os botões.
##
## Abre quando o jogador aperta E na caixa (ela chama `open_for` pelo grupo).

## Aviso para o HUD mostrar (chave de texts.csv).
signal notice(text_key: String)

var _player: Player
var _box: StorageBox

@onready var _title_label: Label = %TitleLabel
@onready var _you_list: VBoxContainer = %YouList
@onready var _inside_title: Label = %InsideTitle
@onready var _inside_list: VBoxContainer = %InsideList
@onready var _notice_label: Label = %NoticeLabel


func _ready() -> void:
	add_to_group(get_panel_group())
	hide()


## Grupo pelo qual a caixa abre este painel.
func get_panel_group() -> StringName:
	return &""


## Quantidades dos botões de pôr e tirar; MAX_REQUEST_AMOUNT é "tudo".
func get_step_amounts() -> Array[int]:
	return [1, StorageBox.MAX_REQUEST_AMOUNT]


func bind_player(player: Player) -> void:
	_player = player
	player.inventory.changed.connect(_refresh)


func get_box() -> StorageBox:
	return _box


## Linhas de cada lista como "nome xN" (para os testes). `side`: "you" ou "inside".
func get_rows(side: String) -> PackedStringArray:
	var list := _you_list if side == "you" else _inside_list
	var rows: PackedStringArray = []
	for row: Node in list.get_children():
		if row is HBoxContainer:
			rows.append((row.get_child(0) as Label).text)
	return rows


func open_for(box: StorageBox) -> void:
	if _player == null or box == null or visible or _player.health.is_dead() or _player.is_ui_busy():
		return
	_box = box
	_notice_label.text = ""
	box.changed.connect(_refresh)
	box.notice.connect(_on_notice)
	show()
	_player.set_menu_open(true)
	_title_label.text = tr(box.get_text_prefix() + "_TITLE")
	_refresh()


func close() -> void:
	if _box != null and is_instance_valid(_box):
		_box.changed.disconnect(_refresh)
		_box.notice.disconnect(_on_notice)
	_box = null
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
	if _player == null or not _player.is_inside_tree() or _box == null or not is_instance_valid(_box) \
			or not _box.is_inside_tree() or _box.is_queued_for_deletion() \
			or _player.health.is_dead() or not _player.is_near(_box):
		close()


func _on_notice(text_key: String) -> void:
	_notice_label.text = tr(text_key)
	notice.emit(text_key)


func _refresh() -> void:
	if _box == null or not visible:
		return
	_inside_title.text = tr(_box.get_text_prefix() + "_INSIDE_TITLE").format({"current": _box.get_total(), "max": _box.capacity})
	_clear(_you_list)
	_clear(_inside_list)
	for item in Catalog.get_items():
		if _box.can_store(item):
			_add_row(_you_list, item, _player.inventory.get_amount(item), true)
		_add_row(_inside_list, item, _box.get_amount(item), false)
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


func _add_row(list: VBoxContainer, item: ItemData, amount: int, into_box: bool) -> void:
	if amount <= 0:
		return
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = "%s x%d" % [tr(item.name_key), amount]
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	for step in get_step_amounts():
		row.add_child(_make_button(_step_text(step, into_box), item, step, into_box))
	list.add_child(row)


func _step_text(step: int, into_box: bool) -> String:
	if step == StorageBox.MAX_REQUEST_AMOUNT:
		return tr("BAG_PUT_ALL" if into_box else "BAG_TAKE_ALL")
	if step == 1:
		return tr("BAG_PUT_ONE" if into_box else "BAG_TAKE_ONE")
	return tr("BAG_PUT_N" if into_box else "BAG_TAKE_N").format({"n": step})


func _make_button(text: String, item: ItemData, amount: int, into_box: bool) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(_request_move.bind(String(item.id), amount, into_box))
	return button


func _request_move(id: String, amount: int, into_box: bool) -> void:
	if _box != null and is_instance_valid(_box):
		_box.request_move.rpc_id(1, id, amount, into_box)
