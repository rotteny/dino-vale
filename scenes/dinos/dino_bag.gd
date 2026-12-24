class_name DinoBag
extends Node
## Bolsa de um dino (toda espécie tem, desde o nascimento): guarda a comida da dieta e a ração,
## de onde o dino domado come (BagMeal), o que o golpe coleta e, no Parasauro, a comida dos filhotes, limitada pelo peso e pelos espaços (a sela decide quantos,
## Dino.get_bag_slots). O dono põe e tira por um painel;
## o golpe enche (StrikeGatherer) e o Caretaker esvazia (alimenta filhotes).
##
## Só quem hospeda decide: dono, distância, tipo de item, quantidade e peso. Os
## outros computadores guardam uma cópia só enquanto o painel está aberto (o host
## manda o conteúdo a quem abriu). O pedido do cliente é dado não confiável.
## Mover item é uma troca no mesmo instante (gasta de um lado e soma no outro),
## então nada duplica nem se perde. O conteúdo vai no save do dino e, com ele
## morto, sai junto com o saque do corpo (Dino.harvest).
##
## A comida aqui dentro continua estragando, 2x mais devagar que na mochila (regra do autor),
## 1 unidade por vez em cada pilha (ItemStacks). O que estraga vira item podre na própria bolsa.
## Pilhas além dos espaços (save antigo, ou a sela levada do corpo) são excedente: saem, mas
## não recebem nada e nenhum espaço novo abre (ItemStacks).
## A espécie pode aliviar o peso do que coleta (DinoSpecies.cargo_weight_reduction).

## O conteúdo mudou (nos dois lados).
signal changed
## O host aceitou o pedido de abrir (só em quem pediu).
signal opened
## Aviso ou recusa para o jogador: chave de texts.csv.
signal notice(text_key: String)
## Só em quem monta o dino: peso, capacidade e espaços usados, para a linha de carga do HUD.
signal cargo_status(weight: float, capacity: float, used_slots: int)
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
## Menor capacidade, em kg, da bolsa de um filhote ou jovem (nunca acima da do adulto): dá
## comida de sobra para crescer mesmo nas espécies pequenas.
const MIN_YOUNG_CAPACITY: float = 3.0
## Teto da redução de peso de uma espécie (dado em .tres).
const MAX_WEIGHT_REDUCTION: float = 0.9

var dino: Dino

var _stacks := ItemStacks.new()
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
	_apply_slots()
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
	if multiplayer.is_server() and not _stacks.tick(delta, SPOIL_SLOWDOWN).is_empty():
		_announce()


## Segundos (no relógio da mochila, ritmo 1x) até a primeira unidade deste item estragar aqui
## dentro; INF para o que não estraga. Só no host.
func get_spoil_seconds_left(item: ItemData) -> float:
	return _stacks.min_left(item) * SPOIL_SLOWDOWN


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
		cargo_status.emit(get_weight(), get_capacity(), get_used_slots())
	else:
		_receive_cargo.rpc_id(peer_id, get_weight(), get_capacity(), get_used_slots())


@rpc("authority", "call_remote", "reliable")
func _receive_cargo(weight: float, capacity: float, used_slots: int) -> void:
	if multiplayer.get_remote_sender_id() != 1 or multiplayer.is_server():
		return
	if not is_finite(weight) or not is_finite(capacity):
		return
	cargo_status.emit(clampf(weight, 0.0, 100000.0), clampf(capacity, 0.0, 100000.0),
			clampi(used_slots, 0, ItemStacks.MAX_EXCESS_SLOTS))


@rpc("authority", "call_remote", "reliable")
func _receive_full() -> void:
	if multiplayer.get_remote_sender_id() == 1 and not multiplayer.is_server():
		cargo_full.emit()


## Capacidade em kg: base da espécie, +bag_per_point por ponto de Carga e o bônus da sela de carga,
## vezes o tamanho de agora (filhote e jovem), com o mínimo de MIN_YOUNG_CAPACITY. Quem não hospeda usa o valor que o host mandou.
func get_capacity() -> float:
	if dino == null or dino.species == null:
		return 0.0
	if not multiplayer.is_server():
		return _net_capacity
	return _compute_capacity()


func _compute_capacity() -> float:
	var full := DinoStats.get_bag_capacity(dino.species, dino.genes) * (1.0 + dino.get_saddle_capacity_bonus())
	return clampf(full * dino.get_growth_scale(), minf(MIN_YOUNG_CAPACITY, full), full)


## Peso de uma unidade nesta bolsa, já com a redução da espécie.
func get_unit_weight(item: ItemData) -> float:
	var reduction: float = dino.species.cargo_weight_reduction.get(item.id, 0.0)
	return item.weight * (1.0 - clampf(reduction, 0.0, MAX_WEIGHT_REDUCTION))


## Espaços que a sela de agora dá.
func get_total_slots() -> int:
	return dino.get_bag_slots() if dino != null else 0


## Pilhas na bolsa (pode passar do total: excedente).
func get_used_slots() -> int:
	return _stacks.used()


## A pilha do lugar, ou {} (vazio). Não altere o que volta.
func get_stacks() -> Array:
	var shown: Array = []
	shown.resize(_stacks.size())
	for index in _stacks.size():
		var stack := _stacks.stack_at(index)
		if not stack.is_empty():
			shown[index] = [stack["item"], stack["amount"]]
	return shown


func _apply_slots() -> void:
	_stacks.slot_count = get_total_slots()


func is_allowed(item: ItemData) -> bool:
	# Ovo guarda estado próprio, que a bolsa não sabe levar.
	if item == null or item.is_egg():
		return false
	return dino != null and (item.is_seed or dino.species.accepts_cargo(item))


func get_amount(item: ItemData) -> int:
	return _stacks.get_amount(item)


func get_items() -> Dictionary[ItemData, int]:
	return _stacks.get_totals()


func is_empty() -> bool:
	return _stacks.is_empty()


func get_weight() -> float:
	var total := 0.0
	var items := get_items()
	for item in items:
		total += get_unit_weight(item) * items[item]
	return total


## Peso só das frutas (o Forager para de colher na metade da capacidade).
func get_fruit_weight() -> float:
	var total := 0.0
	var items := get_items()
	for item in items:
		if item.is_fruit:
			total += get_unit_weight(item) * items[item]
	return total


## Quantas unidades do item ainda entram, pelo que vier primeiro: espaços ou peso. Regra do
## autor no peso: a sacola aceita até chegar aos 100% da Carga (a última unidade pode passar um
## pouco); cheia, recusa. Com 100% o dino não anda mais.
func get_room_for(item: ItemData) -> int:
	if item == null or not is_allowed(item):
		return 0
	return mini(_get_weight_room(item, get_capacity()), _stacks.room_for(item))


## Como get_room_for, para o que já tem `age_seconds` de idade: velho demais entra podre, e o
## espaço que conta é o do item podre.
func get_room_for_aged(item: ItemData, age_seconds: float) -> int:
	if item == null or not is_allowed(item):
		return 0
	if not item.is_perishable() or not SpoilRules.is_rotten_by_age(item, age_seconds):
		return get_room_for(item)
	return mini(_get_weight_room(item, get_capacity()), _stacks.room_for(item.spoils_into))


func _get_weight_room(item: ItemData, capacity: float) -> int:
	var unit := get_unit_weight(item)
	if unit <= 0.0:
		return MAX_STORED
	var left := capacity - get_weight()
	if left <= WEIGHT_SLACK:
		return 0
	return clampi(ceili(left / unit - WEIGHT_SLACK), 0, MAX_STORED)


## Só quem hospeda. Guarda o que couber e devolve quantas unidades entraram.
func add(item: ItemData, amount: int, left: float = -1.0) -> int:
	if not multiplayer.is_server():
		return 0
	var accepted := clampi(mini(amount, get_room_for(item)), 0, MAX_STORED)
	if accepted > 0:
		_stacks.add(item, accepted, left)
		_announce()
	return accepted


## Como add, para o que já tem `age_seconds` de idade (carne tirada de um corpo): o tempo que
## resta encurta e, velho demais, entra podre.
func add_aged(item: ItemData, amount: int, age_seconds: float) -> int:
	if not item.is_perishable() or age_seconds <= 0.0:
		return add(item, amount)
	if not SpoilRules.is_rotten_by_age(item, age_seconds):
		return add(item, amount, SpoilRules.left_for_age(item, age_seconds))
	if not multiplayer.is_server():
		return 0
	var accepted := _stacks.add(item.spoils_into, clampi(mini(amount, get_room_for_aged(item, age_seconds)), 0, MAX_STORED))
	if accepted > 0:
		_announce()
	return accepted


## Só quem hospeda. Tira o que houver e devolve quantas unidades saíram.
func remove(item: ItemData, amount: int) -> int:
	if not multiplayer.is_server() or item == null:
		return 0
	var taken := clampi(mini(amount, get_amount(item)), 0, MAX_STORED)
	if taken > 0:
		_stacks.take(item, taken)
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
	if dino.health.is_dead() or not dino.taming.is_tamed():
		return "NOTICE_BAG_NOT_NOW"
	if not dino.taming.is_owned_by(player):
		return "NOTICE_BAG_NOT_OWNER"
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
	# Para dentro, só a dieta, sementes e o que a espécie carrega. Para fora, também o que apodreceu aqui.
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
	var portions := player.inventory.take_portions(item, count)
	for portion: Array in portions:
		_stacks.add(item, portion[0], portion[1])
	if not portions.is_empty():
		_announce()


func _take(player: Player, item: ItemData, amount: int) -> void:
	_move_out(player.inventory, item, amount)


## Passa da bolsa para a mochila, com o tempo de estrago de cada porção. Mochila sem espaço: só
## sai o que cabe, o resto fica na bolsa (e o dono é avisado).
func _move_out(inventory: Inventory, item: ItemData, amount: int) -> void:
	var wanted := mini(amount, get_amount(item))
	var count := mini(wanted, inventory.get_room_for(item))
	if count < wanted:
		inventory.reject(item)
	if count <= 0:
		return
	for portion: Array in _stacks.take(item, count):
		inventory.add_item(item, portion[0], portion[1])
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
	_receive_contents.rpc_id(peer_id, _stacks.to_data(), get_capacity(), grant)


@rpc("authority", "call_local", "reliable")
func _receive_contents(stacks: Array, capacity: float, grant: bool) -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1] or multiplayer.is_server():
		return
	_net_capacity = clampf(capacity, 0.0, 100000.0) if is_finite(capacity) else 0.0
	_apply_slots()
	_stacks.load_data(stacks, func(item: ItemData) -> bool:
		return is_allowed(item) or SpoilRules.is_rotten_form(item))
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
		_stacks.clear()


## {id: quantidade}, para o save.
func get_save_data() -> Dictionary:
	var data := {}
	var items := get_items()
	for item: ItemData in items:
		data[String(item.id)] = items[item]
	return data


## As pilhas com o tempo de estrago, à parte do save do conteúdo.
func get_spoil_save_data() -> Dictionary:
	return {"stacks": _stacks.to_data()}


## Devolve o conteúdo do save. Dado de fora: ignora item desconhecido ou que a
## espécie não aceita, quantidade inválida, e corta o que passar do maior peso que o dino
## poderia levar (com a melhor sela de carga: tirar a sela do corpo não pode apagar carga).
## Os espaços não cortam: o que passar vira excedente.
## Save antigo (sem pilhas) vale o relógio e as "velhas" que trazia.
## Roda depois de os genes estarem prontos (a capacidade depende da Carga).
func load_save_data(data: Variant, spoil_data: Variant = null) -> void:
	_stacks.clear()
	_apply_slots()
	var bonus := dino.species.saddle.get_max_capacity_bonus() if dino.species.saddle != null else 0.0
	var limit := DinoStats.get_bag_capacity(dino.species, dino.genes) * (1.0 + bonus)
	var spoil: Dictionary = spoil_data if spoil_data is Dictionary else {}
	var saved := ItemStacks.new()
	if spoil.get("stacks") is Array:
		saved.load_data(spoil["stacks"])
	else:
		var saved_left: Variant = spoil.get("left")
		var old_left := func(item: ItemData) -> float:
			var value: Variant = (saved_left as Dictionary).get(String(item.id)) if saved_left is Dictionary else null
			return float(value) if value is float or value is int else SpoilRules.legacy_left(item)
		saved.load_totals(data, spoil.get("old"), old_left)
	for index in saved.size():
		var stack := saved.stack_at(index)
		if stack.is_empty():
			continue
		var item: ItemData = stack["item"]
		var amount: int = stack["amount"]
		# O que apodreceu na bolsa volta mesmo não sendo coisa que a espécie carrega.
		if is_allowed(item) or not SpoilRules.is_rotten_form(item):
			amount = mini(amount, _get_weight_room(item, limit) if is_allowed(item) else 0)
		_stacks.append(item, amount, stack["left"])
	_band_cache = -1
	changed.emit()


## Quem saiu da partida deixa de ver o painel. O que estava na bolsa não muda.
func _on_peer_left(peer_id: int) -> void:
	_viewers.erase(peer_id)


## Só quem hospeda: a capacidade pode ter mudado (a Carga subiu de nível). Refaz a linha de carga
## de quem monta e manda a cópia nova a quem está com o painel aberto.
func refresh_capacity() -> void:
	_apply_slots()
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
