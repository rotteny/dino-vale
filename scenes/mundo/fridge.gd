class_name Fridge
extends StorageBox
## Geladeira: guarda só o que estraga (carne, frutas, legumes e cozido), 5x mais devagar
## (regra do autor). O jogador põe e tira por um painel (FridgePanel); nenhum dino come dela.
## O estoque, o estrago e os pedidos são do StorageBox.

const GROUP: StringName = &"fridges"
## Os painéis abertos neste computador ouvem este grupo (`open_for`).
const PANEL_GROUP: StringName = &"fridge_panels"


func _init() -> void:
	slowdown = 5.0


func _ready() -> void:
	add_to_group(GROUP)
	super()


## O que a geladeira aceita: só perecível (ovo não é comida e tem regra própria, a integridade).
static func accepts(item: ItemData) -> bool:
	return item != null and item.is_perishable() and not item.is_egg()


func can_store(item: ItemData) -> bool:
	return accepts(item)


func get_panel_group() -> StringName:
	return PANEL_GROUP


func get_text_prefix() -> String:
	return "FRIDGE"


func get_prompt() -> String:
	return tr("PROMPT_FRIDGE").format({"count": get_total(), "capacity": capacity})
