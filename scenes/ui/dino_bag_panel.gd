class_name DinoBagPanel
extends PanelContainer
## Painel da carga do dino: à esquerda o que o jogador carrega e que a
## carga aceita, à direita o que está na carga. Os botões pedem ao host (DinoBag), que
## confere tudo; aqui só se mostra o que o host mandou.
##
## Hoje ele vive dentro da tela do dino (DinoScreen), no modo `embedded`: a tela abre, fecha
## e segura o jogador; aqui ficam só a conversa com o host e as duas listas.

## Aviso para o HUD mostrar (chave de texts.csv).
signal notice(text_key: String)
## Só embutido: o host abriu e as listas estão prontas / recusou / o painel se fechou sozinho.
signal loaded
signal denied(text_key: String)
signal closed

const ACTION: StringName = &"open_dino_bag"
## Quantas unidades o botão "tudo" pede, no máximo (o host limita de novo).
const ALL_AMOUNT: int = DinoBag.MAX_REQUEST_AMOUNT
const WAIT_SECONDS: float = 3.0
## Largura mínima de cada lista quando embutido (a tela do dino divide o espaço com os atributos).
const EMBEDDED_COLUMN_WIDTH: float = 230.0

## Ligado antes de entrar na árvore: a tela do dino cuida das teclas, do menu aberto e do cabeçalho.
var embedded: bool = false
var _player: Player
var _dino: Dino
var _is_waiting: bool = false
## Segundos que ele espera a resposta do host antes de desistir.
var _wait_left: float = 0.0

@onready var _title_label: Label = %TitleLabel
@onready var _bag_title: Label = %BagTitle
@onready var _you_list: VBoxContainer = %YouList
@onready var _bag_list: VBoxContainer = %BagList
@onready var _weight_bar: ProgressBar = %WeightBar
@onready var _weight_label: Label = %WeightLabel
@onready var _notice_label: Label = %NoticeLabel


func _ready() -> void:
	hide()
	if embedded:
		set_process_input(false)
		set_process_unhandled_input(false)
		$Rows/Header.hide()
		$Rows/TitleSeparator.hide()
		add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		custom_minimum_size = Vector2.ZERO
		for column in [$Rows/Columns/YouColumn, $Rows/Columns/BagColumn]:
			(column as Control).custom_minimum_size.x = EMBEDDED_COLUMN_WIDTH


## Liga o painel ao jogador local. Só quem controla um jogador usa.
func bind_player(player: Player) -> void:
	_player = player
	player.inventory.changed.connect(_refresh)


func get_dino() -> Dino:
	return _dino


## Esperando o host responder ao pedido de abrir.
func is_waiting() -> bool:
	return _is_waiting


## Texto de um dos avisos do painel (para os testes).
func get_notice_text() -> String:
	return _notice_label.text


## Mostra as linhas de cada lado como "nome: quantidade" (para os testes).
func get_rows(bag_side: bool) -> PackedStringArray:
	var rows: PackedStringArray = []
	for row: Node in (_bag_list if bag_side else _you_list).get_children():
		if row is HBoxContainer:
			rows.append((row.get_child(0) as Label).text)
	return rows


func get_weight_text() -> String:
	return _weight_label.text


## Pede ao host para abrir a bolsa deste dino. O painel só aparece quando ele aceita.
func open_for(dino: Dino) -> void:
	if _is_waiting or visible or _player == null or dino == null or dino.bag == null:
		return
	_dino = dino
	_is_waiting = true
	_wait_left = WAIT_SECONDS
	_notice_label.text = ""
	dino.bag.opened.connect(_on_opened, CONNECT_ONE_SHOT)
	dino.bag.changed.connect(_refresh)
	dino.bag.notice.connect(_on_notice)
	dino.bag.request_open.rpc_id(1)


func close() -> void:
	var was_open := visible or _is_waiting
	_release()
	if visible:
		hide()
		if not embedded:
			_player.set_menu_open(false)
	if embedded and was_open:
		closed.emit()


## Solta o dino: desliga os sinais, avisa o host que fechou e esquece o conteúdo.
func _release() -> void:
	if _dino != null and is_instance_valid(_dino) and _dino.bag != null:
		var bag := _dino.bag
		if bag.opened.is_connected(_on_opened):
			bag.opened.disconnect(_on_opened)
		bag.changed.disconnect(_refresh)
		bag.notice.disconnect(_on_notice)
		bag.request_close.rpc_id(1)
		bag.forget_contents()
	_dino = null
	_is_waiting = false


## Abre com [B] mirando num dino do jogador que tem bolsa, com o mundo livre.
func _unhandled_input(event: InputEvent) -> void:
	if _player == null or not event.is_action_pressed(ACTION) or visible:
		return
	if _player.is_ui_busy() or _player.rider.is_mounted():
		return
	var target := _player.interactor.get_target() as DinoInteraction
	if target != null and target.dino.bag != null and target.dino.taming.is_owned_by(_player):
		open_for(target.dino)
		get_viewport().set_input_as_handled()


## Aberto, B, Tab e Esc fecham (antes do inventário e da pausa, que também ouvem estas teclas).
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(ACTION) or event.is_action_pressed("toggle_inventory") or event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


## Fecha se o dino não puder mais ser usado: morto, montado, dormindo ou longe.
func _physics_process(delta: float) -> void:
	if not visible and not _is_waiting:
		return
	_wait_left -= delta
	if _is_waiting and _wait_left <= 0.0:
		close()
	elif _dino == null or not is_instance_valid(_dino) or _dino.health.is_dead() or _dino.taming.is_asleep():
		close()
	elif not _can_use_while_riding() or not _player.is_near(_dino):
		close()
	elif _player.health.is_dead():
		close()


## A carga só vale com o jogador a pé, ou montado justamente neste dino.
func _can_use_while_riding() -> bool:
	if _player.rider.is_mounted():
		return _player.rider.get_mount() == _dino
	return _dino.get_state() != Dino.State.MOUNTED


func _on_opened() -> void:
	_is_waiting = false
	show()
	if not embedded:
		_player.set_menu_open(true)
	_title_label.text = tr("BAG_TITLE").format({"dino": _dino.get_title()})
	_refresh()
	loaded.emit()


func _on_notice(text_key: String) -> void:
	_is_waiting = false
	_notice_label.text = tr(text_key)
	if embedded:
		if not visible:
			# Recusou antes de abrir: a tela do dino segue sem a carga e mostra o motivo.
			_release()
			denied.emit(text_key)
		return
	notice.emit(text_key)
	if not visible:
		close()


func _refresh() -> void:
	if _dino == null or _dino.bag == null or not visible:
		return
	var bag := _dino.bag
	_fill(_you_list, _player.inventory.get_items(), false)
	_fill(_bag_list, bag.get_items(), true)
	var capacity := bag.get_capacity()
	_bag_title.text = tr("BAG_BAG_TITLE")
	_weight_bar.max_value = maxf(capacity, 0.1)
	_weight_bar.value = bag.get_weight()
	_weight_label.text = tr("INVENTORY_WEIGHT").format(
		{"current": "%.1f" % bag.get_weight(), "max": "%.1f" % capacity}
	)


## Uma linha por item que a bolsa aceita e que existe naquele lado.
func _fill(list: VBoxContainer, amounts: Dictionary[ItemData, int], is_bag: bool) -> void:
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	var shown := 0
	var listed: Array = _dino.species.get_carry_items().duplicate()
	# O que apodreceu na bolsa não está na lista de carga, mas precisa poder sair.
	if is_bag:
		for item: ItemData in amounts:
			if not listed.has(item):
				listed.append(item)
	for item: ItemData in listed:
		var amount: int = amounts.get(item, 0)
		if amount > 0:
			list.add_child(_make_row(item, amount, is_bag))
			shown += 1
	if shown == 0:
		var empty := Label.new()
		empty.text = tr("BAG_EMPTY")
		empty.add_theme_color_override("font_color", Color(0.6, 0.62, 0.65))
		list.add_child(empty)


func _make_row(item: ItemData, amount: int, is_bag: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = "%s x%d" % [tr(item.name_key), amount]
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	row.add_child(_make_button(tr("BAG_TAKE_ONE" if is_bag else "BAG_PUT_ONE"), item, 1, not is_bag))
	row.add_child(_make_button(tr("BAG_TAKE_ALL" if is_bag else "BAG_PUT_ALL"), item, ALL_AMOUNT, not is_bag))
	return row


func _make_button(text: String, item: ItemData, amount: int, into_bag: bool) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(_request_move.bind(item, amount, into_bag))
	return button


func _request_move(item: ItemData, amount: int, into_bag: bool) -> void:
	if _dino != null and _dino.bag != null:
		_dino.bag.request_move.rpc_id(1, String(item.id), amount, into_bag)
