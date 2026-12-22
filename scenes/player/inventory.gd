class_name Inventory
extends Node
## Itens que um jogador carrega, limitados pelo peso (atributo Carga).
##
## Único lugar que guarda e altera os itens. A interface só escuta os sinais.
## No co-op, quem altera é quem hospeda; o dono do jogador recebe uma cópia.

## Teto de unidades de um item (a rede e o save nunca passam disso).
const MAX_STORED: int = 100000

## Emitido quando qualquer quantidade muda.
signal changed
## Emitido quando um item não coube inteiro por causa do peso.
signal item_rejected(item: ItemData)
## Emitido quando os itens são trocados de uma vez pelos do save (não é ganho nem gasto).
signal restored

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


## Guarda o que couber e devolve quantas unidades entraram.
func add_item(item: ItemData, amount: int) -> int:
	var accepted := mini(amount, _get_room_for(item))
	if accepted > 0:
		_items[item] = get_amount(item) + accepted
		_announce_change()
	if accepted < amount:
		item_rejected.emit(item)
		if _has_remote_owner():
			_receive_rejection.rpc_id(_get_owner_id(), item.id)
	return accepted


## Gasta todos os itens da lista, ou nenhum se faltar algum.
func spend(cost: Dictionary[ItemData, int]) -> bool:
	if not has_items(cost):
		return false
	for item in cost:
		_items[item] -= cost[item]
		if _items[item] == 0:
			_items.erase(item)
	_announce_change()
	return true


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


func _get_room_for(item: ItemData) -> int:
	if allow_overweight:
		return maxi(0, MAX_STORED - get_amount(item))
	if item.weight <= 0.0:
		return 9999
	# A folga mínima evita perder uma unidade por arredondamento de decimais.
	return maxi(0, floori((max_weight - get_weight()) / item.weight + 0.001))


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
	_receive_items.rpc_id(_get_owner_id(), amounts)


@rpc("authority", "reliable")
func _receive_items(amounts: Dictionary) -> void:
	_items.clear()
	for id: StringName in amounts:
		_items[Catalog.get_item(id)] = amounts[id]
	changed.emit()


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
	for id: String in data:
		var item := Catalog.get_item(StringName(id))
		if item and int(data[id]) > 0:
			# Soma: um item antigo (dardo) pode virar um que o save já tem.
			_items[item] = _items.get(item, 0) + int(data[id])
	changed.emit()


## Faixa de peso do jogador (CarryRules): normal, pesado (80%) ou sobrecarregado (100%).
func get_load_band() -> CarryRules.Band:
	return CarryRules.band_for(get_weight(), max_weight)


## Peso carregado como fração da Carga (1,0 = 100%).
func get_load_ratio() -> float:
	return get_weight() / max_weight if max_weight > 0.0 else 0.0
