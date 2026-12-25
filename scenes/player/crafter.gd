class_name Crafter
extends Node
## Transforma itens do inventário em outros itens: flechas, rações e kits de construção.
##
## O dono do jogador pede; quem hospeda confere ingredientes, espaço na carga, o nível das
## receitas travadas e, nas receitas de estação, se o jogador está com a tela daquela bancada
## aberta. Depois gasta e entrega. O pedido viaja com o número da receita em
## Catalog.get_recipes() e, na bancada, o caminho dela. Cada lado usa só o seu inventário:
## receita da mochila gasta e entrega na mochila; receita de bancada gasta e entrega no
## inventário da bancada (o que não couber nela cai no chão).

signal crafted(item: ItemData, amount: int)
## No dono, depois de `crafted` numa bancada: quanto ficou nela e quanto caiu no chão.
signal crafted_elsewhere(item: ItemData, in_bench: int, dropped: int)
## Emitido no dono ao pedir uma criação que passou nas conferências locais.
signal craft_started(item: ItemData)
## Emitido quando não deu para fabricar, com a chave do texto do motivo.
signal craft_failed(reason_key: String)

## Um caminho de nó maior que isto não é de bancada nenhuma.
const MAX_PATH_LENGTH: int = 200

@export var player: Player


## Chave do texto "Fabrique na {estação}" (um por estação em texts.csv).
static func get_station_key(station_id: StringName) -> String:
	return "STATION_" + String(station_id).to_upper()


## Pede para fabricar uma receita. Avisa na hora se faltar material ou espaço. `bench`: a
## bancada cuja tela está aberta (null = a mochila, no menu do Tab, onde receita de estação
## não se fabrica).
func craft(recipe: RecipeData, bench: CraftingStation = null) -> void:
	var index := Catalog.get_recipes().find(recipe)
	if index < 0:
		return
	if not recipe.is_unlocked(player.progress.level):
		craft_failed.emit("NOTICE_LEVEL_TOO_LOW")
		return
	if (bench == null and recipe.requires_station != &"") or (bench != null and not _is_usable(bench, recipe)):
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
	var bench: CraftingStation = null
	if not bench_path.is_empty():
		if bench_path.length() > MAX_PATH_LENGTH:
			return
		bench = get_node_or_null(bench_path) as CraftingStation
		# Só quem o host sabe que está com a tela desta bancada aberta.
		if bench == null or not _is_usable(bench, recipe) or not bench.storage.is_open_by(get_multiplayer_authority()):
			return
	elif recipe.requires_station != &"":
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


## Na bancada: gasta só do inventário dela e o produto fica nela; o que não couber cai no chão.
## Devolve (feitos, na bancada, no chão); feitos é -1 se falta material.
func _make_at(bench: CraftingStation, recipe: RecipeData) -> Vector3i:
	if not _has_ingredients(recipe, bench):
		return Vector3i(-1, 0, 0)
	for item in recipe.ingredients:
		bench.storage.consume(item, recipe.ingredients[item])
	var in_bench := bench.storage.deposit(recipe.result_item, recipe.result_amount)
	var dropped := recipe.result_amount - in_bench
	if dropped > 0:
		bench.overflowed.emit({String(recipe.result_item.id): dropped})
	return Vector3i(recipe.result_amount, in_bench, dropped)


func _has_ingredients(recipe: RecipeData, bench: CraftingStation) -> bool:
	if bench == null:
		return player.inventory.has_items(recipe.ingredients)
	for item in recipe.ingredients:
		if bench.storage.get_amount(item) < recipe.ingredients[item]:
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
