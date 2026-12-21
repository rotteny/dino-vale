class_name AlertHub
extends Node
## Cérebro do alerta, só no host. Varre a cada segundo todos os vigias (Sentinel) e, para
## cada jogador, decide que avisos mandar. O controle é por animal e por jogador, não por
## Parasauro: três vigias perto da base dão um aviso por animal, não três.
##
## Quem recebe: o dono do vigia e todo jogador a até AlertRules.LISTEN_RADIUS dele.
## Quem dispara: selvagem adulto, vivo e acordado com species.alert_level > 0.
## Regras contra o ruído (spec 6.3): um aviso por entrada; só repete se o animal sair e
## voltar depois de 60 s (leve) ou 30 s (alarme); leves seguidos viram um; o alarme
## silencia o leve; "Está chegando!" uma vez, na metade do raio.
## Nada aqui guarda espécie, sexo ou nível no que vai ao jogador: só classe, direção
## e distância (Player.send_alert).

## Um aviso saiu para `player` (o teste escuta; o envio pela rede é Player.send_alert).
signal alert_sent(player: Player, kind: int, bearing: int, distance: int)

const GROUP: StringName = &"alert_hub"
## De quanto em quanto tempo a varredura roda, em segundos.
const SWEEP_SECONDS: float = 1.0
## Quanto tempo uma lembrança de animal fora do raio é guardada antes de sumir.
const FORGET_SECONDS: float = 120.0

static var _instance: AlertHub


## O que o jogador já viu de um animal.
class Sighting extends RefCounted:
	var inside: bool = false
	var last_fired: float = -INF
	var close_warned: bool = false
	var left_at: float = -INF


## O que o jogador já recebeu, para as janelas entre avisos.
class Listener extends RefCounted:
	var last_light: float = -INF
	var last_alarm: float = -INF
	## Animal (id da instância) -> Sighting.
	var seen: Dictionary = {}


var _clock: float = 0.0
var _left: float = SWEEP_SECONDS
## Jogador (id da instância) -> Listener.
var _listeners: Dictionary = {}


## Garante um único AlertHub vivo na árvore. Chamado pelo Sentinel do host.
static func ensure(tree: SceneTree) -> AlertHub:
	# Ainda não entrou na árvore (add_child adiado): vale, senão cada vigia criaria um.
	if is_instance_valid(_instance) and (not _instance.is_inside_tree() or _instance.get_tree() == tree):
		return _instance
	var hub := AlertHub.new()
	hub.name = "AlertHub"
	_instance = hub
	tree.root.add_child.call_deferred(hub)
	return hub


func _ready() -> void:
	add_to_group(GROUP)


func _physics_process(delta: float) -> void:
	tick(delta)


## Avança o relógio e varre a cada SWEEP_SECONDS. Público para os testes.
func tick(delta: float) -> void:
	_left -= delta
	while _left <= 0.0:
		_left += SWEEP_SECONDS
		# O relógio anda em passos de varredura: as janelas se contam entre varreduras.
		_clock += SWEEP_SECONDS
		sweep()


## Uma varredura. Público para os testes.
func sweep() -> void:
	var covered := _collect_coverage()
	var honkers: Dictionary = {}
	for key: int in _listeners.keys():
		if not is_instance_valid(instance_from_id(key)):
			_listeners.erase(key)
	var player_ids: Array = covered.keys()
	for known_id: int in _listeners:
		if not player_ids.has(known_id):
			player_ids.append(known_id)
	for player_id: int in player_ids:
		var player := instance_from_id(player_id) as Player
		if player != null:
			_update_player(player, covered.get(player_id, {}), honkers)
	_forget_left_animals(covered)
	for animal_id: int in honkers:
		(honkers[animal_id] as Sentinel).honk()


## Jogador (id) -> { animal (id) -> {"animal", "sentinel"} }, o vigia mais perto do animal.
func _collect_coverage() -> Dictionary:
	var result: Dictionary = {}
	var sentinels := _get_active_sentinels()
	if sentinels.is_empty():
		return result
	var animals := _get_sources()
	for sentinel in sentinels:
		var listeners := _get_recipients(sentinel)
		if listeners.is_empty():
			continue
		var radius := sentinel.get_radius()
		for animal in animals:
			var distance := animal.global_position.distance_to(sentinel.dino.global_position)
			if distance > radius:
				continue
			for player in listeners:
				var per_player: Dictionary = result.get_or_add(player.get_instance_id(), {})
				var known: Dictionary = per_player.get(animal.get_instance_id(), {})
				if known.is_empty() or distance < float(known["distance"]):
					per_player[animal.get_instance_id()] = {
						"animal": animal, "sentinel": sentinel, "distance": distance, "radius": radius,
					}
	return result


func _get_active_sentinels() -> Array[Sentinel]:
	var found: Array[Sentinel] = []
	for node in get_tree().get_nodes_in_group(Sentinel.GROUP):
		var sentinel := node as Sentinel
		if sentinel != null and sentinel.is_active():
			found.append(sentinel)
	return found


## Selvagens que disparam: adultos, vivos, acordados, fora do descanso de caça.
func _get_sources() -> Array[Dino]:
	var found: Array[Dino] = []
	for node in get_tree().get_nodes_in_group(Dino.BEINGS_GROUP):
		var animal := node as Dino
		if (
			animal != null and animal.species.alert_level > 0 and not animal.taming.is_tamed()
			and animal.is_adult() and not animal.health.is_dead() and not animal.taming.is_asleep()
			and not animal.is_hunt_resting()
		):
			found.append(animal)
	return found


## O dono (onde estiver) e todo jogador vivo a até LISTEN_RADIUS do vigia.
func _get_recipients(sentinel: Sentinel) -> Array[Player]:
	var found: Array[Player] = []
	var owner_player := sentinel.dino.taming.get_tamer()
	for node in get_tree().get_nodes_in_group(Dino.BEINGS_GROUP):
		var player := node as Player
		if player == null or player.health.is_dead():
			continue
		var near := player.global_position.distance_to(sentinel.dino.global_position) <= AlertRules.LISTEN_RADIUS
		if near or player == owner_player:
			found.append(player)
	return found


func _update_player(player: Player, covered: Dictionary, honkers: Dictionary) -> void:
	var listener: Listener = _listeners.get_or_add(player.get_instance_id(), Listener.new())
	for animal_id: int in covered:
		var info: Dictionary = covered[animal_id]
		var sighting: Sighting = listener.seen.get_or_add(animal_id, Sighting.new())
		_update_sighting(player, listener, sighting, info, honkers)
	for animal_id: int in listener.seen:
		var sighting: Sighting = listener.seen[animal_id]
		if not covered.has(animal_id) and sighting.inside:
			sighting.inside = false
			sighting.left_at = _clock


func _update_sighting(
	player: Player, listener: Listener, sighting: Sighting, info: Dictionary, honkers: Dictionary
) -> void:
	var animal: Dino = info["animal"]
	var sentinel: Sentinel = info["sentinel"]
	var level := animal.species.alert_level
	var kind := AlertRules.get_kind(level, animal.species.body_length)
	var from_player := animal.global_position.distance_to(player.global_position)
	if sighting.inside:
		var half: bool = float(info["distance"]) <= float(info["radius"]) * AlertRules.CLOSE_FRACTION
		if AlertRules.is_alarm(kind) and not sighting.close_warned and half:
			sighting.close_warned = true
			listener.last_alarm = _clock
			_deliver(player, AlertRules.Kind.CLOSE, animal, from_player, sentinel)
		return
	var cooldown := AlertRules.ALARM_COOLDOWN if AlertRules.is_alarm(kind) else AlertRules.LIGHT_COOLDOWN
	if _clock - sighting.last_fired < cooldown:
		# Voltou cedo demais: entra em silêncio.
		sighting.inside = true
		return
	if not AlertRules.is_alarm(kind):
		if animal.species.alert_ignore_near > 0.0 and from_player < animal.species.alert_ignore_near:
			# Já está à vista de quem ouviria: não precisa de aviso.
			sighting.inside = true
			return
		var since_light := _clock - listener.last_light
		if _clock - listener.last_alarm < AlertRules.LIGHT_SILENCE:
			return
		if since_light < AlertRules.LIGHT_MERGE:
			# Junta no aviso que acabou de sair.
			sighting.inside = true
			sighting.last_fired = _clock
			return
		if since_light < AlertRules.LIGHT_MIN_GAP:
			return
		listener.last_light = _clock
	else:
		if _clock - listener.last_alarm < AlertRules.ALARM_MIN_GAP:
			return
		listener.last_alarm = _clock
		sighting.close_warned = float(info["distance"]) <= float(info["radius"]) * AlertRules.CLOSE_FRACTION
		honkers[animal.get_instance_id()] = sentinel
	sighting.inside = true
	sighting.last_fired = _clock
	_deliver(player, kind, animal, from_player, sentinel)


## Manda o aviso ao jogador. Se ele é o dono do vigia, o vigia ganha o XP do alerta.
func _deliver(player: Player, kind: int, animal: Dino, distance: float, sentinel: Sentinel) -> void:
	var bearing := AlertRules.get_bearing(player.global_position, animal.global_position)
	var shown := AlertRules.round_distance(distance)
	player.send_alert(kind, bearing, shown)
	if player == sentinel.dino.taming.get_tamer():
		sentinel.dino.training.on_alert(animal)
	alert_sent.emit(player, kind, bearing, shown)


## Esquece animais que saíram de vez ou sumiram, para a lista não crescer.
func _forget_left_animals(_covered: Dictionary) -> void:
	for listener: Listener in _listeners.values():
		for animal_id: int in listener.seen.keys():
			var sighting: Sighting = listener.seen[animal_id]
			var gone := not is_instance_valid(instance_from_id(animal_id))
			if gone or (not sighting.inside and _clock - maxf(sighting.left_at, sighting.last_fired) > FORGET_SECONDS):
				listener.seen.erase(animal_id)
