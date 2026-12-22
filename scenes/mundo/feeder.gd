class_name Feeder
extends Interactable
## Comedouro: o jogador abastece com comida e os dinos domados por perto comem
## sozinhos, cada um só o que for da sua dieta.

const FEEDERS_GROUP: StringName = &"feeders"
## Até onde um dino come deste cocho. O kit (kit_feeder.tres) mostra o mesmo número no anel.
const FEED_RANGE: float = 20.0
## Abaixo desta fração, a contagem fica vermelha para avisar com antecedência.
const LOW_FRACTION: float = 0.25
const LOW_COLOR: Color = Color(1.0, 0.35, 0.3)

@export var capacity: int = 60

## Comida guardada, como {id: quantidade}. Só quem hospeda altera; a cada
## mudança vira um dicionário novo, para a rede perceber e enviar.
var stock: Dictionary = {}
## Quantas unidades de cada perecível do estoque são velhas ({id: quantidade}, só no host; veja SpoilRules).
var stock_old: Dictionary = {}

@onready var _count_label: Label3D = $CountLabel
@onready var _food: MeshInstance3D = $Food


func _ready() -> void:
	add_to_group(FEEDERS_GROUP)
	add_to_group(SpoilClock.GROUP)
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


## Recolhe para a mochila o que apodreceu no estoque (matéria-prima do narcótico) e passa
## para o comedouro toda a comida do inventário que couber.
func interact(player: Player) -> void:
	var new_stock := stock.duplicate()
	var new_old := stock_old.duplicate()
	_collect_rotten(player, new_stock, new_old)
	for item: ItemData in player.inventory.get_items().keys():
		var room := capacity - _total_of(new_stock)
		if item.food_value <= 0.0 or room <= 0:
			continue
		var count := mini(player.inventory.get_amount(item), room)
		var old_part := mini(player.inventory.get_old_amount(item), count)
		var cost: Dictionary[ItemData, int] = {item: count}
		if player.inventory.spend(cost):
			var id := String(item.id)
			SpoilRules.add_fresh(new_stock, id, count)
			if old_part > 0:
				new_old[id] = SpoilRules.old_of(new_stock, new_old, id) + old_part
	stock = new_stock
	stock_old = new_old
	_refresh()


## Tira uma unidade de alguma das comidas pedidas e devolve qual foi, ou nada.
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


## Chamado pelo SpoilClock na virada de época: as velhas do estoque apodrecem. Só o host converte.
func on_epoch_turned(item: ItemData) -> void:
	if not multiplayer.is_server() or not item.is_perishable() or get_amount(item) <= 0:
		return
	var new_stock := stock.duplicate()
	var new_old := stock_old.duplicate()
	SpoilRules.turn(new_stock, new_old, String(item.id), String(item.spoils_into.id))
	stock = new_stock
	stock_old = new_old
	_refresh()


## Passa para a mochila toda a comida podre do estoque (o que não couber fica).
func _collect_rotten(player: Player, new_stock: Dictionary, new_old: Dictionary) -> void:
	for id: String in new_stock.keys():
		var item := Catalog.find_item(StringName(id))
		if item == null or not _is_rotten_form(item):
			continue
		var moved := player.inventory.add_item(item, int(new_stock[id]))
		SpoilRules.take(new_stock, new_old, id, moved)


## É o resultado do estrago de algum perecível (carne podre)?
func _is_rotten_form(item: ItemData) -> bool:
	for other in Catalog.get_items():
		if other.is_perishable() and other.spoils_into == item:
			return true
	return false


## O que está guardado, como {id: quantidade}, para cair no chão se o comedouro quebrar.
func get_drop_contents() -> Dictionary:
	return stock.duplicate()


func get_save_data() -> Dictionary:
	return {"stock": stock, "stock_old": stock_old}


func load_save_data(data: Dictionary) -> void:
	var loaded := {}
	for id: String in data["stock"]:
		loaded[id] = int(data["stock"][id])
	stock = loaded
	stock_old = SpoilRules.sanitize(loaded, _read_old(data.get("stock_old")))
	_refresh()


func _read_old(value: Variant) -> Dictionary:
	var result := {}
	if value is Dictionary:
		for id: Variant in value:
			result[str(id)] = (value as Dictionary)[id]
	return result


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
