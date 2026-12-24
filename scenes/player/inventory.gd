class_name Inventory
extends Node
## Itens que um jogador carrega, limitados pelo peso (atributo Carga).
##
## Único lugar que guarda e altera os itens. A interface só escuta os sinais.
## No co-op, quem altera é quem hospeda; o dono do jogador recebe uma cópia.

## Teto de unidades de um item (a rede e o save nunca passam disso).
const MAX_STORED: int = 100000
## De quanto em quanto tempo o dono recebe a integridade dos ovos carregados.
const EGG_REFRESH_SECONDS: float = 5.0

## Emitido quando qualquer quantidade muda.
signal changed
## Emitido quando um item não coube inteiro por causa do peso.
signal item_rejected(item: ItemData)
## Emitido quando perecíveis apodrecem aqui (host e dono): `item` é o que apodreceu e `amount` quantas.
signal spoiled(item: ItemData, amount: int)
## Emitido quando os itens são trocados de uma vez pelos do save (não é ganho nem gasto).
signal restored
## No host: o dono pediu para largar unidades no chão (quantidade já conferida). Quem tira da
## mochila e põe no chão é o DeathManager, que cuida das sacolinhas.
signal drop_requested(item: ItemData, amount: int)

## Peso máximo, em quilos. Vai subir de nível com o atributo Carga.
@export var max_weight: float = 30.0
## Regra do autor: o jogador pode pegar item acima da Carga (só fica parado, ver CarryRules).
## Desligado, o inventário recusa o que passa do peso máximo.
@export var allow_overweight: bool = true

## Peso que não é de item: a água do cantil (PlayerNeeds põe aqui). Conta na Carga.
var extra_weight: float = 0.0:
	set(value):
		value = maxf(value, 0.0)
		if is_equal_approx(extra_weight, value):
			return
		extra_weight = value
		changed.emit()

var _items: Dictionary[ItemData, int] = {}
## Quantas unidades de cada perecível são "velhas" (subconjunto de `_items`; veja SpoilRules).
var _old: Dictionary[ItemData, int] = {}
## Estado de cada ovo fértil carregado (veja EggRules); um por unidade do item de ovo.
var _eggs: Array[Dictionary] = []
var _egg_refresh_left: float = EGG_REFRESH_SECONDS


func _ready() -> void:
	add_to_group(SpoilClock.GROUP)
	set_physics_process(multiplayer.is_server())


func _physics_process(delta: float) -> void:
	tick_eggs(delta)


## Só quem hospeda: os ovos guardados envelhecem, sem chocar. Público para os testes.
func tick_eggs(delta: float) -> void:
	if _eggs.is_empty() or not multiplayer.is_server():
		return
	var spoiled_species := EggRules.tick_carried(_eggs, delta)
	for species in spoiled_species:
		var item := Catalog.find_egg_item(species)
		_change_amount(item, -1)
		spoiled.emit(item, 1)
		if _has_remote_owner():
			_receive_spoil.rpc_id(_get_owner_id(), item.id, 1)
	_egg_refresh_left -= delta
	if not spoiled_species.is_empty() or _egg_refresh_left <= 0.0:
		_egg_refresh_left = EGG_REFRESH_SECONDS
		_announce_change()


## Só quem hospeda: guarda um ovo com todo o estado dele. Devolve falso se não coube.
func add_egg(state: Dictionary) -> bool:
	var egg := EggRules.sanitize(state)
	if egg.is_empty():
		return false
	var item := Catalog.find_egg_item(StringName(egg["species"]))
	if item == null:
		return false
	if _get_room_for(item) < 1:
		_reject(item)
		return false
	_eggs.append(egg)
	_change_amount(item, 1)
	_announce_change()
	return true


## Só quem hospeda: tira o ovo mais antigo desta espécie e devolve o estado (vazio se não há).
func take_egg(species: StringName) -> Dictionary:
	for index in _eggs.size():
		if StringName(_eggs[index]["species"]) == species:
			var egg: Dictionary = _eggs.pop_at(index)
			_change_amount(Catalog.find_egg_item(species), -1)
			_announce_change()
			return egg
	return {}


## Cópia dos ovos carregados (no dono, só o resumo).
func get_eggs() -> Array[Dictionary]:
	return _eggs.duplicate(true)


## Os ovos com o estado inteiro, para o save (só o host tem).
func get_egg_save_data() -> Array:
	return _eggs.duplicate(true)


## Só quem hospeda: restaura os ovos, depois de load_save_data. Não é ganho: não passa pelo peso.
func load_egg_save_data(data: Variant) -> void:
	for egg in _eggs:
		var old_item := Catalog.find_egg_item(StringName(egg["species"]))
		_items.erase(old_item)
	_eggs.clear()
	for egg in EggRules.sanitize_list(data):
		var item := Catalog.find_egg_item(StringName(egg["species"]))
		if item != null:
			_eggs.append(egg)
			_change_amount(item, 1)
	_announce_change()


## No dono: pede ao host para largar unidades no chão. Só intenção.
func request_drop(item: ItemData, amount: int) -> void:
	if item != null:
		_request_drop.rpc_id(1, String(item.id), amount)


@rpc("any_peer", "call_local", "reliable")
func _request_drop(item_id: String, amount: int) -> void:
	if not multiplayer.is_server() or item_id.length() > PlayerNeeds.MAX_ID_LENGTH:
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender != 0 and sender != _get_owner_id():
		push_warning("Largar: pedido de quem não é o dono descartado")
		return
	var item := Catalog.find_item(StringName(item_id))
	if item == null or amount < 1 or amount > get_amount(item):
		return
	drop_requested.emit(item, amount)


## Guarda o que couber e devolve quantas unidades entraram.
func add_item(item: ItemData, amount: int) -> int:
	# Ovo só entra com o estado dele (add_egg).
	if item.is_egg():
		return 0
	var accepted := mini(amount, _get_room_for(item))
	if accepted > 0:
		_items[item] = get_amount(item) + accepted
		_announce_change()
	if accepted < amount:
		_reject(item)
	return accepted


## Gasta todos os itens da lista, ou nenhum se faltar algum.
func spend(cost: Dictionary[ItemData, int]) -> bool:
	if not has_items(cost):
		return false
	for item in cost:
		if item.is_egg():
			_drop_eggs(item.egg_species, cost[item])
		SpoilRules.take(_items, _old, item, cost[item])
	_announce_change()
	return true


## Guarda o que couber de um item que já tem `age_seconds` de idade (chão, carcaça). Perecível:
## abaixo de 1 época entra fresco, de 1 a 2 entra velho e acima de 2 entra podre.
func add_item_aged(item: ItemData, amount: int, age_seconds: float) -> int:
	if not item.is_perishable() or age_seconds <= 0.0:
		return add_item(item, amount)
	var accepted := mini(amount, _get_room_for(item))
	if accepted > 0:
		SpoilRules.add_aged(_items, _old, item, item.spoils_into, accepted, age_seconds / item.spoil_epoch_seconds)
		_announce_change()
	if accepted < amount:
		_reject(item)
	return accepted


## Como add_item, mas `old_amount` das unidades já chegam velhas (saindo de uma fogueira ou
## do comedouro, onde já tinham idade). Devolve quantas entraram.
func add_item_split(item: ItemData, amount: int, old_amount: int) -> int:
	var accepted := add_item(item, amount)
	var marked := mini(old_amount, accepted)
	if marked > 0 and item.is_perishable():
		_old[item] = SpoilRules.old_of(_items, _old, item) + marked
		_announce_change()
	return accepted


## Quantas unidades do item são velhas (apodrecem na próxima virada de época).
func get_old_amount(item: ItemData) -> int:
	return SpoilRules.old_of(_items, _old, item)


## Chamado pelo SpoilClock (grupo `spoilers`) na virada de época do item. Só o host converte;
## o dono recebe o dicionário novo e o aviso pela rede.
func on_epoch_turned(item: ItemData) -> void:
	if not multiplayer.is_server() or not item.is_perishable() or get_amount(item) <= 0:
		return
	var rotted := SpoilRules.turn(_items, _old, item, item.spoils_into)
	_announce_change()
	if rotted > 0:
		spoiled.emit(item, rotted)
		if _has_remote_owner():
			_receive_spoil.rpc_id(_get_owner_id(), item.id, rotted)


func has_items(cost: Dictionary[ItemData, int]) -> bool:
	for item in cost:
		if get_amount(item) < cost[item]:
			return false
	return true


func get_amount(item: ItemData) -> int:
	return _items.get(item, 0)


## Cópia dos itens, para ninguém alterar o inventário por fora.
func get_items() -> Dictionary[ItemData, int]:
	return _items.duplicate()


func get_weight() -> float:
	var total := extra_weight
	for item in _items:
		total += item.weight * _items[item]
	return total


## Cabem estas unidades depois de gastar o custo? Serve para não gastar os
## ingredientes de uma receita cujo resultado não caberia na carga.
func has_room_after_spending(cost: Dictionary[ItemData, int], item: ItemData, amount: int) -> bool:
	var weight_after := get_weight()
	for ingredient in cost:
		weight_after -= ingredient.weight * cost[ingredient]
	weight_after += item.weight * amount
	return allow_overweight or weight_after <= max_weight + 0.001


## Cabem os ganhos depois de gastar o custo? É a conta da troca (melhorar uma peça no
## lugar): paga o kit novo e recebe o que a peça velha devolve, num passo só. Se não
## coubesse, o material da peça velha sumiria.
func has_room_after_exchange(cost: Dictionary[ItemData, int], gains: Dictionary[ItemData, int]) -> bool:
	var weight_after := get_weight()
	for ingredient in cost:
		weight_after -= ingredient.weight * cost[ingredient]
	for gain in gains:
		weight_after += gain.weight * gains[gain]
	return allow_overweight or weight_after <= max_weight + 0.001


## Cabem estas unidades na carga agora?
func has_room_for(item: ItemData, amount: int) -> bool:
	return _get_room_for(item) >= amount


## Quantas unidades deste item ainda cabem na carga.
func get_room_for(item: ItemData) -> int:
	return _get_room_for(item)


func _get_room_for(item: ItemData) -> int:
	if allow_overweight:
		return maxi(0, MAX_STORED - get_amount(item))
	if item.weight <= 0.0:
		return 9999
	# A folga mínima evita perder uma unidade por arredondamento de decimais.
	return maxi(0, floori((max_weight - get_weight()) / item.weight + 0.001))


func _change_amount(item: ItemData, delta: int) -> void:
	var amount := get_amount(item) + delta
	if amount > 0:
		_items[item] = amount
	else:
		_items.erase(item)


func _drop_eggs(species: StringName, amount: int) -> void:
	for index in range(_eggs.size() - 1, -1, -1):
		if amount > 0 and StringName(_eggs[index]["species"]) == species:
			_eggs.remove_at(index)
			amount -= 1


func _reject(item: ItemData) -> void:
	item_rejected.emit(item)
	if _has_remote_owner():
		_receive_rejection.rpc_id(_get_owner_id(), item.id)


func _get_owner_id() -> int:
	return get_parent().get_multiplayer_authority()


func _has_remote_owner() -> bool:
	return _get_owner_id() in multiplayer.get_peers()


func _announce_change() -> void:
	changed.emit()
	if not _has_remote_owner():
		return
	var amounts: Dictionary[StringName, int] = {}
	for item in _items:
		amounts[item.id] = _items[item]
	var aging: Dictionary[StringName, int] = {}
	for item in _old:
		aging[item.id] = _old[item]
	var eggs: Array = []
	for egg in _eggs:
		eggs.append({
			"species": egg["species"], "age": egg["age"],
			"incubation": egg["incubation"], "integrity": egg["integrity"],
		})
	_receive_items.rpc_id(_get_owner_id(), amounts, aging, eggs)


@rpc("authority", "reliable")
func _receive_items(amounts: Dictionary, aging: Dictionary, eggs: Array) -> void:
	_items.clear()
	_old.clear()
	_eggs.assign(eggs)
	for id: StringName in amounts:
		var item := Catalog.find_item(id)
		if item != null:
			_items[item] = amounts[id]
			var old_amount := int(aging.get(id, 0))
			if old_amount > 0:
				_old[item] = old_amount
	changed.emit()


@rpc("authority", "reliable")
func _receive_spoil(item_id: StringName, amount: int) -> void:
	var item := Catalog.find_item(item_id)
	if item != null:
		spoiled.emit(item, amount)


@rpc("authority", "reliable")
func _receive_rejection(item_id: StringName) -> void:
	item_rejected.emit(Catalog.get_item(item_id))


## Os itens como {id: quantidade}, para o save.
func get_save_data() -> Dictionary:
	var data := {}
	for item: ItemData in _items:
		data[String(item.id)] = _items[item]
	return data


## Troca os itens pelos do save. Roda em todos os computadores, com os mesmos
## dados, então não precisa avisar ninguém pela rede.
func load_save_data(data: Dictionary) -> void:
	restored.emit()
	_items.clear()
	_old.clear()
	_eggs.clear()
	for id: String in data:
		var item := Catalog.get_item(StringName(id))
		# Ovos voltam por load_egg_save_data, só no host.
		if item and not item.is_egg() and int(data[id]) > 0:
			# Soma: um item antigo (dardo) pode virar um que o save já tem.
			_items[item] = _items.get(item, 0) + int(data[id])
	changed.emit()


## As unidades velhas como {id: quantidade}, para o save (campo aditivo: save antigo não tem e
## tudo carrega fresco).
func get_aging_save_data() -> Dictionary:
	var data := {}
	for item in _old:
		var amount := SpoilRules.old_of(_items, _old, item)
		if amount > 0:
			data[String(item.id)] = amount
	return data


## Restaura as velhas depois de `load_save_data`. Dado de fora: o que não bate com os itens é cortado.
func load_aging_save_data(data: Variant) -> void:
	_old.clear()
	if data is Dictionary:
		for id: Variant in data:
			var item := Catalog.find_item(StringName(str(id)))
			var value: Variant = (data as Dictionary)[id]
			if item != null and item.is_perishable() and (value is int or value is float):
				var amount := clampi(int(value), 0, get_amount(item))
				if amount > 0:
					_old[item] = amount
	changed.emit()


## Faixa de peso do jogador (CarryRules): normal, pesado (80%) ou sobrecarregado (100%).
func get_load_band() -> CarryRules.Band:
	return CarryRules.band_for(get_weight(), max_weight)


## Peso carregado como fração da Carga (1,0 = 100%).
func get_load_ratio() -> float:
	return get_weight() / max_weight if max_weight > 0.0 else 0.0
