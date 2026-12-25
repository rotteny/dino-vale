class_name Interactor
extends Area3D
## Acha o Interactable que o jogador está mirando (ou, sem nada na mira, o mais próximo à frente)
## e aciona ele. Nada atrás do jogador ganha o [E]. O dino domado só ganha o [E] quando é a coisa mirada. Entre
## alimentar um selvagem e pegar um ovo do chão, alimentar ganha, a não ser que a câmera esteja mais
## virada para o ovo. Ovo ganha do esterco que está em cima dele.

## Emitido quando o alvo muda. O alvo é null quando não há nada por perto.
signal target_changed(target: Interactable)
## O pedido de acasalar não foi aceito; reason_key é a chave do aviso.
signal mate_failed(reason_key: String)
## O pedido de alimentar o filhote na mão não foi aceito.
signal feed_failed(reason_key: String)
## Resposta ao pedido de colocar ou tirar a sela (sucesso ou motivo da recusa).
signal saddle_notice(notice_key: String)
## O [E] foi num alvo que abre uma tela local (a do dino): o HUD abre e nada vai ao host.
signal local_ui_requested(target: Interactable)

## Item do esterco, que cede para o ovo.
const DUNG_ID: StringName = &"dung"
## Quanto o ovo precisa estar mais na mira (cosseno) que o dino para o [E] ficar com ele.
const EGG_AIM_MARGIN: float = 0.03
## Quanto o dino domado precisa estar mais no centro (cosseno) que o outro alvo mirado.
const CENTER_MARGIN: float = 0.01
## Folga, em graus além da borda do alvo, em que ele ainda conta como mirado.
const AIM_CONE_DEGREES: float = 30.0
## Folga além da borda do dino domado para ele contar como mirado (bem mais justa que a dos outros).
const COMPANION_AIM_DEGREES: float = 10.0
## No desempate entre mirados: graus que vale cada metro de distância.
const AIM_DEGREES_PER_METER: float = 8.0
## Sem nada na mira: metros que vale cada grau de penalidade do alvo na disputa do mais próximo.
const METERS_PER_PENALTY_DEGREE: float = 0.1
## Quanto o raio do alvo pode alargar o cone, no máximo (o que está debaixo do pé não conta como mirado).
const MAX_RADIUS_RATIO: float = 0.5
## A até esta distância no chão, o alvo está debaixo do pé e não tem frente nem costas.
const UNDERFOOT_DISTANCE: float = 0.5
## Ovo a até esta distância do esterco ganha o [E].
const EGG_OVER_DUNG_DISTANCE: float = 1.2

@export var player: Player

var _target: Interactable
## O alvo pode sumir do mundo sem aviso, quando outro jogador o pega.
var _had_target: bool = false


func _ready() -> void:
	if not is_multiplayer_authority():
		set_physics_process(false)
		set_process_unhandled_input(false)


func _physics_process(_delta: float) -> void:
	_update_target()


func _unhandled_input(event: InputEvent) -> void:
	if player.is_ui_busy():
		return
	if event.is_action_pressed("interact") and is_instance_valid(_target):
		if _target.opens_local_ui(player):
			local_ui_requested.emit(_target)
		else:
			_request_interact.rpc_id(1, _target.get_path())
		_update_target()
	if event.is_action_pressed("mate") and is_instance_valid(_target) and _target is GardenBed:
		(_target as GardenBed).request_toggle_replant.rpc_id(1)
	if event.is_action_pressed("feed_baby") and is_instance_valid(_target) and _target is GardenBed:
		(_target as GardenBed).request_fertilize.rpc_id(1)
	if event.is_action_pressed("mate") and is_instance_valid(_target) and _target is DinoInteraction:
		_request_mate.rpc_id(1, _target.get_path())
	if event.is_action_pressed("feed_baby") and is_instance_valid(_target) and _target is DinoInteraction:
		_request_feed.rpc_id(1, _target.get_path())
	if event.is_action_pressed("saddle") and is_instance_valid(_target) and _target is DinoInteraction:
		_request_saddle.rpc_id(1, _target.get_path())


func get_target() -> Interactable:
	return _target


## Desligado, ele esquece o alvo e para de procurar.
func set_enabled(enabled: bool) -> void:
	set_physics_process(enabled)
	set_process_unhandled_input(enabled)
	if not enabled:
		_target = null
		_had_target = false
		target_changed.emit(null)


func _update_target() -> void:
	var nearest := _prefer_feeding(_prefer_egg_over_dung(_find_aimed()))
	var has_vanished := _had_target and not is_instance_valid(_target)
	if not has_vanished and nearest == _target:
		return
	_target = nearest
	_had_target = nearest != null
	target_changed.emit(_target)


## O mirado com a menor conta (desvio da mira, distância e penalidade do alvo); sem nada na
## mira, o mais próximo da metade da frente. O dino domado fica fora dessas duas contas: só entra se a mira estiver
## nele, e perde para outro alvo mirado que esteja tão no centro quanto ele ou mais.
func _find_aimed() -> Interactable:
	var aimed: Interactable = null
	var aimed_score := INF
	var nearest: Interactable = null
	var nearest_distance := INF
	var companion: Interactable = null
	var companion_score := INF
	for target in _get_candidates():
		var distance := global_position.distance_to(target.global_position)
		var miss := _get_aim_miss(target)
		var score := miss + distance * AIM_DEGREES_PER_METER + target.get_aim_penalty()
		if target.is_companion():
			if miss <= COMPANION_AIM_DEGREES and score < companion_score:
				companion = target
				companion_score = score
			continue
		if miss <= AIM_CONE_DEGREES and score < aimed_score:
			aimed = target
			aimed_score = score
		if not _is_behind(target) \
				and distance + target.get_aim_penalty() * METERS_PER_PENALTY_DEGREE < nearest_distance:
			nearest = target
			nearest_distance = distance + target.get_aim_penalty() * METERS_PER_PENALTY_DEGREE
	# Mirado em que o [E] não faria nada (desmaiado sem comida) cede a algo mais perto que não
	# seja fundo (grama).
	if aimed != null and not aimed.is_useful_to(player) and nearest != null and nearest.get_aim_penalty() <= 0.0 \
			and nearest_distance < global_position.distance_to(aimed.global_position):
		aimed = nearest
	if companion != null and (aimed == null or _get_aim(companion) > _get_aim(aimed) + CENTER_MARGIN):
		return companion
	return aimed if aimed != null else nearest


## Os alvos ao alcance. Um item recém-coletado ainda existe até o fim do quadro, e a área de uma
## peça desmontada já saiu da árvore. Coleta coberta nem aparece, para não esconder outro alvo.
func _get_candidates() -> Array[Interactable]:
	var result: Array[Interactable] = []
	for area in get_overlapping_areas():
		if not area is Interactable or area.is_queued_for_deletion() or not area.is_inside_tree():
			continue
		if not _is_covered(area as Interactable):
			result.append(area as Interactable)
	return result


## Graus entre a mira e a borda do alvo, no plano do chão (0: a mira passa por ele).
func _get_aim_miss(target: Interactable) -> float:
	var to := target.global_position - player.global_position
	to.y = 0.0
	var distance := to.length()
	var angle := acos(clampf(_get_aim(target), -1.0, 1.0))
	var widening := asin(minf(target.get_aim_radius() / maxf(distance, 0.001), MAX_RADIUS_RATIO))
	return maxf(rad_to_deg(angle - widening), 0.0)


func _prefer_egg_over_dung(chosen: Interactable) -> Interactable:
	var pickup := chosen as Pickup
	if pickup == null or pickup.item.id != DUNG_ID:
		return chosen
	for target in _get_candidates():
		if _is_ground_egg(target) \
				and target.global_position.distance_to(pickup.global_position) <= EGG_OVER_DUNG_DISTANCE:
			return target
	return chosen


## Com comida que um selvagem ao alcance aceita, o [E] vai para o que está na mira entre eles,
## e não para o ovo do chão (nem para outro selvagem mais perto e fora da mira). Ovo mais na mira
## que o dino continua sendo pego.
func _prefer_feeding(nearest: Interactable) -> Interactable:
	if not _is_ground_egg(nearest) and not _wants_food(nearest):
		return nearest
	var dino: Interactable = null
	var dino_aim := -INF
	var egg: Interactable = null
	var egg_aim := -INF
	for area in get_overlapping_areas():
		if not area is Interactable or area.is_queued_for_deletion() or not area.is_inside_tree():
			continue
		var target := area as Interactable
		var aim := _get_aim(target)
		if _wants_food(target) and aim > dino_aim and not _is_behind(target):
			dino = target
			dino_aim = aim
		elif _is_ground_egg(target) and aim > egg_aim and not _is_behind(target) \
				and not _is_covered(target):
			egg = target
			egg_aim = aim
	if dino == null:
		return nearest
	return egg if egg != null and egg_aim > dino_aim + EGG_AIM_MARGIN else dino


## Nas costas do jogador (o que está debaixo do pé não conta).
func _is_behind(target: Interactable) -> bool:
	var to := target.global_position - player.global_position
	to.y = 0.0
	return to.length() > UNDERFOOT_DISTANCE and _get_aim(target) < 0.0


## Quão virada a câmera está para o alvo, no plano do chão (1: de frente; -1: de costas).
func _get_aim(target: Interactable) -> float:
	var to := target.global_position - player.global_position
	to.y = 0.0
	return player.get_look_direction().dot(to.normalized())


func _wants_food(target: Interactable) -> bool:
	return target is DinoInteraction and (target as DinoInteraction).wants_food_from(player)


## Ovo solto: fértil, largado pelo dodô ou jogado fora por alguém (ninho não conta).
func _is_ground_egg(target: Interactable) -> bool:
	if target is EggInteraction:
		return true
	if target is Pickup:
		return _is_egg_item((target as Pickup).item)
	if target is LootBag:
		var id := (target as LootBag).dropped_item
		return id != &"" and _is_egg_item(Catalog.get_item(id))
	return false


## Ovo fértil ou de comida (o do dodô, sem espécie para chocar; os ids começam com egg_).
func _is_egg_item(item: ItemData) -> bool:
	return item.is_egg() or String(item.id).begins_with("egg_")


## Coleta (ou item no chão) atrás de parede, porta ou portão fechado não se alcança.
func _is_covered(target: Interactable) -> bool:
	return target.is_gathering() and StructureDamage.is_covered(player, target)


## Quem hospeda confere a distância e faz a interação acontecer.
@rpc("authority", "call_local", "reliable")
func _request_interact(target_path: NodePath) -> void:
	var target := get_node_or_null(target_path) as Interactable
	if multiplayer.is_server() and target and not player.is_dead() and player.is_near(target) \
			and not _is_covered(target):
		target.interact(player)


## Quem hospeda confere a distância e o dono, e começa o acasalamento. Se não
## der, avisa quem pediu.
@rpc("authority", "call_local", "reliable")
func _request_mate(target_path: NodePath) -> void:
	if not multiplayer.is_server() or player.is_dead():
		return
	var target := get_node_or_null(target_path) as DinoInteraction
	if target == null or not player.is_near(target):
		return
	var reason := target.dino.breeding.request_mate(player)
	if not reason.is_empty():
		_report_mate_failed.rpc_id(get_multiplayer_authority(), reason)


@rpc("any_peer", "call_local", "reliable")
func _report_mate_failed(reason_key: String) -> void:
	# Só quem hospeda (id 1, ou 0 quando a chamada é local) pode avisar.
	if multiplayer.get_remote_sender_id() in [0, 1]:
		mate_failed.emit(reason_key)


## Quem hospeda confere a distância, o dono e o item, e alimenta o filhote.
## Se não der, avisa quem pediu.
@rpc("authority", "call_local", "reliable")
func _request_feed(target_path: NodePath) -> void:
	if not multiplayer.is_server() or player.is_dead():
		return
	var target := get_node_or_null(target_path) as DinoInteraction
	if target == null or not player.is_near(target):
		return
	var reason := target.dino.request_hand_feed(player)
	if not reason.is_empty():
		_report_feed_failed.rpc_id(get_multiplayer_authority(), reason)


@rpc("any_peer", "call_local", "reliable")
func _report_feed_failed(reason_key: String) -> void:
	if multiplayer.get_remote_sender_id() in [0, 1]:
		feed_failed.emit(reason_key)


## Quem hospeda confere dono, distância e o resto das regras, e coloca ou tira a
## sela. Avisa quem pediu do resultado, seja a sela colocada ou o motivo da recusa.
@rpc("authority", "call_local", "reliable")
func _request_saddle(target_path: NodePath) -> void:
	if not multiplayer.is_server() or player.is_dead():
		return
	var target := get_node_or_null(target_path) as DinoInteraction
	if target == null or not player.is_near(target):
		return
	_report_saddle.rpc_id(get_multiplayer_authority(), target.dino.request_saddle(player))


## A tela do dino pede a sela `item_id` do inventário (vazio: tirar). Quem hospeda decide.
func request_saddle_item(target: DinoInteraction, item_id: StringName) -> void:
	if target != null:
		_request_saddle_item.rpc_id(1, target.get_path(), String(item_id))


@rpc("authority", "call_local", "reliable")
func _request_saddle_item(target_path: NodePath, item_id: String) -> void:
	if not multiplayer.is_server() or player.is_dead() or item_id.length() > 64:
		return
	var target := get_node_or_null(target_path) as DinoInteraction
	if target == null or not player.is_near(target):
		return
	var notice := target.dino.request_saddle_item(player, StringName(item_id))
	_report_saddle.rpc_id(get_multiplayer_authority(), notice)


@rpc("any_peer", "call_local", "reliable")
func _report_saddle(notice_key: String) -> void:
	if multiplayer.get_remote_sender_id() in [0, 1]:
		saddle_notice.emit(notice_key)
