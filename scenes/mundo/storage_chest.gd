class_name StorageChest
extends StorageBox
## Baú e armário: guardam qualquer item menos ovo (que tem estado próprio), em lugares de grade.
## Cada lugar leva uma pilha de até `stack_size` unidades de um item. Comida estraga no ritmo da
## mochila. Números provisórios, para a game design balancear (docs/decisoes.md, bloco 195).

## Começo das chaves de texts.csv ("CHEST" ou "WARDROBE").
@export var text_prefix: String = "CHEST"
## Lugares na grade.
@export var slots: int = 16
## Unidades por lugar.
@export var stack_size: int = 50


func _ready() -> void:
	capacity = slots * stack_size
	super()


static func accepts(item: ItemData) -> bool:
	return item != null and not item.is_egg()


func can_store(item: ItemData) -> bool:
	return accepts(item)


func get_text_prefix() -> String:
	return text_prefix


func get_slot_count() -> int:
	return slots


func get_stacks() -> Array:
	var stacks: Array = []
	for item in Catalog.get_items():
		var left := get_amount(item)
		while left > 0:
			stacks.append([item, mini(left, stack_size)])
			left -= stack_size
	return stacks


## Lugares ocupados pelo conteúdo `amounts` ({id: quantidade}).
func count_slots(amounts: Dictionary) -> int:
	var used := 0
	for id: String in amounts:
		used += ceili(int(amounts[id]) / float(stack_size))
	return used


## Sobra da pilha aberta deste item mais os lugares livres.
func get_room_in(amounts: Dictionary, item: ItemData) -> int:
	var id := String(item.id)
	var others := amounts.duplicate()
	others.erase(id)
	var room := (slots - count_slots(others)) * stack_size - int(amounts.get(id, 0))
	return maxi(0, room)


## O estragado pode ter passado dos lugares (a pilha que apodreceu pela metade virou duas):
## não some ao carregar.
func _get_load_room(loaded: Dictionary, item: ItemData) -> int:
	if SpoilStore.is_rotten_form(item):
		return maxi(0, capacity - int(loaded.get(String(item.id), 0)))
	return get_room_in(loaded, item)


func get_inside_title() -> String:
	return tr(text_prefix + "_INSIDE_TITLE").format({"current": count_slots(stock), "max": slots})


func get_prompt() -> String:
	return tr("PROMPT_" + text_prefix).format({"count": count_slots(stock), "capacity": slots})


func _update_visual() -> void:
	_count_label.text = "%d/%d" % [count_slots(stock), slots]
