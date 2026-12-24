class_name DinoOverrun
extends RefCounted
## Regra do autor: um dino muito maior passa por cima do menor (para ninguém travar) e, correndo,
## o atropela. Cada dino guarda aqui só os menores com quem está sobreposto; só quem hospeda mexe
## (os dinos só se movem nele). É a mesma ideia do DinoSqueeze: ignora a colisão até os corpos se
## separarem.
##
## Jogador a pé: só um selvagem muito maior E correndo passa por cima (parado ou andando, o corpo
## continua sólido). O jogador é movido no computador dele, então a passagem é aplicada em cada
## computador, a partir de `Dino.net_overrunning`; o dano é só de quem hospeda.

## Altura do maior, em relação à do menor, a partir da qual ele passa por cima.
const HEIGHT_RATIO: float = 2.8
## Fração da velocidade de corrida da espécie que já conta como correndo.
const RUN_FRACTION: float = 0.9
## Dano do atropelamento: fração da Vida máxima da vítima.
const TRAMPLE_FRACTION: float = 0.04
## Segundos entre um atropelamento e outro da mesma vítima pelo mesmo dino.
const TRAMPLE_COOLDOWN: float = 1.0
## Altura do jogador nesta regra: o boneco em pé. A cápsula de colisão (1,8 m) pediria 5,04 m e
## nem o Rex (5,0 m) atropelaria.
const PLAYER_HEIGHT: float = 1.75

var _dino: Dino
var _passing: Array[Dino] = []
var _passing_players: Array[Player] = []
## Vítima (id de instância) -> passo de física a partir do qual pode apanhar de novo.
var _next_trample: Dictionary[int, int] = {}


func _init(dino: Dino) -> void:
	_dino = dino


## `big` passa por cima de `small`? Vale o corpo no tamanho atual, sem contar o cavaleiro.
static func can_pass(big: Dino, small: Dino) -> bool:
	return big.get_body_height() >= small.get_body_height() * HEIGHT_RATIO - 0.001


## Quem atropela quem: domado nunca fere domado (nem acorda na marra quem está nocauteado, para
## não estragar uma doma) e selvagem não fere a própria espécie, como no golpe.
static func can_trample(big: Dino, small: Dino) -> bool:
	if big.health.is_dead() or small.health.is_dead() or not can_pass(big, small):
		return false
	if big.taming.is_tamed():
		return not small.taming.is_tamed() and not small.taming.is_asleep()
	return big.species != small.species


## Este dino, andando a `speed`, está em disparada capaz de atropelar um jogador a pé?
static func is_charging(dino: Dino, speed: float) -> bool:
	return not dino.health.is_dead() and not dino.taming.is_tamed() \
			and dino.get_body_height() >= PLAYER_HEIGHT * HEIGHT_RATIO - 0.001 \
			and dino.is_running_at(speed, RUN_FRACTION)


## Depois do move_and_slide de `mover`: quem encostou num dino muito maior ou muito menor deixa de
## colidir com ele. O par fica na lista do maior, venha o contato de um lado ou do outro.
static func check_contacts(mover: Dino) -> void:
	for index: int in mover.get_slide_collision_count():
		var collision := mover.get_slide_collision(index)
		for body: int in collision.get_collision_count():
			var other := collision.get_collider(body) as Dino
			if other == null or other.health.is_dead():
				continue
			if can_pass(mover, other):
				mover.get_overrun().add(other)
			elif can_pass(other, mover):
				other.get_overrun().add(mover)


func add(small: Dino) -> void:
	if small in _passing:
		return
	_dino.add_collision_exception_with(small)
	small.add_collision_exception_with(_dino)
	_passing.append(small)


func is_passing(small: Dino) -> bool:
	return small in _passing


func is_passing_player(player: Player) -> bool:
	return player in _passing_players


## Em todos os computadores: deixa o jogador a pé passar sob o dino em disparada e devolve a
## colisão quando os corpos se separam. O dano sai só de quem hospeda.
func tick_players() -> void:
	if _dino.net_overrunning:
		for player: Player in _dino.get_tree().get_nodes_in_group(Player.PLAYERS_GROUP):
			if not player in _passing_players and not player.rider.is_mounted() and _is_under(player):
				_dino.add_collision_exception_with(player)
				player.add_collision_exception_with(_dino)
				_passing_players.append(player)
	for index: int in range(_passing_players.size() - 1, -1, -1):
		var player: Player = _passing_players[index]
		if not is_instance_valid(player):
			_passing_players.remove_at(index)
		elif player.rider.is_mounted() or not _is_under(player):
			_dino.remove_collision_exception_with(player)
			player.remove_collision_exception_with(_dino)
			_passing_players.remove_at(index)
		elif _dino.net_overrunning and _dino.is_multiplayer_authority() and not player.is_dead() \
				and StructureDamage.find_blocker(_dino, player).is_empty() and _is_due(player):
			# Roupa, escudo e proteção ao nascer valem, como em qualquer golpe.
			player.health.take_damage(player.health.max_health * TRAMPLE_FRACTION, _dino)


## Corpos se encostando no plano do chão, com o jogador entre os pés e o dorso do dino.
func _is_under(player: Player) -> bool:
	var rise := player.global_position.y - _dino.global_position.y
	return rise > -PLAYER_HEIGHT and rise < _dino.get_body_height() \
			and not _dino.is_clear_of(player.global_position, Dino.PLAYER_RADIUS)


## Devolve a colisão a quem já saiu de baixo e atropela quem está sob um dino correndo.
## `speed`: a velocidade no chão com que ele andou neste passo.
func tick(speed: float) -> void:
	if _passing.is_empty():
		return
	var is_running := _dino.is_running_at(speed, RUN_FRACTION)
	for index: int in range(_passing.size() - 1, -1, -1):
		var small: Dino = _passing[index]
		if not is_instance_valid(small):
			_passing.remove_at(index)
		elif small.health.is_dead():
			# O corpo caído de um miúdo não segura o grandão: a exceção dura até o corpo sumir.
			continue
		elif _dino.get_gap_to(small) > Dino.CLEAR_MARGIN:
			_dino.remove_collision_exception_with(small)
			small.remove_collision_exception_with(_dino)
			_passing.remove_at(index)
		elif is_running:
			_trample(small)


func _trample(small: Dino) -> void:
	if can_trample(_dino, small) and _is_due(small):
		small.health.take_damage(small.health.max_health * TRAMPLE_FRACTION, _dino)


## Já passou o intervalo desta vítima? Se passou, começa a contar outro.
func _is_due(victim: Node3D) -> bool:
	var frame := Engine.get_physics_frames()
	var key := victim.get_instance_id()
	if _next_trample.get(key, 0) > frame:
		return false
	for id: int in _next_trample.keys():
		if _next_trample[id] <= frame:
			_next_trample.erase(id)
	_next_trample[key] = frame + roundi(TRAMPLE_COOLDOWN * Engine.physics_ticks_per_second)
	return true
