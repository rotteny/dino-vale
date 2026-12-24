class_name DinoTraining
extends Node
## Treino por uso de um dino domado (docs/specs/niveis-unicos.md, seção 7). Só o host
## calcula: ações que gastam recurso de verdade (coleta, golpe em selvagem, abate, aviso do
## vigia, cuidado de filhote) rendem XP, e a cada TrainingRules.xp_for_next o dino ganha um
## nível sorteado como qualquer outro (DinoGenes.add_random_points).
##
## O XP só vale com o dino domado, adulto, acordado, vivo e o dono conectado. Há um teto de
## 40 XP por minuto (a janela é deslizante, então a máquina de XP não passa disso) e cada
## fonte tem o próprio limite. O nó existe em todos os computadores (o nome é fixo para os
## RPCs acharem o caminho); xp e trained só chegam ao dono, por RPC, no máximo 1 vez por segundo.

## Chegou do host o XP e o treino (no dono; no host, quando mudam). O painel escuta.
signal progress_changed

const NODE_NAME: StringName = &"Training"
## De quanto em quanto tempo o XP novo vai ao dono, no máximo.
const SEND_SECONDS: float = 1.0
## Quantos alvos, animais e filhotes lembrar antes de esquecer todos (os que sumiram não voltam).
const MAX_REMEMBERED: int = 128

var dino: Dino
## Sorteio dos níveis de treino. Os testes trocam por um com semente.
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _clock: float = 0.0
## Ganhos recentes: (instante, XP). Soma dos últimos WINDOW_SECONDS nunca passa do teto.
var _window: Array[Vector2] = []
## Alvo selvagem (id da instância) -> XP de golpes já recebido dele.
var _target_xp: Dictionary = {}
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
	dino = get_parent() as Dino
	rng.randomize()
	set_physics_process(dino != null and dino.is_multiplayer_authority())


func _physics_process(delta: float) -> void:
	tick(delta)


## Anda o relógio de `delta` segundos: janela do balde, aviso agrupado e envio ao dono.
## Público para os testes não esperarem quadros.
func tick(delta: float) -> void:
	_clock += delta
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


func is_complete() -> bool:
	return TrainingRules.is_complete(dino.genes.trained, dino.genes.get_level())


## XP que o balde ainda deixa ganhar agora.
func get_window_room() -> int:
	var cutoff := _clock - TrainingRules.WINDOW_SECONDS
	var used := 0
	for entry in _window:
		if entry.x > cutoff:
			used += int(entry.y)
	return maxi(TrainingRules.XP_PER_WINDOW - used, 0)


## Dá XP, limitado ao balde, e sobe os níveis que couberem. Devolve o XP que entrou.
## Todas as fontes passam por aqui.
func award(amount: int) -> int:
	if amount <= 0 or not can_train() or is_complete():
		return 0
	var granted := mini(amount, get_window_room())
	if granted <= 0:
		return 0
	_window.append(Vector2(_clock, float(granted)))
	_prune_window()
	dino.genes.xp += granted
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
	if levels > 0:
		dino.apply_training_gain()
		_notify_level_up(levels)
	_mark_dirty(levels > 0)
	return granted


## O golpe entrou na carga (algo foi coletado). `gained` é o que StrikeGatherer devolveu.
func on_gather(gained: Dictionary) -> void:
	if not gained.is_empty():
		award(TrainingRules.XP_GATHER)


## Golpe de combate. `was_awake`: o alvo estava desperto antes do golpe. Selvagem de nível
## alto o bastante rende 1 por golpe (até 100 por alvo); o abate rende 15, fora desse limite.
func on_strike(target: Node3D, was_awake: bool, killed: bool, counts_hit: bool = true) -> void:
	var wild := target as Dino
	if wild == null or wild == dino or wild.taming.is_tamed():
		return
	if not TrainingRules.counts_as_target(dino.genes.get_level(), wild.genes.get_level()):
		return
	if was_awake and counts_hit:
		var key := wild.get_instance_id()
		var earned: int = _target_xp.get(key, 0)
		var room := TrainingRules.MAX_XP_PER_TARGET - earned
		if room > 0:
			_remember(_target_xp, key, earned + award(mini(TrainingRules.XP_HIT, room)))
	if killed:
		award(TrainingRules.XP_KILL)


## O vigia avisou o dono de um animal. O mesmo animal só rende de novo depois de 300 s.
func on_alert(animal: Node3D) -> void:
	_award_with_cooldown(_alert_until, animal, TrainingRules.XP_ALERT, TrainingRules.ALERT_COOLDOWN_SECONDS)


## Um filhote foi alimentado. O mesmo filhote só rende de novo depois de 60 s.
func on_care(baby: Node3D) -> void:
	_award_with_cooldown(_care_until, baby, TrainingRules.XP_CARE, TrainingRules.CARE_COOLDOWN_SECONDS)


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


func _award_with_cooldown(cooldowns: Dictionary, source: Node3D, amount: int, seconds: float) -> void:
	if not is_instance_valid(source):
		return
	var key := source.get_instance_id()
	if _clock < float(cooldowns.get(key, -1.0)):
		return
	if award(amount) > 0:
		_remember(cooldowns, key, _clock + seconds)


func _remember(memory: Dictionary, key: int, value: Variant) -> void:
	if memory.size() >= MAX_REMEMBERED and not memory.has(key):
		memory.clear()
	memory[key] = value


func _prune_window() -> void:
	var cutoff := _clock - TrainingRules.WINDOW_SECONDS
	_window = _window.filter(func(entry: Vector2) -> bool: return entry.x > cutoff)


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
