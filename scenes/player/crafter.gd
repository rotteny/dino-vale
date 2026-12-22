class_name Crafter
extends Node
## Transforma itens do inventário em outros itens: flechas, rações e kits de construção.
##
## O dono do jogador pede; quem hospeda confere ingredientes, espaço na carga e,
## nas receitas de estação, a bancada por perto, e o nível das receitas travadas. Depois gasta e entrega. O pedido viaja só com o número da receita em Catalog.get_recipes().

signal crafted(item: ItemData, amount: int)
## Emitido no dono ao pedir uma criação que passou nas conferências locais.
signal craft_started(item: ItemData)
## Emitido quando não deu para fabricar, com a chave do texto do motivo.
signal craft_failed(reason_key: String)

@export var player: Player


## Chave do texto "Precisa de {estação}" (um por estação em texts.csv).
static func get_station_key(station_id: StringName) -> String:
	return "STATION_" + String(station_id).to_upper()


## Pede para fabricar uma receita. Avisa na hora se faltar material ou espaço.
func craft(recipe: RecipeData) -> void:
	var index := Catalog.get_recipes().find(recipe)
	if index < 0:
		return
	if not recipe.is_unlocked(player.progress.level):
		craft_failed.emit("NOTICE_LEVEL_TOO_LOW")
		return
	if recipe.requires_station != &"" and not player.is_near_station(recipe.requires_station):
		craft_failed.emit(get_station_key(recipe.requires_station))
		return
	if not player.inventory.has_items(recipe.ingredients):
		craft_failed.emit("NOTICE_MISSING_ITEMS")
	elif not player.inventory.has_room_after_spending(recipe.ingredients, recipe.result_item, recipe.result_amount):
		craft_failed.emit("NOTICE_TOO_HEAVY")
	else:
		craft_started.emit(recipe.result_item)
		_request_craft.rpc_id(1, index)


## Quem hospeda confere de novo: o pedido veio da rede e não é confiável.
@rpc("authority", "call_local", "reliable")
func _request_craft(index: int) -> void:
	if not multiplayer.is_server() or player.is_dead() or index < 0 or index >= Catalog.get_recipes().size():
		return
	var recipe := Catalog.get_recipes()[index]
	# O nível que vale é o que o host tem, nunca o que o cliente diz.
	if not recipe.is_unlocked(player.progress.level):
		return
	# O pedido veio da rede: a estação também é conferida aqui, com a posição que o host conhece.
	if recipe.requires_station != &"" and not player.is_near_station(recipe.requires_station):
		return
	var inventory := player.inventory
	if not inventory.has_room_after_spending(recipe.ingredients, recipe.result_item, recipe.result_amount):
		return
	if not inventory.spend(recipe.ingredients):
		return
	var amount := inventory.add_item(recipe.result_item, recipe.result_amount)
	player.progress.award_craft(recipe)
	_confirm_craft.rpc_id(get_multiplayer_authority(), recipe.result_item.id, amount)


@rpc("any_peer", "call_local", "reliable")
func _confirm_craft(item_id: StringName, amount: int) -> void:
	var item := Catalog.find_item(item_id)
	if multiplayer.get_remote_sender_id() == 1 and item != null:
		crafted.emit(item, amount)
