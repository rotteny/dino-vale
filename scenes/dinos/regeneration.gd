class_name Regeneration
extends Node
## Regeneração de vida de um dino (só no host). Spec: docs/specs/regeneracao.md.
##
## Um tick de 1 s por dino, defasado por `instance_id % STAGGER_SLOTS` para centenas de dinos
## não caírem no mesmo quadro; sai cedo com a vida cheia. A taxa vem da espécie (fração da Vida
## máxima por segundo) e para: nos COMBAT_LOCK s depois de um golpe, com a barriga vazia
## (domado), dormindo na doma e morto. Domado com a barriga baixa regenera pela metade.
## Herbívoro selvagem ferido pasta (parado, sem gastar nada do mundo) e ganha um bônus;
## carnívoro devora carcaça e cura na hora, proporcional à carne que conseguiu tirar.
##
## A lógica não conhece animação: a pose de comer é do Dino (begin_eating).

## Intervalo do tick, em segundos.
const TICK_SECONDS: float = 1.0
## Em quantas fatias de tempo os dinos se espalham (por id de instância).
const STAGGER_SLOTS: int = 10
## Segundos depois de um golpe em que não regenera.
const COMBAT_LOCK: float = 10.0
## Barriga abaixo desta fração (e acima de 0) do domado regenera pela metade.
const BELLY_LOW: float = 0.25
const BELLY_LOW_FACTOR: float = 0.5
## Herbívoro selvagem só pasta com a vida abaixo desta fração.
const GRAZE_BELOW: float = 0.8
## Jogador a menos disto, em metros, impede e interrompe o pasto.
const GRAZE_INTERRUPT_RANGE: float = 8.0
## Distância máxima da carcaça para o carnívoro domado devorar, em metros.
const DEVOUR_RANGE: float = 8.0
## O domado devora também quando a barriga está abaixo desta fração.
const DEVOUR_HUNGRY_BELOW: float = 0.6

var dino: Dino

var _tick_left: float = 0.0
var _elapsed: float = 0.0
var _graze_cooldown_left: float = 0.0
var _bonus_left: float = 0.0
## Quem tira o dino da pose de comer: jogador a menos desta distância (0 = ninguém).
var _wake_range: float = 0.0


static func create(owner_dino: Dino) -> Regeneration:
	var regeneration := Regeneration.new()
	regeneration.name = "Regeneration"
	regeneration.dino = owner_dino
	# Defasagem inicial: cada dino cai numa fatia diferente do segundo.
	regeneration._tick_left = float(owner_dino.get_instance_id() % STAGGER_SLOTS) * TICK_SECONDS / STAGGER_SLOTS
	return regeneration


func _physics_process(delta: float) -> void:
	tick(delta)


## Faz o tempo andar `delta` segundos. Público para os testes.
func tick(delta: float) -> void:
	_elapsed += delta
	_tick_left -= delta
	if _tick_left > 0.0:
		return
	var elapsed := _elapsed
	_elapsed = 0.0
	_tick_left = TICK_SECONDS
	_run(elapsed)


## Fração da Vida máxima por segundo agora, sem o bônus do pasto. Zero se algo trava.
func get_base_rate() -> float:
	var species := dino.species
	if species.regen_per_second <= 0.0 or dino.health.is_dead() or dino.taming.is_asleep():
		return 0.0
	if dino.get_seconds_since_hit() < COMBAT_LOCK:
		return 0.0
	var rate := species.regen_per_second
	if dino.taming.is_tamed():
		var belly := dino.get_food_fraction()
		if belly <= 0.0:
			return 0.0
		if belly < BELLY_LOW:
			rate *= BELLY_LOW_FACTOR
	return rate


## O pasto está dando bônus agora?
func has_graze_bonus() -> bool:
	return _bonus_left > 0.0


func _run(elapsed: float) -> void:
	if dino.health.is_dead():
		return
	var bonus_time := minf(elapsed, _bonus_left)
	_bonus_left = maxf(_bonus_left - elapsed, 0.0)
	_graze_cooldown_left = maxf(_graze_cooldown_left - elapsed, 0.0)
	_check_wake()
	var fraction := dino.health.get_fraction()
	if fraction < 1.0:
		var rate := get_base_rate()
		if rate > 0.0:
			var gain := rate * elapsed
			if not dino.taming.is_tamed():
				gain += dino.species.graze_bonus_per_second * bonus_time
			dino.health.heal(dino.health.max_health * gain)
	if dino.taming.is_tamed():
		_try_devour_nearby()
	else:
		_try_graze()


## A pose de comer acaba se um jogador chega perto demais (o que já foi curado fica).
func _check_wake() -> void:
	if dino.get_state() != Dino.State.EAT:
		_wake_range = 0.0
		return
	if _wake_range > 0.0 and _is_player_within(_wake_range):
		dino.stop_eating()
		# Interrompeu o pasto: o que falta do bônus se perde.
		_bonus_left = 0.0
		_wake_range = 0.0


## Herbívoro selvagem ferido: para e pasta. Só em IDLE ou WANDER, sem trava de combate,
## com a recarga cumprida e sem jogador por perto.
func _try_graze() -> void:
	var species := dino.species
	if species.graze_bonus_per_second <= 0.0 or _graze_cooldown_left > 0.0:
		return
	if dino.health.get_fraction() >= GRAZE_BELOW or dino.taming.is_asleep():
		return
	if dino.get_seconds_since_hit() < COMBAT_LOCK \
			or not dino.get_state() in [Dino.State.IDLE, Dino.State.WANDER, Dino.State.CURIOUS]:
		return
	if _is_player_within(GRAZE_INTERRUPT_RANGE):
		return
	# A recarga conta do fim do bônus: ciclo = bônus + espera.
	_graze_cooldown_left = species.graze_bonus_seconds + species.graze_cooldown
	_bonus_left = species.graze_bonus_seconds
	_wake_range = GRAZE_INTERRUPT_RANGE
	dino.begin_eating(species.graze_seconds)


## Selvagem: depois de matar, devora a carcaça da própria presa. Só dela: corpo largado não vale.
## Devolve true se comeu.
func devour_kill(victim: Dino) -> bool:
	if dino.taming.is_tamed() or victim == null or dino.health.get_fraction() >= 1.0:
		return false
	return _devour(victim)


## Domado carnívoro parado (IDLE, WANDER ou STAY): devora a carcaça mais perto, a até
## DEVOUR_RANGE, se está ferido ou com fome. Não vai atrás dela: só come a que alcança.
func _try_devour_nearby() -> void:
	var species := dino.species
	if species.devour_meat_fraction <= 0.0 or dino.get_growth_stage() == Dino.GrowthStage.BABY:
		return
	if not dino.get_state() in [Dino.State.IDLE, Dino.State.WANDER, Dino.State.STAY]:
		return
	if dino.taming.is_asleep() or dino.get_seconds_since_hit() < COMBAT_LOCK:
		return
	if dino.health.get_fraction() >= 1.0 and dino.get_food_fraction() >= DEVOUR_HUNGRY_BELOW:
		return
	var nearest: Dino = null
	var nearest_distance := DEVOUR_RANGE
	for body: Node in dino.get_tree().get_nodes_in_group(Carcass.GROUP):
		var corpse := body as Dino
		if corpse == null or corpse == dino or corpse.is_queued_for_deletion():
			continue
		if corpse.carcass.meat_left <= 0 or corpse.carcass.was_devoured_by(dino.get_instance_id()):
			continue
		var distance := dino.global_position.distance_to(corpse.global_position)
		if distance <= nearest_distance:
			nearest = corpse
			nearest_distance = distance
	if nearest != null:
		_devour(nearest)


## Tira a carne devida do corpo, cura em proporção ao que conseguiu e vira a pose de comer.
func _devour(corpse: Dino) -> bool:
	var species := dino.species
	if species.devour_meat_fraction <= 0.0 or dino.health.is_dead():
		return false
	var result := corpse.carcass.take_for_devour(dino.get_instance_id(), species.devour_meat_fraction)
	var taken: int = result["taken"]
	var due: int = result["due"]
	if taken <= 0 or due <= 0:
		return false
	dino.health.heal(dino.health.max_health * float(taken) / float(due))
	if dino.taming.is_tamed():
		var meat := corpse.carcass.get_item(Carcass.Kind.MEAT)
		if meat != null:
			dino.food = minf(dino.food + meat.food_value * taken, dino.get_food_capacity())
	_wake_range = species.rest_wake_range
	dino.begin_eating(species.devour_seconds)
	corpse.clear_corpse_if_empty()
	return true


func _is_player_within(distance: float) -> bool:
	for player: Player in dino.get_tree().get_nodes_in_group(Player.PLAYERS_GROUP):
		if player.global_position.distance_to(dino.global_position) < distance:
			return true
	return false
