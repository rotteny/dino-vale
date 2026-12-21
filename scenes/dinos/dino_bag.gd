class_name DinoBag
extends Node
## Bolsa de carga de um dino (o Parasauro): guarda frutas e carne crua, limitada
## pelo peso. O dono põe e tira por um painel; o próprio dino enche (Forager) e
## esvazia (Caretaker, que alimenta filhotes).
##
## Só quem hospeda decide: dono, distância, tipo de item, quantidade e peso. Os
## outros computadores guardam uma cópia só enquanto o painel está aberto (o host
## manda o conteúdo a quem abriu). O pedido do cliente é dado não confiável.
## Mover item é uma troca no mesmo instante (gasta de um lado e soma no outro),
## então nada duplica nem se perde. O conteúdo vai no save do dino e, com ele
## morto, sai junto com o saque do corpo (Dino.harvest).

## O conteúdo mudou (nos dois lados).
signal changed
## O host aceitou o pedido de abrir (só em quem pediu).
signal opened
## Aviso ou recusa para o jogador: chave de texts.csv.
signal notice(text_key: String)

## Maior quantidade aceita em um pedido. Acima disso o pedido é descartado.
const MAX_REQUEST_AMOUNT: int = 1000
## Quantos computadores podem ter o painel aberto ao mesmo tempo.
const MAX_VIEWERS: int = 16
## Folga contra erro de arredondamento do peso, em kg.
const WEIGHT_SLACK: float = 0.001
## Limite de quantidade de um item que um save ou a rede pode trazer.
const MAX_STORED: int = 100000

var dino: Dino

var _items: Dictionary[ItemData, int] = {}
## Quem hospeda: computadores que estão com o painel aberto (ids de par).
var _viewers: Array[int] = []
## Nos outros computadores: a capacidade que o host informou.
var _net_capacity: float = 0.0


func _ready() -> void:
	dino = get_parent() as Dino
	if multiplayer.is_server():
		multiplayer.peer_disconnected.connect(_on_peer_left)


## Capacidade em kg: base da espécie e +bag_per_point por ponto de Carga.
## Quem não hospeda usa o valor que o host mandou.
func get_capacity() -> float:
	if dino == null or dino.species == null or dino.species.bag_capacity <= 0.0:
		return 0.0
	if not multiplayer.is_server():
		return _net_capacity
	return _compute_capacity()


func _compute_capacity() -> float:
	var points := clampi(dino.genes.get_points(DinoGenes.Attribute.CARRY), 0, DinoGenes.MAX_LEVEL)
	return dino.species.bag_capacity * (1.0 + dino.species.bag_per_point * points)


func is_allowed(item: ItemData) -> bool:
	return item != null and dino != null and dino.species.bag_items.has(item)


func get_amount(item: ItemData) -> int:
	return _items.get(item, 0)


func get_items() -> Dictionary[ItemData, int]:
	return _items.duplicate()


func is_empty() -> bool:
	return _items.is_empty()


func get_weight() -> float:
	var total := 0.0
	for item in _items:
		total += item.weight * _items[item]
	return total


## Peso só das frutas (o Forager para de colher na metade da capacidade).
func get_fruit_weight() -> float:
	var total := 0.0
	for item in _items:
		if item.is_fruit:
			total += item.weight * _items[item]
	return total


## Quantas unidades do item ainda cabem.
func get_room_for(item: ItemData) -> int:
	if item == null or not is_allowed(item):
		return 0
	if item.weight <= 0.0:
		return MAX_STORED
	return maxi(0, floori((get_capacity() - get_weight()) / item.weight + WEIGHT_SLACK))


## Só quem hospeda. Guarda o que couber e devolve quantas unidades entraram.
func add(item: ItemData, amount: int) -> int:
	if not multiplayer.is_server():
		return 0
	var accepted := clampi(mini(amount, get_room_for(item)), 0, MAX_STORED)
	if accepted > 0:
		_items[item] = get_amount(item) + accepted
		_announce()
	return accepted


## Só quem hospeda. Tira o que houver e devolve quantas unidades saíram.
func remove(item: ItemData, amount: int) -> int:
	if not multiplayer.is_server() or item == null:
		return 0
	var taken := clampi(mini(amount, get_amount(item)), 0, MAX_STORED)
	if taken > 0:
		_items[item] -= taken
		if _items[item] <= 0:
			_items.erase(item)
		_announce()
	return taken


## Só quem hospeda. Passa tudo o que couber para o inventário (saque do corpo).
func drain_to(inventory: Inventory) -> void:
	for item: ItemData in get_items():
		var got := inventory.add_item(item, get_amount(item))
		remove(item, got)


## Motivo (chave de aviso) pelo qual o jogador não pode mexer na bolsa agora, ou
## vazio se pode. Roda no host, a cada pedido.
func check_access(player: Player) -> String:
	if player == null or player.health.is_dead() or dino == null:
		return "NOTICE_BAG_NOT_NOW"
	if dino.species.bag_capacity <= 0.0 or dino.health.is_dead() or not dino.taming.is_tamed():
		return "NOTICE_BAG_NOT_NOW"
	if not dino.taming.is_owned_by(player):
		return "NOTICE_BAG_NOT_OWNER"
	if not dino.is_adult():
		return "NOTICE_BAG_TOO_YOUNG"
	if dino.taming.is_asleep() or dino.get_state() in [Dino.State.MOUNTED, Dino.State.UNCONSCIOUS, Dino.State.DEAD]:
		return "NOTICE_BAG_NOT_NOW"
	if player.rider.is_mounted():
		return "NOTICE_BAG_NOT_NOW"
	if not player.is_near(dino):
		return "NOTICE_BAG_TOO_FAR"
	return ""


## Pedido do jogador para abrir o painel. O host confere e manda o conteúdo.
@rpc("any_peer", "call_local", "reliable")
func request_open() -> void:
	if not multiplayer.is_server():
		return
	var sender := _get_sender()
	var reason := check_access(_find_player(sender))
	if not reason.is_empty():
		_reply(sender, reason)
		return
	if not _viewers.has(sender):
		_prune_viewers()
		if _viewers.size() >= MAX_VIEWERS:
			_reply(sender, "NOTICE_BAG_NOT_NOW")
			return
		_viewers.append(sender)
	_send_contents(sender, true)


@rpc("any_peer", "call_local", "reliable")
func request_close() -> void:
	if multiplayer.is_server():
		_viewers.erase(_get_sender())


## Pedido de pôr (into_bag) ou tirar um item. Tudo é conferido aqui: dono, distância,
## item, quantidade e peso. O item viaja pelo id, que é dado de fora.
@rpc("any_peer", "call_local", "reliable")
func request_move(item_id: String, amount: int, into_bag: bool) -> void:
	if not multiplayer.is_server():
		return
	var sender := _get_sender()
	var player := _find_player(sender)
	var reason := check_access(player)
	if not reason.is_empty():
		_reply(sender, reason)
		return
	if amount < 1 or amount > MAX_REQUEST_AMOUNT or item_id.length() > 64:
		print("[bag] pedido descartado de %d: fora da faixa (quantidade %d, id com %d letras)" % [sender, amount, item_id.length()])
		return
	var item := Catalog.find_item(StringName(item_id))
	if item == null or not is_allowed(item):
		_reply(sender, "NOTICE_BAG_WRONG_ITEM")
		return
	if into_bag:
		_put(player, item, amount, sender)
	else:
		_take(player, item, amount)


func _put(player: Player, item: ItemData, amount: int, sender: int) -> void:
	var count := mini(amount, player.inventory.get_amount(item))
	if count <= 0:
		return
	count = mini(count, get_room_for(item))
	if count <= 0:
		_reply(sender, "NOTICE_BAG_FULL")
		return
	var cost: Dictionary[ItemData, int] = {item: count}
	if player.inventory.spend(cost):
		add(item, count)


func _take(player: Player, item: ItemData, amount: int) -> void:
	var count := mini(amount, get_amount(item))
	if count <= 0:
		return
	# Inventário cheio: só sai o que cabe, o resto fica na bolsa (e o dono é avisado do peso).
	remove(item, player.inventory.add_item(item, count))


func _get_sender() -> int:
	var sender := multiplayer.get_remote_sender_id()
	return multiplayer.get_unique_id() if sender == 0 else sender


func _find_player(peer_id: int) -> Player:
	for player: Player in get_tree().get_nodes_in_group(Player.PLAYERS_GROUP):
		if player.get_multiplayer_authority() == peer_id:
			return player
	return null


func _prune_viewers() -> void:
	var alive := multiplayer.get_peers()
	var kept: Array[int] = []
	for peer in _viewers:
		if peer == multiplayer.get_unique_id() or peer in alive:
			kept.append(peer)
	_viewers = kept


## Avisa quem mexe: no próprio host é direto, nos outros vai pela rede.
func _reply(peer_id: int, text_key: String) -> void:
	if peer_id == multiplayer.get_unique_id():
		notice.emit(text_key)
	else:
		_receive_notice.rpc_id(peer_id, text_key)


## O conteúdo mudou: cada computador com o painel aberto recebe uma cópia.
func _announce() -> void:
	changed.emit()
	if not multiplayer.is_server():
		return
	_prune_viewers()
	for peer in _viewers:
		_send_contents(peer, false)


func _send_contents(peer_id: int, grant: bool) -> void:
	if peer_id == multiplayer.get_unique_id():
		if grant:
			opened.emit()
		return
	var amounts: Dictionary = {}
	for item in _items:
		amounts[String(item.id)] = _items[item]
	_receive_contents.rpc_id(peer_id, amounts, get_capacity(), grant)


@rpc("authority", "call_local", "reliable")
func _receive_contents(amounts: Dictionary, capacity: float, grant: bool) -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1] or multiplayer.is_server():
		return
	_net_capacity = clampf(capacity, 0.0, 100000.0) if is_finite(capacity) else 0.0
	_items.clear()
	for id: Variant in amounts:
		var item := Catalog.find_item(StringName(str(id)))
		if item != null and is_allowed(item):
			_items[item] = clampi(DinoGenes.to_int(amounts[id], 0), 0, MAX_STORED)
	changed.emit()
	if grant:
		opened.emit()


@rpc("authority", "call_local", "reliable")
func _receive_notice(text_key: String) -> void:
	if multiplayer.get_remote_sender_id() in [0, 1] and text_key.begins_with("NOTICE_BAG_"):
		notice.emit(text_key)


## Só nos computadores que não hospedam: esquece a cópia quando o painel fecha.
func forget_contents() -> void:
	if not multiplayer.is_server():
		_items.clear()


## {id: quantidade}, para o save.
func get_save_data() -> Dictionary:
	var data := {}
	for item: ItemData in _items:
		data[String(item.id)] = _items[item]
	return data


## Devolve o conteúdo do save. Dado de fora: ignora item desconhecido ou que a
## espécie não aceita, quantidade inválida, e corta o que passar da capacidade.
## Roda depois de os genes estarem prontos (a capacidade depende da Carga).
func load_save_data(data: Variant) -> void:
	_items.clear()
	if data is Dictionary:
		for id: Variant in data:
			if not (id is String or id is StringName):
				continue
			var item := Catalog.find_item(StringName(id))
			if not is_allowed(item):
				continue
			var amount := mini(DinoGenes.to_int(data[id], 0), MAX_STORED)
			amount = mini(amount, get_room_for(item))
			if amount > 0:
				_items[item] = amount
	changed.emit()


## Quem saiu da partida deixa de ver o painel. O que estava na bolsa não muda.
func _on_peer_left(peer_id: int) -> void:
	_viewers.erase(peer_id)
