class_name SpoilRules
extends RefCounted
## Regra do estrago em duas gerações (spec fogueira-comida-pilao, A3).
##
## Cada contêiner guarda, por item, `counts` (quantas unidades) e `old` (quantas dessas são
## "velhas", sempre um subconjunto). Na virada de época do item (SpoilClock), as velhas viram o
## item podre e todas as frescas viram velhas. Cada unidade dura entre 1 e 2 épocas, sem float
## por unidade e sem poder "rejuvenescer" a velha misturando com fresca. Ao gastar, sai a velha
## primeiro. As chaves podem ser ItemData (inventário) ou ids em texto (comedouro, fogueira).


## Quantas unidades velhas existem (nunca mais que o total).
static func old_of(counts: Dictionary, old: Dictionary, key: Variant) -> int:
	return clampi(int(old.get(key, 0)), 0, int(counts.get(key, 0)))


## Tira `amount` unidades (a velha primeiro). Altera os dois dicionários no lugar.
static func take(counts: Dictionary, old: Dictionary, key: Variant, amount: int) -> void:
	var have := int(counts.get(key, 0))
	var taken := clampi(amount, 0, have)
	if taken <= 0:
		return
	var old_left := old_of(counts, old, key) - taken
	if have - taken <= 0:
		counts.erase(key)
		old.erase(key)
		return
	counts[key] = have - taken
	if old_left > 0:
		old[key] = old_left
	else:
		old.erase(key)


## Soma unidades frescas.
static func add_fresh(counts: Dictionary, key: Variant, amount: int) -> void:
	if amount > 0:
		counts[key] = int(counts.get(key, 0)) + amount


## Soma unidades com uma idade em épocas: abaixo de 1 entra fresca, de 1 a 2 entra velha e
## acima de 2 entra podre (como `rotten_key`). Serve ao chão e à carcaça.
static func add_aged(counts: Dictionary, old: Dictionary, key: Variant, rotten_key: Variant, amount: int, age_epochs: float) -> void:
	if amount <= 0:
		return
	if age_epochs >= 2.0:
		add_fresh(counts, rotten_key, amount)
		return
	add_fresh(counts, key, amount)
	if age_epochs >= 1.0:
		old[key] = old_of(counts, old, key) + amount


## Moveu `amount` unidades de um contêiner para outro, preservando a idade: sai a velha primeiro
## e as velhas que saíram entram velhas no destino.
static func move(from_counts: Dictionary, from_old: Dictionary, to_counts: Dictionary, to_old: Dictionary, key: Variant, amount: int) -> int:
	var moved := clampi(amount, 0, int(from_counts.get(key, 0)))
	if moved <= 0:
		return 0
	var moved_old := mini(old_of(from_counts, from_old, key), moved)
	take(from_counts, from_old, key, moved)
	add_fresh(to_counts, key, moved)
	if moved_old > 0:
		to_old[key] = old_of(to_counts, to_old, key) + moved_old
	return moved


## Virada de época: as velhas apodrecem (viram `into_key`) e as frescas ficam velhas. Devolve
## quantas apodreceram.
static func turn(counts: Dictionary, old: Dictionary, key: Variant, into_key: Variant) -> int:
	var total := int(counts.get(key, 0))
	if total <= 0:
		old.erase(key)
		return 0
	var rotted := old_of(counts, old, key)
	if rotted > 0:
		counts[into_key] = int(counts.get(into_key, 0)) + rotted
	if total - rotted > 0:
		counts[key] = total - rotted
		old[key] = total - rotted
	else:
		counts.erase(key)
		old.erase(key)
	return rotted


## Save é dado não confiável: corta `old` para ficar dentro do total de cada chave.
static func sanitize(counts: Dictionary, old: Dictionary) -> Dictionary:
	var clean := {}
	for key: Variant in old:
		var value: Variant = old[key]
		if not (value is int or value is float) or not counts.has(key):
			continue
		var amount := clampi(int(value), 0, int(counts[key]))
		if amount > 0:
			clean[key] = amount
	return clean
