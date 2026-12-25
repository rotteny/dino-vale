class_name Feeder
extends StorageBox
## Comedouro: o jogador escolhe no painel (StoragePanel) que comida e quanto vai para o cocho,
## e pode tirar de volta. Os dinos domados por perto comem sozinhos, cada um só o que for da
## sua dieta. A comida estraga 2x mais devagar que na mochila (regra do autor). O estoque,
## o estrago e os pedidos são do StorageBox.

const FEEDERS_GROUP: StringName = &"feeders"

## Até onde um dino come deste cocho. O kit (kit_feeder.tres) mostra o mesmo número no anel.
const FEED_RANGE: float = 20.0
## Abaixo desta fração de lugares ocupados, a contagem fica vermelha para avisar com antecedência.
const LOW_FRACTION: float = 0.25
const LOW_COLOR: Color = Color(1.0, 0.35, 0.3)

@onready var _food: MeshInstance3D = $Food


func _init() -> void:
	slowdown = 2.0
	slots = 8


func _ready() -> void:
	add_to_group(FEEDERS_GROUP)
	super()


## Só comida. O que apodrece lá dentro não está aqui: fica até alguém tirar.
static func accepts(item: ItemData) -> bool:
	return item != null and item.food_value > 0.0 and not item.is_egg()


func can_store(item: ItemData) -> bool:
	return accepts(item)


func _put(player: Player, item: ItemData, amount: int, slot: int, sender: int) -> void:
	var before := get_amount(item)
	super(player, item, amount, slot, sender)
	if get_amount(item) > before:
		player.first_steps.notify_feeder_filled()


func get_text_prefix() -> String:
	return "FEEDER"


func get_prompt() -> String:
	return tr("PROMPT_FILL_FEEDER").format({"count": get_used_slots(), "capacity": slots})


## Há pelo menos uma unidade de alguma das comidas pedidas?
func has_food(foods: Array[ItemData]) -> bool:
	for item in foods:
		if get_amount(item) > 0:
			return true
	return false


## Tira uma unidade de alguma das comidas pedidas e devolve qual foi, ou nada. Sai da pilha que
## estraga primeiro; o que já estragou não está na lista de ninguém.
func take_food(foods: Array[ItemData]) -> ItemData:
	for item in foods:
		if not _get_stacks().take(item, 1).is_empty():
			_sync()
			return item
	return null


func _update_visual() -> void:
	super()
	_count_label.modulate = LOW_COLOR if get_used_slots() < slots * LOW_FRACTION else Color.WHITE
	_food.visible = get_total() > 0
