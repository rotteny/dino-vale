class_name StoragePanel
extends PanelContainer
## Painel das caixas de guardar (geladeira, comedouro, baú e armário): à esquerda o que o jogador
## carrega e a caixa aceita, à direita o que está guardado, na troca de dois lados (TransferView).
## Os pedidos vão ao host (StorageBox), que confere tudo; aqui só se mostra.
##
## Abre quando o jogador aperta E na caixa (ela chama `open_for` pelo grupo).

## Aviso para o HUD mostrar (chave de texts.csv).
signal notice(text_key: String)

## Mesmo ajuste das outras telas: encolhe se a janela for baixa ou estreita demais.
const FIT_MARGIN: float = 8.0
const FIT_BOTTOM_RESERVE: float = 122.0

var _player: Player
var _box: StorageBox
var _view: TransferView

@onready var _title_label: Label = %TitleLabel
@onready var _info_label: Label = %InfoLabel
@onready var _notice_label: Label = %NoticeLabel


func _ready() -> void:
	add_to_group(StorageBox.PANEL_GROUP)
	_view = TransferView.new()
	_view.move_requested.connect(_on_move_requested)
	_view.arrange_requested.connect(_on_arrange_requested)
	_view.arrangeable = true
	_view.organize_other_requested.connect(_on_organize_requested)
	$Rows.add_child(_view)
	$Rows.move_child(_view, _info_label.get_index() + 1)
	resized.connect(_fit_to_viewport)
	visibility_changed.connect(_fit_to_viewport)
	get_viewport().size_changed.connect(_fit_to_viewport)
	hide()


func bind_player(player: Player) -> void:
	_player = player
	_view.bind_inventory(player.inventory)
	player.inventory.changed.connect(_refresh)


func get_box() -> StorageBox:
	return _box


func get_view() -> TransferView:
	return _view


func get_notice_text() -> String:
	return _notice_label.text


## Cada pilha de um lado como "nome xN" (para os testes). `side`: "you" ou "inside".
func get_rows(side: String) -> PackedStringArray:
	var rows: PackedStringArray = []
	for slot in _view.get_grid(side == "inside").get_slots():
		if slot.item != null:
			rows.append("%s x%d" % [tr(slot.item.name_key), slot.amount])
	return rows


func open_for(box: StorageBox) -> void:
	if _player == null or box == null or visible:
		return
	if _player.health.is_dead() or _player.is_ui_busy():
		# O host já marcou este computador com a caixa aberta: desfaz.
		box.request_close.rpc_id(1)
		return
	_box = box
	_notice_label.text = ""
	box.changed.connect(_refresh)
	box.notice.connect(_on_notice)
	_view.clear_selection()
	show()
	_player.set_menu_open(true)
	_title_label.text = tr(box.get_text_prefix() + "_TITLE")
	_info_label.text = tr(box.get_text_prefix() + "_HINT")
	_refresh()
	_view.focus_start()


func close() -> void:
	if _box != null and is_instance_valid(_box):
		_box.changed.disconnect(_refresh)
		_box.notice.disconnect(_on_notice)
		if _box.is_inside_tree() and _player != null and _player.is_inside_tree():
			_box.request_close.rpc_id(1)
	_box = null
	if visible:
		hide()
		# Saiu da partida (o host fechou): o jogador já não está na árvore.
		if _player != null and _player.is_inside_tree():
			_player.set_menu_open(false)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if _view.handle_input(event):
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("toggle_inventory") or event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


## Fecha se a caixa sumiu ou o jogador morreu ou se afastou.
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
	if _box == null or not is_instance_valid(_box) or not visible:
		return
	var you := _player.inventory.get_grid_stacks(_box.can_store).filter(
			func(entry: Variant) -> bool: return entry != null)
	_view.set_content(you, _box.get_stacks(), _box.get_inside_title(), _box.get_slot_count())


func _on_move_requested(item: ItemData, amount: int, from_box: bool, slot: int) -> void:
	if _box != null and is_instance_valid(_box):
		_box.request_move.rpc_id(1, String(item.id), amount, not from_box, slot)


func _on_arrange_requested(from: int, to: int, amount: int) -> void:
	if _box != null and is_instance_valid(_box):
		_box.request_arrange.rpc_id(1, from, to, amount)


func _on_organize_requested(mode: ItemSort.Mode) -> void:
	if _box != null and is_instance_valid(_box):
		_box.request_organize.rpc_id(1, mode, TranslationServer.get_locale())


## Encolhe o painel (sem mexer no desenho) quando a janela é pequena demais para ele.
func _fit_to_viewport() -> void:
	if not is_inside_tree():
		return
	var view := get_viewport_rect().size
	var factor := 1.0
	if size.y > 0.0 and size.x > 0.0:
		factor = minf(1.0, minf((view.y - FIT_MARGIN - FIT_BOTTOM_RESERVE) / size.y, (view.x - 2.0 * FIT_MARGIN) / size.x))
	pivot_offset = size * 0.5
	scale = Vector2(factor, factor)
