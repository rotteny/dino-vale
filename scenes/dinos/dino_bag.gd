class_name DinoBag
extends Node
## Carga de um dino (Stego, Trike, Parasauro...): guarda o que o golpe coleta e, no
## Parasauro, a comida dos filhotes, limitada pelo peso. O dono põe e tira por um painel;
## o golpe enche (StrikeGatherer) e o Caretaker esvazia (alimenta filhotes).
##
## Só quem hospeda decide: dono, distância, tipo de item, quantidade e peso. Os
## outros computadores guardam uma cópia só enquanto o painel está aberto (o host
## manda o conteúdo a quem abriu). O pedido do cliente é dado não confiável.
## Mover item é uma troca no mesmo instante (gasta de um lado e soma no outro),
## então nada duplica nem se perde. O conteúdo vai no save do dino e, com ele
## morto, sai junto com o saque do corpo (Dino.harvest).
##
## A comida aqui dentro continua estragando, 2x mais devagar que na mochila (regra do autor,
## SpoilStore). O que estraga fica na bolsa como item podre até alguém tirar.

## O conteúdo mudou (nos dois lados).
signal changed
## O host aceitou o pedido de abrir (só em quem pediu).
signal opened
## Aviso ou recusa para o jogador: chave de texts.csv.
signal notice(text_key: String)
## Só em quem monta o dino: peso e capacidade atuais, para a linha de carga do HUD.
signal cargo_status(weight: float, capacity: float)
## Só em quem monta o dino: o golpe não coletou porque a carga não tem espaço.
signal cargo_full

## Maior quantidade aceita em um pedido. Acima disso o pedido é descartado.
const MAX_REQUEST_AMOUNT: int = 1000
## Quantos computadores podem ter o painel aberto ao mesmo tempo.
const MAX_VIEWERS: int = 16
## Folga contra erro de arredondamento do peso, em kg.
const WEIGHT_SLACK: float = 0.001
## Limite de quantidade de um item que um save ou a rede pode trazer.
const MAX_STORED: int = 100000
## No máximo uma atualização da linha de carga por este tempo, em segundos, ao cavaleiro.
const CARGO_SEND_SECONDS: float = 0.5
## Segundos mínimos entre dois avisos de "carga cheia" ao cavaleiro.
const FULL_NOTICE_SECONDS: float = 4.0
## Quantas vezes mais devagar que na mochila a comida estraga aqui.
const SPOIL_SLOWDOWN: float = 2.0

var dino: Dino

var _items: Dictionary[ItemData, int] = {}
## Quantas unidades de cada perecível são velhas (só no host; veja SpoilRules).
var _old: Dictionary[ItemData, int] = {}
## Só no host: o relógio de estrago da bolsa.
var _spoil := SpoilStore.new(SPOIL_SLOWDOWN)
## Quem hospeda: relógio, para espaçar o aviso de carga cheia e a linha de carga.
var _clock: float = 0.0
var _last_full_notice: float = -1000000.0
var _next_cargo_send: float = 0.0
var _cargo_dirty: bool = true
var _last_rider: int = 0
## Quem hospeda: computadores que estão com o painel aberto (ids de par).
var _viewers: Array[int] = []
## Nos outros computadores: a capacidade que o host informou.
var _net_capacity: float = 0.0
## Faixa de peso guardada (CarryRules.Band); -1 quando precisa refazer a conta.
var _band_cache: int = -1


func _ready() -> void:
	dino = get_parent() as Dino
	set_physics_process(multiplayer.is_server())
	if multiplayer.is_server():
		multiplayer.peer_disconnected.connect(_on_peer_left)


## Só quem hospeda: anda o relógio e mantém a linha de carga de quem monta o dino.
func _physics_process(delta: float) -> void:
	tick(delta)


## Faz o relógio andar `delta` segundos. Público para os testes não esperarem quadros.
func tick(delta: float) -> void:
	_tick_spoil(delta)
	_clock += delta
	if _clock < _next_cargo_send:
		return
	var rider := get_rider_peer()
	if rider == 0:
		_last_rider = 0
		_cargo_dirty = true
		return
	if rider != _last_rider or _cargo_dirty:
		_last_rider = rider
		_cargo_dirty = false
		_next_cargo_send = _clock + CARGO_SEND_SECONDS
		_send_cargo(rider)


## Só quem hospeda: a comida envelhece e estraga.
func _tick_spoil(delta: float) -> void:
	if not multiplayer.is_server():
		return
	var clock := SpoilStore.find_clock(get_tree())
	var turned := false
	for item: ItemData in _items.keys():
		if not item.is_perishable():
			continue
		for i in _spoil.advance(item, delta, clock):
			SpoilRules.turn(_items, _old, item, item.spoils_into)
			turned = true
	if turned:
		_announce()


## Quantas unidades do item são velhas (só no host).
func get_old_amount(item: ItemData) -> int:
	return SpoilRules.old_of(_items, _old, item)


## Segundos (no relógio global, ritmo 1x) até a primeira unidade deste item estragar aqui
## dentro; INF para o que não estraga. A velha vira na próxima época, a fresca na seguinte.
## Só no host.
func get_spoil_seconds_left(item: ItemData) -> float:
	if not item.is_perishable():
		return INF
	var left := _spoil.get_left(item, SpoilStore.find_clock(get_tree()))
	if get_old_amount(item) <= 0:
		left += item.spoil_epoch_seconds
	return left * _spoil.factor


## Id de par de quem está montado neste dino, ou 0 se ninguém. Só quem hospeda.
func get_rider_peer() -> int:
	if dino == null or dino.get_state() != Dino.State.MOUNTED:
		return 0
	for player: Player in get_tree().get_nodes_in_group(Player.PLAYERS_GROUP):
		if player.rider.get_mount() == dino:
			return player.get_multiplayer_authority()
	return 0


## Só quem hospeda. O golpe não coletou por falta de espaço: avisa o cavaleiro, no
## máximo uma vez a cada FULL_NOTICE_SECONDS. Sem cavaleiro, ninguém é avisado.
func notify_full() -> void:
	if _clock - _last_full_notice < FULL_NOTICE_SECONDS:
		return
	var rider := get_rider_peer()
	if rider == 0:
		return
	_last_full_notice = _clock
	if rider == multiplayer.get_unique_id():
		cargo_full.emit()
	else:
		_receive_full.rpc_id(rider)


func _send_cargo(peer_id: int) -> void:
	if peer_id == multiplayer.get_unique_id():
		cargo_status.emit(get_weight(), get_capacity())
	else:
		_receive_cargo.rpc_id(peer_id, get_weight(), get_capacity())


@rpc("authority", "call_remote", "reliable")
func _receive_cargo(weight: float, capacity: float) -> void:
	if multiplayer.get_remote_sender_id() != 1 or multiplayer.is_server():
		return
	if not is_finite(weight) or not is_finite(capacity):
		return
	cargo_status.emit(clampf(weight, 0.0, 100000.0), clampf(capacity, 0.0, 100000.0))


@rpc("authority", "call_remote", "reliable")
func _receive_full() -> void:
	if multiplayer.get_remote_sender_id() == 1 and not multiplayer.is_server():
		cargo_full.emit()


## Capacidade em kg: base da espécie e +bag_per_point por ponto de Carga.
## Quem não hospeda usa o valor que o host mandou.
func get_capacity() -> float:
	if dino == null or dino.species == null or dino.species.bag_capacity <= 0.0:
		return 0.0
	if not multiplayer.is_server():
		return _net_capacity
	return _compute_capacity()


func _compute_capacity() -> float:
	return DinoStats.get_bag_capacity(dino.species, dino.genes)


func is_allowed(item: ItemData) -> bool:
	# Ovo guarda estado próprio, que a bolsa não sabe levar.
	if item == null or item.is_egg():
		return false
	return dino != null and (item.is_seed or dino.species.accepts_cargo(item))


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


## Quantas unidades do item ainda entram. Regra do autor: a sacola aceita até chegar aos 100% da
## Carga (a última unidade pode passar um pouco); cheia, recusa. Com 100% o dino não anda mais.
func get_room_for(item: ItemData) -> int:
	if item == null or not is_allowed(item):
		return 0
	if item.weight <= 0.0:
		return MAX_STORED
	var left := get_capacity() - get_weight()
	if left <= WEIGHT_SLACK:
		return 0
	return clampi(ceili(left / item.weight - WEIGHT_SLACK), 0, MAX_STORED)


## Só quem hospeda. Guarda o que couber e devolve quantas unidades entraram.
func add(item: ItemData, amount: int) -> int:
	if not multiplayer.is_server():
		return 0
	var accepted := clampi(mini(amount, get_room_for(item)), 0, MAX_STORED)
	if accepted > 0:
		if item.is_perishable() and get_amount(item) <= 0:
			_spoil.start(item, SpoilStore.find_clock(get_tree()))
		_items[item] = get_amount(item) + accepted
		_announce()
	return accepted


## Como add, para o que já tem `age_seconds` de idade (carne tirada de um corpo): abaixo de
## 1 época entra fresco, de 1 a 2 entra velho e acima de 2 entra podre, como na mochila.
func add_aged(item: ItemData, amount: int, age_seconds: float) -> int:
	if not item.is_perishable():
		return add(item, amount)
	if not multiplayer.is_server():
		return 0
	var accepted := clampi(mini(amount, get_room_for(item)), 0, MAX_STORED)
	if accepted <= 0:
		return 0
	if get_amount(item) <= 0:
		_spoil.start(item, SpoilStore.find_clock(get_tree()))
	SpoilRules.add_aged(_items, _old, item, item.spoils_into, accepted, age_seconds / item.spoil_epoch_seconds)
	_announce()
	return accepted


## Só quem hospeda. Tira o que houver e devolve quantas unidades saíram.
func remove(item: ItemData, amount: int) -> int:
	if not multiplayer.is_server() or item == null:
		return 0
	var taken := clampi(mini(amount, get_amount(item)), 0, MAX_STORED)
	if taken > 0:
		# A velha sai primeiro.
		SpoilRules.take(_items, _old, item, taken)
		_announce()
	return taken


## Só quem hospeda. Passa tudo o que couber para o inventário (saque do corpo).
func drain_to(inventory: Inventory) -> void:
	for item: ItemData in get_items():
		_move_out(inventory, item, get_amount(item))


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
	if dino.taming.is_asleep() or dino.get_state() in [Dino.State.UNCONSCIOUS, Dino.State.DEAD]:
		return "NOTICE_BAG_NOT_NOW"
	# Montado, só a carga do próprio dino que se monta; a pé, só a de um dino que ninguém monta.
	if player.rider.is_mounted():
		if player.rider.get_mount() != dino:
			return "NOTICE_BAG_NOT_NOW"
	elif dino.get_state() == Dino.State.MOUNTED:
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
	# Só mexe quem está com a bolsa aberta.
	if not _viewers.has(sender):
		_reply(sender, "NOTICE_BAG_NOT_NOW")
		return
	if amount < 1 or amount > MAX_REQUEST_AMOUNT or item_id.length() > 64:
		print("[bag] pedido descartado de %d: fora da faixa (quantidade %d, id com %d letras)" % [sender, amount, item_id.length()])
		return
	var item := Catalog.find_item(StringName(item_id))
	# Para dentro, só o que a espécie carrega. Para fora, também o que apodreceu aqui.
	if item == null or (not is_allowed(item) and (into_bag or get_amount(item) <= 0)):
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
	var old_part := mini(player.inventory.get_old_amount(item), count)
	var had := get_amount(item) > 0
	var cost: Dictionary[ItemData, int] = {item: count}
	if not player.inventory.spend(cost):
		return
	if not item.is_perishable():
		add(item, count)
		return
	var aged := _spoil.put(item, count, old_part, had, SpoilStore.find_clock(get_tree()))
	if aged.x > 0:
		_items[item.spoils_into] = get_amount(item.spoils_into) + aged.x
	if aged.y + aged.z > 0:
		_items[item] = get_amount(item) + aged.y + aged.z
	if aged.y > 0:
		_old[item] = get_old_amount(item) + aged.y
	_announce()


func _take(player: Player, item: ItemData, amount: int) -> void:
	_move_out(player.inventory, item, amount)


## Passa da bolsa para a mochila, conservando a idade. Mochila sem espaço: só sai o que cabe,
## o resto fica na bolsa (e o dono é avisado do peso).
func _move_out(inventory: Inventory, item: ItemData, amount: int) -> void:
	var count := mini(mini(amount, get_amount(item)), inventory.get_room_for(item))
	if count <= 0:
		return
	if not item.is_perishable():
		remove(item, inventory.add_item(item, count))
		return
	var old_part := mini(get_old_amount(item), count)
	var aged := _spoil.leave(item, count, old_part, SpoilStore.find_clock(get_tree()))
	SpoilRules.take(_items, _old, item, count)
	var rotted := aged.x - inventory.add_item(item.spoils_into, aged.x)
	# A comida estragada que não couber na mochila fica na bolsa.
	if rotted > 0:
		_items[item.spoils_into] = get_amount(item.spoils_into) + rotted
	inventory.add_item_split(item, aged.y + aged.z, aged.y)
	_announce()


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
	_band_cache = -1
	changed.emit()
	if not multiplayer.is_server():
		return
	_cargo_dirty = true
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
		if item != null and (is_allowed(item) or SpoilStore.is_rotten_form(item)):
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


## Idade do conteúdo, à parte do save do conteúdo (save antigo não tem: tudo fresco).
func get_spoil_save_data() -> Dictionary:
	var old := {}
	for item: ItemData in _old:
		old[String(item.id)] = _old[item]
	return {"old": old, "left": _spoil.get_left_data(), "debt": _spoil.get_debt_data()}


## Devolve o conteúdo do save. Dado de fora: ignora item desconhecido ou que a
## espécie não aceita, quantidade inválida, e corta o que passar da capacidade.
## Roda depois de os genes estarem prontos (a capacidade depende da Carga).
func load_save_data(data: Variant, spoil_data: Variant = null) -> void:
	_items.clear()
	_old.clear()
	var spoil: Dictionary = spoil_data if spoil_data is Dictionary else {}
	var saved_old: Variant = spoil.get("old")
	if data is Dictionary:
		for id: Variant in data:
			if not (id is String or id is StringName):
				continue
			var item := Catalog.find_item(StringName(id))
			if item == null:
				continue
			var amount := mini(DinoGenes.to_int(data[id], 0), MAX_STORED)
			# O que apodreceu na bolsa volta mesmo não sendo coisa que a espécie carrega.
			if is_allowed(item) or not SpoilStore.is_rotten_form(item):
				amount = mini(amount, get_room_for(item))
			if amount <= 0:
				continue
			_items[item] = amount
			if item.is_perishable() and saved_old is Dictionary:
				var old := clampi(DinoGenes.to_int((saved_old as Dictionary).get(String(item.id)), 0), 0, amount)
				if old > 0:
					_old[item] = old
	_spoil.load_data(spoil.get("left"), spoil.get("debt"))
	_band_cache = -1
	changed.emit()


## Quem saiu da partida deixa de ver o painel. O que estava na bolsa não muda.
func _on_peer_left(peer_id: int) -> void:
	_viewers.erase(peer_id)


## Só quem hospeda: a capacidade pode ter mudado (a Carga subiu de nível). Refaz a linha de carga
## de quem monta e manda a cópia nova a quem está com o painel aberto.
func refresh_capacity() -> void:
	_announce()


## Faixa de peso da carga (CarryRules): normal, pesada (80%: não corre) ou cheia (100%: não anda).
## Só vale em quem hospeda, que é quem move o dino; nos outros é sempre normal. A conta fica
## guardada até o conteúdo mudar, porque o dino a consulta a cada quadro.
func get_load_band() -> CarryRules.Band:
	if not multiplayer.is_server() or dino == null:
		return CarryRules.Band.NORMAL
	if _band_cache < 0:
		_band_cache = CarryRules.band_for(get_weight(), get_capacity())
	return _band_cache as CarryRules.Band
