class_name Crafter
extends Node
## Transforma itens do inventário em outros itens. Por enquanto só dardos.

signal crafted(item: ItemData, amount: int)
## Emitido quando não deu para fabricar, com a chave do texto do motivo.
signal craft_failed(reason_key: String)

@export var player: Player
@export var darts_recipe: RecipeData


func _ready() -> void:
	if not is_multiplayer_authority():
		set_process_unhandled_input(false)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("craft_darts"):
		craft(darts_recipe)


func craft(recipe: RecipeData) -> void:
	if not player.inventory.spend(recipe.ingredients):
		craft_failed.emit("NOTICE_MISSING_ITEMS")
		return
	var amount := player.inventory.add_item(recipe.result_item, recipe.result_amount)
	crafted.emit(recipe.result_item, amount)
