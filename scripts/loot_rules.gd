class_name LootRules
extends RefCounted
## Regras dos pertences que o jogador deixa ao morrer. O "pacote" é um dicionário
## compatível com JSON: {"items": {id: quantidade}, "slots": [9 ids], "equipped": id,
## "worn": {"chest": id, ...}, "old": {id: quantas são velhas, veja SpoilRules}, "restoring": bool, "eggs": [estado, ...] (um por unidade de ovo)}. "restoring" marca que o dono já começou a
## vestir de volta (uma pegada parcial não perde o que falta vestir na próxima).
## Os itens do jogo só têm quantidade (não há durabilidade):
## tudo o que cada item tem de estado é a quantidade e onde ele estava (barra, mão, corpo).
## Só quem hospeda mexe nos pacotes; dado de save passa por `sanitize`.

## Teto de uma pilha e de tipos de item num pacote vindo de fora (save).
const MAX_STACK: int = 9999
const MAX_KINDS: int = 200
const WORN_KEYS: Array[String] = ["chest", "legs", "feet", "off_hand"]


static func empty_pack() -> Dictionary:
	return {"items": {}, "old": {}, "slots": [], "equipped": "", "worn": {}, "restoring": false, "eggs": []}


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
	var eggs := EggRules.sanitize_list(source.get("eggs"))
	for egg in eggs:
		var egg_id := String(Catalog.find_egg_item(StringName(egg["species"])).id)
		items[egg_id] = int(items.get(egg_id, 0)) + 1
	pack["eggs"] = eggs
	pack["items"] = items
	var raw_old: Variant = source.get("old")
	if raw_old is Dictionary:
		pack["old"] = SpoilRules.sanitize(items, raw_old)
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


## Só no host: guarda tudo o que o jogador tem num pacote e esvazia o jogador (mochila,
## barra rápida, mão e corpo). A soma de unidades antes e depois é a mesma.
static func take_all(player: Player) -> Dictionary:
	var pack := empty_pack()
	var items: Dictionary[ItemData, int] = player.inventory.get_items()
	for item in items:
		(pack["items"] as Dictionary)[String(item.id)] = items[item]
		var old := player.inventory.get_old_amount(item)
		if old > 0:
			(pack["old"] as Dictionary)[String(item.id)] = old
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


## Só no host: passa para o jogador o que couber no peso e tira do pacote o que passou.
## O dono, com o corpo e a barra vazios, recebe de volta o que usava (só do que ele agora
## tem). Devolve quantas unidades entraram.
static func give_to(pack: Dictionary, player: Player, is_owner: bool) -> int:
	var moved := 0
	var items: Dictionary = pack["items"]
	var old: Dictionary = pack.get("old", {})
	var ids: Array = items.keys()
	ids.sort()
	for id: String in ids:
		var item := Catalog.find_item(StringName(id))
		if item == null:
			items.erase(id)
			continue
		if item.is_egg():
			continue
		var amount := int(items[id])
		var accepted := player.inventory.add_item_split(item, amount, SpoilRules.old_of(items, old, id))
		moved += accepted
		# A velha saiu primeiro.
		SpoilRules.take(items, old, id, accepted)
	moved += _give_eggs(pack, player)
	if is_owner:
		_restore_gear(pack, player)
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
