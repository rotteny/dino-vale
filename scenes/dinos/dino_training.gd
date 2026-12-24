class_name DinoTraining
extends Node
## XP por atividades de um dino domado (docs/specs/genetica-e-niveis.md, seção 3). Só o host
## calcula: coletar, lutar, trabalhar no posto, explorar, carregar carga, chocar, vigiar e
## cuidar de filhote rendem XP, e a cada TrainingRules.xp_for_next o dino ganha um nível
## sorteado como qualquer outro (DinoGenes.add_random_points). Os números estão em
## DinoXpConfig.
##
## O XP só vale com o dino domado, adulto, acordado, vivo e o dono conectado. Cada atividade
## tem uma cota por hora (acima dela rende uma fração) e tudo sai de uma reserva que enche
## devagar, então deixar o jogo ligado não vira máquina de XP. O nó existe em todos os
## computadores (o nome é fixo para os RPCs acharem o caminho); xp e trained só chegam ao
## dono, por RPC, no máximo 1 vez por segundo.

## Chegou do host o XP e o treino (no dono; no host, quando mudam). O painel escuta.
signal progress_changed

const NODE_NAME: StringName = &"Training"
## De quanto em quanto tempo o XP novo vai ao dono, no máximo.
const SEND_SECONDS: float = 1.0
## Quantos alvos, animais e filhotes lembrar; passou disso, o mais antigo é esquecido.
const MAX_REMEMBERED: int = 128
## De quanto em quanto tempo o quadrado e a zona do dino são conferidos.
const EXPLORE_SECONDS: float = 0.5
## Quantos quadrados recentes guardar (o mapa de 400 x 400 m tem cerca de 280).
const MAX_CELLS: int = 512
const NO_CELL: int = -1
## Folga para a fração acumulada não perder um ponto por arredondamento.
const EPSILON: float = 0.000001

var dino: Dino
## Números do XP. Os testes podem trocar por uma cópia.
var config: DinoXpConfig = DinoXpConfig.load_default()
## Sorteio dos níveis de treino. Os testes trocam por um com semente.
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _clock: float = 0.0
## Reserva geral de XP: começa cheia.
var _reserve: float = 0.0
## Parte de XP que ainda não completou um ponto.
var _fraction: float = 0.0
## Atividade -> XP já recebido na janela de cota em andamento, e há quanto ela começou.
var _quota_used: Dictionary[StringName, float] = {}
var _quota_age: float = 0.0
## Zonas do mapa que este dino já descobriu montado (id -> true). Vai para o save.
var _zones: Dictionary[StringName, bool] = {}
## Quadrado do mapa -> instante do último passo nele. Vai para o save, como idade.
var _cells: Dictionary[int, float] = {}
var _cell: int = NO_CELL
var _explore_left: float = 0.0
var _layout: MapLayout = MapLayout.load_default()
## Alvo selvagem (id da instância) -> fração da Vida dele já paga a este dino.
var _target_paid: Dictionary = {}
## Animal / filhote (id da instância) -> instante em que pode render de novo.
var _alert_until: Dictionary = {}
var _care_until: Dictionary = {}
var _send_left: float = 0.0
var _is_dirty: bool = false
## Aviso ao dono: a primeira subida sai na hora; as seguintes, até o fim da janela, juntam
## numa linha só que sai quando a janela fecha.
var _notice_until: float = -1.0
var _extra_levels: int = 0


static func create() -> DinoTraining:
	var training := DinoTraining.new()
	training.name = NODE_NAME
	return training


func _ready() -> void:
	_reserve = config.reserve_max
	dino = get_parent() as Dino
	rng.randomize()
	set_physics_process(dino != null and dino.is_multiplayer_authority())


func _physics_process(delta: float) -> void:
	tick(delta)


## Anda o relógio de `delta` segundos: reserva, janela de cota, exploração, aviso agrupado e
## envio ao dono. Público para os testes não esperarem quadros.
func tick(delta: float) -> void:
	_clock += delta
	_reserve = minf(_reserve + delta * config.reserve_per_minute / 60.0, config.reserve_max)
	if not _quota_used.is_empty():
		_quota_age += delta
		if _quota_age >= config.quota_window_seconds:
			_quota_used.clear()
			_quota_age = 0.0
	_explore_left -= delta
	if _explore_left <= 0.0:
		_explore_left = EXPLORE_SECONDS
		explore()
	if _extra_levels > 0 and _clock >= _notice_until:
		_flush_notice()
	_send_left -= delta
	if _is_dirty and _send_left <= 0.0:
		_send_progress()


## Pode ganhar XP agora? Domado, vivo, adulto, acordado, com o dono conectado.
func can_train() -> bool:
	return (
		is_instance_valid(dino) and dino.is_multiplayer_authority() and dino.taming.is_tamed()
		and not dino.health.is_dead() and not dino.taming.is_asleep() and dino.is_adult()
		and not dino.get_state() in [Dino.State.UNCONSCIOUS, Dino.State.DEAD]
		and dino.taming.get_tamer() != null
	)


## No teto de nível do dino (DinoGenes.get_level_cap).
func is_complete() -> bool:
	return dino.genes.is_at_level_cap()


## XP que a reserva geral ainda deixa ganhar agora.
func get_reserve() -> float:
	return _reserve


## Dá XP e sobe os níveis que couberem. Todas as fontes passam por aqui: com `activity`, o
## que passar da cota dela rende só over_quota_rate; e nada passa da reserva geral. Devolve o
## XP aceito, que pode ser uma fração (ela acumula até completar um ponto).
func award(amount: float, activity: StringName = &"") -> float:
	if amount <= 0.0 or not can_train() or is_complete():
		return 0.0
	var granted := minf(_apply_quota(amount, activity), _reserve)
	if granted <= 0.0:
		return 0.0
	_reserve -= granted
	if config.quotas.has(activity):
		_quota_used[activity] = _quota_used.get(activity, 0.0) + granted
	_fraction += granted
	var whole := floori(_fraction + EPSILON)
	if whole <= 0:
		return granted
	_fraction = maxf(_fraction - whole, 0.0)
	dino.genes.xp += whole
	var levels := 0
	while not is_complete() and dino.genes.xp >= TrainingRules.xp_for_next(dino.genes.trained):
		dino.genes.xp -= TrainingRules.xp_for_next(dino.genes.trained)
		dino.genes.trained += 1
		# Garante os status iniciais guardados antes de o treino mexer nos atuais.
		if not dino.genes.has_base():
			dino.genes.freeze_base()
		dino.genes.add_random_points(1, rng)
		levels += 1
	if is_complete():
		dino.genes.xp = 0
		_fraction = 0.0
	if levels > 0:
		dino.apply_training_gain()
		_notify_level_up(levels)
	_mark_dirty(levels > 0)
	return granted


## O golpe entrou na carga (algo foi coletado). `gained` é o que StrikeGatherer devolveu.
func on_gather(gained: Dictionary) -> void:
	if not gained.is_empty():
		award(config.gather_xp, DinoXpConfig.GATHER)


## Este golpe pode render XP? Conferir ANTES do dano, que acorda, irrita ou mata o alvo. Só
## selvagem acordado; perto de construção, só se ele estiver atacando.
func can_reward_strike(target: Node3D) -> bool:
	var wild := target as Dino
	if wild == null or wild == dino or wild.taming.is_tamed() or wild.taming.is_asleep() \
			or wild.get_state() in [Dino.State.UNCONSCIOUS, Dino.State.DEAD] or not can_train():
		return false
	return wild.get_state() in [Dino.State.CHASE, Dino.State.ATTACK] or not _is_near_building(wild.global_position)


## Golpe de combate que passou em can_reward_strike. `taken` é a fração da Vida máxima do alvo
## que o golpe tirou. Cada alvo paga no máximo uma Vida inteira (regenerar não rende de novo);
## o abate paga kill_bonus a mais.
func on_strike(target: Dino, taken: float, killed: bool) -> void:
	var key := target.get_instance_id()
	var paid: float = _target_paid.get(key, 0.0)
	var fraction := clampf(taken, 0.0, 1.0 - paid)
	_remember(_target_paid, key, paid + fraction)
	if killed:
		fraction += config.kill_bonus
	var value := config.fight_base_xp + config.fight_level_xp * target.genes.get_level()
	award(fraction * value, DinoXpConfig.COMBAT)


## Um produto entrou no posto de trabalho.
func on_work() -> void:
	award(config.work_xp, DinoXpConfig.WORK)


## O dino chocou um ovo por `seconds` segundos de incubação.
func on_brood(seconds: float) -> void:
	award(seconds / 60.0 * config.brood_xp_per_egg_minute, DinoXpConfig.BROOD)


## Um ovo em que ele fez mais da metade da incubação chocou.
func on_hatch() -> void:
	award(config.hatch_xp, DinoXpConfig.BROOD)


## O vigia avisou o dono de um animal. O mesmo animal só rende de novo depois do descanso.
func on_alert(animal: Node3D) -> void:
	_award_with_cooldown(_alert_until, animal, config.alert_xp, DinoXpConfig.WATCH, config.alert_cooldown_seconds)


## Um filhote foi alimentado. O mesmo filhote só rende de novo depois do descanso.
func on_care(baby: Node3D) -> void:
	_award_with_cooldown(_care_until, baby, config.care_xp, DinoXpConfig.CARE, config.care_cooldown_seconds)


## Explorar e carregar: zona nova (montado), quadrado novo (montado) e quadrado novo com carga
## (montado ou seguindo). Público para os testes.
func explore() -> void:
	var is_mounted := is_instance_valid(dino) and dino.get_state() == Dino.State.MOUNTED
	var is_loaded := _is_loaded()
	if not (is_mounted or (is_loaded and dino.get_order() == Dino.State.FOLLOW)) \
			or not can_train() or is_complete():
		_cell = NO_CELL
		return
	if is_mounted:
		_discover_zone()
	var cell := get_cell_key(dino.global_position)
	var has_entered := cell != _cell
	var is_new: bool = not _cells.has(cell) or _clock - _cells[cell] >= config.cell_memory_seconds
	_cell = cell
	# Ficar no quadrado também é pisar nele: o prazo conta da saída.
	_cells[cell] = _clock
	if _cells.size() > MAX_CELLS:
		_prune_cells()
	if not (has_entered and is_new):
		return
	if is_mounted:
		award(config.terrain_xp, DinoXpConfig.TERRAIN)
	if is_loaded:
		award(config.carry_xp, DinoXpConfig.CARRY)


## O quadrado do mapa em que o ponto cai, como um número só.
func get_cell_key(at: Vector3) -> int:
	var size := maxf(config.cell_size, 1.0)
	var x := clampi(floori(at.x / size), -512, 511) + 512
	var z := clampi(floori(at.z / size), -512, 511) + 512
	return x * 1024 + z


## O que o save guarda: só o que difere de um dino sem histórico.
func get_save_data() -> Dictionary:
	var data := {}
	if _reserve < config.reserve_max:
		data["reserve"] = snappedf(_reserve, 0.01)
	if _fraction > 0.0:
		data["fraction"] = snappedf(_fraction, 0.001)
	if not _quota_used.is_empty():
		var used := {}
		for activity in _quota_used:
			used[String(activity)] = snappedf(_quota_used[activity], 0.01)
		data["quota"] = used
		data["hour"] = roundi(_quota_age)
	if not _zones.is_empty():
		data["zones"] = _zones.keys().map(func(id: StringName) -> String: return String(id))
	_prune_cells()
	if not _cells.is_empty():
		# Lista corrida (quadrado, idade, quadrado, idade...): curta mesmo com centenas de dinos.
		var cells: Array[int] = []
		for cell in _cells:
			cells.append(cell)
			cells.append(floori(_clock - _cells[cell]))
		data["cells"] = cells
	return data


## O save é dado de fora: cada campo é conferido e limitado. Ausente, o dino não tem histórico.
func load_save_data(raw: Variant) -> void:
	var data: Dictionary = raw if raw is Dictionary else {}
	_reserve = _number(data.get("reserve"), config.reserve_max, config.reserve_max)
	_fraction = _number(data.get("fraction"), 0.999, 0.0)
	_quota_used.clear()
	_quota_age = _number(data.get("hour"), config.quota_window_seconds, 0.0)
	var used: Variant = data.get("quota")
	if used is Dictionary:
		for activity in DinoXpConfig.ACTIVITIES:
			var value := _number(used.get(String(activity)), 1000000000.0, 0.0)
			if value > 0.0:
				_quota_used[activity] = value
	_zones.clear()
	var zones: Variant = data.get("zones")
	if zones is Array:
		for id: Variant in zones:
			if id is String and _layout.get_zone(StringName(id)) != null:
				_zones[StringName(id)] = true
	_cells.clear()
	_cell = NO_CELL
	var cells: Variant = data.get("cells")
	if cells is Array:
		for index in range(0, mini(cells.size() - 1, MAX_CELLS * 2), 2):
			var cell := int(_number(cells[index], 1048575.0, 0.0))
			var age := _number(cells[index + 1], config.cell_memory_seconds, config.cell_memory_seconds)
			# Quadrado 0 é o canto a 12 km do mapa: não existe, então também é lixo.
			if cell > 0 and age < config.cell_memory_seconds:
				_cells[cell] = _clock - age


## Só no computador do dono: pede ao host o XP e o treino de agora (ao abrir o painel).
func request_progress_from_host() -> void:
	if not multiplayer.is_server():
		request_progress.rpc_id(1)


## Pedido do dono. O host confere quem pede e responde só a ele.
@rpc("any_peer", "call_remote", "reliable")
func request_progress() -> void:
	if not multiplayer.is_server() or not is_instance_valid(dino):
		return
	var owner_player := dino.taming.get_tamer()
	var sender := multiplayer.get_remote_sender_id()
	if owner_player != null and owner_player.get_multiplayer_authority() == sender:
		_receive_progress.rpc_id(sender, dino.genes.xp, dino.genes.trained)


@rpc("authority", "call_remote", "reliable")
func _receive_progress(xp: int, trained: int) -> void:
	if multiplayer.get_remote_sender_id() != 1 or multiplayer.is_server() or not is_instance_valid(dino):
		return
	dino.genes.trained = DinoGenes.sanitize_trained(trained)
	dino.genes.xp = DinoGenes.sanitize_xp(xp, dino.genes.trained)
	progress_changed.emit()


## Quanto de `amount` vale depois da cota da atividade: em cheio até ela, a fração acima.
func _apply_quota(amount: float, activity: StringName) -> float:
	if not config.quotas.has(activity):
		return amount
	var full := minf(amount, maxf(config.quotas[activity] - _quota_used.get(activity, 0.0), 0.0))
	return full + (amount - full) * config.over_quota_rate


## A carga na bolsa chegou à fração que rende XP por quadrado novo?
func _is_loaded() -> bool:
	if not is_instance_valid(dino) or dino.bag == null or dino.bag.is_empty():
		return false
	var capacity := dino.bag.get_capacity()
	return capacity > 0.0 and dino.bag.get_weight() >= capacity * config.carry_min_ratio - EPSILON


## Zona nova, uma vez por dino. Sem reserva para o valor inteiro, espera, para não pagar pela
## metade e nunca mais.
func _discover_zone() -> void:
	var zone := _layout.zone_at(dino.global_position)
	if zone == null or _zones.has(zone.id) or _reserve < minf(config.zone_xp, config.reserve_max):
		return
	if award(config.zone_xp) > 0.0:
		_zones[zone.id] = true


func _prune_cells() -> void:
	for cell: int in _cells.keys():
		if _clock - _cells[cell] >= config.cell_memory_seconds:
			_cells.erase(cell)
	while _cells.size() > MAX_CELLS:
		_cells.erase(_cells.keys()[0])


## Há construção (peça ou móvel) a menos de building_radius do ponto?
func _is_near_building(at: Vector3) -> bool:
	var limit := config.building_radius * config.building_radius
	for piece: Node3D in get_tree().get_nodes_in_group(StructureRules.GROUP):
		if piece.global_position.distance_squared_to(at) < limit:
			return true
	for furniture: Durability in get_tree().get_nodes_in_group(Durability.GROUP):
		if furniture.is_inside_tree() and furniture.closest_point(at).distance_squared_to(at) < limit:
			return true
	return false


## Número vindo do save, entre 0 e `top`; o que não for número finito vira `fallback`.
func _number(value: Variant, top: float, fallback: float) -> float:
	if not (value is float or value is int) or not is_finite(float(value)):
		return fallback
	return clampf(float(value), 0.0, top)


func _award_with_cooldown(cooldowns: Dictionary, source: Node3D, amount: float, activity: StringName,
		seconds: float) -> void:
	if not is_instance_valid(source):
		return
	var key := source.get_instance_id()
	if _clock < float(cooldowns.get(key, -1.0)):
		return
	if award(amount, activity) > 0.0:
		_remember(cooldowns, key, _clock + seconds)


func _remember(memory: Dictionary, key: int, value: Variant) -> void:
	if memory.size() >= MAX_REMEMBERED and not memory.has(key):
		memory.erase(memory.keys()[0])
	memory[key] = value


func _mark_dirty(immediately: bool) -> void:
	_is_dirty = true
	if immediately:
		_send_left = 0.0
		_send_progress()


## Só o host. Manda xp e trained ao dono; no computador do host, só avisa o painel.
func _send_progress() -> void:
	_is_dirty = false
	_send_left = SEND_SECONDS
	var owner_player := dino.taming.get_tamer()
	if owner_player == null:
		return
	var peer := owner_player.get_multiplayer_authority()
	if peer == multiplayer.get_unique_id():
		progress_changed.emit()
	elif peer in multiplayer.get_peers():
		_receive_progress.rpc_id(peer, dino.genes.xp, dino.genes.trained)


func _notify_level_up(count: int) -> void:
	if _clock >= _notice_until:
		_notice_until = _clock + TrainingRules.NOTICE_GROUP_SECONDS
		_extra_levels = 0
		_send_notice(count)
	else:
		_extra_levels += count


func _flush_notice() -> void:
	var count := _extra_levels
	_extra_levels = 0
	_send_notice(count)


func _send_notice(count: int) -> void:
	var owner_player := dino.taming.get_tamer()
	if owner_player != null:
		owner_player.send_dino_level_up(dino.species.name_key, dino.genes.get_level(), count)
