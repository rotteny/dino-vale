class_name FireBox
extends RefCounted
## O fogo de uma fonte de calor: os segundos que restam e quando cada madeira ou tábua posta
## termina de queimar (é aí que sai o carvão). Os combustíveis e tempos vêm da FuelTable.
##
## As unidades queimam em ordem de chegada. Só quem hospeda põe e queima; pela rede vai só
## `seconds` (a máquina o expõe como propriedade no StateSync).

const TABLE: FuelTable = preload("res://data/clima/combustiveis.tres")
const EPSILON: float = 0.001

var seconds: float = 0.0
## Segundos de fogo que faltam até cada unidade que dá carvão terminar, em ordem crescente.
var _marks: Array[float] = []


static func find(item: ItemData) -> FuelEntry:
	return TABLE.find(item)


func is_lit() -> bool:
	return seconds > 0.0


## Passa da mochila para o fogo até `amount` unidades, só as que couberem inteiras sob `limit`.
## Devolve quantas entraram: 0 = fogo cheio, -1 = o jogador não tem o item.
func put(player: Player, entry: FuelEntry, amount: int, limit: float) -> int:
	var have := player.inventory.get_amount(entry.item)
	if have < 1:
		return -1
	var count := 0
	while count < mini(amount, have) and seconds + entry.seconds * (count + 1) <= limit + EPSILON:
		count += 1
	if count <= 0:
		return 0
	var cost: Dictionary[ItemData, int] = {entry.item: count}
	if not player.inventory.spend(cost):
		return -1
	for i in count:
		seconds = minf(seconds + entry.seconds, limit)
		if entry.gives_charcoal:
			_marks.append(seconds)
	return count


## Queima até `delta` segundos e devolve quantos carvões saíram.
func burn(delta: float) -> int:
	var used := minf(delta, seconds)
	if used <= 0.0:
		return 0
	seconds -= used
	if seconds < 0.00001:
		seconds = 0.0
	var done := 0
	for i in _marks.size():
		_marks[i] -= used
	while not _marks.is_empty() and _marks[0] <= EPSILON:
		_marks.remove_at(0)
		done += 1
	return done


func get_marks_save() -> Array:
	return _marks.duplicate()


## Save é dado não confiável: o fogo é cortado em `limit` e só entram marcas dentro dele, no
## máximo uma por unidade que caberia. Save antigo não tem marcas (o que já queimava não dá carvão).
func load_state(saved_seconds: Variant, saved_marks: Variant, limit: float) -> void:
	seconds = clampf(_number(saved_seconds), 0.0, limit)
	_marks.clear()
	if not saved_marks is Array:
		return
	var shortest := INF
	for entry in TABLE.entries:
		if entry.gives_charcoal:
			shortest = minf(shortest, entry.seconds)
	var most := int(limit / shortest) + 1
	for value: Variant in saved_marks as Array:
		var mark := _number(value)
		if _marks.size() < most and mark > 0.0 and mark <= seconds + EPSILON:
			_marks.append(mark)
	_marks.sort()


static func _number(value: Variant) -> float:
	if (value is float or value is int) and is_finite(float(value)):
		return float(value)
	return 0.0
