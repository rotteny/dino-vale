class_name GrassPicker
extends Interactable
## Ponto de colheita de um tufo de grama alta. O golpe (MeleeAttack) tira 1 palha no ritmo dele;
## o [E] também tira 1 palha, sem ferramenta e sem
## Vigor, e a recarga de `cooldown_seconds` vale para o jogador (não para o tufo), então
## trocar de tufo não pula a espera. Toque durante a recarga não se perde: fica na fila e a
## palha sai quando ela acaba (1 toque = 1 palha, no mesmo ritmo). A reserva do tufo (ResourceNode) é a fonte da verdade:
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


## Toques esperando a recarga, por jogador (só em quem hospeda).
var _queued: Dictionary[Player, int] = {}


func _ready() -> void:
	set_physics_process(false)


func _physics_process(_delta: float) -> void:
	tick()


## Entrega os toques guardados que a recarga já liberou. Público para os testes.
func tick() -> void:
	for player: Variant in _queued.keys():
		if not is_instance_valid(player) or not _can_still_pick(player):
			_queued.erase(player)
		elif _now() >= float(player.get_meta(READY_META, -INF)):
			_queued[player] -= 1
			if not _pick(player) or _queued[player] <= 0:
				_queued.erase(player)
	set_physics_process(not _queued.is_empty())


## Quantos toques deste jogador ainda esperam.
func get_queued(player: Player) -> int:
	return _queued.get(player, 0)


## Liga ou desliga o ponto de colheita (a fonte chama a cada mudança de estado).
func set_active(active: bool) -> void:
	collision_layer = INTERACTABLE_LAYER if active else 0
	prompt_changed.emit()


func get_prompt() -> String:
	return tr("PROMPT_PICK_GRASS")


## A grama cobre o chão todo: cede para o que mais estiver na mira.
func get_aim_penalty() -> float:
	return 15.0


func is_gathering() -> bool:
	return true


## Quem hospeda: na recarga, guarda o toque (no máximo o que o tufo ainda tem); livre, colhe já.
func interact(player: Player) -> void:
	if source == null or item == null or not source.is_harvestable():
		return
	if _now() < float(player.get_meta(READY_META, -INF)):
		_queued[player] = mini(get_queued(player) + 1, source.reserve)
		set_physics_process(true)
		return
	_pick(player)


## Perto o bastante e com tufo de pé: quem se afasta abandona a fila.
func _can_still_pick(player: Player) -> bool:
	return source != null and source.is_harvestable() and not player.is_dead() \
			and player.is_near(self)


## Só em quem hospeda: o golpe colhe 1 palha, sem usar nem mexer na recarga do [E].
func strike(player: Player) -> bool:
	return source != null and source.is_harvestable() and _take(player)


## Colheita do [E]: tira 1 palha e começa a recarga do jogador.
func _pick(player: Player) -> bool:
	if not _take(player):
		return false
	player.set_meta(READY_META, _now() + cooldown_seconds)
	return true


## Põe 1 palha na mochila e só então gasta da reserva. Mochila cheia: o inventário avisa o
## peso e nada sai do tufo.
func _take(player: Player) -> bool:
	if player.inventory.add_item(item, 1) <= 0:
		return false
	player.progress.award_gather(item, 1, false)
	source.consume(item, player.global_position, player)
	return true


## Segundos de jogo, pelos quadros de física: a recarga não depende do relógio real.
func _now() -> float:
	return float(Engine.get_physics_frames()) / float(Engine.physics_ticks_per_second)
