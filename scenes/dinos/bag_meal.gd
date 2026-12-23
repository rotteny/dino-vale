class_name BagMeal
extends RefCounted
## O dino domado com fome e sem cocho por perto come da própria bolsa (regra do autor).
## Só quem hospeda chama (Dino._process_hunger, no mesmo ritmo do cocho). A bolsa e a comida
## do dino já vão pela rede, então os clientes veem sem nada novo.


## Come no máximo um item da dieta, o que está mais perto de estragar. Devolve o item comido,
## ou nada. O ganho é o mesmo do cocho (food_value) e só come quando ele cabe inteiro na
## barriga, para não gastar a bolsa com um dino quase cheio.
static func eat(dino: Dino) -> ItemData:
	if dino.bag == null or not dino.can_eat_from_feeders() or has_feeder_food(dino):
		return null
	var best: ItemData = null
	var best_left := INF
	# Só a dieta: o que estragou na bolsa não está nela. Empate fica com a ordem da espécie.
	for item: ItemData in dino.species.diet_foods:
		if dino.bag.get_amount(item) <= 0:
			continue
		var left := dino.bag.get_spoil_seconds_left(item)
		if best == null or left < best_left:
			best = item
			best_left = left
	if best == null or dino.species.max_food - dino.food < minf(best.food_value, dino.species.max_food):
		return null
	if dino.bag.remove(best, 1) != 1:
		return null
	dino.food = minf(dino.food + best.food_value, dino.species.max_food)
	return best


## Há algum cocho ao alcance com comida que este dino come (dieta ou ração)?
static func has_feeder_food(dino: Dino) -> bool:
	var foods := dino.get_feeder_foods()
	for feeder: Feeder in dino.get_tree().get_nodes_in_group(Feeder.FEEDERS_GROUP):
		if dino.is_in_feed_range(feeder.global_position) and feeder.has_food(foods):
			return true
	return false
