class_name RepairRules
extends RefCounted
## Custo do reparo de peças e móveis (regra do autor, 2026-12-24): a receita do kit x a fração
## da vida perdida, arredondado para cima, no mínimo 1 de cada ingrediente.


static func get_cost(kit: ItemData, health: float, max_health: float) -> Dictionary[ItemData, int]:
	var cost: Dictionary[ItemData, int] = {}
	if kit == null or max_health <= 0.0 or health >= max_health - 0.001:
		return cost
	var recipe := Catalog.find_recipe_for(kit)
	if recipe == null:
		return cost
	var lost := clampf(1.0 - health / max_health, 0.0, 1.0)
	for ingredient in recipe.ingredients:
		var full := float(recipe.ingredients[ingredient]) / maxi(recipe.result_amount, 1)
		if full > 0.0:
			# A folga evita que o erro da conta em ponto flutuante cobre uma unidade a mais.
			cost[ingredient] = maxi(ceili(full * lost - 0.0001), 1)
	return cost
