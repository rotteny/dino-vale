class_name ItemStacks
extends RefCounted
## Pilhas de itens em lugares (docs/specs/pilhas.md): mochila, caixas de guardar, bolsa do dino e
## sacolinha usam este mesmo modelo. Cada lugar leva um tipo, até `ItemData.max_stack`, e o
## relógio de estrago da pilha.
##
## Lugar = {} (vazio) ou {"item": ItemData, "amount": int, "left": float} (ovo: mais "egg").
## `left` são os segundos (ritmo 1x) até a pilha perder 1 unidade; perdida, volta ao tempo cheio.
## Juntar fica com o menor; dividir copia.
##
## Excedente: o que um save antigo traz além dos lugares fica do lugar `slot_count` em diante.
## Sai e se usa normalmente, mas não recebe nada, e nenhum lugar novo abre enquanto durar.

## Teto de lugares excedentes (save é dado não confiável).
const MAX_EXCESS_SLOTS: int = 200
## Teto de unidades de um item (a rede e o save nunca passam disso).
const MAX_UNITS: int = 100000

## Lugares (0 = sem limite, só o do dono: peso ou capacidade).
var slot_count: int = 0

var _slots: Array[Dictionary] = []
## Lugares vazios guardados para quem saiu e volta (o que está vestido ou na mão): item novo só
## cai neles quando não há outro lugar.
var reserved: Array[int] = []


func _init(count: int = 0) -> void:
	slot_count = count


## Quantos lugares existem agora (contando vazios no meio e excedentes).
func size() -> int:
	return _slots.size()


## A pilha do lugar, ou {} se vazio ou fora da faixa. Não altere o que volta.
func stack_at(index: int) -> Dictionary:
	return _slots[index] if index >= 0 and index < _slots.size() else {}


## Lugares ocupados.
func used() -> int:
	var count := 0
	for stack in _slots:
		if not stack.is_empty():
			count += 1
	return count


func is_empty() -> bool:
	return used() == 0


func get_amount(item: ItemData) -> int:
	var total := 0
	for stack in _slots:
		if not stack.is_empty() and stack["item"] == item:
			total += int(stack["amount"])
	return total


func get_totals() -> Dictionary[ItemData, int]:
	var totals: Dictionary[ItemData, int] = {}
	for stack in _slots:
		if not stack.is_empty():
			var item: ItemData = stack["item"]
			totals[item] = totals.get(item, 0) + int(stack["amount"])
	return totals


## Quantas unidades de `item` ainda cabem nos lugares.
func room_for(item: ItemData) -> int:
	if item == null:
		return 0
	if slot_count <= 0:
		return maxi(0, MAX_UNITS - get_amount(item))
	var room := 0
	if not item.is_egg():
		for index in mini(_slots.size(), slot_count):
			var stack := _slots[index]
			if not stack.is_empty() and stack["item"] == item:
				room += maxi(0, item.max_stack - int(stack["amount"]))
	return room + maxi(0, slot_count - used()) * item.max_stack


## Guarda o que couber (nas pilhas abertas e depois em lugar vazio) e devolve quantas entraram.
## `left` < 0: tempo cheio. Ovo só entra por add_egg.
func add(item: ItemData, amount: int, left: float = -1.0) -> int:
	if item == null or item.is_egg():
		return 0
	var accepted := clampi(mini(amount, room_for(item)), 0, MAX_UNITS)
	if accepted > 0:
		_fill(item, accepted, SpoilRules.clamp_left(item, left))
	return accepted


## Põe um ovo (um lugar por ovo, com o estado dele). Falso se não há lugar.
func add_egg(item: ItemData, state: Dictionary) -> bool:
	if item == null or room_for(item) < 1:
		return false
	_place({"item": item, "amount": 1, "left": 0.0, "egg": state})
	return true


## Troca uma unidade de `out_item` (pilha de 1) por `in_item` no mesmo lugar, sem precisar de
## lugar livre: serve para a troca de sela. Falso se não há essa pilha.
func swap_single(out_item: ItemData, in_item: ItemData) -> bool:
	for index in _slots.size():
		var stack := _slots[index]
		if not stack.is_empty() and stack["item"] == out_item and int(stack["amount"]) == 1:
			_slots[index] = {"item": in_item, "amount": 1, "left": SpoilRules.clamp_left(in_item, -1.0)}
			return true
	return false


## Tira até `amount` unidades do item e devolve as porções [quantidade, left]. Perecível sai da
## pilha com menos tempo; o resto, da menor pilha (libera lugar).
func take(item: ItemData, amount: int) -> Array:
	var indexes: Array[int] = []
	for index in _slots.size():
		if not _slots[index].is_empty() and _slots[index]["item"] == item:
			indexes.append(index)
	var key := "left" if item != null and item.is_perishable() else "amount"
	indexes.sort_custom(func(a: int, b: int) -> bool:
		var first := float(_slots[a][key])
		var second := float(_slots[b][key])
		return a > b if first == second else first < second)
	var portions: Array = []
	var missing := amount
	for index in indexes:
		if missing <= 0:
			break
		var taken := mini(missing, int(_slots[index]["amount"]))
		portions.append([taken, float(_slots[index]["left"])])
		_shrink(index, taken)
		missing -= taken
	_settle()
	return portions


## Como take, mas da pilha do lugar `index`.
func take_at(index: int, amount: int) -> Array:
	var stack := stack_at(index)
	var taken := mini(amount, int(stack.get("amount", 0)))
	if taken <= 0:
		return []
	var portions: Array = [[taken, float(stack["left"])]]
	_shrink(index, taken)
	_settle()
	return portions


## Os estados dos ovos, na ordem dos lugares (as próprias referências).
func get_eggs() -> Array[Dictionary]:
	var eggs: Array[Dictionary] = []
	for stack in _slots:
		if stack.has("egg"):
			eggs.append(stack["egg"])
	return eggs


## Tira um ovo: o do lugar `index`, se for desta espécie; senão o primeiro dela. {} se não há.
func take_egg(species: StringName, index: int = -1) -> Dictionary:
	var candidates: Array = [index]
	candidates.append_array(range(_slots.size()))
	for i: int in candidates:
		var stack := stack_at(i)
		if stack.has("egg") and StringName((stack["egg"] as Dictionary).get("species", "")) == species:
			var egg: Dictionary = stack["egg"]
			_slots[i] = {}
			_settle()
			return egg
	return {}


## Tira os ovos cujo estado não está mais em `kept` (os que estragaram).
func keep_eggs(kept: Array[Dictionary]) -> void:
	for index in _slots.size():
		if _slots[index].has("egg") and not kept.any(
				func(egg: Dictionary) -> bool: return is_same(egg, _slots[index]["egg"])):
			_slots[index] = {}
	_settle()


## Arrastar dentro da mesma grade: move, junta ou troca; parte da pilha vai para lugar vazio ou
## pilha do mesmo item. Falso se não pode. Excedente não recebe.
func arrange(from: int, to: int, amount: int) -> bool:
	var source := stack_at(from)
	if source.is_empty() or from == to or to < 0 or amount < 1:
		return false
	if (slot_count > 0 and to >= slot_count) or (slot_count <= 0 and to >= _slots.size() + 1):
		return false
	var count := mini(amount, int(source["amount"]))
	var whole := count == int(source["amount"])
	_grow(to + 1)
	var target := _slots[to]
	if target.is_empty():
		if whole:
			_slots[to] = source
			_slots[from] = {}
		else:
			if slot_count > 0 and used() >= slot_count:
				return false
			_slots[to] = {"item": source["item"], "amount": count, "left": source["left"]}
			source["amount"] = int(source["amount"]) - count
	elif target["item"] == source["item"] and not source.has("egg") \
			and int(target["amount"]) < (target["item"] as ItemData).max_stack:
		var moved := mini(count, (target["item"] as ItemData).max_stack - int(target["amount"]))
		target["amount"] = int(target["amount"]) + moved
		target["left"] = minf(float(target["left"]), float(source["left"]))
		_shrink(from, moved)
	elif whole and (slot_count <= 0 or from < slot_count):
		_slots[to] = source
		_slots[from] = target
	else:
		return false
	_settle()
	return true


## Organizar (ItemSort): junta as incompletas, ordena e encosta tudo no começo; o que passar dos
## lugares continua excedente, no fim. Falso se já estava assim.
func organize(mode: ItemSort.Mode, locale: String) -> bool:
	var ordered := ItemSort.arranged(_slots, mode, locale)
	var same := ordered.size() == _slots.size()
	for index in ordered.size():
		if not same:
			break
		same = is_same(ordered[index], _slots[index])
	if same:
		return false
	_slots = ordered
	return true


## Anda o estrago: cada pilha vencida perde 1 unidade e volta ao tempo cheio. O que sai vira o
## item podre; sem lugar (ou se o podre também estragou), some. Devolve {item: quantas saíram}.
func tick(delta: float, factor: float = 1.0) -> Dictionary:
	var rotted: Dictionary = {}
	if delta <= 0.0 or not is_finite(delta) or factor <= 0.0 or SpoilRules.speed_mult <= 0.0:
		return rotted
	var step := delta * SpoilRules.speed_mult / factor
	for index in _slots.size():
		var stack := _slots[index]
		if stack.is_empty() or not (stack["item"] as ItemData).is_perishable():
			continue
		var item: ItemData = stack["item"]
		var lost := SpoilRules.advance(item, stack, step, int(stack["amount"]))
		if lost > 0:
			rotted[item] = int(rotted.get(item, 0)) + lost
			_shrink(index, lost)
	if rotted.is_empty():
		return rotted
	_settle()
	for item: ItemData in rotted:
		if item.spoils_into != null:
			add(item.spoils_into, rotted[item])
	return rotted


## Menor tempo (ritmo 1x) das pilhas do item; INF se não há ou não estraga.
func min_left(item: ItemData) -> float:
	var least := INF
	if item == null or not item.is_perishable():
		return least
	for stack in _slots:
		if not stack.is_empty() and stack["item"] == item:
			least = minf(least, float(stack["left"]))
	return least


func clear() -> void:
	_slots.clear()


func clone() -> ItemStacks:
	var copy := ItemStacks.new(slot_count)
	for stack in _slots:
		copy._slots.append(stack.duplicate())
	return copy


## Para a rede: [id, quantidade, left] por lugar ([] = vazio). `with_left` falso omite o tempo
## (caixas: só se manda de novo quando o conteúdo muda).
func get_layout(with_left: bool = true) -> Array:
	var layout: Array = []
	for stack in _slots:
		if stack.is_empty():
			layout.append([])
			continue
		var entry: Array = [String((stack["item"] as ItemData).id), int(stack["amount"])]
		if with_left:
			entry.append(float(stack["left"]))
		layout.append(entry)
	return layout


## Nos outros computadores: refaz as pilhas pelo que o host mandou.
func set_layout(layout: Array, eggs: Array = []) -> void:
	_slots.clear()
	var egg_index := 0
	for entry: Variant in layout:
		var stack := {}
		if entry is Array and (entry as Array).size() >= 2:
			var item := Catalog.find_item(StringName(str(entry[0])))
			if item != null:
				stack = {
					"item": item, "amount": clampi(DinoGenes.to_int(entry[1], 0), 1, MAX_UNITS),
					"left": float(entry[2]) if (entry as Array).size() > 2 else SpoilRules.full_left(item),
				}
				if item.is_egg() and egg_index < eggs.size():
					stack["egg"] = eggs[egg_index]
					egg_index += 1
		_slots.append(stack)


## Para o save: {"id", "n", "left"} por lugar ({} = vazio). Ovo vai sem o estado (segredo do
## host, salvo à parte).
func to_data() -> Array:
	var data: Array = []
	for stack in _slots:
		if stack.is_empty():
			data.append({})
			continue
		data.append({
			"id": String((stack["item"] as ItemData).id), "n": int(stack["amount"]),
			"left": float(stack["left"]),
		})
	return data


## Carrega to_data. Dado de fora: id desconhecido ou recusado por `allow` é ignorado, o que passa
## da pilha vira outra pilha, o tempo fica na faixa. Ovo não entra aqui (volta com o estado).
## Devolve [[lugar, item]] dos ovos, para quem tem o estado.
func load_data(data: Variant, allow: Callable = Callable()) -> Array:
	_slots.clear()
	var egg_places: Array = []
	if not data is Array:
		return egg_places
	var overflow: Array = []
	var limit := (slot_count if slot_count > 0 else MAX_UNITS) + MAX_EXCESS_SLOTS
	for index in mini((data as Array).size(), limit):
		_grow(index + 1)
		var entry: Variant = data[index]
		if not entry is Dictionary:
			continue
		var item := Catalog.find_item(StringName(str((entry as Dictionary).get("id", ""))))
		if item == null or (allow.is_valid() and not allow.call(item)):
			continue
		if item.is_egg():
			egg_places.append([index, item])
			continue
		var amount := clampi(DinoGenes.to_int((entry as Dictionary).get("n"), 0), 0, MAX_UNITS)
		if amount <= 0:
			continue
		var raw: Variant = (entry as Dictionary).get("left")
		var left := SpoilRules.clamp_left(item, float(raw) if raw is float or raw is int else -1.0)
		var here := mini(amount, item.max_stack)
		_slots[index] = {"item": item, "amount": here, "left": left}
		if amount > here:
			overflow.append([item, amount - here, left])
	for extra: Array in overflow:
		append(extra[0], extra[1], extra[2])
	_trim()
	return egg_places


## Carrega o formato antigo ({id: quantidade} e {id: velhas}), na ordem do Catalog. `old_left`
## dá o tempo das pilhas de um item que tinha unidades velhas. Nada se perde: o que passa dos
## lugares vira excedente.
func load_totals(totals: Variant, old: Variant, old_left: Callable, allow: Callable = Callable()) -> void:
	_slots.clear()
	if not totals is Dictionary:
		return
	var sums: Dictionary[ItemData, int] = {}
	for id: Variant in totals:
		var item := Catalog.find_item(StringName(str(id)))
		var value: Variant = (totals as Dictionary)[id]
		if item == null or item.is_egg() or not (value is int or value is float) or not is_finite(float(value)):
			continue
		if allow.is_valid() and not allow.call(item):
			continue
		# Soma: um item antigo pode virar um que o save já tem.
		sums[item] = mini(sums.get(item, 0) + maxi(int(value), 0), MAX_UNITS)
	for item: ItemData in Catalog.get_items():
		var amount: int = sums.get(item, 0)
		if amount <= 0:
			continue
		var left := SpoilRules.full_left(item)
		if old is Dictionary and DinoGenes.to_int((old as Dictionary).get(String(item.id)), 0) > 0:
			left = SpoilRules.clamp_left(item, float(old_left.call(item)))
		append(item, amount, left)


## Guarda sem respeitar os lugares (carga de save): o que passar vira excedente, até o teto.
func append(item: ItemData, amount: int, left: float = -1.0) -> void:
	var missing := amount
	var time := SpoilRules.clamp_left(item, left)
	while missing > 0 and _slots.size() <= maxi(slot_count, 0) + MAX_EXCESS_SLOTS * (1 if slot_count > 0 else 50):
		var here := mini(missing, item.max_stack)
		_place({"item": item, "amount": here, "left": time})
		missing -= here


## Põe um ovo num lugar pedido (se livre) ou no primeiro livre, mesmo que excedente (carga).
func restore_egg(item: ItemData, state: Dictionary, index: int = -1) -> void:
	var stack := {"item": item, "amount": 1, "left": 0.0, "egg": state}
	if index >= 0 and index < _slots.size() + 1:
		_grow(index + 1)
		if _slots[index].is_empty():
			_slots[index] = stack
			return
	_place(stack)


## Enche as pilhas abertas e abre lugares. Quem chama já conferiu o espaço.
func _fill(item: ItemData, amount: int, left: float) -> void:
	var missing := amount
	var limit := slot_count if slot_count > 0 else _slots.size()
	for index in mini(_slots.size(), limit):
		var stack := _slots[index]
		if missing <= 0:
			break
		if stack.is_empty() or stack["item"] != item or int(stack["amount"]) >= item.max_stack:
			continue
		var here := mini(missing, item.max_stack - int(stack["amount"]))
		stack["amount"] = int(stack["amount"]) + here
		stack["left"] = minf(float(stack["left"]), left)
		missing -= here
	while missing > 0:
		var here := mini(missing, item.max_stack)
		_place({"item": item, "amount": here, "left": left})
		missing -= here


func _place(stack: Dictionary) -> void:
	var fallback := -1
	for index in _slots.size():
		if _slots[index].is_empty():
			if not reserved.has(index):
				_slots[index] = stack
				return
			if fallback < 0:
				fallback = index
	var next := _slots.size()
	while reserved.has(next):
		next += 1
	if fallback >= 0 and slot_count > 0 and next >= slot_count:
		_slots[fallback] = stack
		return
	_grow(next + 1)
	_slots[next] = stack


## O primeiro lugar com o item, ou -1.
func find(item: ItemData) -> int:
	for index in _slots.size():
		if not _slots[index].is_empty() and _slots[index]["item"] == item:
			return index
	return -1


## Devolve 1 unidade ao lugar de onde saiu; ocupado (ou desconhecido), vai para outro.
func put_back(item: ItemData, index: int) -> void:
	if index >= 0 and (slot_count <= 0 or index < slot_count) and stack_at(index).is_empty():
		_grow(index + 1)
		_slots[index] = {"item": item, "amount": 1, "left": SpoilRules.clamp_left(item, -1.0)}
		return
	append(item, 1)


func _grow(length: int) -> void:
	while _slots.size() < length:
		_slots.append({})


func _shrink(index: int, amount: int) -> void:
	_slots[index]["amount"] = int(_slots[index]["amount"]) - amount
	if int(_slots[index]["amount"]) <= 0:
		_slots[index] = {}


## Lugar comum que abriu recebe a última pilha excedente (o excedente some sozinho).
func _settle() -> void:
	if slot_count > 0 and _slots.size() > slot_count:
		var hole := 0
		var last := _slots.size() - 1
		while hole < slot_count and last >= slot_count:
			if not _slots[hole].is_empty():
				hole += 1
			elif _slots[last].is_empty():
				last -= 1
			else:
				_slots[hole] = _slots[last]
				_slots[last] = {}
	_trim()


func _trim() -> void:
	while not _slots.is_empty() and _slots.back().is_empty():
		_slots.pop_back()
