class_name GrassPicker
extends Interactable
## Ponto de colheita à mão de um tufo de grama alta: [E] tira 1 palha, sem ferramenta e sem
## Vigor, e a recarga de `cooldown_seconds` vale para o jogador (não para o tufo), então
## trocar de tufo não pula a espera. A reserva do tufo (ResourceNode) é a fonte da verdade:
## o picker só liga quando ela está de pé e com palha, em todos os computadores.
##
## Só quem hospeda tira a palha (o Interactor já pede a interação a ele).

## Camada de física "interactable".
const INTERACTABLE_LAYER: int = 4
## Onde o relógio da recarga fica guardado, no próprio jogador (só existe em quem hospeda).
const READY_META: StringName = &"grass_ready_at"

@export var source: ResourceNode
## O que o tufo dá.
@export var item: ItemData
## Segundos entre duas colheitas do mesmo jogador.
@export var cooldown_seconds: float = 1.5


## Liga ou desliga o ponto de colheita (a fonte chama a cada mudança de estado).
func set_active(active: bool) -> void:
	collision_layer = INTERACTABLE_LAYER if active else 0
	prompt_changed.emit()


func get_prompt() -> String:
	return tr("PROMPT_PICK_GRASS")


func is_gathering() -> bool:
	return true


## Quem hospeda: respeita a recarga, põe 1 palha na mochila e só então gasta da reserva.
## Mochila cheia: o inventário avisa o peso e nada sai do tufo.
func interact(player: Player) -> void:
	if source == null or item == null or not source.is_harvestable():
		return
	var now := _now()
	if now < float(player.get_meta(READY_META, -INF)):
		return
	if player.inventory.add_item(item, 1) <= 0:
		return
	player.set_meta(READY_META, now + cooldown_seconds)
	player.progress.award_gather(item, 1, false)
	source.consume(item, player.global_position, player)


## Segundos de jogo, pelos quadros de física: a recarga não depende do relógio real.
func _now() -> float:
	return float(Engine.get_physics_frames()) / float(Engine.physics_ticks_per_second)
