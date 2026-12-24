class_name DinoBagPanel
extends PanelContainer
## Painel da carga do dino: à esquerda o que o jogador carrega e que a carga aceita, à direita o
## que está na carga, na troca de dois lados (TransferView, com os gestos de mover e dividir). Os
## pedidos vão ao host (DinoBag), que confere tudo; aqui só se mostra o que o host mandou.
##
## Hoje ele vive dentro da tela do dino (DinoScreen), no modo `embedded`: a tela abre, fecha
## e segura o jogador; aqui ficam só a conversa com o host e as duas grades.

## Aviso para o HUD mostrar (chave de texts.csv).
signal notice(text_key: String)
## Só embutido: o host abriu e as grades estão prontas / recusou / o painel se fechou sozinho.
signal loaded
signal denied(text_key: String)
signal closed

const ACTION: StringName = &"open_dino_bag"
const WAIT_SECONDS: float = 3.0
## Largura mínima de cada grade quando embutido (a tela do dino divide o espaço com os atributos).
const EMBEDDED_COLUMN_WIDTH: float = 280.0
## Ligado antes de entrar na árvore: a tela do dino cuida das teclas, do menu aberto e do cabeçalho.
var embedded: bool = false
var _player: Player
var _dino: Dino
var _is_waiting: bool = false
## Segundos que ele espera a resposta do host antes de desistir.
var _wait_left: float = 0.0
var _view: TransferView

@onready var _title_label: Label = %TitleLabel
@onready var _weight_bar: ProgressBar = %WeightBar
@onready var _weight_label: Label = %WeightLabel
@onready var _notice_label: Label = %NoticeLabel


func _ready() -> void:
	hide()
	_view = TransferView.new()
	_view.move_requested.connect(_on_move_requested)
	$Rows.add_child(_view)
	$Rows.move_child(_view, $Rows/TitleSeparator.get_index() + 1)
	if embedded:
		set_process_unhandled_input(false)
		$Rows/Header.hide()
		$Rows/TitleSeparator.hide()
		add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		custom_minimum_size = Vector2.ZERO
		_view.set_column_width(EMBEDDED_COLUMN_WIDTH)


## Liga o painel ao jogador local. Só quem controla um jogador usa.
func bind_player(player: Player) -> void:
	_player = player
	_view.bind_inventory(player.inventory)
	player.inventory.changed.connect(_refresh)


func get_dino() -> Dino:
	return _dino


## Esperando o host responder ao pedido de abrir.
func is_waiting() -> bool:
	return _is_waiting


## Texto de um dos avisos do painel (para os testes).
func get_notice_text() -> String:
	return _notice_label.text


## Mostra os itens de cada lado como "nome: quantidade" (para os testes).
func get_rows(bag_side: bool) -> PackedStringArray:
	var rows: PackedStringArray = []
	for slot in get_grid(bag_side).get_slots():
		if slot.item != null:
			rows.append("%s x%d" % [tr(slot.item.name_key), slot.amount])
	return rows


func get_grid(bag_side: bool) -> ItemGrid:
	return _view.get_grid(bag_side)


func get_view() -> TransferView:
	return _view


## O botão do detalhe que move 1 unidade, ou a pilha toda.
func get_move_button(all: bool) -> Button:
	return _view.get_move_button(all)


func get_selected() -> ItemData:
	return _view.get_selected()


## Os textos do detalhe: nome, tipo e quantidade, peso e efeito (para os testes).
func get_detail_texts() -> Dictionary[String, String]:
	return _view.get_detail_texts()


## Foco no primeiro item, para o teclado e o controle.
func focus_start() -> void:
	_view.focus_start()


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
	dino.tree_exiting.connect(close)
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
	if is_instance_valid(_dino) and _dino.tree_exiting.is_connected(close):
		_dino.tree_exiting.disconnect(close)
	if _dino != null and is_instance_valid(_dino) and _dino.bag != null:
		var bag := _dino.bag
		if bag.opened.is_connected(_on_opened):
			bag.opened.disconnect(_on_opened)
		bag.changed.disconnect(_refresh)
		bag.notice.disconnect(_on_notice)
		# Dino saindo da árvore: a bolsa já saiu e não há a quem avisar.
		if bag.is_inside_tree():
			bag.request_close.rpc_id(1)
			bag.forget_contents()
	_dino = null
	_is_waiting = false
	_view.clear_selection()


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
## Embutido, quem fecha é a tela do dino; aqui só as teclas da troca (X do controle).
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if _view.handle_input(event):
		get_viewport().set_input_as_handled()
		return
	if embedded:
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
	if not embedded:
		focus_start()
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


## A sela mudou: os espaços e a capacidade são outros.
func refresh() -> void:
	_refresh()


func _refresh() -> void:
	if _dino == null or _dino.bag == null or not visible:
		return
	var bag := _dino.bag
	var capacity := bag.get_capacity()
	var mine := _player.inventory.get_grid_stacks(bag.is_allowed).filter(
			func(entry: Variant) -> bool: return entry != null)
	_view.set_content(mine, _list(bag.get_items()), tr("BAG_BAG_TITLE"))
	_weight_bar.max_value = maxf(capacity, 0.1)
	_weight_bar.value = bag.get_weight()
	_weight_label.text = tr("INVENTORY_WEIGHT").format(
		{"current": "%.1f" % bag.get_weight(), "max": "%.1f" % capacity}
	) + " · " + tr("BAG_SLOTS").format({"used": bag.get_used_slots(), "total": bag.get_total_slots()})


## Os totais da bolsa, na ordem da lista de carga da espécie. O que apodreceu nela não está na
## lista, mas precisa poder sair.
func _list(amounts: Dictionary[ItemData, int]) -> Array:
	var listed: Array = _dino.species.get_carry_items().duplicate()
	for item: ItemData in amounts:
		if not listed.has(item):
			listed.append(item)
	var shown: Array = []
	for item: ItemData in listed:
		var amount: int = amounts.get(item, 0)
		if amount > 0:
			shown.append([item, amount])
	return shown


func _on_move_requested(item: ItemData, amount: int, from_bag: bool, _slot: int) -> void:
	if _dino != null and _dino.bag != null:
		_dino.bag.request_move.rpc_id(1, String(item.id), amount, not from_bag)
