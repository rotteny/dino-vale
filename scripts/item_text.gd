class_name ItemText
extends RefCounted
## Textos do detalhe de um item (tipo, peso e efeito), usados pela mochila e pela carga do dino.

## Calor de uma fogueira a até 1 m (campfire.tscn).
const ONE_CAMPFIRE_HEAT: float = 100.0
## Quantos usos o detalhe de um material lista antes de resumir.
const MAX_USES_SHOWN: int = 3
## Chave do texto de cada tipo de item.
const KIND_KEYS: Dictionary[ItemData.Kind, String] = {
	ItemData.Kind.RESOURCE: "INV_KIND_RESOURCE",
	ItemData.Kind.FOOD: "INV_KIND_FOOD",
	ItemData.Kind.RATION: "INV_KIND_RATION",
	ItemData.Kind.BUILDING: "INV_KIND_BUILDING",
	ItemData.Kind.TOOL: "INV_KIND_TOOL",
	ItemData.Kind.SADDLE: "INV_KIND_SADDLE",
	ItemData.Kind.EGG: "INV_KIND_EGG",
	ItemData.Kind.ARMOR: "INV_KIND_ARMOR",
}


## Quilos sem zeros sobrando: 0.02, 0.5, 10. Há itens de 20 g, por isso duas casas.
static func format_kg(kg: float) -> String:
	return ("%.2f" % kg).rstrip("0").rstrip(".")


## "Peso: 0.5 kg cada (10 kg no total)".
static func weight_line(item: ItemData, amount: int) -> String:
	return _t("INV_DETAIL_WEIGHT").format(
		{"weight": format_kg(item.weight), "total": format_kg(item.weight * amount)}
	)


## O que o item faz, em uma frase. Só o que já existe no jogo.
static func describe(item: ItemData, inventory: Inventory, equipment: Equipment) -> String:
	if item.accepts_ammo != &"":
		return _t("INV_EFFECT_BOW")
	if item.is_ammo():
		return _t("INV_EFFECT_AMMO").format({
			"damage": "%.0f" % item.ammo_damage,
			"torpor": "%.0f" % item.ammo_torpor,
		})
	match item.get_kind():
		ItemData.Kind.EGG:
			return _describe_egg(item)
		ItemData.Kind.BUILDING:
			return _t("INV_EFFECT_KIT")
		ItemData.Kind.TOOL:
			if item.tool_torpor > 0.0:
				return _t("INV_EFFECT_CLUB").format({
					"damage": "%.0f" % item.tool_damage,
					"torpor": "%.0f" % item.tool_torpor,
					"stamina": String.num(item.tool_stamina, 1).trim_suffix(".0"),
				})
			var parts: PackedStringArray = []
			for entry in item.tool_yields:
				if entry != null and entry.item != null:
					var key := "INV_TOOL_YIELD"
					if entry.hits == 1:
						key = "INV_TOOL_YIELD_CARCASS" if entry.target_group == &"carcasses" else "INV_TOOL_YIELD_HIT"
					parts.append(_t(key).format({
						"product": _t(entry.item.name_key),
						"amount": entry.amount,
						"side": entry.side_amount,
						"hits": entry.hits,
						"target": _t("INV_TARGET_" + String(entry.target_group).to_upper()),
					}))
			return _t("INV_EFFECT_TOOL").format({
				"yields": "; ".join(parts),
				"damage": "%.0f" % item.tool_damage,
				"stamina": String.num(item.tool_stamina, 1).trim_suffix(".0"),
			})
		ItemData.Kind.ARMOR:
			return _describe_armor(item, equipment)
		ItemData.Kind.SADDLE:
			var protection := 0.0
			var dino_name := ""
			if Catalog.has_species(item.saddle_species):
				var species := Catalog.get_species(item.saddle_species)
				dino_name = _t(species.name_key)
				protection = species.saddle.get_reduction(item.saddle_level, item.saddle_kind) if species.saddle else 0.0
				if species.saddle != null and item.saddle_kind == ItemData.SaddleKind.CARGO:
					return _t("INV_EFFECT_SADDLE_CARGO").format({
						"dino": dino_name, "percent": roundi(protection * 100.0),
						"slots": species.bag_slots_cargo,
						"weight": roundi(species.saddle.get_capacity_bonus(item.saddle_level, item.saddle_kind) * 100.0),
					})
			return _t("INV_EFFECT_SADDLE").format({"dino": dino_name, "percent": roundi(protection * 100.0)})
		ItemData.Kind.RATION:
			return _t("INV_EFFECT_RATION").format({
				"diet": _t("DIET_" + String(item.ration_diet).to_upper()),
				"speed": "%.1f" % item.taming_speed,
			})
		ItemData.Kind.FOOD:
			var text := _t("INV_EFFECT_FOOD").format({"value": "%.0f" % item.food_value}) if item.food_value > 0.0 else ""
			# Primeiro o que interessa a quem lê (fome e sede do jogador), depois o dino.
			if item.is_edible_by_player():
				text = _describe_player_food(item) + ("\n" + text if not text.is_empty() else "")
			return text
	if item.is_canteen():
		return _t("INV_EFFECT_CANTEEN").format({"sips": item.canteen_sips, "value": "%.0f" % NeedsConfig.get_default().sip_value})
	if item.is_edible_by_player():
		return _describe_player_food(item)
	if item.is_seed:
		return _t("INV_USE_SEED")
	var use_key := "INV_USE_" + String(item.id).to_upper()
	if _t(use_key) != use_key:
		return _t(use_key)
	if item.resets_points:
		return _t("INV_EFFECT_MEMORY_TEA")
	if item.narcotic_torpor > 0.0:
		return _t("INV_EFFECT_NARCOTIC").format({"value": "%.0f" % item.narcotic_torpor})
	return _describe_uses(item)


## "Usado para fazer: ...", pelas receitas que gastam o item. Sem nenhuma, o texto genérico.
static func _describe_uses(item: ItemData) -> String:
	var names: PackedStringArray = []
	for recipe: RecipeData in Catalog.get_recipes():
		if recipe.result_item != null and recipe.ingredients.has(item):
			var result := _t(recipe.result_item.name_key)
			if not names.has(result):
				names.append(result)
	if names.is_empty():
		return _t("INV_EFFECT_RESOURCE")
	var shown := ", ".join(names.slice(0, MAX_USES_SHOWN))
	var key := "INV_USED_IN_MORE" if names.size() > MAX_USES_SHOWN else "INV_USED_IN"
	return _t(key).format({"items": shown, "n": names.size() - MAX_USES_SHOWN})


## "Você come: repõe 6 de fome e 8 de sede.", mais a cura, se a comida cura.
static func _describe_player_food(item: ItemData) -> String:
	var text := _describe_player_needs(item)
	if item.player_heal_per_second > 0.0 and item.player_heal_seconds > 0.0:
		text += "\n" + _t("INV_EFFECT_PLAYER_HEAL").format(
			{"rate": "%.0f" % item.player_heal_per_second, "seconds": "%.0f" % item.player_heal_seconds}
		)
	return text


static func _describe_player_needs(item: ItemData) -> String:
	if item.player_food > 0.0 and item.player_thirst > 0.0:
		return _t("INV_EFFECT_PLAYER_BOTH").format(
			{"food": "%.0f" % item.player_food, "thirst": "%.0f" % item.player_thirst}
		)
	if item.player_food > 0.0:
		return _t("INV_EFFECT_PLAYER_FOOD").format({"value": "%.0f" % item.player_food})
	if item.player_thirst > 0.0:
		return _t("INV_EFFECT_PLAYER_THIRST").format({"value": "%.0f" % item.player_thirst})
	return ""


## Como o ovo choca. A faixa e o estado de cada um são barrinhas (EggItemInfo).
static func _describe_egg(item: ItemData) -> String:
	var species := Catalog.get_species(item.egg_species)
	var text := _t("INV_EFFECT_EGG").format({
		"min": roundi(species.egg_heat_min), "max": roundi(species.egg_heat_max),
		"fire": roundi(ONE_CAMPFIRE_HEAT),
	})
	# Uma fogueira dá no máximo 100: acima disso é preciso somar fontes.
	if species.egg_heat_min > ONE_CAMPFIRE_HEAT:
		text += "\n" + _t("INV_EGG_NEEDS_MORE_HEAT")
	return text


## Efeito da roupa ou do escudo, com a mudança de proteção ao selecionar uma peça que não está vestida.
static func _describe_armor(item: ItemData, equipment: Equipment) -> String:
	if item.is_shield():
		return _t("INV_EFFECT_SHIELD").format({"percent": roundi(item.block_reduction * 100.0)})
	var text := _t("INV_EFFECT_ARMOR").format({"percent": roundi(item.damage_reduction * 100.0)})
	if equipment != null and not equipment.is_equipped(item):
		var slot := EquipmentRules.slot_of(item)
		var before := equipment.get_armor_reduction()
		var worn := equipment.get_in_slot(slot as EquipmentRules.Slot)
		var after := minf(before - (worn.damage_reduction if worn != null else 0.0) + item.damage_reduction, EquipmentRules.ARMOR_MAX_REDUCTION)
		text += "\n" + _t("INV_EQUIP_CHANGE").format({"from": roundi(before * 100.0), "to": roundi(after * 100.0)})
	return text


static func _t(key: String) -> String:
	return String(TranslationServer.translate(key))


## Frase do estrago de uma pilha: o ritmo do item e quanto falta para a próxima unidade (`left`,
## em segundos no ritmo da mochila).
static func spoil_line(item: ItemData, left: float) -> String:
	return TranslationServer.translate("INV_AGING").format({
		"min": ceili(item.spoil_epoch_seconds / 60.0), "next": ceili(maxf(left, 0.0) / 60.0),
	})
