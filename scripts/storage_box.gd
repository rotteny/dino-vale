class_name StorageBox
extends Interactable
## Caixa de guardar no mundo (geladeira, comedouro, baú e armário): estoque, estrago
## (SpoilStore), pedidos de pôr e tirar pelo painel (StoragePanel) e save.
##
## Só quem hospeda decide. Os outros recebem só o estoque.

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

## Unidades que cabem (de todos os itens juntos).
@export var capacity: int = 60
## Quantas vezes mais devagar estraga.
@export var slowdown: float = 1.0

## Estoque {id: quantidade}. Só quem hospeda altera; a cada mudança vira um dicionário novo,
## para a rede perceber e enviar.
var stock: Dictionary = {}
## Quantas unidades de cada item são velhas (só no host; veja SpoilRules).
var stock_old: Dictionary = {}

## Só no host: o relógio de dentro.
var _spoil := SpoilStore.new()
## Só no host: quem está com a caixa aberta (ids de par). Só esses movem item.
var _viewers: Array[int] = []

@onready var _count_label: Label3D = $CountLabel


func _ready() -> void:
	$StateSync.delta_synchronized.connect(_refresh)
	set_physics_process(multiplayer.is_server())
	if multiplayer.is_server():
		multiplayer.peer_disconnected.connect(_on_peer_left)
	_refresh()


func _physics_process(delta: float) -> void:
	tick(delta)


## Só quem hospeda: anda o estrago de dentro. Público para os testes não esperarem quadros.
func tick(delta: float) -> void:
	if not multiplayer.is_server():
		return
	_spoil.factor = slowdown
	var clock := SpoilStore.find_clock(get_tree())
	for id: String in stock.keys():
		var item := Catalog.find_item(StringName(id))
		if item == null or not item.is_perishable():
			continue
		for i in _spoil.advance(item, delta, clock):
			_turn(item)


## O que a caixa aceita que entre (cada subclasse diz).
func can_store(_item: ItemData) -> bool:
	return false


## Lugares fixos na grade (0 = sem limite de pilhas, só o de unidades).
func get_slot_count() -> int:
	return 0


## As pilhas mostradas na grade: [item, quantidade], na ordem do Catalog.
func get_stacks() -> Array:
	var stacks: Array = []
	for item in Catalog.get_items():
		var amount := get_amount(item)
		if amount > 0:
			stacks.append([item, amount])
	return stacks


## Título do lado da caixa no painel.
func get_inside_title() -> String:
	return tr(get_text_prefix() + "_INSIDE_TITLE").format({"current": get_total(), "max": capacity})


## Quantas unidades de `item` ainda cabem, dado o conteúdo `amounts` ({id: quantidade}).
func get_room_in(amounts: Dictionary, _item: ItemData) -> int:
	var total := 0
	for id: String in amounts:
		total += int(amounts[id])
	return maxi(0, capacity - total)


## Começo das chaves de aviso e de texto desta caixa em texts.csv ("FRIDGE", "FEEDER").
func get_text_prefix() -> String:
	return ""


func get_total() -> int:
	var total := 0
	for id: String in stock:
		total += int(stock[id])
	return total


func get_amount(item: ItemData) -> int:
	return int(stock.get(String(item.id), 0))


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


## Pedido do jogador para guardar ou tirar. O pedido é dado de fora: tudo é conferido aqui
## (quem, distância, item, quantidade e espaço), e a troca é um passo só.
@rpc("any_peer", "call_local", "reliable")
func request_move(id: String, amount: int, into_box: bool) -> void:
	if not multiplayer.is_server():
		return
	var sender := _get_sender()
	var player := _check_user(sender)
	if player == null:
		return
	if not _viewers.has(sender):
		_reply(sender, "NOT_NOW")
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
		_put(player, item, amount, sender)
	else:
		_take(player, item, amount)
	_refresh()


func _put(player: Player, item: ItemData, amount: int, sender: int) -> void:
	var have := player.inventory.get_amount(item)
	var count := mini(mini(amount, have), get_room_in(stock, item))
	if count <= 0:
		if have > 0:
			_reply(sender, "FULL")
		return
	var old_part := mini(player.inventory.get_old_amount(item), count)
	var had := get_amount(item) > 0
	var cost: Dictionary[ItemData, int] = {item: count}
	if not player.inventory.spend(cost):
		return
	var id := String(item.id)
	var new_stock := stock.duplicate()
	var new_old := stock_old.duplicate()
	var rotted := 0
	if item.is_perishable():
		_spoil.factor = slowdown
		var aged := _spoil.put(item, count, old_part, had, SpoilStore.find_clock(get_tree()))
		rotted = aged.x
		SpoilRules.add_fresh(new_stock, String(item.spoils_into.id), aged.x)
		SpoilRules.add_fresh(new_stock, id, aged.y + aged.z)
		if aged.y > 0:
			new_old[id] = SpoilRules.old_of(new_stock, new_old, id) + aged.y
	else:
		SpoilRules.add_fresh(new_stock, id, count)
	stock = new_stock
	stock_old = new_old
	if rotted > 0:
		_reply(sender, "SPOILED")


func _take(player: Player, item: ItemData, amount: int) -> void:
	var id := String(item.id)
	var count := mini(mini(amount, get_amount(item)), player.inventory.get_room_for(item))
	if count <= 0:
		return
	var new_stock := stock.duplicate()
	var new_old := stock_old.duplicate()
	var old_part := mini(SpoilRules.old_of(new_stock, new_old, id), count)
	SpoilRules.take(new_stock, new_old, id, count)
	if not item.is_perishable():
		player.inventory.add_item(item, count)
	else:
		var aged := _spoil.leave(item, count, old_part, SpoilStore.find_clock(get_tree()))
		var rotted := aged.x - player.inventory.add_item(item.spoils_into, aged.x)
		# A comida estragada que não couber na mochila fica na caixa.
		SpoilRules.add_fresh(new_stock, String(item.spoils_into.id), rotted)
		player.inventory.add_item_split(item, aged.y + aged.z, aged.y)
		if aged.x > 0:
			_reply(player.get_multiplayer_authority(), "SPOILED")
	stock = new_stock
	stock_old = new_old


func _on_peer_left(peer_id: int) -> void:
	_viewers.erase(peer_id)


func _turn(item: ItemData) -> void:
	var new_stock := stock.duplicate()
	var new_old := stock_old.duplicate()
	SpoilRules.turn(new_stock, new_old, String(item.id), String(item.spoils_into.id))
	stock = new_stock
	stock_old = new_old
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


## `what`: FULL, NOT_NOW ou SPOILED.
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
	return stock.duplicate()


## Quantas das unidades de get_drop_contents já são velhas.
func get_drop_old() -> Dictionary:
	return stock_old.duplicate()


func get_save_data() -> Dictionary:
	return {"stock": stock, "stock_old": stock_old, "left": _spoil.get_left_data(), "debt": _spoil.get_debt_data()}


## Dado de fora (save): só o que a caixa aceita e o que isso vira ao estragar, dentro da
## capacidade. Não dispara aviso nenhum.
func load_save_data(data: Dictionary) -> void:
	var loaded := {}
	var saved_stock := _read_dictionary(data.get("stock"))
	for id: String in saved_stock:
		var item := Catalog.find_item(StringName(id))
		if item == null or not (can_store(item) or SpoilStore.is_rotten_form(item)):
			continue
		var count := clampi(DinoGenes.to_int(saved_stock[id], 0), 0, _get_load_room(loaded, item))
		if count > 0:
			# Chave pelo id atual: um item antigo (ovo de Comp) soma no que o substituiu.
			var key := String(item.id)
			loaded[key] = int(loaded.get(key, 0)) + count
	stock = loaded
	stock_old = SpoilRules.sanitize(loaded, _read_dictionary(data.get("stock_old")))
	_spoil.load_data(data.get("left"), data.get("debt"))
	_refresh()


## Quanto do save ainda entra. O estrago pode abrir uma pilha a mais do que os lugares, por isso
## cada caixa pode ser mais folgada ao carregar.
func _get_load_room(loaded: Dictionary, item: ItemData) -> int:
	return get_room_in(loaded, item)


func _read_dictionary(value: Variant) -> Dictionary:
	var result := {}
	if value is Dictionary:
		for key: Variant in value:
			result[str(key)] = (value as Dictionary)[key]
	return result


func _refresh() -> void:
	_update_visual()
	changed.emit()
	prompt_changed.emit()


func _update_visual() -> void:
	_count_label.text = "%d/%d" % [get_total(), capacity]
