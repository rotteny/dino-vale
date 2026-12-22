class_name FlowerPicker
extends GrassPicker
## [E] na flor: colhe o tufo inteiro, sem ferramenta e sem Vigor. A flor não vira item: ou dá a
## semente da cor ou nada. O sorteio (com a garantia depois de falhas seguidas) é do host.


func get_prompt() -> String:
	return tr("PROMPT_PICK_FLOWER_%s" % String((source as Flower).kind).to_upper())


func interact(player: Player) -> void:
	var flower := source as Flower
	var manager := GardenManager.find(get_tree())
	if flower == null or manager == null or not flower.is_harvestable():
		return
	var seed_item: ItemData = GardenConfig.get_default().flower_seeds.get(flower.kind)
	if seed_item == null:
		return
	if manager.roll_flower_seed(player.player_name):
		# Sem espaço, a semente se perde com o aviso do inventário.
		var added := player.inventory.add_item(seed_item, 1)
		player.progress.award_gather(seed_item, added, false)
	else:
		player.send_activity(&"info", "LOG_NO_SEED")
	flower.consume(seed_item, player.global_position, player)
