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
	if player.is_ui_busy():
		return
	if event.is_action_pressed("craft_darts"):
		craft_darts()


func craft_darts() -> void:
	if player.inventory.has_items(darts_recipe.ingredients):
		_request_darts.rpc_id(1)
	else:
		craft_failed.emit("NOTICE_MISSING_ITEMS")


@rpc("authority", "call_local", "reliable")
func _request_darts() -> void:
	if not multiplayer.is_server() or not player.inventory.spend(darts_recipe.ingredients):
		return
	var amount := player.inventory.add_item(darts_recipe.result_item, darts_recipe.result_amount)
	_confirm_darts.rpc_id(get_multiplayer_authority(), amount)


@rpc("any_peer", "call_local", "reliable")
func _confirm_darts(amount: int) -> void:
	if multiplayer.get_remote_sender_id() == 1:
		crafted.emit(darts_recipe.result_item, amount)
