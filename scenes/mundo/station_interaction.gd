class_name StationInteraction
extends Interactable
## O que o jogador faz ao apertar E numa estação de trabalho: abrir o painel de
## criação já na aba certa. O Tab perto da estação continua funcionando.
##
## Quem hospeda recebe o pedido e manda o dono do jogador abrir o painel.

@export var station: CraftingStation


func get_prompt() -> String:
	return tr("PROMPT_USE_STATION").format({"station": tr(station.name_key).to_lower()})


func interact(player: Player) -> void:
	player.send_station_opened(station.station_id)
