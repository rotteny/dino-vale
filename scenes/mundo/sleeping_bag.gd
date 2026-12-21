class_name SleepingBag
extends Interactable
## Saco de dormir instalado: o jogador que o escolhe renasce nele ao morrer.
##
## Cada jogador tem um só ponto de renascimento. Escolher outro saco solta o anterior.
## O vínculo é o nome do jogador (como o dono de um dino), então vale depois de sair e
## voltar à partida. Sem saco (destruído, removido) o jogador renasce no ponto de início.

const GROUP: StringName = &"sleeping_bags"
## Tamanho máximo aceito para o nome vindo do save.
const MAX_NAME_LENGTH: int = 40
## Altura acima do saco onde o jogador reaparece, em metros.
const RESPAWN_HEIGHT: float = 0.4

## Nome do jogador que renasce aqui (vazio = saco ainda livre). Replicado pela rede.
var bound_name: String = "":
	set(value):
		bound_name = value
		prompt_changed.emit()


## O saco onde este jogador renasce, ou null se ele não tem (ou foi removido).
static func find_for(tree: SceneTree, wanted_name: String) -> SleepingBag:
	if wanted_name.is_empty():
		return null
	for bag: SleepingBag in tree.get_nodes_in_group(GROUP):
		if bag.bound_name == wanted_name and not bag.is_queued_for_deletion():
			return bag
	return null


func _ready() -> void:
	add_to_group(GROUP)
	# Também é um ponto de renascimento genérico (a tela de morte pergunta ao grupo).
	add_to_group(RespawnRules.GROUP)


## Que tipo de ponto de renascimento é este (ver RespawnRules.POINT_KINDS).
func get_respawn_kind() -> StringName:
	return RespawnRules.KIND_SLEEPING_BAG


## O jogador que renasce aqui (vazio = saco livre).
func get_respawn_owner() -> String:
	return bound_name


## Onde o jogador reaparece.
func get_respawn_position() -> Vector3:
	return global_position + Vector3(0.0, RESPAWN_HEIGHT, 0.0)


func get_prompt() -> String:
	if bound_name.is_empty():
		return tr("PROMPT_SET_SPAWN")
	var local := Player.get_local(get_tree())
	if local != null and local.player_name == bound_name:
		return tr("PROMPT_SPAWN_MINE")
	return tr("PROMPT_SPAWN_OTHER").format({"name": bound_name})


## Só quem hospeda chega aqui. Saco de outro jogador não é tomado.
func interact(player: Player) -> void:
	if player.player_name.is_empty() or not bound_name.is_empty():
		return
	for bag: SleepingBag in get_tree().get_nodes_in_group(GROUP):
		if bag != self and bag.bound_name == player.player_name:
			bag.bound_name = ""
	bound_name = player.player_name
	player.send_activity(&"info", "LOG_SPAWN_SET")


func get_save_data() -> Dictionary:
	return {"owner": bound_name}


## Dado de arquivo não é confiável: o que não for texto vira saco livre.
func load_save_data(data: Dictionary) -> void:
	var saved: Variant = data.get("owner", "")
	bound_name = String(saved).left(MAX_NAME_LENGTH) if saved is String else ""
