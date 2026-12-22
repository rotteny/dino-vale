class_name OrangeTree
extends Bush
## Laranjeira silvestre: um arbusto grande que só dá fruta. [E] ou golpe de dino colhe; a árvore
## nunca some (não é fonte de madeira nem de palha, fora do grupo das árvores) e as laranjas voltam
## depois de `regrow_seconds`. Construção por perto não a derruba.


func get_prompt() -> String:
	if fruit_left <= 0:
		return tr("PROMPT_ORANGE_TREE_EMPTY")
	return tr("PROMPT_PICK_ORANGE").format({"n": fruit_left})


func interact(player: Player) -> void:
	var fruits := player.inventory.add_item(fruit_item, fruit_left)
	if fruits <= 0:
		return
	fruit_left -= fruits
	var manager := GardenManager.find(get_tree())
	if manager != null:
		manager.roll_fruit_seeds(fruit_item, fruits, func(seed_item: ItemData) -> int: return player.inventory.add_item(seed_item, 1))
	player.progress.award_gather(fruit_item, fruits, false)
	_wait_if_empty()
	_refresh()


## A árvore continua de pé mesmo sem fruta.
func is_harvested() -> bool:
	return false


func _vanish() -> void:
	pass
