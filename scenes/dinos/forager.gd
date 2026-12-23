class_name Forager
extends Node
## Colheita de frutas do Parasauro: solto na ordem "ficar", ele vai aos arbustos com fruta
## perto do posto, colhe para a bolsa (DinoBag) e volta ao posto. As frutas servem para
## alimentar filhotes (Caretaker) e, no futuro, para poções.
##
## Só quem hospeda roda. Condições: domado, vivo, adulto, acordado, não montado e na ordem
## "ficar" (seguindo o dono ele não larga o dono para colher). Para quando as frutas
## na bolsa ocupam gather_fruit_share da capacidade. Montar, ferir, nocautear ou dar
## ordem tiram o dino do estado FORAGE (Dino._enter chama stop()).
##
## O Dino só anda: este nó escolhe o alvo e diz para onde ir (get_goal) e se deve andar.
## Anti-travamento: o alvo escolhido não muda até acabar, ficar inválido ou travar; quem
## não chega, por não fazer progresso, vai para uma lista de espera e não é escolhido de
## novo por um tempo. Dois Parasauros nunca colhem o mesmo arbusto.

enum Phase { IDLE, GO, PICK, RETURN }

const FORAGERS_GROUP: StringName = &"foragers"
## De quanto em quanto tempo, parado em "ficar", ele procura um arbusto.
const SCAN_SECONDS: float = 2.0
## Segundos por fruta colhida.
const PICK_SECONDS: float = 1.5
## Distância (no plano) do centro do corpo ao arbusto para colher, em metros.
const PICK_REACH: float = 3.0
## Se o arbusto passar disto (empurrado), ele volta a andar.
const PICK_LOOSE: float = 4.0
## Chegar ao posto é ficar a esta distância.
const ARRIVE: float = 1.5
## Tem de se aproximar pelo menos isto do alvo a cada STUCK_SECONDS, senão está preso.
const PROGRESS_MIN: float = 0.3
const STUCK_SECONDS: float = 4.0
## Quanto tempo um arbusto inalcançável fica sem ser escolhido.
const BLACKLIST_SECONDS: float = 90.0
## Teto de uma saída para colher (ida, colheita e volta). Estourou, volta ao posto.
const MAX_TRIP_SECONDS: float = 120.0
## Folga contra erro de arredondamento do peso, em kg.
const WEIGHT_SLACK: float = 0.001

var dino: Dino
## O posto de "ficar": onde a ordem foi dada. O Dino atualiza.
var post: Vector3
var phase: Phase = Phase.IDLE
var target: Bush

var _clock: float = 0.0
var _scan_left: float = 0.0
var _pick_left: float = 0.0
var _trip_time: float = 0.0
var _best_distance: float = INF
var _stuck_time: float = 0.0
## Arbusto (id da instância) -> até quando não é escolhido.
var _blacklist: Dictionary = {}


func _ready() -> void:
	dino = get_parent() as Dino
	post = dino.global_position
	add_to_group(FORAGERS_GROUP)
	_scan_left = randf() * SCAN_SECONDS


func _physics_process(delta: float) -> void:
	_clock += delta
	if dino.get_state() != Dino.State.STAY:
		return
	_scan_left -= delta
	if _scan_left <= 0.0:
		_scan_left += SCAN_SECONDS
		try_start()


## Pode colher agora? Domado, vivo, adulto, acordado, solto e na ordem "ficar".
func can_forage() -> bool:
	return (
		is_instance_valid(dino) and dino.bag != null and dino.species.gathers_fruit
		and dino.taming.is_tamed() and not dino.health.is_dead() and not dino.taming.is_asleep()
		and dino.is_adult() and dino.get_order() == Dino.State.STAY
		and dino.get_state() in [Dino.State.STAY, Dino.State.FORAGE]
	)


## As frutas já ocupam a parte da bolsa que a espécie reserva a elas?
## Com `item`, diz se mais uma unidade dele passaria do limite.
func is_fruit_limit_reached(item: ItemData = null) -> bool:
	var limit := dino.bag.get_capacity() * dino.species.gather_fruit_share + WEIGHT_SLACK
	var fruit_weight := dino.bag.get_fruit_weight()
	if item != null:
		return fruit_weight + item.weight > limit
	for each: ItemData in dino.species.bag_items:
		if each.is_fruit and fruit_weight + each.weight <= limit:
			return false
	return true


## Procura um arbusto e, se achar, sai para colher. Público para os testes.
func try_start() -> bool:
	if not can_forage() or dino.get_state() != Dino.State.STAY or is_fruit_limit_reached():
		return false
	var bush := _find_bush()
	if bush == null:
		return false
	_trip_time = 0.0
	_select(bush)
	dino.begin_forage()
	return true


## O Dino saiu do estado de colheita: solta o arbusto.
func stop() -> void:
	target = null
	phase = Phase.IDLE
	_scan_left = SCAN_SECONDS


## Chamado a cada quadro de física enquanto o Dino está colhendo.
func update(delta: float) -> void:
	if not can_forage():
		dino.end_forage()
		return
	_trip_time += delta
	if _trip_time > MAX_TRIP_SECONDS and phase != Phase.RETURN:
		_give_up_target()
	match phase:
		Phase.GO:
			_update_go(delta)
		Phase.PICK:
			_update_pick(delta)
		Phase.RETURN:
			_update_return(delta)
		_:
			_go_home()


## Para onde o corpo deve ir: o arbusto ou o posto.
func get_goal() -> Vector3:
	if phase in [Phase.GO, Phase.PICK] and is_instance_valid(target):
		return target.global_position
	return post


## Anda (ida e volta) ou fica parado (colhendo).
func is_walking() -> bool:
	return phase in [Phase.GO, Phase.RETURN]


## Animação do corpo parado: morde ao colher.
func get_action() -> String:
	return "Attack" if phase == Phase.PICK and _pick_left < PICK_SECONDS * 0.4 else "Idle"


## Alguém (outro colhedor) já está indo a este arbusto ou colhendo nele?
func is_claimed_by_other(bush: Bush) -> bool:
	for other: Forager in get_tree().get_nodes_in_group(FORAGERS_GROUP):
		if other != self and is_instance_valid(other) and other.target == bush and other.phase in [Phase.GO, Phase.PICK]:
			return true
	return false


func _select(bush: Bush) -> void:
	target = bush
	phase = Phase.GO
	_best_distance = INF
	_stuck_time = 0.0


func _update_go(delta: float) -> void:
	if not _is_target_valid():
		_next_target()
		return
	var distance := _flat_distance(target.global_position)
	if distance <= PICK_REACH:
		# Perto, mas do outro lado de uma parede: desiste deste arbusto por um tempo.
		if StructureDamage.is_covered(dino, target):
			_give_up_target()
			return
		phase = Phase.PICK
		_pick_left = PICK_SECONDS
		return
	if _is_stuck(distance, delta):
		_give_up_target()


func _update_pick(delta: float) -> void:
	if not _is_target_valid():
		_next_target()
		return
	if _flat_distance(target.global_position) > PICK_LOOSE:
		phase = Phase.GO
		_best_distance = INF
		_stuck_time = 0.0
		return
	_pick_left -= delta
	if _pick_left > 0.0:
		return
	_pick_left = PICK_SECONDS
	# A parede pode ter subido no meio da colheita.
	if StructureDamage.is_covered(dino, target):
		_give_up_target()
	elif not _pick_one():
		_next_target()


func _update_return(delta: float) -> void:
	var distance := _flat_distance(post)
	if distance <= ARRIVE:
		dino.end_forage()
	elif _is_stuck(distance, delta):
		# Não chega ao posto: passa a considerar este lugar o posto.
		post = dino.global_position
		dino.end_forage()


func _go_home() -> void:
	target = null
	phase = Phase.RETURN
	_best_distance = INF
	_stuck_time = 0.0


## Colhe uma fruta do alvo para a bolsa. Falso se não deu para colher mais.
func _pick_one() -> bool:
	var item := target.fruit_item
	if not dino.bag.is_allowed(item) or is_fruit_limit_reached(item) or dino.bag.get_room_for(item) < 1:
		return false
	if target.harvest_fruit(1) != 1:
		return false
	dino.bag.add(item, 1)
	# Continua enquanto o arbusto tiver fruta e a bolsa aceitar mais.
	return target.fruit_left > 0 and not is_fruit_limit_reached(item) and dino.bag.get_room_for(item) >= 1


## Acabou este arbusto: o próximo, se houver, ou a volta ao posto.
func _next_target() -> void:
	target = null
	if is_fruit_limit_reached():
		_go_home()
		return
	var bush := _find_bush()
	if bush == null:
		_go_home()
	else:
		_select(bush)


func _give_up_target() -> void:
	if is_instance_valid(target):
		_blacklist[target.get_instance_id()] = _clock + BLACKLIST_SECONDS
	_go_home()


func _is_target_valid() -> bool:
	return (
		is_instance_valid(target) and not target.is_queued_for_deletion() and target.fruit_left > 0
		and not _is_blacklisted(target)
	)


func _is_blacklisted(bush: Bush) -> bool:
	return _clock < float(_blacklist.get(bush.get_instance_id(), 0.0))


## Sem progresso por STUCK_SECONDS: está preso. Chegar mais perto zera o relógio.
func _is_stuck(distance: float, delta: float) -> bool:
	if distance < _best_distance - PROGRESS_MIN:
		_best_distance = distance
		_stuck_time = 0.0
		return false
	_stuck_time += delta
	return _stuck_time >= STUCK_SECONDS


## O arbusto com fruta mais perto do dino, dentro do raio do dino e do posto, que a bolsa
## aceita, que não está na lista de espera nem com outro colhedor. Empate: o nome menor.
func _find_bush() -> Bush:
	var radius := dino.species.gather_radius
	var best: Bush = null
	var best_distance := INF
	for bush: Bush in get_tree().get_nodes_in_group(Bush.BUSHES_GROUP):
		if bush.fruit_left <= 0 or bush.is_queued_for_deletion() or not dino.bag.is_allowed(bush.fruit_item):
			continue
		if _is_blacklisted(bush) or is_claimed_by_other(bush):
			continue
		var distance := _flat_distance(bush.global_position)
		if distance > radius or _flat_distance_from(post, bush.global_position) > radius:
			continue
		if distance < best_distance - 0.001 or (absf(distance - best_distance) <= 0.001 and best != null and bush.name < best.name):
			best = bush
			best_distance = distance
	return best


func _flat_distance(point: Vector3) -> float:
	return _flat_distance_from(dino.global_position, point)


func _flat_distance_from(from: Vector3, to: Vector3) -> float:
	return Vector2(from.x - to.x, from.z - to.z).length()
