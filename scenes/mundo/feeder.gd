class_name Feeder
extends StorageBox
## Comedouro: o jogador escolhe no painel (FeederPanel) que comida e quanto vai para o cocho,
## e pode tirar de volta. Os dinos domados por perto comem sozinhos, cada um só o que for da
## sua dieta. A comida estraga 2x mais devagar que na mochila (regra do autor). O estoque,
## o estrago e os pedidos são do StorageBox.

const FEEDERS_GROUP: StringName = &"feeders"
## Os painéis abertos neste computador ouvem este grupo (`open_for`).
const PANEL_GROUP: StringName = &"feeder_panels"
## Até onde um dino come deste cocho. O kit (kit_feeder.tres) mostra o mesmo número no anel.
const FEED_RANGE: float = 20.0
## Abaixo desta fração, a contagem fica vermelha para avisar com antecedência.
const LOW_FRACTION: float = 0.25
const LOW_COLOR: Color = Color(1.0, 0.35, 0.3)

@onready var _food: MeshInstance3D = $Food


func _init() -> void:
	slowdown = 2.0


func _ready() -> void:
	add_to_group(FEEDERS_GROUP)
	super()


## Só comida. O que apodrece lá dentro não está aqui: fica até alguém tirar.
static func accepts(item: ItemData) -> bool:
	return item != null and item.food_value > 0.0 and not item.is_egg()


func can_store(item: ItemData) -> bool:
	return accepts(item)


func get_panel_group() -> StringName:
	return PANEL_GROUP


func get_text_prefix() -> String:
	return "FEEDER"


func get_prompt() -> String:
	return tr("PROMPT_FILL_FEEDER").format({"count": get_total(), "capacity": capacity})


## Há pelo menos uma unidade de alguma das comidas pedidas?
func has_food(foods: Array[ItemData]) -> bool:
	for item in foods:
		if int(stock.get(String(item.id), 0)) > 0:
			return true
	return false


## Tira uma unidade de alguma das comidas pedidas e devolve qual foi, ou nada. Sai a velha
## primeiro; o que já estragou não está na lista de ninguém.
func take_food(foods: Array[ItemData]) -> ItemData:
	for item in foods:
		var id := String(item.id)
		if int(stock.get(id, 0)) > 0:
			var new_stock := stock.duplicate()
			var new_old := stock_old.duplicate()
			SpoilRules.take(new_stock, new_old, id, 1)
			stock = new_stock
			stock_old = new_old
			_refresh()
			return item
	return null


func _update_visual() -> void:
	super()
	var total := get_total()
	_count_label.modulate = LOW_COLOR if total < capacity * LOW_FRACTION else Color.WHITE
	_food.visible = total > 0
