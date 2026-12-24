class_name Caretaker
extends Node
## Cuidado de filhotes: um dino com species.cares_for_young (o Parasauro) acelera o
## crescimento dos filhotes e jovens do mesmo dono dentro do raio dele.
##
## Só quem hospeda decide. Regras: cuidador domado, vivo, adulto, acordado e não
## montado; o efeito é um multiplicador fixo (não soma entre cuidadores); cada
## cuidador segura no máximo care_max_young; um filhote já seguro por outro cuidador
## que ainda o atende não é tomado. Sem comida na bolsa que o filhote coma, o cuidador não
## ajuda nem o segura. Quem cresce é o Dino (get_care_multiplier).

## De quanto em quanto tempo a lista é refeita, em segundos.
const CHECK_SECONDS: float = 0.5
## De quanto em quanto tempo ele olha se algum filhote precisa de comida.
const FEED_CHECK_SECONDS: float = 1.0
## Depois de alimentar um filhote, espera este tempo antes de dar de novo ao mesmo.
const FEED_PAUSE_SECONDS: float = 5.0
## Entre dois avisos de "sem comida", no mínimo este tempo, para qualquer filhote.
const NO_FOOD_WARN_SECONDS: float = 60.0

var dino: Dino
var _held: Array[Dino] = []
var _left: float = 0.0
var _feed_left: float = 0.0
## Relógio próprio (soma o delta), para o teste poder acelerar o tempo.
var _clock: float = 0.0
## Filhote (id da instância) -> quando pode receber de novo.
var _fed_until: Dictionary = {}
## Filhotes já avisados de falta de comida; saem da lista ao comer ou ao passar a fome.
var _warned: Dictionary = {}
var _last_warn: float = -NO_FOOD_WARN_SECONDS


func _ready() -> void:
	dino = get_parent() as Dino
	_left = randf() * CHECK_SECONDS
	_feed_left = randf() * FEED_CHECK_SECONDS


func _physics_process(delta: float) -> void:
	_clock += delta
	_feed_left -= delta
	if _feed_left <= 0.0:
		_feed_left += FEED_CHECK_SECONDS
		feed_tick()
	_left -= delta
	if _left > 0.0:
		return
	_left += CHECK_SECONDS
	tick()


## Pode cuidar agora?
func is_active() -> bool:
	return is_instance_valid(dino) and is_able(dino)


## A mesma condição, a partir do dino: serve também no cliente (anel e ícones de cuidado).
static func is_able(carer: Dino) -> bool:
	return (
		carer.species.cares_for_young and carer.taming.is_tamed()
		and not carer.health.is_dead() and not carer.taming.is_asleep() and carer.is_adult()
		and not carer.get_state() in [Dino.State.MOUNTED, Dino.State.UNCONSCIOUS, Dino.State.DEAD]
	)


## Este cuidador está atendendo o dino agora?
func holds(young: Dino) -> bool:
	return is_active() and _held.has(young) and has_food_for(young)


## Tem na bolsa algo que este filhote come? Sem isso não há cuidado.
func has_food_for(young: Dino) -> bool:
	return dino.bag != null and young.find_hand_feed_item(dino.bag.get_amount) != null


func get_held() -> Array[Dino]:
	return _held


## Refaz a lista de quem é cuidado. Público para os testes.
func tick() -> void:
	var wanted: Array[Dino] = []
	if is_active():
		wanted = _pick_young()
	_held = wanted
	for young in wanted:
		young.caretaker = self


## Os mais perto, dentro do raio, até o limite.
func _pick_young() -> Array[Dino]:
	var near: Array[Dino] = []
	for young: Dino in dino.get_tree().get_nodes_in_group(Dino.YOUNG_GROUP):
		if _can_take(young):
			near.append(young)
	near.sort_custom(func(a: Dino, b: Dino) -> bool:
		return a.global_position.distance_squared_to(dino.global_position) < b.global_position.distance_squared_to(dino.global_position))
	return near.slice(0, dino.species.care_max_young)


func _can_take(young: Dino) -> bool:
	if young == dino or young.is_adult() or young.health.is_dead() or not young.taming.is_tamed():
		return false
	if young.taming.get_owner_name() != dino.taming.get_owner_name():
		return false
	if young.global_position.distance_to(dino.global_position) > dino.species.care_radius:
		return false
	if not has_food_for(young):
		return false
	var other := young.caretaker
	return other == null or other == self or not is_instance_valid(other) or not other.holds(young)


## Alimenta com a comida da bolsa os filhotes e jovens (todo não adulto, que morre rápido de
## fome) do mesmo dono dentro do raio de cuidado. Só dá quando falta pelo menos o
## ganho de um item, então nada é desperdiçado. Público para os testes.
func feed_tick() -> void:
	if not is_active() or dino.bag == null:
		return
	for baby: Dino in dino.get_tree().get_nodes_in_group(Dino.YOUNG_GROUP):
		if not _can_feed(baby):
			continue
		var key := baby.get_instance_id()
		if not baby.can_take_hand_feed():
			_warned.erase(key)
			continue
		if _clock < float(_fed_until.get(key, 0.0)):
			continue
		var item := baby.find_hand_feed_item(dino.bag.get_amount)
		if item == null:
			# Com comida na própria bolsa o filhote se vira: não há o que avisar.
			if baby.bag == null or baby.find_hand_feed_item(baby.bag.get_amount) == null:
				_warn_no_food(baby)
		elif dino.bag.remove(item, 1) == 1:
			baby.apply_hand_feed()
			dino.training.on_care(baby)
			_fed_until[key] = _clock + FEED_PAUSE_SECONDS
			_warned.erase(key)
			_tell_owner("LOG_BAG_FED", baby)


func _can_feed(baby: Dino) -> bool:
	return (
		baby != dino and not baby.is_adult()
		and not baby.health.is_dead() and baby.taming.is_tamed()
		and baby.taming.get_owner_name() == dino.taming.get_owner_name()
		and baby.global_position.distance_to(dino.global_position) <= dino.species.care_radius
	)


## Avisa o dono uma vez por filhote faminto (e não mais que um aviso por minuto).
func _warn_no_food(baby: Dino) -> void:
	var key := baby.get_instance_id()
	if _warned.has(key) or _clock - _last_warn < NO_FOOD_WARN_SECONDS:
		return
	_warned[key] = true
	_last_warn = _clock
	_tell_owner("LOG_BAG_NO_FOOD", baby)


func _tell_owner(text_key: String, baby: Dino) -> void:
	var owner_player := dino.taming.get_tamer()
	if owner_player != null:
		owner_player.send_activity(&"info", text_key, baby.species.name_key)
