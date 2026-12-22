class_name Fridge
extends Interactable
## Geladeira: guarda só o que estraga (carne, frutas, legumes e cozido). Dentro dela o relógio de estrago
## anda a 1/`slowdown` (regra do autor: dura 5x mais). O jogador põe e tira por um painel
## (FridgePanel); nenhum dino come dela.
##
## O estrago segue a regra de duas gerações do resto do jogo (SpoilRules: frescas e velhas),
## com um relógio próprio por item. Ele começa na mesma fase do relógio global quando a
## geladeira está sem o item. Ao pôr ou tirar, a fase de dentro e a de fora podem diferir:
## a diferença (em épocas) vai somando numa conta por item e, quando passa de meia unidade,
## uma unidade envelhece um passo. Assim tirar nunca rejuvenesce e o progresso se mantém.
##
## Só quem hospeda decide. Os outros recebem só o estoque.

## Aviso ou recusa para o jogador (chave de texts.csv).
signal notice(text_key: String)
## O estoque mudou (nos dois lados).
signal changed

const GROUP: StringName = &"fridges"
## Os painéis abertos neste computador ouvem este grupo (`open_for`).
const PANEL_GROUP: StringName = &"fridge_panels"
## Maior quantidade aceita em um pedido. Acima disso o pedido é descartado.
const MAX_REQUEST_AMOUNT: int = 1000
const MAX_ID_LENGTH: int = 32

## Unidades que cabem (de todos os itens juntos).
@export var capacity: int = 60
## Quantas vezes mais devagar estraga.
@export var slowdown: float = 5.0

## Estoque {id: quantidade}. Só quem hospeda altera; a cada mudança vira um dicionário novo,
## para a rede perceber e enviar.
var stock: Dictionary = {}
## Quantas unidades de cada item são velhas (só no host; veja SpoilRules).
var stock_old: Dictionary = {}

## Só no host: segundos (no ritmo normal) que faltam para a virada de cada item guardado.
var _left: Dictionary = {}
## Só no host: diferença de fase ainda não cobrada, por item, em épocas.
var _debt: Dictionary = {}

@onready var _count_label: Label3D = $CountLabel


func _ready() -> void:
	add_to_group(GROUP)
	$StateSync.delta_synchronized.connect(_refresh)
	set_physics_process(multiplayer.is_server())
	_refresh()


func _physics_process(delta: float) -> void:
	tick(delta)


## Só quem hospeda: anda o estrago de dentro. Público para os testes não esperarem quadros.
func tick(delta: float) -> void:
	if not multiplayer.is_server() or delta <= 0.0 or not is_finite(delta) or slowdown <= 0.0:
		return
	var clock := _get_clock()
	var speed := clock.speed_mult if clock != null else 1.0
	if speed <= 0.0:
		return
	for id: String in stock.keys():
		var item := Catalog.find_item(StringName(id))
		if item == null or not item.is_perishable():
			continue
		var left := _get_left(item) - delta * speed / slowdown
		while left <= 0.0:
			left += item.spoil_epoch_seconds
			_turn(item)
		_left[id] = left


## O que a geladeira aceita: só perecível (ovo não é comida e tem regra própria, a integridade).
static func accepts(item: ItemData) -> bool:
	return item != null and item.is_perishable() and not item.is_egg()


func get_total() -> int:
	var total := 0
	for id: String in stock:
		total += int(stock[id])
	return total


func get_amount(item: ItemData) -> int:
	return int(stock.get(String(item.id), 0))


func get_prompt() -> String:
	return tr("PROMPT_FRIDGE").format({"count": get_total(), "capacity": capacity})


## Só quem hospeda (o Interactor confere a distância): manda abrir o painel no computador
## de quem apertou E.
func interact(player: Player) -> void:
	if player == null or player.health.is_dead():
		return
	var peer := player.get_multiplayer_authority()
	if peer == multiplayer.get_unique_id():
		open_here()
	elif peer in multiplayer.get_peers():
		_receive_open.rpc_id(peer)


@rpc("authority", "call_remote", "reliable")
func _receive_open() -> void:
	if multiplayer.get_remote_sender_id() == 1:
		open_here()


func open_here() -> void:
	get_tree().call_group(PANEL_GROUP, "open_for", self)


## Pedido do jogador para guardar ou tirar. O pedido é dado de fora: tudo é conferido aqui
## (quem, distância, item, quantidade e espaço), e a troca é um passo só.
@rpc("any_peer", "call_local", "reliable")
func request_move(id: String, amount: int, into_fridge: bool) -> void:
	if not multiplayer.is_server():
		return
	var sender := _get_sender()
	var player := _check_user(sender)
	if player == null:
		return
	if amount < 1 or amount > MAX_REQUEST_AMOUNT or id.length() > MAX_ID_LENGTH:
		print("[fridge] pedido descartado de %d: fora da faixa (quantidade %d)" % [sender, amount])
		return
	var item := Catalog.find_item(StringName(id))
	# Para dentro, só perecível. Para fora, o que estiver guardado (inclusive o que apodreceu).
	if item == null or (into_fridge and not accepts(item)):
		print("[fridge] pedido descartado de %d: item não aceito" % sender)
		return
	if into_fridge:
		_put(player, item, amount, sender)
	else:
		_take(player, item, amount)
	_refresh()


func _put(player: Player, item: ItemData, amount: int, sender: int) -> void:
	var have := player.inventory.get_amount(item)
	var count := mini(mini(amount, have), capacity - get_total())
	if count <= 0:
		if have > 0:
			_reply(sender, "NOTICE_FRIDGE_FULL")
		return
	var old_part := mini(player.inventory.get_old_amount(item), count)
	var cost: Dictionary[ItemData, int] = {item: count}
	if not player.inventory.spend(cost):
		return
	var id := String(item.id)
	var diff := 0.0
	if get_amount(item) <= 0:
		# Geladeira sem o item: o relógio de dentro começa na fase do relógio global.
		_left[id] = _outside_left(item)
	else:
		diff = (_get_left(item) - _outside_left(item)) / item.spoil_epoch_seconds
	var aged := _age(item, count, old_part, diff)
	var new_stock := stock.duplicate()
	var new_old := stock_old.duplicate()
	SpoilRules.add_fresh(new_stock, String(item.spoils_into.id), aged.x)
	SpoilRules.add_fresh(new_stock, id, aged.y + aged.z)
	if aged.y > 0:
		new_old[id] = SpoilRules.old_of(new_stock, new_old, id) + aged.y
	stock = new_stock
	stock_old = new_old
	if aged.x > 0:
		_reply(sender, "NOTICE_FRIDGE_SPOILED")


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
		var diff := (_outside_left(item) - _get_left(item)) / item.spoil_epoch_seconds
		var aged := _age(item, count, old_part, diff)
		var rotted := aged.x - player.inventory.add_item(item.spoils_into, aged.x)
		# A carne podre que não couber na mochila fica na geladeira.
		SpoilRules.add_fresh(new_stock, String(item.spoils_into.id), rotted)
		player.inventory.add_item_split(item, aged.y + aged.z, aged.y)
		if aged.x > 0:
			_reply(player.get_multiplayer_authority(), "NOTICE_FRIDGE_SPOILED")
	stock = new_stock
	stock_old = new_old


## Cobra a diferença de fase de `count` unidades (`old_part` delas velhas) que mudam de lugar.
## Devolve (podres, velhas, frescas). `diff` é quantas épocas cada unidade tem a mais do que o
## destino mostra; negativo fica de crédito. Nunca rejuvenesce.
func _age(item: ItemData, count: int, old_part: int, diff: float) -> Vector3i:
	var id := String(item.id)
	var debt := float(_debt.get(id, 0.0)) + diff * count
	var steps := clampi(floori(debt + 0.5), 0, count)
	_debt[id] = clampf(debt - steps, -1.0, 1.0)
	# A velha primeiro, como no consumo.
	var rotted := mini(steps, old_part)
	var fresh := count - old_part
	var turned := mini(steps - rotted, fresh)
	return Vector3i(rotted, old_part - rotted + turned, fresh - turned)


func _turn(item: ItemData) -> void:
	var new_stock := stock.duplicate()
	var new_old := stock_old.duplicate()
	SpoilRules.turn(new_stock, new_old, String(item.id), String(item.spoils_into.id))
	stock = new_stock
	stock_old = new_old
	_refresh()


func _get_left(item: ItemData) -> float:
	return float(_left.get(String(item.id), _outside_left(item)))


## Segundos até a virada do item fora da geladeira (relógio global).
func _outside_left(item: ItemData) -> float:
	var clock := _get_clock()
	return clock.get_left(item) if clock != null else item.spoil_epoch_seconds


func _get_clock() -> SpoilClock:
	return get_tree().get_first_node_in_group(SpoilClock.NODE_GROUP) as SpoilClock


func _check_user(sender: int) -> Player:
	for player: Player in get_tree().get_nodes_in_group(Player.PLAYERS_GROUP):
		if player.get_multiplayer_authority() != sender:
			continue
		if not player.health.is_dead() and player.is_near(self):
			return player
		break
	_reply(sender, "NOTICE_FRIDGE_NOT_NOW")
	return null


func _get_sender() -> int:
	var sender := multiplayer.get_remote_sender_id()
	return multiplayer.get_unique_id() if sender == 0 else sender


func _reply(peer_id: int, text_key: String) -> void:
	if peer_id == multiplayer.get_unique_id():
		notice.emit(text_key)
	elif peer_id in multiplayer.get_peers():
		_receive_notice.rpc_id(peer_id, text_key)


@rpc("authority", "call_remote", "reliable")
func _receive_notice(text_key: String) -> void:
	if multiplayer.get_remote_sender_id() == 1 and text_key.begins_with("NOTICE_FRIDGE_"):
		notice.emit(text_key)


## O que está guardado, como {id: quantidade}, para cair no chão se a geladeira quebrar.
func get_drop_contents() -> Dictionary:
	return stock.duplicate()


func get_save_data() -> Dictionary:
	return {"stock": stock, "stock_old": stock_old, "left": _left, "debt": _debt}


## Dado de fora (save): só perecível e o que ele vira ao estragar, dentro da capacidade.
## Não dispara aviso nenhum.
func load_save_data(data: Dictionary) -> void:
	var loaded := {}
	var room := capacity
	var saved_stock := _read_dictionary(data.get("stock"))
	for id: String in saved_stock:
		var item := Catalog.find_item(StringName(id))
		if item == null or not (accepts(item) or _is_rotten_form(item)):
			continue
		var count := clampi(DinoGenes.to_int(saved_stock[id], 0), 0, room)
		if count > 0:
			loaded[id] = count
			room -= count
	stock = loaded
	stock_old = SpoilRules.sanitize(loaded, _read_dictionary(data.get("stock_old")))
	_left.clear()
	_debt.clear()
	var saved_left := _read_dictionary(data.get("left"))
	var saved_debt := _read_dictionary(data.get("debt"))
	for item in Catalog.get_items():
		if not accepts(item):
			continue
		var id := String(item.id)
		var left := _read_float(saved_left.get(id))
		if left > 0.0:
			_left[id] = minf(left, item.spoil_epoch_seconds)
		if saved_debt.has(id):
			_debt[id] = clampf(_read_float(saved_debt[id]), -1.0, 1.0)
	_refresh()


func _read_dictionary(value: Variant) -> Dictionary:
	var result := {}
	if value is Dictionary:
		for key: Variant in value:
			result[str(key)] = (value as Dictionary)[key]
	return result


func _read_float(value: Variant) -> float:
	if not (value is float or value is int) or not is_finite(float(value)):
		return 0.0
	return float(value)


## É o resultado do estrago de algum perecível (carne podre)?
func _is_rotten_form(item: ItemData) -> bool:
	for other in Catalog.get_items():
		if other.is_perishable() and other.spoils_into == item:
			return true
	return false


func _refresh() -> void:
	_count_label.text = "%d/%d" % [get_total(), capacity]
	changed.emit()
	prompt_changed.emit()
