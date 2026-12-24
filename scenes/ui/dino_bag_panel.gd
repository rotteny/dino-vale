class_name DinoBagPanel
extends PanelContainer
## Painel da carga do dino: à esquerda o que o jogador carrega e que a carga aceita, à direita o
## que está na carga, em duas grades iguais à da mochila (ItemGrid). Clique escolhe o item e mostra
## o detalhe com os botões de mover 1 ou tudo; duplo clique, Y do controle ou arrastar para a outra
## grade movem a pilha; clique direito ou X movem 1. Os pedidos vão ao host (DinoBag), que confere
## tudo; aqui só se mostra o que o host mandou.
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
## Quantas unidades o botão "tudo" pede, no máximo (o host limita de novo).
const ALL_AMOUNT: int = DinoBag.MAX_REQUEST_AMOUNT
const WAIT_SECONDS: float = 3.0
## Largura mínima de cada grade quando embutido (a tela do dino divide o espaço com os atributos).
const EMBEDDED_COLUMN_WIDTH: float = 280.0
## Altura reservada ao detalhe, para a tela não pular ao escolher um item.
const DETAIL_HEIGHT: float = 128.0

## Ligado antes de entrar na árvore: a tela do dino cuida das teclas, do menu aberto e do cabeçalho.
var embedded: bool = false
var _player: Player
var _dino: Dino
var _is_waiting: bool = false
## Segundos que ele espera a resposta do host antes de desistir.
var _wait_left: float = 0.0
## O item escolhido e de que lado ele está.
var _selected: ItemData
var _is_selected_in_bag: bool = false
var _detail_icon: ItemIconView
var _detail_name: Label
var _detail_info: Label
var _detail_weight: Label
var _detail_effect: Label
var _egg_info: EggItemInfo
var _detail_buttons: HBoxContainer
var _one_button: Button
var _all_button: Button
var _pad_hint: Label
## Já chegou algum botão de controle (vale como controle ligado).
var _pad_seen: bool = false

@onready var _title_label: Label = %TitleLabel
@onready var _bag_title: Label = %BagTitle
@onready var _you_grid: ItemGrid = %YouGrid
@onready var _bag_grid: ItemGrid = %BagGrid
@onready var _weight_bar: ProgressBar = %WeightBar
@onready var _weight_label: Label = %WeightLabel
@onready var _notice_label: Label = %NoticeLabel


func _ready() -> void:
	hide()
	var group := ButtonGroup.new()
	for grid: ItemGrid in [_you_grid, _bag_grid]:
		var into_bag := grid == _bag_grid
		grid.setup(group, _can_drop.bind(grid), _on_drop)
		grid.slot_pressed.connect(_on_slot_pressed.bind(into_bag))
		grid.item_activated.connect(_move_from.bind(into_bag, ALL_AMOUNT))
		grid.item_context.connect(_move_from.bind(into_bag, 1))
	_build_detail()
	if embedded:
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


## Mostra os itens de cada lado como "nome: quantidade" (para os testes).
func get_rows(bag_side: bool) -> PackedStringArray:
	var rows: PackedStringArray = []
	for slot in get_grid(bag_side).get_slots():
		if slot.item != null:
			rows.append("%s x%d" % [tr(slot.item.name_key), slot.amount])
	return rows


func get_grid(bag_side: bool) -> ItemGrid:
	return _bag_grid if bag_side else _you_grid


## O botão do detalhe que move 1 unidade, ou a pilha toda.
func get_move_button(all: bool) -> Button:
	return _all_button if all else _one_button


func get_selected() -> ItemData:
	return _selected


## Os textos do detalhe: nome, tipo e quantidade, peso e efeito (para os testes).
func get_detail_texts() -> Dictionary[String, String]:
	return {
		"name": _detail_name.text, "info": _detail_info.text,
		"weight": _detail_weight.text, "effect": _detail_effect.text,
	}


## Foco no primeiro item (do jogador; sem nada, o da carga), para o teclado e o controle.
func focus_start() -> void:
	_pad_hint.visible = _pad_seen or not Input.get_connected_joypads().is_empty()
	for grid: ItemGrid in [_you_grid, _bag_grid]:
		if grid.get_slots()[0].item != null:
			grid.get_slots()[0].grab_focus()
			return
	_you_grid.get_slots()[0].grab_focus()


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
	_selected = null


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
## Embutido, quem fecha é a tela do dino; aqui só o X do controle.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if _handle_pad(event):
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


func _refresh() -> void:
	if _dino == null or _dino.bag == null or not visible:
		return
	var bag := _dino.bag
	_you_grid.set_items(_list(_player.inventory.get_items(), false))
	_bag_grid.set_items(_list(bag.get_items(), true))
	var capacity := bag.get_capacity()
	_bag_title.text = tr("BAG_BAG_TITLE")
	_weight_bar.max_value = maxf(capacity, 0.1)
	_weight_bar.value = bag.get_weight()
	_weight_label.text = tr("INVENTORY_WEIGHT").format(
		{"current": "%.1f" % bag.get_weight(), "max": "%.1f" % capacity}
	)
	_refresh_selection()


## Os itens que a bolsa aceita e que existem naquele lado, na ordem da lista de carga da espécie.
func _list(amounts: Dictionary[ItemData, int], is_bag: bool) -> Dictionary[ItemData, int]:
	var listed: Array = _dino.species.get_carry_items().duplicate()
	# O que apodreceu na bolsa não está na lista de carga, mas precisa poder sair.
	if is_bag:
		for item: ItemData in amounts:
			if not listed.has(item):
				listed.append(item)
	var shown: Dictionary[ItemData, int] = {}
	for item: ItemData in listed:
		var amount: int = amounts.get(item, 0)
		if amount > 0:
			shown[item] = amount
	return shown


func _on_slot_pressed(slot: InventorySlot, in_bag: bool) -> void:
	_selected = slot.item
	_is_selected_in_bag = in_bag
	_refresh_selection()


## Marca o slot escolhido e refaz o detalhe (o item pode ter acabado daquele lado).
func _refresh_selection() -> void:
	var slot := get_grid(_is_selected_in_bag).get_slot_for(_selected) if _selected != null else null
	if slot == null:
		_selected = null
	for grid: ItemGrid in [_you_grid, _bag_grid]:
		for other in grid.get_slots():
			other.set_pressed_no_signal(other == slot)
	var focused := get_viewport().gui_get_focus_owner()
	var had_button_focus := focused != null and (focused == _one_button or focused == _all_button)
	_update_detail(slot.amount if slot != null else 0)
	# Os botões sumiram com o foco neles: o controle volta para a grade.
	if had_button_focus and _selected == null and is_visible_in_tree():
		focus_start()


func _update_detail(amount: int) -> void:
	_detail_buttons.visible = _selected != null
	_detail_icon.set_item(_selected)
	_egg_info.show_item(_selected, _player.inventory if _selected != null else null)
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
	# Ovos não entram na carga; o efeito dos outros itens não depende da mochila.
	_detail_effect.text = ItemText.describe(_selected, _player.inventory, null)
	# A idade só é conhecida do lado do jogador (o host não manda a da carga).
	if not _is_selected_in_bag and _selected.is_perishable():
		var old_amount := _player.inventory.get_old_amount(_selected)
		_detail_effect.text += "\n" + tr("INV_AGING").format({
			"fresh": amount - old_amount, "old": old_amount,
			"min": ceili(_selected.spoil_epoch_seconds / 60.0),
		})
	_one_button.text = tr("BAG_TAKE_ONE" if _is_selected_in_bag else "BAG_PUT_ONE")
	_all_button.text = tr("BAG_TAKE_ALL" if _is_selected_in_bag else "BAG_PUT_ALL")


## Move o item de um dos lados para o outro (from_bag: está na carga e vai para o jogador).
func _move_from(item: ItemData, from_bag: bool, amount: int) -> void:
	_request_move(item, amount, not from_bag)


func _move_selected(amount: int) -> void:
	if _selected != null:
		_move_from(_selected, _is_selected_in_bag, amount)


## Arrasto aceito só de um slot da outra grade.
func _can_drop(data: Variant, grid: ItemGrid) -> bool:
	if not data is Dictionary or not (data as Dictionary).get("source") is InventorySlot:
		return false
	var other := _you_grid if grid == _bag_grid else _bag_grid
	return other.get_slots().has((data as Dictionary)["source"])


func _on_drop(data: Variant) -> void:
	var source: InventorySlot = (data as Dictionary)["source"]
	if source.item != null:
		_move_from(source.item, _bag_grid.get_slots().has(source), ALL_AMOUNT)


## X do controle num slot focado move 1 (o mesmo botão de interagir, que sem slot focado segue
## fechando a tela). Devolve true se consumiu o toque.
func _handle_pad(event: InputEvent) -> bool:
	if not event is InputEventJoypadButton or not event.is_pressed():
		return false
	_pad_seen = true
	_pad_hint.visible = true
	if not event.is_action_pressed(&"interact"):
		return false
	var slot := get_viewport().gui_get_focus_owner() as InventorySlot
	if slot == null:
		return false
	for from_bag: bool in [false, true]:
		if get_grid(from_bag).get_slots().has(slot):
			if slot.item != null:
				_move_from(slot.item, from_bag, 1)
			return true
	return false


## Detalhe do item (entre as grades e a barra de peso), montado em código.
func _build_detail() -> void:
	var box := HBoxContainer.new()
	box.custom_minimum_size.y = DETAIL_HEIGHT
	box.add_theme_constant_override("separation", 10)
	_detail_icon = ItemIconView.new()
	_detail_icon.custom_minimum_size = InventorySlot.SLOT_SIZE
	_detail_icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	box.add_child(_detail_icon)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", 1)
	box.add_child(texts)
	_detail_name = _make_detail_label(texts, 16)
	# Tipo, quantidade e peso dividem a linha: a altura fica para o efeito (e a idade da comida).
	var facts := HBoxContainer.new()
	facts.add_theme_constant_override("separation", 12)
	texts.add_child(facts)
	_detail_info = _make_detail_label(facts, 12)
	_detail_weight = _make_detail_label(facts, 12)
	_detail_effect = _make_detail_label(texts, 12)
	_detail_effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_effect.max_lines_visible = 3
	_egg_info = EggItemInfo.new()
	_detail_effect.add_sibling(_egg_info)
	_detail_buttons = HBoxContainer.new()
	_one_button = _make_button(1)
	_all_button = _make_button(ALL_AMOUNT)
	texts.add_child(_detail_buttons)
	$Rows.add_child(box)
	$Rows.move_child(box, $Rows/Columns.get_index() + 1)
	_pad_hint = _make_detail_label($Rows, 12)
	$Rows.move_child(_pad_hint, box.get_index() + 1)
	_pad_hint.text = "BAG_PAD_HINT"
	_pad_hint.modulate.a = 0.7
	_pad_hint.visible = false
	_update_detail(0)


func _make_detail_label(parent: Node, font_size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label


func _make_button(amount: int) -> Button:
	var button := Button.new()
	button.add_theme_font_size_override("font_size", 13)
	button.pressed.connect(_move_selected.bind(amount))
	_detail_buttons.add_child(button)
	return button


func _request_move(item: ItemData, amount: int, into_bag: bool) -> void:
	if _dino != null and _dino.bag != null:
		_dino.bag.request_move.rpc_id(1, String(item.id), amount, into_bag)
