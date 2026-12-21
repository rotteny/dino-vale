class_name Crafter
extends Node
## Transforma itens do inventário em outros itens: dardos, rações e kits de construção.
##
## O dono do jogador pede; quem hospeda confere ingredientes e espaço na carga,
## gasta e entrega. O pedido viaja só com o número da receita em Catalog.get_recipes().

signal crafted(item: ItemData, amount: int)
## Emitido quando não deu para fabricar, com a chave do texto do motivo.
signal craft_failed(reason_key: String)

@export var player: Player
## Receita do atalho de dardos (a mesma que está em Catalog.get_recipes()).
@export var darts_recipe: RecipeData


func _ready() -> void:
	if not is_multiplayer_authority():
		set_process_unhandled_input(false)


func _unhandled_input(event: InputEvent) -> void:
	if player.is_ui_busy():
		return
	if event.is_action_pressed("craft_darts"):
		craft_darts()


## Atalho dos dardos (tecla de criar dardos).
func craft_darts() -> void:
	craft(darts_recipe)


## Pede para fabricar uma receita. Avisa na hora se faltar material ou espaço.
func craft(recipe: RecipeData) -> void:
	var index := Catalog.get_recipes().find(recipe)
	if index < 0:
		return
	if not player.inventory.has_items(recipe.ingredients):
		craft_failed.emit("NOTICE_MISSING_ITEMS")
	elif not player.inventory.has_room_after_spending(recipe.ingredients, recipe.result_item, recipe.result_amount):
		craft_failed.emit("NOTICE_TOO_HEAVY")
	else:
		_request_craft.rpc_id(1, index)


## Quem hospeda confere de novo: o pedido veio da rede e não é confiável.
@rpc("authority", "call_local", "reliable")
func _request_craft(index: int) -> void:
	if not multiplayer.is_server() or index < 0 or index >= Catalog.get_recipes().size():
		return
	var recipe := Catalog.get_recipes()[index]
	var inventory := player.inventory
	if not inventory.has_room_after_spending(recipe.ingredients, recipe.result_item, recipe.result_amount):
		return
	if not inventory.spend(recipe.ingredients):
		return
	var amount := inventory.add_item(recipe.result_item, recipe.result_amount)
	_confirm_craft.rpc_id(get_multiplayer_authority(), recipe.result_item.id, amount)


@rpc("any_peer", "call_local", "reliable")
func _confirm_craft(item_id: StringName, amount: int) -> void:
	var item := Catalog.find_item(item_id)
	if multiplayer.get_remote_sender_id() == 1 and item != null:
		crafted.emit(item, amount)
