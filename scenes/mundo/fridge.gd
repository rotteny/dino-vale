class_name Fridge
extends StorageBox
## Geladeira: guarda só o que estraga (carne, frutas, legumes e cozido), 5x mais devagar
## (regra do autor). O jogador põe e tira por um painel (StoragePanel); nenhum dino come dela.
## O estoque, o estrago e os pedidos são do StorageBox.

const GROUP: StringName = &"fridges"



func _init() -> void:
	slowdown = 5.0
	slots = 12


func _ready() -> void:
	add_to_group(GROUP)
	super()


## O que a geladeira aceita: perecível que vira podre e fruta, que só some (ovo não é comida e tem regra própria, a integridade).
static func accepts(item: ItemData) -> bool:
	return item != null and item.is_perishable() and (item.spoils_into != null or item.is_fruit) and not item.is_egg()


func can_store(item: ItemData) -> bool:
	return accepts(item)


func get_text_prefix() -> String:
	return "FRIDGE"


func get_prompt() -> String:
	return tr("PROMPT_FRIDGE").format({"count": get_used_slots(), "capacity": slots})
