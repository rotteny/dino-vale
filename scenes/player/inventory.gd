class_name Inventory
extends Node
## Itens que um jogador carrega, limitados pelo peso (atributo Carga) e por `SLOTS` lugares, cada
## um com uma pilha (ItemStacks, docs/specs/pilhas.md). O que está vestido ou na mão fica à parte
## (`set_worn`): pesa, mas não ocupa lugar.
##
## Único lugar que guarda e altera os itens. A interface só escuta os sinais.
## No co-op, quem altera é quem hospeda; o dono do jogador recebe uma cópia.

## Lugares fixos da mochila.
const SLOTS: int = 30
## Teto de unidades de um item (a rede e o save nunca passam disso).
const MAX_STORED: int = 100000
## De quanto em quanto tempo o dono recebe a integridade dos ovos carregados.
const EGG_REFRESH_SECONDS: float = 5.0

## Emitido quando qualquer quantidade muda.
signal changed
## Emitido quando um item não coube inteiro (sem lugar, ou pelo peso se `allow_overweight` for falso).
signal item_rejected(item: ItemData)
## Emitido quando perecíveis apodrecem aqui (host e dono): `item` é o que apodreceu e `amount` quantas.
signal spoiled(item: ItemData, amount: int)
## Emitido quando os itens são trocados de uma vez pelos do save (não é ganho nem gasto).
signal restored
## No host: o dono pediu para largar unidades no chão (quantidade já conferida). Quem tira da
## mochila e põe no chão é o DeathManager, que cuida das sacolinhas.
signal drop_requested(item: ItemData, amount: int, slot: int)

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

var _stacks := ItemStacks.new(SLOTS)
## Vestidos e na mão: uma unidade cada, fora dos lugares ({"item", "amount": 1, "left": 0.0}).
var _worn: Array[Dictionary] = []
## Lugares dos ovos no save, esperando o estado deles (load_egg_save_data).
var _egg_places: Array = []
var _egg_refresh_left: float = EGG_REFRESH_SECONDS


func _ready() -> void:
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		tick_eggs(delta)
		tick_spoil(delta)
		return
	# No dono, o tempo só anda na tela; quem perde unidade é o host.
	for index in _stacks.size():
		var stack := _stacks.stack_at(index)
		if not stack.is_empty() and float(stack["left"]) > 0.0:
			stack["left"] = maxf(float(stack["left"]) - delta * SpoilRules.speed_mult, 0.0)


## Só quem hospeda: o estrago anda, 1 unidade por vez em cada pilha. Público para os testes.
func tick_spoil(delta: float) -> void:
	if not multiplayer.is_server():
		return
	var rotted := _stacks.tick(delta)
	if rotted.is_empty():
		return
	_announce_change()
	for item: ItemData in rotted:
		spoiled.emit(item, rotted[item])
		if _has_remote_owner():
			_receive_spoil.rpc_id(_get_owner_id(), item.id, rotted[item])


## Só quem hospeda: os ovos guardados envelhecem, sem chocar. Público para os testes.
func tick_eggs(delta: float) -> void:
	if not multiplayer.is_server():
		return
	var eggs := _stacks.get_eggs()
	if eggs.is_empty():
		return
	var spoiled_species := EggRules.tick_carried(eggs, delta)
	if not spoiled_species.is_empty():
		_stacks.keep_eggs(eggs)
	for species in spoiled_species:
		var item := Catalog.find_egg_item(species)
		spoiled.emit(item, 1)
		if _has_remote_owner():
			_receive_spoil.rpc_id(_get_owner_id(), item.id, 1)
	_egg_refresh_left -= delta
	if not spoiled_species.is_empty() or _egg_refresh_left <= 0.0:
		_egg_refresh_left = EGG_REFRESH_SECONDS
		_announce_change()


## Só quem hospeda: guarda um ovo com todo o estado dele (um lugar por ovo). Falso se não coube.
func add_egg(state: Dictionary) -> bool:
	var egg := EggRules.sanitize(state)
	if egg.is_empty():
		return false
	var item := Catalog.find_egg_item(StringName(egg["species"]))
	if item == null:
		return false
	if _get_room_for(item) < 1 or not _stacks.add_egg(item, egg):
		reject(item)
		return false
	_announce_change()
	return true


## Só quem hospeda: tira um ovo desta espécie (o do lugar `slot`, se for dela) e devolve o
## estado (vazio se não há).
func take_egg(species: StringName, slot: int = -1) -> Dictionary:
	var egg := _stacks.take_egg(species, slot)
	if not egg.is_empty():
		_announce_change()
	return egg


## Cópia dos ovos carregados (no dono, só o resumo).
func get_eggs() -> Array[Dictionary]:
	return _stacks.get_eggs().duplicate(true)


## Os ovos com o estado inteiro, para o save (só o host tem).
func get_egg_save_data() -> Array:
	return _stacks.get_eggs().duplicate(true)


## Só quem hospeda: restaura os ovos, depois de load_save_data. Não é ganho: não passa pelo peso
## nem pelos lugares.
func load_egg_save_data(data: Variant) -> void:
	for egg in _stacks.get_eggs():
		_stacks.take_egg(StringName(egg["species"]))
	var places := _egg_places.duplicate()
	for egg in EggRules.sanitize_list(data):
		var item := Catalog.find_egg_item(StringName(egg["species"]))
		if item == null:
			continue
		var index := -1
		for i in places.size():
			if places[i][1] == item:
				index = places[i][0]
				places.remove_at(i)
				break
		_stacks.restore_egg(item, egg, index)
	_announce_change()


## Só quem hospeda: o que está vestido ou na mão sai dos lugares; o que foi tirado volta (sem
## lugar livre, vira excedente: nada se perde).
func set_worn(items: Array[ItemData]) -> void:
	if not multiplayer.is_server():
		return
	var wanted := items.duplicate()
	var kept: Array[Dictionary] = []
	var removed: Array[Dictionary] = []
	for stack in _worn:
		var at := wanted.find(stack["item"])
		if at >= 0:
			wanted.remove_at(at)
			kept.append(stack)
		else:
			removed.append(stack)
	var added := false
	for item: ItemData in wanted:
		var home := _stacks.find(item) if item != null else -1
		if home >= 0 and not _stacks.take_at(home, 1).is_empty():
			# `home`: o lugar de onde saiu, onde continua aparecendo e para onde volta.
			kept.append({"item": item, "amount": 1, "left": 0.0, "home": home})
			added = true
	if removed.is_empty() and not added:
		return
	_worn = kept
	_reserve_worn_places()
	for stack in removed:
		_stacks.put_back(stack["item"], int(stack.get("home", -1)))
	_announce_change()


func _reserve_worn_places() -> void:
	_stacks.reserved.clear()
	for stack in _worn:
		var home := int(stack.get("home", -1))
		if home >= 0:
			_stacks.reserved.append(home)


## Quantos lugares mostrar: os fixos, os excedentes e, depois deles, o que está vestido.
func get_slot_count() -> int:
	return maxi(_stacks.size(), SLOTS) + _worn.size()


## Lugares ocupados (o vestido não conta).
func get_used_slots() -> int:
	return _stacks.used()


## A pilha do lugar (mochila e, do fim em diante, o vestido), ou {}. Só leitura.
func get_slot_stack(index: int) -> Dictionary:
	var base := maxi(_stacks.size(), SLOTS)
	if index >= base:
		return _worn[index - base] if index - base < _worn.size() else {}
	return _stacks.stack_at(index)


## O lugar é de uma peça vestida ou na mão?
func is_worn_slot(index: int) -> bool:
	return index >= maxi(_stacks.size(), SLOTS) and not get_slot_stack(index).is_empty()


## As pilhas como se mostram na grade: por lugar, [item, quantidade, lugar, vestido] ou null. O
## vestido aparece no lugar de onde saiu; se ele foi ocupado, nas casas vazias do fim (ou em
## casas a mais). Não ocupa lugar. `accepts` filtra.
func get_grid_stacks(accepts: Callable = Callable()) -> Array:
	var shown: Array = []
	shown.resize(maxi(_stacks.size(), SLOTS))
	for index in _stacks.size():
		var stack := _stacks.stack_at(index)
		if not stack.is_empty() and (not accepts.is_valid() or accepts.call(stack["item"])):
			shown[index] = [stack["item"], int(stack["amount"]), index, false]
	var base := shown.size()
	var spot := base - 1
	var homeless: Array[int] = []
	for i in _worn.size():
		var item: ItemData = _worn[i]["item"]
		if accepts.is_valid() and not accepts.call(item):
			continue
		var home := int(_worn[i].get("home", -1))
		if home >= 0 and home < base and shown[home] == null and _stacks.stack_at(home).is_empty():
			shown[home] = [item, 1, base + i, true]
		else:
			homeless.append(i)
	for i in homeless:
		var item: ItemData = _worn[i]["item"]
		while spot >= 0 and (shown[spot] != null or not _stacks.stack_at(spot).is_empty()):
			spot -= 1
		var entry := [item, 1, base + i, true]
		if spot >= 0:
			shown[spot] = entry
			spot -= 1
		else:
			shown.append(entry)
	return shown


## No dono: pede ao host para largar unidades no chão. Só intenção.
func request_drop(item: ItemData, amount: int, slot: int = -1) -> void:
	if item != null:
		_request_drop.rpc_id(1, String(item.id), amount, slot)


@rpc("any_peer", "call_local", "reliable")
func _request_drop(item_id: String, amount: int, slot: int) -> void:
	if not multiplayer.is_server() or item_id.length() > PlayerNeeds.MAX_ID_LENGTH:
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender != 0 and sender != _get_owner_id():
		push_warning("Largar: pedido de quem não é o dono descartado")
		return
	var item := Catalog.find_item(StringName(item_id))
	if item == null or amount < 1 or amount > get_amount(item):
		return
	drop_requested.emit(item, amount, slot)


## No dono: arrastar uma pilha para outro lugar da mochila (mover, juntar, trocar, dividir).
func request_arrange(from: int, to: int, amount: int) -> void:
	_request_arrange.rpc_id(1, from, to, amount)


@rpc("any_peer", "call_local", "reliable")
func _request_arrange(from: int, to: int, amount: int) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender != 0 and sender != _get_owner_id():
		push_warning("Arrumar mochila: pedido de quem não é o dono descartado")
		return
	arrange(from, to, amount)


## Só quem hospeda. Falso se não pode (lugar de fora da mochila, sem espaço).
func arrange(from: int, to: int, amount: int) -> bool:
	if to >= SLOTS or from >= maxi(_stacks.size(), SLOTS) or not _stacks.arrange(from, to, amount):
		return false
	_announce_change()
	return true


## No dono: pede ao host para organizar a mochila pelo critério, com o nome no idioma dele.
func request_organize(mode: ItemSort.Mode) -> void:
	_request_organize.rpc_id(1, mode, TranslationServer.get_locale())


@rpc("any_peer", "call_local", "reliable")
func _request_organize(mode: int, locale: String) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender != 0 and sender != _get_owner_id():
		push_warning("Organizar mochila: pedido de quem não é o dono descartado")
		return
	if not ItemSort.is_valid_request(mode, locale):
		push_warning("Organizar mochila: pedido fora da faixa descartado")
		return
	organize(mode as ItemSort.Mode, locale)


## Só quem hospeda. O vestido e o que está na mão ficam fora dos lugares e não se mexem.
func organize(mode: ItemSort.Mode, locale: String) -> void:
	if _stacks.organize(mode, locale):
		_announce_change()


## Guarda o que couber e devolve quantas unidades entraram. `left` é o tempo que o perecível
## traz (< 0: cheio).
func add_item(item: ItemData, amount: int, left: float = -1.0) -> int:
	# Ovo só entra com o estado dele (add_egg).
	if item.is_egg():
		return 0
	var accepted := _stacks.add(item, mini(amount, _get_room_for(item)), left)
	if accepted > 0:
		_announce_change()
	if accepted < amount:
		reject(item)
	return accepted


## Só quem hospeda: entrega uma unidade de `out_item` e recebe `in_item` no mesmo lugar.
## Não falha por falta de espaço (troca de sela).
func swap_single(out_item: ItemData, in_item: ItemData) -> bool:
	if not _stacks.swap_single(out_item, in_item):
		return false
	_announce_change()
	return true


## Gasta todos os itens da lista, ou nenhum se faltar algum.
func spend(cost: Dictionary[ItemData, int]) -> bool:
	if not has_items(cost):
		return false
	for item in cost:
		if item.is_egg():
			for i in cost[item]:
				_stacks.take_egg(item.egg_species)
		else:
			_take(item, cost[item], -1)
	_announce_change()
	return true


## Só quem hospeda: tira até `amount` unidades (do lugar `slot`, se for do item) e devolve as
## porções [quantidade, tempo que levam].
func take_portions(item: ItemData, amount: int, slot: int = -1) -> Array:
	if item == null or item.is_egg() or amount <= 0:
		return []
	var portions := _take(item, amount, slot)
	if not portions.is_empty():
		_announce_change()
	return portions


## Guarda o que couber de um item que já tem `age_seconds` de idade (chão, carcaça): o tempo
## que resta encurta e, velho demais, entra podre.
func add_item_aged(item: ItemData, amount: int, age_seconds: float) -> int:
	if not item.is_perishable() or age_seconds <= 0.0:
		return add_item(item, amount)
	if SpoilRules.is_rotten_by_age(item, age_seconds):
		return add_item(item.spoils_into, amount)
	return add_item(item, amount, SpoilRules.left_for_age(item, age_seconds))


func has_items(cost: Dictionary[ItemData, int]) -> bool:
	for item in cost:
		if get_amount(item) < cost[item]:
			return false
	return true


func get_amount(item: ItemData) -> int:
	var total := _stacks.get_amount(item)
	for stack in _worn:
		if stack["item"] == item:
			total += 1
	return total


## Cópia dos itens, para ninguém alterar o inventário por fora.
func get_items() -> Dictionary[ItemData, int]:
	var totals := _stacks.get_totals()
	for stack in _worn:
		var item: ItemData = stack["item"]
		totals[item] = totals.get(item, 0) + 1
	return totals


## Menor tempo (ritmo 1x) até uma pilha deste item perder 1 unidade; INF se não há.
func get_spoil_left(item: ItemData) -> float:
	return _stacks.min_left(item)


func get_weight() -> float:
	var total := extra_weight
	var items := get_items()
	for item in items:
		total += item.weight * items[item]
	return total


## Cabem estas unidades depois de gastar o custo? Serve para não gastar os ingredientes de uma
## receita cujo resultado não caberia (peso ou lugares, contando os que o custo libera).
func has_room_after_spending(cost: Dictionary[ItemData, int], item: ItemData, amount: int) -> bool:
	var gains: Dictionary[ItemData, int] = {item: amount}
	return has_room_after_exchange(cost, gains)


## Cabem os ganhos depois de gastar o custo? É a conta da troca (melhorar uma peça no
## lugar): paga o kit novo e recebe o que a peça velha devolve, num passo só. Se não
## coubesse, o material da peça velha sumiria.
func has_room_after_exchange(cost: Dictionary[ItemData, int], gains: Dictionary[ItemData, int]) -> bool:
	var after := _stacks.clone()
	var weight_after := get_weight()
	for ingredient in cost:
		after.take(ingredient, cost[ingredient])
		weight_after -= ingredient.weight * cost[ingredient]
	for gain in gains:
		if after.add(gain, gains[gain]) < gains[gain]:
			return false
		weight_after += gain.weight * gains[gain]
	return allow_overweight or weight_after <= max_weight + 0.001


## Cabem estas unidades agora?
func has_room_for(item: ItemData, amount: int) -> bool:
	return _get_room_for(item) >= amount


## Quantas unidades deste item ainda cabem (lugares e, se for o caso, peso).
func get_room_for(item: ItemData) -> int:
	return _get_room_for(item)


## Avisa o dono de que algo não coube (o item fica na origem).
func reject(item: ItemData) -> void:
	item_rejected.emit(item)
	if _has_remote_owner():
		_receive_rejection.rpc_id(_get_owner_id(), item.id)


func _get_room_for(item: ItemData) -> int:
	var room := _stacks.room_for(item)
	if allow_overweight or item.weight <= 0.0:
		return room
	# A folga mínima evita perder uma unidade por arredondamento de decimais.
	return mini(room, maxi(0, floori((max_weight - get_weight()) / item.weight + 0.001)))


## Tira do lugar pedido (se for do item), depois das outras pilhas e por fim do vestido.
func _take(item: ItemData, amount: int, slot: int) -> Array:
	var portions: Array = []
	var missing := amount
	if slot >= 0 and get_slot_stack(slot).get("item") == item:
		if is_worn_slot(slot):
			_worn.remove_at(slot - maxi(_stacks.size(), SLOTS))
			_reserve_worn_places()
			portions.append([1, 0.0])
		else:
			portions = _stacks.take_at(slot, missing)
		for portion: Array in portions:
			missing -= portion[0]
	for portion: Array in _stacks.take(item, missing):
		portions.append(portion)
		missing -= portion[0]
	for index in range(_worn.size() - 1, -1, -1):
		if missing > 0 and _worn[index]["item"] == item:
			_worn.remove_at(index)
			_reserve_worn_places()
			portions.append([1, 0.0])
			missing -= 1
	return portions


func _get_owner_id() -> int:
	return get_parent().get_multiplayer_authority()


func _has_remote_owner() -> bool:
	return _get_owner_id() in multiplayer.get_peers()


func _announce_change() -> void:
	changed.emit()
	if not _has_remote_owner():
		return
	var worn: Array = []
	for stack in _worn:
		worn.append([String((stack["item"] as ItemData).id), int(stack.get("home", -1))])
	var eggs: Array = []
	for egg in _stacks.get_eggs():
		eggs.append({
			"species": egg["species"], "age": egg["age"],
			"incubation": egg["incubation"], "integrity": egg["integrity"],
		})
	_receive_items.rpc_id(_get_owner_id(), _stacks.get_layout(), worn, eggs)


@rpc("authority", "reliable")
func _receive_items(layout: Array, worn: Array, eggs: Array) -> void:
	_stacks.set_layout(layout, eggs)
	_worn.clear()
	for entry: Variant in worn:
		if not entry is Array or (entry as Array).size() < 2:
			continue
		var item := Catalog.find_item(StringName(str(entry[0])))
		if item != null:
			_worn.append({"item": item, "amount": 1, "left": 0.0, "home": DinoGenes.to_int(entry[1], -1)})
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
	var items := get_items()
	for item: ItemData in items:
		data[String(item.id)] = items[item]
	return data


## As pilhas por lugar, para o save (campo aditivo). O vestido vai no fim, marcado.
func get_slot_save_data() -> Array:
	var data := _stacks.to_data()
	for stack in _worn:
		data.append({"id": String((stack["item"] as ItemData).id), "n": 1, "worn": true, "at": int(stack.get("home", -1))})
	return data


## Troca os itens pelos do save. Roda em todos os computadores, com os mesmos dados, então não
## precisa avisar ninguém pela rede. Com `slots`, cada pilha volta ao seu lugar; save antigo tem
## só `data` ({id: quantidade}) e `aging` (as "velhas"). Nada se perde: o que passar dos lugares
## vira excedente.
func load_save_data(data: Dictionary, slots: Variant = null, aging: Variant = null) -> void:
	restored.emit()
	_stacks.clear()
	_worn.clear()
	_stacks.reserved.clear()
	_egg_places.clear()
	if slots is Array and not (slots as Array).is_empty():
		var main: Array = []
		for entry: Variant in slots:
			if entry is Dictionary and (entry as Dictionary).get("worn", false) == true:
				var item := Catalog.find_item(StringName(str((entry as Dictionary).get("id", ""))))
				if item != null and not item.is_egg() and _worn.size() < EquipmentRules.SLOT_KEYS.size():
					var home := clampi(DinoGenes.to_int((entry as Dictionary).get("at"), -1), -1, SLOTS - 1)
					_worn.append({"item": item, "amount": 1, "left": 0.0, "home": home})
			else:
				main.append(entry)
		_egg_places = _stacks.load_data(main)
		_reserve_worn_places()
	else:
		# Ovos voltam por load_egg_save_data, só no host.
		_stacks.load_totals(data, aging, SpoilRules.legacy_left)
	changed.emit()


## Faixa de peso do jogador (CarryRules): normal, pesado (80%) ou sobrecarregado (100%).
func get_load_band() -> CarryRules.Band:
	return CarryRules.band_for(get_weight(), max_weight)


## Peso carregado como fração da Carga (1,0 = 100%).
func get_load_ratio() -> float:
	return get_weight() / max_weight if max_weight > 0.0 else 0.0
