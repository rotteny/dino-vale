class_name Well
extends Interactable
## Poço rústico: a fonte de água da base enquanto o mapa não tem rio nem lago. O [E] enche um
## cantil do jogador (ou mata a sede de quem não tem cantil). Não gasta nada. Só quem hospeda
## aplica; o tempo entre usos é por jogador (PlayerNeeds).


func get_prompt() -> String:
	return tr("PROMPT_WELL")


func interact(player: Player) -> void:
	player.needs.use_well()
