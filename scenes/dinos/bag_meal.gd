class_name BagMeal
extends RefCounted
## O dino domado com fome e sem cocho por perto come da própria bolsa (regra do autor). O
## filhote, que não come do cocho, come sempre daqui.
## Só quem hospeda chama (Dino._process_hunger, no mesmo ritmo do cocho). A bolsa e a comida
## do dino já vão pela rede, então os clientes veem sem nada novo.


## Come no máximo um item: da dieta, o que está mais perto de estragar, e a ração só quando
## nada da dieta cabe (a mesma ordem do cocho). Devolve o item comido, ou nada. O ganho é o
## mesmo do cocho (food_value) e vale a mesma regra de não desperdiçar
## (`fits`).
static func eat(dino: Dino) -> ItemData:
	if dino.bag == null or dino.health.is_dead() or not dino.taming.is_tamed():
		return null
	if dino.can_eat_from_feeders() and has_feeder_food(dino):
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
	if best == null or not fits(dino, best):
		best = _find_ration(dino)
	if best == null:
		return null
	if dino.bag.remove(best, 1) != 1:
		return null
	dino.food = minf(dino.food + best.food_value, dino.species.max_food)
	return best


## A ração da dieta que está na bolsa e cabe na barriga, ou nada.
static func _find_ration(dino: Dino) -> ItemData:
	for item: ItemData in dino.get_feeder_foods():
		if dino.species.is_own_ration(item) and dino.bag.get_amount(item) > 0 and fits(dino, item):
			return item
	return null


## O dino come este item agora, do cocho ou da bolsa? Só se o ganho couber inteiro na barriga,
## para não desperdiçar. Com a barriga a zero (já perdendo vida) come sempre. Item maior que a
## barriga toda espera ela esvaziar.
static func fits(dino: Dino, item: ItemData) -> bool:
	var missing := dino.species.max_food - dino.food
	return dino.food <= 0.0 or missing >= minf(item.food_value, dino.species.max_food)


## Há algum cocho ao alcance com comida que este dino come (dieta ou ração)?
static func has_feeder_food(dino: Dino) -> bool:
	var foods := dino.get_feeder_foods()
	for feeder: Feeder in dino.get_tree().get_nodes_in_group(Feeder.FEEDERS_GROUP):
		if dino.is_in_feed_range(feeder.global_position) and feeder.has_food(foods):
			return true
	return false
