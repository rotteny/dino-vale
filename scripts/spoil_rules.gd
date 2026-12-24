class_name SpoilRules
extends RefCounted
## Regra do estrago (regra do autor, 2026-12-24): numa pilha, só 1 unidade estraga por vez. A
## pilha guarda `left`, os segundos (ritmo 1x) até perder 1; perdida, o relógio reinicia com o
## tempo cheio do item (`ItemData.spoil_epoch_seconds`). O que vira podre também estraga e some.
## Juntar fica com o menor `left`, dividir copia. Só o host anda o relógio, e só com o jogo aberto.
##
## Cada dono de pilhas anda as suas (mochila e sacolinha 1x, bolsa e cocho 2x mais devagar,
## geladeira 5x). ItemStacks tem as pilhas; aqui ficam a conta do tempo e os compartimentos de
## máquina ({id: quantidade} e {id: left}, uma pilha por item).

## Menor fração do tempo cheio que sobra a algo que já chega velho (corpo, chão).
const MIN_AGED_FRACTION: float = 0.1

## Multiplicador de velocidade (0 desliga o estrago). Constante de servidor.
static var speed_mult: float = 1.0
## Relógio global de um save antigo, {id: segundos}: tempo das unidades que já eram "velhas".
static var _legacy_left: Dictionary = {}


## Tempo cheio de uma unidade (0 para o que não estraga).
static func full_left(item: ItemData) -> float:
	return item.spoil_epoch_seconds if item != null and item.is_perishable() else 0.0


## Tempo dentro da faixa do item; negativo, zero ou estranho vira o tempo cheio.
static func clamp_left(item: ItemData, left: float) -> float:
	var full := full_left(item)
	if full <= 0.0 or left <= 0.0 or not is_finite(left):
		return full
	return minf(left, full)


## Tempo de algo que já tem `age_seconds` (carne de um corpo ou do chão).
static func left_for_age(item: ItemData, age_seconds: float) -> float:
	var full := full_left(item)
	return clampf(full - age_seconds, full * MIN_AGED_FRACTION, full)


## Com 2 tempos cheios de idade, já chega podre (o que não vira outra coisa não some do chão).
static func is_rotten_by_age(item: ItemData, age_seconds: float) -> bool:
	return item.is_perishable() and item.spoils_into != null and age_seconds >= item.spoil_epoch_seconds * 2.0


## É o resultado do estrago de algum perecível (carne podre, comida estragada)?
static func is_rotten_form(item: ItemData) -> bool:
	for other in Catalog.get_items():
		if other.is_perishable() and other.spoils_into == item:
			return true
	return false


## Anda o relógio de uma pilha (`stack["left"]`) e devolve quantas unidades ela perde.
static func advance(item: ItemData, stack: Dictionary, step: float, amount: int) -> int:
	var left := float(stack.get("left", item.spoil_epoch_seconds)) - step
	var lost := 0
	while left <= 0.0 and lost < amount:
		left += item.spoil_epoch_seconds
		lost += 1
	stack["left"] = maxf(left, 0.001)
	return lost


## Lê o relógio global de um save antigo (o formato novo não tem). Zera com dado ausente.
static func set_legacy_clock(data: Variant) -> void:
	_legacy_left.clear()
	if data is Dictionary:
		for id: Variant in data:
			var value: Variant = (data as Dictionary)[id]
			if (value is int or value is float) and is_finite(float(value)):
				_legacy_left[str(id)] = float(value)


static func legacy_left(item: ItemData) -> float:
	return clamp_left(item, float(_legacy_left.get(String(item.id), -1.0)))


## Compartimento: soma unidades com o tempo que trazem (fica o menor).
static func put_count(counts: Dictionary, lefts: Dictionary, id: String, amount: int, left: float) -> void:
	if amount <= 0:
		return
	var item := Catalog.find_item(StringName(id))
	var time := clamp_left(item, left)
	if time > 0.0:
		lefts[id] = minf(float(lefts.get(id, time)), time) if int(counts.get(id, 0)) > 0 else time
	counts[id] = int(counts.get(id, 0)) + amount


## Compartimento: tira unidades. Devolve o tempo que elas levam.
static func take_count(counts: Dictionary, lefts: Dictionary, id: String, amount: int) -> float:
	var left := float(lefts.get(id, -1.0))
	var rest := int(counts.get(id, 0)) - amount
	if rest > 0:
		counts[id] = rest
	else:
		counts.erase(id)
		lefts.erase(id)
	return left


## Compartimento: anda o estrago, tira 1 por vez de cada pilha vencida e devolve {item: quantas}.
## Quem chama decide onde vai o podre (sem lugar, some).
static func tick_counts(counts: Dictionary, lefts: Dictionary, delta: float) -> Dictionary:
	var rotted: Dictionary = {}
	if delta <= 0.0 or not is_finite(delta) or speed_mult <= 0.0:
		return rotted
	for id: String in counts.keys():
		var item := Catalog.find_item(StringName(id))
		if item == null or not item.is_perishable():
			continue
		var stack := {"left": float(lefts.get(id, item.spoil_epoch_seconds))}
		var lost := advance(item, stack, delta * speed_mult, int(counts[id]))
		lefts[id] = stack["left"]
		if lost > 0:
			take_count(counts, lefts, id, lost)
			rotted[item] = lost
	return rotted


## Lê os tempos salvos de um compartimento, na faixa. Save antigo (só "velhas") usa o relógio
## global salvo.
static func read_lefts(counts: Dictionary, saved: Variant, saved_old: Variant) -> Dictionary:
	var lefts := {}
	for id: String in counts:
		var item := Catalog.find_item(StringName(id))
		if item == null or not item.is_perishable():
			continue
		var value: Variant = (saved as Dictionary).get(id) if saved is Dictionary else null
		if value is int or value is float:
			lefts[id] = clamp_left(item, float(value))
		elif saved_old is Dictionary and DinoGenes.to_int((saved_old as Dictionary).get(id), 0) > 0:
			lefts[id] = legacy_left(item)
		else:
			lefts[id] = full_left(item)
	return lefts
