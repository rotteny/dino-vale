class_name StorageBox
extends Interactable
## Caixa de guardar no mundo (geladeira, comedouro, baú e armário): lugares com pilhas
## (ItemStacks), estrago, pedidos de pôr, tirar e arrumar pelo painel (StoragePanel) e save.
##
## Só quem hospeda decide. Os outros recebem só as pilhas (`layout`).

## Aviso ou recusa para o jogador (chave de texts.csv).
signal notice(text_key: String)
## O estoque mudou (nos dois lados).
signal changed

## Maior quantidade aceita em um pedido. Acima disso o pedido é descartado.
const MAX_REQUEST_AMOUNT: int = 1000
const MAX_ID_LENGTH: int = 32
## Os painéis deste computador ouvem este grupo (`open_for`): um só para todas as caixas.
const PANEL_GROUP: StringName = &"storage_panels"
## Quantos computadores podem estar com a mesma caixa aberta.
const MAX_VIEWERS: int = 16

## Lugares na grade, cada um com uma pilha de até `ItemData.max_stack`.
@export var slots: int = 16
## Quantas vezes mais devagar estraga.
@export var slowdown: float = 1.0

## O que os outros computadores recebem: [id, quantidade] por lugar. Vira um array novo a cada
## mudança, para a rede perceber.
var layout: Array = []:
	set(value):
		layout = value
		if is_inside_tree() and not multiplayer.is_server():
			_get_stacks().set_layout(value)
## Conteúdo como {id: quantidade}. Escrever troca tudo (testes e ferramentas, só no host).
var stock: Dictionary:
	get:
		var totals := {}
		var items := _stacks.get_totals()
		for item: ItemData in items:
			totals[String(item.id)] = items[item]
		return totals
	set(value):
		_get_stacks().load_totals(value, null, Callable())
		_sync()

var _stacks := ItemStacks.new()
## Só no host: quem está com a caixa aberta (ids de par). Só esses movem item.
var _viewers: Array[int] = []

## Contagem acima da caixa; o inventário de bancada não tem.
@onready var _count_label: Label3D = get_node_or_null("CountLabel")


func _ready() -> void:
	_get_stacks()
	$StateSync.delta_synchronized.connect(_refresh)
	set_physics_process(multiplayer.is_server())
	if multiplayer.is_server():
		multiplayer.peer_disconnected.connect(_on_peer_left)
	_refresh()


func _physics_process(delta: float) -> void:
	tick(delta)


## Só quem hospeda: anda o estrago de dentro, 1 unidade por vez. Público para os testes.
func tick(delta: float) -> void:
	if not multiplayer.is_server():
		return
	if not _get_stacks().tick(delta, slowdown).is_empty():
		_sync()


## O que a caixa aceita que entre (cada subclasse diz).
func can_store(_item: ItemData) -> bool:
	return false


func get_slot_count() -> int:
	return slots


func get_used_slots() -> int:
	return _stacks.used()


## A pilha do lugar, ou {}. Só leitura.
func get_slot_stack(index: int) -> Dictionary:
	return _stacks.stack_at(index)


## As pilhas como se mostram na grade: por lugar, [item, quantidade, lugar] ou null.
func get_stacks() -> Array:
	var shown: Array = []
	shown.resize(maxi(_stacks.size(), slots))
	for index in _stacks.size():
		var stack := _stacks.stack_at(index)
		if not stack.is_empty():
			shown[index] = [stack["item"], int(stack["amount"]), index]
	return shown


## Título do lado da caixa no painel.
func get_inside_title() -> String:
	return tr(get_text_prefix() + "_INSIDE_TITLE").format({"current": get_used_slots(), "max": slots})


## Quantas unidades de `item` ainda cabem.
func get_room_for(item: ItemData) -> int:
	return _get_stacks().room_for(item)


## Começo das chaves de aviso e de texto desta caixa em texts.csv ("FRIDGE", "FEEDER").
func get_text_prefix() -> String:
	return ""


func get_total() -> int:
	var total := 0
	for index in _stacks.size():
		total += int(_stacks.stack_at(index).get("amount", 0))
	return total


func get_amount(item: ItemData) -> int:
	return _stacks.get_amount(item)


## Só quem hospeda: este computador está com a tela aberta?
func is_open_by(peer_id: int) -> bool:
	return _viewers.has(peer_id)


## Só quem hospeda (o Interactor confere a distância): manda abrir o painel no computador
## de quem apertou E.
func interact(player: Player) -> void:
	if player == null or player.health.is_dead() or not multiplayer.is_server():
		return
	var peer := player.get_multiplayer_authority()
	var is_local := peer == multiplayer.get_unique_id()
	if not is_local and not peer in multiplayer.get_peers():
		return
	if not _viewers.has(peer):
		if _viewers.size() >= MAX_VIEWERS:
			_reply(peer, "NOT_NOW")
			return
		_viewers.append(peer)
	if is_local:
		open_here()
	else:
		_receive_open.rpc_id(peer)


@rpc("authority", "call_remote", "reliable")
func _receive_open() -> void:
	if multiplayer.get_remote_sender_id() == 1:
		open_here()


func open_here() -> void:
	get_tree().call_group(PANEL_GROUP, "open_for", self)


## O painel fechou (ou nem abriu): este computador deixa de poder mover.
@rpc("any_peer", "call_local", "reliable")
func request_close() -> void:
	if multiplayer.is_server():
		_viewers.erase(_get_sender())


## Pedido do jogador para guardar ou tirar; `slot` é o lugar de onde sai (-1 = qualquer). O
## pedido é dado de fora: tudo é conferido aqui (quem, distância, item, quantidade, lugar e
## espaço), e a troca é um passo só.
@rpc("any_peer", "call_local", "reliable")
func request_move(id: String, amount: int, into_box: bool, slot: int = -1) -> void:
	if not multiplayer.is_server():
		return
	var sender := _get_sender()
	var player := _check_viewer(sender)
	if player == null:
		return
	if amount < 1 or amount > MAX_REQUEST_AMOUNT or id.length() > MAX_ID_LENGTH:
		print("[storage] pedido descartado de %d: fora da faixa (quantidade %d)" % [sender, amount])
		return
	var item := Catalog.find_item(StringName(id))
	# Para dentro, só o que a caixa aceita. Para fora, o que estiver guardado (inclusive o que apodreceu).
	if item == null or (into_box and not can_store(item)):
		print("[storage] pedido descartado de %d: item não aceito" % sender)
		return
	if into_box:
		_put(player, item, amount, slot, sender)
	else:
		_take(player, item, amount, slot)


## Pedido de arrastar uma pilha dentro da caixa (mover, juntar, trocar, dividir).
@rpc("any_peer", "call_local", "reliable")
func request_arrange(from: int, to: int, amount: int) -> void:
	if not multiplayer.is_server() or _check_viewer(_get_sender()) == null:
		return
	if to < slots and _get_stacks().arrange(from, to, amount):
		_sync()


## Pedido de organizar a caixa; só de quem está com ela aberta.
@rpc("any_peer", "call_local", "reliable")
func request_organize(mode: int, locale: String) -> void:
	if not multiplayer.is_server() or _check_viewer(_get_sender()) == null:
		return
	if not ItemSort.is_valid_request(mode, locale):
		print("[storage] pedido de organizar fora da faixa descartado")
		return
	if _get_stacks().organize(mode as ItemSort.Mode, locale):
		_sync()


func _check_viewer(sender: int) -> Player:
	var player := _check_user(sender)
	if player != null and not _viewers.has(sender):
		_reply(sender, "NOT_NOW")
		return null
	return player


func _put(player: Player, item: ItemData, amount: int, slot: int, sender: int) -> void:
	var from_slot: Dictionary = player.inventory.get_slot_stack(slot)
	var have := int(from_slot.get("amount", 0)) if from_slot.get("item") == item \
			else player.inventory.get_amount(item)
	var count := mini(mini(amount, have), get_room_for(item))
	if count <= 0:
		if have > 0:
			_reply(sender, "FULL")
		return
	for portion: Array in player.inventory.take_portions(item, count, slot):
		_stacks.add(item, portion[0], portion[1])
	_sync()


func _take(player: Player, item: ItemData, amount: int, slot: int) -> void:
	var from_slot := _stacks.stack_at(slot)
	var from_here: bool = from_slot.get("item") == item
	var wanted := mini(amount, int(from_slot["amount"]) if from_here else get_amount(item))
	var count := mini(wanted, player.inventory.get_room_for(item))
	# Sem espaço, o que não cabe fica na caixa.
	if count < wanted:
		player.inventory.reject(item)
	if count <= 0:
		return
	var portions := _stacks.take_at(slot, count) if from_here else _stacks.take(item, count)
	for portion: Array in portions:
		player.inventory.add_item(item, portion[0], portion[1])
	_sync()


func _on_peer_left(peer_id: int) -> void:
	_viewers.erase(peer_id)


## As pilhas, com os lugares da cena (o export só está certo depois de instanciada).
func _get_stacks() -> ItemStacks:
	_stacks.slot_count = slots
	return _stacks


## Só quem hospeda: o conteúdo mudou.
func _sync() -> void:
	layout = _stacks.get_layout(false)
	if is_node_ready():
		_refresh()


func _check_user(sender: int) -> Player:
	for player: Player in get_tree().get_nodes_in_group(Player.PLAYERS_GROUP):
		if player.get_multiplayer_authority() != sender:
			continue
		if not player.health.is_dead() and player.is_near(self):
			return player
		break
	_reply(sender, "NOT_NOW")
	return null


func _get_sender() -> int:
	var sender := multiplayer.get_remote_sender_id()
	return multiplayer.get_unique_id() if sender == 0 else sender


## `what`: FULL ou NOT_NOW.
func _reply(peer_id: int, what: String) -> void:
	var text_key := "NOTICE_%s_%s" % [get_text_prefix(), what]
	if peer_id == multiplayer.get_unique_id():
		notice.emit(text_key)
	elif peer_id in multiplayer.get_peers():
		_receive_notice.rpc_id(peer_id, text_key)


@rpc("authority", "call_remote", "reliable")
func _receive_notice(text_key: String) -> void:
	if multiplayer.get_remote_sender_id() == 1 and text_key.begins_with("NOTICE_%s_" % get_text_prefix()):
		notice.emit(text_key)


## O que está guardado, como {id: quantidade}, para cair no chão se a caixa quebrar.
func get_drop_contents() -> Dictionary:
	return stock


## As pilhas de get_drop_contents, com o tempo de estrago de cada.
func get_drop_stacks() -> Array:
	return _stacks.to_data().filter(func(entry: Dictionary) -> bool: return not entry.is_empty())


func get_save_data() -> Dictionary:
	return {"stock": stock, "slots": _get_stacks().to_data()}


## Dado de fora (save): só o que a caixa aceita e o que isso vira ao estragar. Save antigo (só
## totais) vira pilhas; nada se perde, o que passar dos lugares fica excedente. Sem aviso.
func load_save_data(data: Dictionary) -> void:
	var allow := func(item: ItemData) -> bool: return can_store(item) or SpoilRules.is_rotten_form(item)
	var stacks := _get_stacks()
	if data.get("slots") is Array:
		stacks.load_data(data["slots"], allow)
	else:
		var saved_left: Variant = data.get("left")
		var old_left := func(item: ItemData) -> float:
			var value: Variant = (saved_left as Dictionary).get(String(item.id)) if saved_left is Dictionary else null
			return float(value) if value is float or value is int else SpoilRules.legacy_left(item)
		stacks.load_totals(data.get("stock"), data.get("stock_old"), old_left, allow)
	_sync()


func _refresh() -> void:
	_update_visual()
	changed.emit()
	prompt_changed.emit()


func _update_visual() -> void:
	if _count_label != null:
		_count_label.text = "%d/%d" % [get_used_slots(), slots]
