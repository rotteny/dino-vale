class_name Crafter
extends Node
## Transforma itens do inventário em outros itens: flechas, rações e kits de construção.
##
## O dono do jogador pede; quem hospeda confere ingredientes, espaço na carga e,
## nas receitas de estação, a bancada por perto, e o nível das receitas travadas. Depois gasta e
## entrega. O pedido viaja com o número da receita em Catalog.get_recipes() e, quando é feito na
## tela de uma bancada, o caminho dela: aí os ingredientes saem primeiro do inventário dela. O
## produto vai para a mochila (o que não couber, para a bancada; o resto, no chão).

signal crafted(item: ItemData, amount: int)
## No dono, depois de `crafted`: quanto não coube na mochila e ficou na bancada ou caiu.
signal crafted_elsewhere(item: ItemData, in_bench: int, dropped: int)
## Emitido no dono ao pedir uma criação que passou nas conferências locais.
signal craft_started(item: ItemData)
## Emitido quando não deu para fabricar, com a chave do texto do motivo.
signal craft_failed(reason_key: String)

## Um caminho de nó maior que isto não é de bancada nenhuma.
const MAX_PATH_LENGTH: int = 200

@export var player: Player


## Chave do texto "Precisa de {estação}" (um por estação em texts.csv).
static func get_station_key(station_id: StringName) -> String:
	return "STATION_" + String(station_id).to_upper()


## Pede para fabricar uma receita. Avisa na hora se faltar material ou espaço. `bench`: a
## bancada cuja tela está aberta (null = só a mochila, como no menu do Tab).
func craft(recipe: RecipeData, bench: CraftingStation = null) -> void:
	var index := Catalog.get_recipes().find(recipe)
	if index < 0:
		return
	if not recipe.is_unlocked(player.progress.level):
		craft_failed.emit("NOTICE_LEVEL_TOO_LOW")
		return
	if recipe.requires_station != &"" and not player.is_near_station(recipe.requires_station):
		craft_failed.emit(get_station_key(recipe.requires_station))
		return
	if bench != null and not _is_usable(bench, recipe):
		craft_failed.emit(get_station_key(recipe.requires_station))
		return
	if not _has_ingredients(recipe, bench):
		craft_failed.emit("NOTICE_MISSING_ITEMS")
	elif bench == null and not player.inventory.has_room_after_spending(recipe.ingredients, recipe.result_item, recipe.result_amount):
		craft_failed.emit("NOTICE_TOO_HEAVY")
	else:
		craft_started.emit(recipe.result_item)
		_request_craft.rpc_id(1, index, String(bench.get_path()) if bench != null else "")


## Quem hospeda confere de novo: o pedido veio da rede e não é confiável.
@rpc("authority", "call_local", "reliable")
func _request_craft(index: int, bench_path: String = "") -> void:
	if not multiplayer.is_server() or player.is_dead() or index < 0 or index >= Catalog.get_recipes().size():
		return
	var recipe := Catalog.get_recipes()[index]
	# O nível que vale é o que o host tem, nunca o que o cliente diz.
	if not recipe.is_unlocked(player.progress.level):
		return
	# O pedido veio da rede: a estação também é conferida aqui, com a posição que o host conhece.
	if recipe.requires_station != &"" and not player.is_near_station(recipe.requires_station):
		return
	var bench: CraftingStation = null
	if not bench_path.is_empty():
		if bench_path.length() > MAX_PATH_LENGTH:
			return
		bench = get_node_or_null(bench_path) as CraftingStation
		if bench == null or not _is_usable(bench, recipe):
			return
	# (feitos, na bancada, no chão)
	var made := _make_at(bench, recipe) if bench != null else Vector3i(_make_from_bag(recipe), 0, 0)
	if made.x < 0:
		return
	player.progress.award_craft(recipe)
	_confirm_craft.rpc_id(get_multiplayer_authority(), recipe.result_item.id, made.x, made.y, made.z)


## Só a mochila: gasta e entrega. Devolve quantos entraram, ou -1 se não deu.
func _make_from_bag(recipe: RecipeData) -> int:
	var inventory := player.inventory
	if not inventory.has_room_after_spending(recipe.ingredients, recipe.result_item, recipe.result_amount):
		return -1
	if not inventory.spend(recipe.ingredients):
		return -1
	return inventory.add_item(recipe.result_item, recipe.result_amount)


## Na bancada: gasta dela primeiro e o resto da mochila; o produto vai para a mochila, depois
## para a bancada, depois para o chão. Devolve (feitos, na bancada, no chão); feitos é -1 se
## falta material.
func _make_at(bench: CraftingStation, recipe: RecipeData) -> Vector3i:
	var failed := Vector3i(-1, 0, 0)
	if not _has_ingredients(recipe, bench):
		return failed
	var from_bag: Dictionary[ItemData, int] = {}
	for item in recipe.ingredients:
		var missing := recipe.ingredients[item] - bench.storage.get_amount(item)
		if missing > 0:
			from_bag[item] = missing
	# A mochila primeiro na execução: se ela recusar, a bancada não perdeu nada.
	if not from_bag.is_empty() and not player.inventory.spend(from_bag):
		return failed
	for item in recipe.ingredients:
		var rest: int = recipe.ingredients[item] - from_bag.get(item, 0)
		if rest > 0:
			bench.storage.consume(item, rest)
	var left := recipe.result_amount
	var room := mini(left, player.inventory.get_room_for(recipe.result_item))
	if room > 0:
		left -= player.inventory.add_item(recipe.result_item, room)
	var in_bench := bench.storage.deposit(recipe.result_item, left) if left > 0 else 0
	left -= in_bench
	if left > 0:
		bench.overflowed.emit({String(recipe.result_item.id): left})
	return Vector3i(recipe.result_amount, in_bench, left)


func _has_ingredients(recipe: RecipeData, bench: CraftingStation) -> bool:
	if bench == null:
		return player.inventory.has_items(recipe.ingredients)
	for item in recipe.ingredients:
		if player.inventory.get_amount(item) + bench.storage.get_amount(item) < recipe.ingredients[item]:
			return false
	return true


## A bancada é a desta receita e o jogador está ao alcance dela?
func _is_usable(bench: CraftingStation, recipe: RecipeData) -> bool:
	return bench.is_inside_tree() and not bench.is_queued_for_deletion() \
			and bench.station_id == recipe.requires_station \
			and bench.global_position.distance_to(player.global_position) <= CraftingStation.REACH


@rpc("any_peer", "call_local", "reliable")
func _confirm_craft(item_id: StringName, amount: int, in_bench: int = 0, dropped: int = 0) -> void:
	var item := Catalog.find_item(item_id)
	if multiplayer.get_remote_sender_id() != 1 or item == null:
		return
	crafted.emit(item, amount)
	if in_bench > 0 or dropped > 0:
		crafted_elsewhere.emit(item, in_bench, dropped)
