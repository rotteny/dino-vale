class_name NestInteraction
extends Interactable
## O [E] num ninho: leva o ovo para o inventário (só o host executa).

@export var nest: Nest


func get_prompt() -> String:
	var item := Catalog.find_egg_item(nest.species_id)
	return tr("PROMPT_PICK_NEST_EGG").format({"item": tr(item.name_key)}) if item != null else ""


## Não se pega através de parede (StructureDamage.is_covered).
func is_gathering() -> bool:
	return true


func interact(player: Player) -> void:
	nest.take_egg(player)
