class_name Feeder
extends Interactable
## Comedouro: o jogador abastece com comida e os dinos domados por perto comem
## sozinhos, cada um só o que for da sua dieta.

const FEEDERS_GROUP: StringName = &"feeders"
## Abaixo desta fração, a contagem fica vermelha para avisar com antecedência.
const LOW_FRACTION: float = 0.25
const LOW_COLOR: Color = Color(1.0, 0.35, 0.3)

@export var capacity: int = 60

## Comida guardada, como {id: quantidade}. Só quem hospeda altera; a cada
## mudança vira um dicionário novo, para a rede perceber e enviar.
var stock: Dictionary = {}

@onready var _count_label: Label3D = $CountLabel
@onready var _food: MeshInstance3D = $Food


func _ready() -> void:
	add_to_group(FEEDERS_GROUP)
	$StateSync.delta_synchronized.connect(_refresh)
	_refresh()


func get_total() -> int:
	var total := 0
	for id: String in stock:
		total += int(stock[id])
	return total


func get_amount(item: ItemData) -> int:
	return int(stock.get(String(item.id), 0))


func get_prompt() -> String:
	return tr("PROMPT_FILL_FEEDER").format({"count": get_total(), "capacity": capacity})


## Passa para o comedouro toda a comida do inventário que couber.
func interact(player: Player) -> void:
	var new_stock := stock.duplicate()
	for item: ItemData in player.inventory.get_items().keys():
		var room := capacity - _total_of(new_stock)
		if item.food_value <= 0.0 or room <= 0:
			continue
		var cost: Dictionary[ItemData, int] = {item: mini(player.inventory.get_amount(item), room)}
		if player.inventory.spend(cost):
			new_stock[String(item.id)] = int(new_stock.get(String(item.id), 0)) + cost[item]
	stock = new_stock
	_refresh()


## Tira uma unidade de alguma das comidas pedidas e devolve qual foi, ou nada.
func take_food(foods: Array[ItemData]) -> ItemData:
	for item in foods:
		var id := String(item.id)
		if int(stock.get(id, 0)) > 0:
			var new_stock := stock.duplicate()
			new_stock[id] = int(new_stock[id]) - 1
			if new_stock[id] == 0:
				new_stock.erase(id)
			stock = new_stock
			_refresh()
			return item
	return null


## O que está guardado, como {id: quantidade}, para cair no chão se o comedouro quebrar.
func get_drop_contents() -> Dictionary:
	return stock.duplicate()


func get_save_data() -> Dictionary:
	return {"stock": stock}


func load_save_data(data: Dictionary) -> void:
	var loaded := {}
	for id: String in data["stock"]:
		loaded[id] = int(data["stock"][id])
	stock = loaded
	_refresh()


func _total_of(amounts: Dictionary) -> int:
	var total := 0
	for id: String in amounts:
		total += int(amounts[id])
	return total


func _refresh() -> void:
	var total := get_total()
	_count_label.text = "%d/%d" % [total, capacity]
	_count_label.modulate = LOW_COLOR if total < capacity * LOW_FRACTION else Color.WHITE
	_food.visible = total > 0
	prompt_changed.emit()
