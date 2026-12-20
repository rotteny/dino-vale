class_name Inventory
extends Node
## Itens que um jogador carrega, limitados pelo peso (atributo Carga).
##
## Único lugar que guarda e altera os itens. A interface só escuta os sinais.

## Emitido quando qualquer quantidade muda.
signal changed
## Emitido quando um item não coube inteiro por causa do peso.
signal item_rejected(item: ItemData)

## Peso máximo, em quilos. Vai subir de nível com o atributo Carga.
@export var max_weight: float = 30.0

var _items: Dictionary[ItemData, int] = {}


## Guarda o que couber e devolve quantas unidades entraram.
func add_item(item: ItemData, amount: int) -> int:
	var accepted := mini(amount, _get_room_for(item))
	if accepted > 0:
		_items[item] = get_amount(item) + accepted
		changed.emit()
	if accepted < amount:
		item_rejected.emit(item)
	return accepted


## Gasta todos os itens da lista, ou nenhum se faltar algum.
func spend(cost: Dictionary[ItemData, int]) -> bool:
	if not has_items(cost):
		return false
	for item in cost:
		_items[item] -= cost[item]
		if _items[item] == 0:
			_items.erase(item)
	changed.emit()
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
	var total := 0.0
	for item in _items:
		total += item.weight * _items[item]
	return total


func _get_room_for(item: ItemData) -> int:
	if item.weight <= 0.0:
		return 9999
	# A folga mínima evita perder uma unidade por arredondamento de decimais.
	return maxi(0, floori((max_weight - get_weight()) / item.weight + 0.001))
