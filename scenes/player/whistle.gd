class_name Whistle
extends Node
## Assobios do jogador: [F] chama o dino da mira para seguir, [G] manda todos os seus
## dinos por perto ficarem e [H] manda todos seguirem.
##
## O dono só aperta a tecla (ações whistle_*); quem hospeda decide tudo: dono do
## dino, alcance, estado e recarga. O resultado volta como linha do registro de
## atividade (Player.send_activity). Sem limite de quantos dinos obedecem: a busca é
## uma passada pelo grupo de seres, só quando o assobio acontece.

## Os dois assobios em grupo (o assobio da mira é outro pedido, com o dino).
enum Call { STOP_ALL, FOLLOW_ALL }

## Até onde o assobio em grupo é ouvido, em metros, a partir do jogador. Mais longe, os
## dinos não ouvem.
const HEARING_RANGE: float = 40.0
## Tamanho máximo do caminho recebido pela rede (nome de nó normal tem menos de 100).
const MAX_PATH_LENGTH: int = 200

@export var player: Player
## Espera mínima entre dois assobios do mesmo jogador (conferida em quem hospeda).
@export var cooldown_seconds: float = 0.5

var _next_allowed_msec: int = 0


func _ready() -> void:
	if not is_multiplayer_authority():
		set_process_unhandled_input(false)


func _unhandled_input(event: InputEvent) -> void:
	if player.is_ui_busy():
		return
	if event.is_action_pressed(&"whistle_follow_one"):
		# Montado o [F] abre a tela do dino montado (DinoScreen), não assobia.
		if player.rider.is_mounted():
			return
		# Mira em nada: nada acontece.
		var target := player.interactor.get_target() as DinoInteraction
		if is_instance_valid(target):
			_request_one.rpc_id(1, target.get_path())
	elif event.is_action_pressed(&"whistle_stop_all"):
		_request_group.rpc_id(1, Call.STOP_ALL)
	elif event.is_action_pressed(&"whistle_follow_all"):
		_request_group.rpc_id(1, Call.FOLLOW_ALL)


## Motivo (chave de texts.csv) de o dino não obedecer ao assobio de `whistler`, ou
## vazio se obedece. Dormindo, desacordado, morto, montado, acasalando, trabalhando num
## posto ou sendo cuidado como filhote: ficam como estão.
static func get_refusal(dino: Dino, whistler: Player) -> String:
	if not dino.taming.is_owned_by(whistler):
		return "LOG_WHISTLE_NOT_YOURS"
	if dino.get_order() == Dino.State.WORK or dino.get_state() == Dino.State.WORK:
		return "LOG_WHISTLE_WORKING"
	if dino.is_cared:
		return "LOG_WHISTLE_CARED"
	if dino.health.is_dead() or dino.taming.is_asleep():
		return "LOG_WHISTLE_BUSY"
	if dino.get_state() in [Dino.State.UNCONSCIOUS, Dino.State.DEAD, Dino.State.MOUNTED, Dino.State.MATE]:
		return "LOG_WHISTLE_BUSY"
	return ""


## Valida o tipo de assobio em grupo vindo da rede: -1 se não existe.
static func sanitize_call(value: Variant) -> int:
	if typeof(value) != TYPE_INT:
		return -1
	return value if value in [Call.STOP_ALL, Call.FOLLOW_ALL] else -1


## Só em quem hospeda: assobio para um dino. Devolve true se o dino mudou de ordem.
func whistle_one(dino: Dino) -> bool:
	if not _accept_request() or not is_instance_valid(dino) or not player.is_near(dino):
		return false
	var refusal := get_refusal(dino, player)
	if not refusal.is_empty():
		player.send_activity(&"warn", refusal)
		return false
	# Carga cheia (100%): o dino não anda, então não segue; o registro diz o motivo.
	if not CarryRules.can_walk(dino.get_carry_band()):
		player.send_activity(&"warn", "LOG_WHISTLE_OVERLOADED")
		return false
	if dino.get_order() == Dino.State.FOLLOW:
		player.send_activity(&"warn", "LOG_WHISTLE_ALREADY")
		return false
	dino.set_whistle_order(Dino.State.FOLLOW)
	player.send_activity(&"info", "LOG_WHISTLE_FOLLOW_ONE")
	return true


## Só em quem hospeda: assobio em grupo. Devolve quantos dinos mudaram de ordem.
func whistle_group(kind: int) -> int:
	if sanitize_call(kind) < 0 or not _accept_request():
		return 0
	var follow := kind == Call.FOLLOW_ALL
	# Seguidor vira "ficar" no G; quem está em "ficar" passa a seguir no H.
	var from_order := Dino.State.STAY if follow else Dino.State.FOLLOW
	var to_order := Dino.State.FOLLOW if follow else Dino.State.STAY
	var origin := player.global_position
	var range_squared := HEARING_RANGE * HEARING_RANGE
	var changed := 0
	var blocked := 0
	for being: Node in get_tree().get_nodes_in_group(Dino.BEINGS_GROUP):
		var dino := being as Dino
		if dino == null or dino.get_order() != from_order:
			continue
		if origin.distance_squared_to(dino.global_position) > range_squared:
			continue
		if not get_refusal(dino, player).is_empty():
			continue
		if follow and not CarryRules.can_walk(dino.get_carry_band()):
			blocked += 1
			continue
		dino.set_whistle_order(to_order)
		changed += 1
	if blocked > 0:
		player.send_activity(&"warn", "LOG_WHISTLE_OVERLOADED_GROUP", str(blocked))
	_report_group(follow, changed)
	return changed


func _report_group(follow: bool, count: int) -> void:
	if count == 0:
		player.send_activity(&"warn", "LOG_WHISTLE_NONE")
		return
	var key := "LOG_WHISTLE_FOLLOW" if follow else "LOG_WHISTLE_STAY"
	if count == 1:
		key += "_ONE"
	player.send_activity(&"info", key, str(count))


## Recarga e jogador vivo. Pedido que passa gasta a recarga; o resto some sem aviso.
func _accept_request() -> bool:
	if not multiplayer.is_server() or player.is_dead():
		return false
	var now := Time.get_ticks_msec()
	if now < _next_allowed_msec:
		return false
	_next_allowed_msec = now + roundi(cooldown_seconds * 1000.0)
	return true


@rpc("authority", "call_local", "reliable")
func _request_one(target_path: NodePath) -> void:
	if not multiplayer.is_server() or String(target_path).length() > MAX_PATH_LENGTH:
		return
	var target := get_node_or_null(target_path) as DinoInteraction
	if target != null and target.dino != null:
		whistle_one(target.dino)


@rpc("authority", "call_local", "reliable")
func _request_group(kind: int) -> void:
	if multiplayer.is_server():
		whistle_group(kind)
