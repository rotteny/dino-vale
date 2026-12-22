class_name NarcoticApplier
extends Node
## Aplica narcótico direto num dino selvagem que dorme perto (spec fogueira-comida-pilao, B2).
##
## O dono pede (pela barra: usar o item narcótico); quem hospeda escolhe o dino (o mais perto que
## dorme, até `MAX_DISTANCE`), confere item, estado, teto do torpor e recarga, e soma
## `narcotic_torpor` do item. Não é golpe: não aplica o `hit_penalty` da doma. Só em selvagem
## dormindo: acordado, domado ou longe, recusa sem gastar. O pedido nunca leva caminho de nó
## (dado de fora), só o id do item.

## Avisa o dono do resultado: "" ao aplicar, ou a chave do motivo da recusa.
signal result(notice_key: String)

## Até onde o dino pode estar, em metros.
const MAX_DISTANCE: float = 3.0
const MAX_ID_LENGTH: int = 40

@export var player: Player
## Espera mínima entre duas aplicações do mesmo jogador (conferida no host).
@export var cooldown_seconds: float = 1.0

var _next_allowed_msec: int = 0


## No dono: pede ao host para aplicar o item no dino dormindo mais perto. Só intenção.
func request_apply(item: ItemData) -> void:
	if item != null and item.narcotic_torpor > 0.0:
		_request_apply.rpc_id(1, String(item.id))


@rpc("any_peer", "call_local", "reliable")
func _request_apply(item_id: String) -> void:
	if not multiplayer.is_server() or item_id.length() > MAX_ID_LENGTH:
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender != 0 and sender != player.get_multiplayer_authority():
		push_warning("Narcótico: pedido de quem não é o dono descartado")
		return
	var item := Catalog.find_item(StringName(item_id))
	if item == null:
		return
	var reason := apply_on_host(item)
	_report.rpc_id(player.get_multiplayer_authority(), reason)


## Só no host: devolve "" se aplicou ou a chave do motivo da recusa. Público para os testes.
func apply_on_host(item: ItemData) -> String:
	if not multiplayer.is_server() or player.is_dead() or item == null or item.narcotic_torpor <= 0.0:
		return "NOTICE_NOT_EDIBLE"
	if player.inventory.get_amount(item) < 1:
		return "NOTICE_MISSING_ITEMS"
	var now := Time.get_ticks_msec()
	if now < _next_allowed_msec:
		return "NOTICE_WAIT"
	var taming := _find_target()
	if taming == null:
		return "NOTICE_NOT_ASLEEP" if _has_other_near() else "NOTICE_NARCOTIC_TOO_FAR"
	if taming.get_torpor_fraction() >= 1.0:
		return "NOTICE_NARCOTIC_FULL"
	var cost: Dictionary[ItemData, int] = {item: 1}
	if not player.inventory.spend(cost):
		return "NOTICE_MISSING_ITEMS"
	_next_allowed_msec = now + int(cooldown_seconds * 1000.0)
	taming.add_torpor(item.narcotic_torpor)
	return ""


## O mais perto dos selvagens que dormem ao alcance, ou null.
func _find_target() -> Taming:
	var best: Taming = null
	var best_distance := MAX_DISTANCE
	for node: Node in get_tree().get_nodes_in_group(Dino.BEINGS_GROUP):
		var dino := node as Dino
		if dino == null or dino.is_queued_for_deletion() or dino.health.is_dead():
			continue
		if dino.taming.is_tamed() or not dino.taming.is_asleep():
			continue
		var distance := dino.global_position.distance_to(player.global_position)
		if distance <= best_distance:
			best_distance = distance
			best = dino.taming
	return best




@rpc("any_peer", "call_local", "reliable")
func _report(notice_key: String) -> void:
	if multiplayer.get_remote_sender_id() in [0, 1]:
		result.emit(notice_key)


## Há algum dino ao alcance que não serve (acordado ou domado)? Muda só o texto da recusa.
func _has_other_near() -> bool:
	for node: Node in get_tree().get_nodes_in_group(Dino.BEINGS_GROUP):
		var dino := node as Dino
		if dino != null and not dino.is_queued_for_deletion() \
				and dino.global_position.distance_to(player.global_position) <= MAX_DISTANCE:
			return true
	return false
