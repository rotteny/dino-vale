class_name EggInteraction
extends Interactable
## O [E] num ovo fértil: leva o ovo para o inventário (só o host executa).

@export var egg: FertileEgg


func get_prompt() -> String:
	var item := Catalog.find_egg_item(egg.species_id)
	return tr("PROMPT_PICK_EGG").format({"item": tr(item.name_key)}) if item != null else ""


## Solto no chão: não se pega através de parede.
func is_gathering() -> bool:
	return true


func interact(player: Player) -> void:
	egg.pick_up(player)
