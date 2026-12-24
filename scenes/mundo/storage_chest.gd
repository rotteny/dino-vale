class_name StorageChest
extends StorageBox
## Baú, armário e cama: guardam qualquer item menos ovo (que tem estado próprio), em lugares de
## grade. Comida estraga no ritmo da mochila.

## Começo das chaves de texts.csv ("CHEST" ou "WARDROBE").
@export var text_prefix: String = "CHEST"

static func accepts(item: ItemData) -> bool:
	return item != null and not item.is_egg()


func can_store(item: ItemData) -> bool:
	return accepts(item)


func get_text_prefix() -> String:
	return text_prefix


func get_prompt() -> String:
	return tr("PROMPT_" + text_prefix).format({"count": get_used_slots(), "capacity": slots})
