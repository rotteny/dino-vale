class_name LootRules
extends RefCounted
## Regras dos pertences que o jogador deixa ao morrer. O "pacote" é um dicionário
## compatível com JSON: {"items": {id: quantidade}, "stacks": [{"id", "n", "left"}] (as pilhas e o
## tempo de estrago de cada; `items` é a soma), "slots": [9 ids], "equipped": id,
## "worn": {"chest": id, ...}, "restoring": bool, "eggs": [estado, ...] (um por unidade de ovo)}. "restoring" marca que o dono já começou a
## vestir de volta (uma pegada parcial não perde o que falta vestir na próxima).
## Os itens do jogo só têm quantidade (não há durabilidade):
## tudo o que cada item tem de estado é a quantidade e onde ele estava (barra, mão, corpo).
## Só quem hospeda mexe nos pacotes; dado de save passa por `sanitize`.

## Teto de uma pilha e de tipos de item num pacote vindo de fora (save).
const MAX_STACK: int = 9999
const MAX_KINDS: int = 200
const MAX_STACKS: int = 600
const WORN_KEYS: Array[String] = ["chest", "legs", "feet", "off_hand"]


static func empty_pack() -> Dictionary:
	return {"items": {}, "stacks": [], "slots": [], "equipped": "", "worn": {}, "restoring": false, "eggs": []}


## Pacote sem itens: não há o que guardar (barra e corpo só apontam para itens).
static func is_empty(pack: Dictionary) -> bool:
	var items: Variant = pack.get("items")
	return not items is Dictionary or (items as Dictionary).is_empty()


## Soma das unidades do pacote (para conferir que nada se perdeu).
static func count_units(pack: Dictionary) -> int:
	var total := 0
	var items: Variant = pack.get("items")
	if items is Dictionary:
		for id: Variant in items:
			total += int(items[id])
	return total


## Limpa um pacote de fora (save): só ids que existem, quantidades de 1 a MAX_STACK, no
## máximo MAX_KINDS tipos, barra com 9 ids sem repetir e peças no slot certo.
static func sanitize(raw: Variant) -> Dictionary:
	var pack := empty_pack()
	if not raw is Dictionary:
		return pack
	var source := raw as Dictionary
	var items := {}
	var raw_items: Variant = source.get("items")
	if raw_items is Dictionary:
		for id: Variant in raw_items:
			if items.size() >= MAX_KINDS:
				break
			var amount: Variant = (raw_items as Dictionary)[id]
			if not (id is String or id is StringName) or not (amount is int or amount is float):
				continue
			if not is_finite(float(amount)):
				continue
			var item := Catalog.find_item(StringName(id))
			# A quantidade de ovo sai da lista de estados, abaixo.
			if item == null or item.is_egg() or int(amount) < 1:
				continue
			items[String(item.id)] = mini(int(items.get(String(item.id), 0)) + int(amount), MAX_STACK)
	var stacks := _sanitize_stacks(source.get("stacks"), items, source.get("old"))
	var eggs := EggRules.sanitize_list(source.get("eggs"))
	for egg in eggs:
		var egg_id := String(Catalog.find_egg_item(StringName(egg["species"])).id)
		items[egg_id] = int(items.get(egg_id, 0)) + 1
	pack["eggs"] = eggs
	pack["stacks"] = stacks
	pack["items"] = items
	pack["slots"] = _sanitize_slots(source.get("slots"))
	var equipped := _sanitize_id(source.get("equipped"))
	pack["equipped"] = equipped if (pack["slots"] as Array).has(equipped) else ""
	var worn := {}
	var raw_worn: Variant = source.get("worn")
	if raw_worn is Dictionary:
		for key in WORN_KEYS:
			var id := _sanitize_id((raw_worn as Dictionary).get(key))
			var item := Catalog.find_item(StringName(id)) if not id.is_empty() else null
			if item != null and items.has(id) and _slot_key_of(item) == key:
				worn[key] = id
	pack["worn"] = worn
	pack["restoring"] = source.get("restoring", false) == true
	return pack


## Pilhas do pacote. Vale o que está em `raw`; o item que só está em `items` (save antigo, caixa que
## quebrou) vira pilhas aqui, com o tempo cheio (ou o do relógio salvo, se tinha velhas).
## Acerta `items` para a soma das pilhas.
static func _sanitize_stacks(raw: Variant, items: Dictionary, old: Variant) -> Array:
	var stacks: Array = []
	var sums := {}
	if raw is Array:
		for entry: Variant in raw:
			if stacks.size() >= MAX_STACKS or not entry is Dictionary:
				continue
			var item := Catalog.find_item(StringName(str((entry as Dictionary).get("id", ""))))
			if item == null or item.is_egg():
				continue
			var id := String(item.id)
			var amount := clampi(DinoGenes.to_int((entry as Dictionary).get("n"), 0), 0,
					mini(item.max_stack, MAX_STACK - int(sums.get(id, 0))))
			if amount <= 0:
				continue
			var left: Variant = (entry as Dictionary).get("left")
			stacks.append({"id": id, "n": amount,
					"left": SpoilRules.clamp_left(item, float(left) if left is float or left is int else -1.0)})
			sums[id] = int(sums.get(id, 0)) + amount
	for id: String in items.keys():
		if sums.has(id):
			continue
		var item := Catalog.find_item(StringName(id))
		var left := SpoilRules.full_left(item)
		if old is Dictionary and DinoGenes.to_int((old as Dictionary).get(id), 0) > 0:
			left = SpoilRules.legacy_left(item)
		var missing := int(items[id])
		while missing > 0 and stacks.size() < MAX_STACKS:
			var here := mini(missing, item.max_stack)
			stacks.append({"id": id, "n": here, "left": left})
			missing -= here
		sums[id] = int(items[id]) - missing
	items.clear()
	items.merge(sums)
	return stacks


## Junta uma porção ao pacote: completa uma pilha do mesmo item (fica o menor tempo) ou abre outra.
static func add_stack(pack: Dictionary, item: ItemData, amount: int, left: float) -> void:
	var id := String(item.id)
	var items: Dictionary = pack["items"]
	items[id] = int(items.get(id, 0)) + amount
	var missing := amount
	for stack: Dictionary in pack["stacks"]:
		if missing > 0 and stack["id"] == id and int(stack["n"]) < item.max_stack:
			var here := mini(missing, item.max_stack - int(stack["n"]))
			stack["n"] = int(stack["n"]) + here
			stack["left"] = minf(float(stack["left"]), left)
			missing -= here
	while missing > 0:
		var here := mini(missing, item.max_stack)
		(pack["stacks"] as Array).append({"id": id, "n": here, "left": left})
		missing -= here


## Anda o estrago das pilhas do pacote (1 unidade por vez). Devolve true se algo mudou.
static func tick_spoil(pack: Dictionary, delta: float) -> bool:
	if delta <= 0.0 or not is_finite(delta) or SpoilRules.speed_mult <= 0.0:
		return false
	var rotted: Dictionary = {}
	var stacks: Array = pack.get("stacks", [])
	for index in range(stacks.size() - 1, -1, -1):
		var stack: Dictionary = stacks[index]
		var item := Catalog.find_item(StringName(str(stack["id"])))
		if item == null or not item.is_perishable():
			continue
		var lost := SpoilRules.advance(item, stack, delta * SpoilRules.speed_mult, int(stack["n"]))
		if lost <= 0:
			continue
		rotted[item] = int(rotted.get(item, 0)) + lost
		stack["n"] = int(stack["n"]) - lost
		if int(stack["n"]) <= 0:
			stacks.remove_at(index)
	var items: Dictionary = pack["items"]
	for item: ItemData in rotted:
		var id := String(item.id)
		items[id] = int(items.get(id, 0)) - int(rotted[item])
		if int(items[id]) <= 0:
			items.erase(id)
		if item.spoils_into != null:
			add_stack(pack, item.spoils_into, rotted[item], SpoilRules.full_left(item.spoils_into))
	return not rotted.is_empty()


## Só no host: guarda tudo o que o jogador tem num pacote e esvazia o jogador (mochila,
## barra rápida, mão e corpo). A soma de unidades antes e depois é a mesma.
static func take_all(player: Player) -> Dictionary:
	var pack := empty_pack()
	var items: Dictionary[ItemData, int] = player.inventory.get_items()
	for item in items:
		(pack["items"] as Dictionary)[String(item.id)] = items[item]
	for entry: Dictionary in player.inventory.get_slot_save_data():
		var item := Catalog.find_item(StringName(str(entry.get("id", ""))))
		if item != null:
			(pack["stacks"] as Array).append(
					{"id": entry["id"], "n": entry["n"], "left": entry.get("left", SpoilRules.full_left(item))})
	pack["eggs"] = player.inventory.get_egg_save_data()
	var hotbar_data := player.hotbar.get_save_data()
	pack["slots"] = hotbar_data["slots"]
	pack["equipped"] = hotbar_data["equipped"]
	var worn := {}
	var equipment_data := player.equipment.get_save_data()
	for key in WORN_KEYS:
		if not String(equipment_data.get(key, "")).is_empty():
			worn[key] = equipment_data[key]
	pack["worn"] = worn
	player.equipment.load_save_data({})
	player.hotbar.set_layout_from_host([])
	player.inventory.spend(items)
	return sanitize(pack)


## Só no host: passa para o jogador o que couber e tira do pacote o que passou.
## O dono, com o corpo e a barra vazios, recebe de volta o que usava (só do que ele agora
## tem). Devolve quantas unidades entraram.
static func give_to(pack: Dictionary, player: Player, is_owner: bool) -> int:
	var moved := _give_stacks(pack, player)
	moved += _give_eggs(pack, player)
	if is_owner:
		_restore_gear(pack, player)
		# O que foi vestido liberou lugar: tenta de novo o que ficou.
		moved += _give_stacks(pack, player)
	return moved


## As pilhas que couberem, o que o dono usava primeiro (vestido, não ocupa lugar).
static func _give_stacks(pack: Dictionary, player: Player) -> int:
	var moved := 0
	var items: Dictionary = pack["items"]
	var gear: Array = (pack.get("worn", {}) as Dictionary).values()
	gear.append(pack.get("equipped", ""))
	var stacks: Array = (pack.get("stacks", []) as Array).duplicate()
	stacks.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return gear.has(x["id"]) and not gear.has(y["id"]))
	var kept: Array = []
	var rejected := {}
	for stack: Dictionary in stacks:
		var id := str(stack["id"])
		var item := Catalog.find_item(StringName(id))
		if item == null:
			items.erase(id)
			continue
		var amount := int(stack["n"])
		# Já recusado: não repete o aviso.
		var accepted := 0 if rejected.has(id) else player.inventory.add_item(item, amount, float(stack["left"]))
		moved += accepted
		if accepted < amount:
			rejected[id] = true
			kept.append({"id": id, "n": amount - accepted, "left": stack["left"]})
		items[id] = int(items.get(id, 0)) - accepted
		if int(items[id]) <= 0:
			items.erase(id)
	pack["stacks"] = kept
	return moved


static func _give_eggs(pack: Dictionary, player: Player) -> int:
	var moved := 0
	var items: Dictionary = pack["items"]
	var kept: Array = []
	for egg: Dictionary in pack.get("eggs", []):
		if not player.inventory.add_egg(egg):
			kept.append(egg)
			continue
		moved += 1
		var id := String(Catalog.find_egg_item(StringName(egg["species"])).id)
		items[id] = int(items.get(id, 0)) - 1
		if items[id] <= 0:
			items.erase(id)
	pack["eggs"] = kept
	return moved


static func _restore_gear(pack: Dictionary, player: Player) -> void:
	var inventory := player.inventory
	var hotbar_empty := true
	for index in Hotbar.SLOT_COUNT:
		if player.hotbar.get_slot_item(index) != null:
			hotbar_empty = false
	var slots: Array = pack.get("slots", [])
	if hotbar_empty and not slots.is_empty():
		var ids: Array[StringName] = []
		for id: Variant in slots:
			ids.append(StringName(id))
		player.hotbar.set_layout_from_host(ids)
		pack["slots"] = []
	var equipped := StringName(String(pack.get("equipped", "")))
	if equipped != &"" and player.hotbar.equipped_id == &"":
		var tool := Catalog.find_item(equipped)
		if tool != null and inventory.get_amount(tool) > 0 and player.hotbar.find_slot_of(tool) >= 0:
			player.hotbar.equipped_id = equipped
			pack["equipped"] = ""
	var worn: Dictionary = pack.get("worn", {})
	if worn.is_empty() or not (pack.get("restoring", false) == true or _body_is_empty(player)):
		return
	# load_save_data troca todos os slots de uma vez: leva junto o que já está vestido.
	var data := {}
	for slot in EquipmentRules.OWN_SLOTS:
		var current := player.equipment.get_in_slot(slot)
		if current != null:
			data[EquipmentRules.SLOT_KEYS[slot]] = String(current.id)
	var dressed := false
	for key: String in worn.keys():
		var item := Catalog.find_item(StringName(worn[key]))
		if not data.has(key) and item != null and inventory.get_amount(item) > 0:
			data[key] = worn[key]
			worn.erase(key)
			dressed = true
	if dressed:
		pack["restoring"] = true
		player.equipment.load_save_data(data)


static func _body_is_empty(player: Player) -> bool:
	for slot in EquipmentRules.OWN_SLOTS:
		if player.equipment.get_in_slot(slot) != null:
			return false
	return true


static func _sanitize_slots(raw: Variant) -> Array:
	var slots := []
	if not raw is Array:
		return slots
	var seen := {}
	for index in mini((raw as Array).size(), Hotbar.SLOT_COUNT):
		var id := _sanitize_id((raw as Array)[index])
		if not id.is_empty() and Catalog.find_item(StringName(id)) != null and not seen.has(id):
			seen[id] = true
			slots.append(id)
		else:
			slots.append("")
	return slots


static func _sanitize_id(value: Variant) -> String:
	if (value is String or value is StringName) and EquipmentRules.is_sane_id(value):
		return String(value)
	return ""


static func _slot_key_of(item: ItemData) -> String:
	var slot := EquipmentRules.slot_of(item)
	if slot < 0 or item.is_tool():
		return ""
	return EquipmentRules.SLOT_KEYS[slot]
