class_name CampfirePanel
extends PanelContainer
## Painel da fogueira: à esquerda o que o jogador carrega e serve à fogueira (palha, madeira, carne
## crua, batata, milho); à direita o fogo, a comida esperando para assar e a saída (assada, carvão, podre). Os botões
## pedem ao host (Campfire.request_move), que confere tudo; aqui só se mostra o que ele replicou.
##
## Abre quando o jogador aperta E na fogueira (ela chama `open_for` pelo grupo).

## Aviso para o HUD mostrar (chave de texts.csv).
signal notice(text_key: String)

## Quantas unidades o botão "tudo" pede, no máximo (o host limita de novo).
const ALL_AMOUNT: int = Campfire.MAX_REQUEST_AMOUNT
const MUTED: Color = Color(0.6, 0.62, 0.65)

var _player: Player
var _campfire: Campfire

@onready var _title_label: Label = %TitleLabel
@onready var _you_list: VBoxContainer = %YouList
@onready var _fuel_title: Label = %FuelTitle
@onready var _fuel_bar: ProgressBar = %FuelBar
@onready var _food_title: Label = %FoodTitle
@onready var _food_list: VBoxContainer = %FoodList
@onready var _cook_bar: ProgressBar = %CookBar
@onready var _output_title: Label = %OutputTitle
@onready var _output_list: VBoxContainer = %OutputList
@onready var _take_all_button: Button = %TakeAllButton
@onready var _state_label: Label = %StateLabel
@onready var _notice_label: Label = %NoticeLabel


func _ready() -> void:
	add_to_group(Campfire.PANEL_GROUP)
	_take_all_button.pressed.connect(_request_move.bind(Campfire.KIND_ALL, 1, false))
	hide()


## Liga o painel ao jogador local. Só quem controla um jogador usa.
func bind_player(player: Player) -> void:
	_player = player
	player.inventory.changed.connect(_refresh)


func get_campfire() -> Campfire:
	return _campfire


func get_notice_text() -> String:
	return _notice_label.text


func get_state_text() -> String:
	return _state_label.text


## Linhas de cada lista como "nome xN" (para os testes). `side`: "you", "food" ou "output".
func get_rows(side: String) -> PackedStringArray:
	var list := _you_list if side == "you" else (_food_list if side == "food" else _output_list)
	var rows: PackedStringArray = []
	for row: Node in list.get_children():
		if row is HBoxContainer:
			rows.append((row.get_child(0) as Label).text)
	return rows


func get_take_all_button() -> Button:
	return _take_all_button


## Chamado pela fogueira (grupo `campfire_panels`) quando o jogador deste computador aperta E.
func open_for(campfire: Campfire) -> void:
	if _player == null or campfire == null or visible or _player.health.is_dead() or _player.is_ui_busy():
		return
	_campfire = campfire
	_notice_label.text = ""
	campfire.changed.connect(_refresh)
	campfire.notice.connect(_on_notice)
	show()
	_player.set_menu_open(true)
	_title_label.text = tr("CAMPFIRE_TITLE")
	_refresh()


func close() -> void:
	if _campfire != null and is_instance_valid(_campfire):
		_campfire.changed.disconnect(_refresh)
		_campfire.notice.disconnect(_on_notice)
	_campfire = null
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


## Fecha se a fogueira sumiu ou o jogador morreu ou se afastou; e anda as barras.
func _process(_delta: float) -> void:
	if not visible:
		return
	if _player == null or not _player.is_inside_tree() or _campfire == null or not is_instance_valid(_campfire) \
			or not _campfire.is_inside_tree() or _campfire.is_queued_for_deletion() \
			or _player.health.is_dead() or not _player.is_near(_campfire):
		close()
		return
	_fuel_bar.max_value = _campfire.max_seconds
	_fuel_bar.value = _campfire.get_seconds_left()
	_cook_bar.max_value = _campfire.cook_seconds
	_cook_bar.value = _campfire.cook_progress
	_fuel_title.text = tr("CAMPFIRE_FUEL").format({"time": Campfire.format_time(_campfire.get_seconds_left())})
	if _campfire.is_output_full() and _campfire.get_queue_total() > 0:
		_state_label.text = tr("CAMPFIRE_STATE_FULL")
	elif not _campfire.is_lit() and _campfire.get_queue_total() > 0:
		_state_label.text = tr("CAMPFIRE_NEEDS_FIRE")
	else:
		_state_label.text = ""


func _on_notice(text_key: String) -> void:
	_notice_label.text = tr(text_key)
	notice.emit(text_key)


func _refresh() -> void:
	if _campfire == null or not visible:
		return
	_food_title.text = tr("CAMPFIRE_FOOD").format({"current": _campfire.get_queue_total(), "max": _campfire.queue_capacity})
	_output_title.text = tr("CAMPFIRE_OUTPUT").format({"current": _campfire.get_output_total(), "max": _campfire.output_capacity})
	_clear(_you_list)
	for entry in _campfire.get_fuels():
		_add_you_row(entry.item, Campfire.KIND_FUEL_PREFIX + String(entry.item.id))
	for raw in _campfire.get_raw_items():
		# A carne aparece sempre; os legumes só para quem os carrega.
		if raw == _campfire.raw_item or _player.inventory.get_amount(raw) > 0:
			_add_you_row(raw, _campfire.get_kind_of(raw))
	_fill(_food_list, _campfire.queue, "", true)
	_fill(_output_list, _campfire.output, "", false)
	_take_all_button.disabled = _campfire.get_output_total() <= 0


func _clear(list: VBoxContainer) -> void:
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()


func _add_you_row(item: ItemData, kind: String) -> void:
	var amount := _player.inventory.get_amount(item)
	var row := _make_row(tr(item.name_key), amount, [
		[tr("BAG_PUT_ONE"), kind, 1, true], [tr("BAG_PUT_ALL"), kind, ALL_AMOUNT, true],
	])
	_you_list.add_child(row)


## Linhas dos itens de `counts` (ou "Vazio"). `fixed_kind` vazio: o tipo é o próprio id (saída) ou,
## na fila de comida, o pedido daquele cru.
func _fill(list: VBoxContainer, counts: Dictionary, fixed_kind: String, is_food: bool) -> void:
	_clear(list)
	var any := false
	for id: String in counts:
		var item := Catalog.find_item(StringName(id))
		if item == null or int(counts[id]) <= 0:
			continue
		any = true
		var kind := fixed_kind if not fixed_kind.is_empty() else id
		if is_food:
			kind = _campfire.get_kind_of(item)
		list.add_child(_make_row(tr(item.name_key), int(counts[id]), [
			[tr("BAG_TAKE_ONE"), kind, 1, false], [tr("BAG_TAKE_ALL"), kind, ALL_AMOUNT, false],
		]))
	if not any:
		var empty := Label.new()
		empty.text = tr("BAG_EMPTY")
		empty.add_theme_font_size_override("font_size", 13)
		empty.add_theme_color_override("font_color", MUTED)
		list.add_child(empty)


func _make_row(name_text: String, amount: int, buttons: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = "%s x%d" % [name_text, amount]
	label.add_theme_font_size_override("font_size", 13)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	for spec: Array in buttons:
		var button := Button.new()
		button.text = spec[0]
		button.focus_mode = Control.FOCUS_NONE
		button.disabled = amount <= 0
		button.add_theme_font_size_override("font_size", 12)
		button.pressed.connect(_request_move.bind(spec[1], spec[2], spec[3]))
		row.add_child(button)
	return row


func _request_move(kind: String, amount: int, into_fire: bool) -> void:
	if _campfire != null and is_instance_valid(_campfire):
		_campfire.request_move.rpc_id(1, kind, amount, into_fire)
