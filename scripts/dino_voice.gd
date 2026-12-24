class_name DinoVoice
extends RefCounted
## Quando um dino solta a voz neste computador: chamado calmo de tempos em tempos, ameaça ao
## partir para o ataque ou fugir, dor ao perder vida e morte. Lê só o que já chega pela rede (estado e vida),
## então vale igual em quem hospeda e em quem entrou, sem mensagem nova. Quem toca é o
## DinoVoicePool. Sem nó: o dino chama tick() no _process.

## Estados em que ele emite o chamado calmo.
const IDLE_STATES: Array[Dino.State] = [
	Dino.State.IDLE, Dino.State.WANDER, Dino.State.CURIOUS, Dino.State.FOLLOW, Dino.State.STAY,
	Dino.State.EAT, Dino.State.FORAGE, Dino.State.WORK,
]
const AGGRO_STATES: Array[Dino.State] = [Dino.State.CHASE, Dino.State.ATTACK, Dino.State.WARN]
## O domado chama mais raro que o selvagem.
const TAMED_INTERVAL_SCALE: float = 2.5
## Descanso entre uma ameaça e outra e entre um grito e outro, em segundos.
const AGGRO_COOLDOWN: float = 8.0
const HURT_COOLDOWN: float = 1.2
## Vida perdida de uma vez para contar como golpe (a fome tira bem menos que isso).
const HURT_MIN: float = 0.5
const HURT_MIN_FRACTION: float = 0.005
## Quem foge espera este tanto do grito de dor antes do alerta, que senão o cortaria.
const FLEE_ALARM_DELAY: float = 0.35
## Ao nascer ou chegar pela rede a vida ainda se acerta: sem som de dor neste começo.
const SETTLE_SECONDS: float = 1.0

var _dino: Dino
var _idle_left: float = 0.0
var _aggro_left: float = 0.0
var _hurt_left: float = 0.0
var _age: float = 0.0
var _last_state: Dino.State = Dino.State.IDLE
var _last_health: float = 0.0
var _step_left: float = 0.0


func _init(dino: Dino) -> void:
	_dino = dino
	# Cada um começa num ponto diferente do intervalo, sem coro na entrada.
	_idle_left = randf() * dino.species.voice_interval_max * _get_interval_scale()
	dino.health.changed.connect(_on_health_changed)


func tick(delta: float) -> void:
	_age += delta
	_aggro_left -= delta
	_hurt_left -= delta
	_idle_left -= delta
	_tick_steps(delta)
	var state := _dino.get_state()
	var hurting := state == Dino.State.FLEE and _hurt_left > HURT_COOLDOWN - FLEE_ALARM_DELAY
	if state != _last_state and not hurting:
		# O aviso do territorial é a regra: brama sempre, sem esperar o descanso entre ameaças.
		if _is_alarm(state) and not _is_alarm(_last_state) and (_aggro_left <= 0.0 or state == Dino.State.WARN):
			_aggro_left = AGGRO_COOLDOWN
			DinoVoicePool.speak(_dino, DinoVoices.AGGRO)
		_last_state = state
	if _idle_left > 0.0:
		return
	_idle_left = randf_range(_dino.species.voice_interval_min, _dino.species.voice_interval_max) * _get_interval_scale()
	if state in IDLE_STATES and not _dino.health.is_dead():
		# Quem ruge patrulhando (Rex) solta a ameaça no lugar do chamado calmo.
		var roars := _dino.species.roar_range > 0.0 and not _dino.taming.is_tamed()
		var kind := DinoVoices.AGGRO if roars else DinoVoices.IDLE
		DinoVoicePool.speak(_dino, kind)


## Ameaça ao atacar, ou o grito de alerta da espécie que foge.
func _is_alarm(state: Dino.State) -> bool:
	return state in AGGRO_STATES or (state == Dino.State.FLEE and _dino.species.flees_when_attacked)


func _get_interval_scale() -> float:
	return TAMED_INTERVAL_SCALE if _dino.taming.is_tamed() else 1.0


## Passo pesado: treme a câmera de quem está perto de um gigante andando.
func _tick_steps(delta: float) -> void:
	var reach := _dino.species.step_shake_range
	if reach <= 0.0:
		return
	_step_left -= delta
	var action := _dino.get_action()
	if _step_left > 0.0 or (action != "Walk" and action != "Run") or _dino.health.is_dead():
		return
	_step_left = 0.45 if action == "Run" else 0.8
	CameraShake.step(_dino.get_viewport().get_camera_3d(), _dino.global_position, reach)


func _on_health_changed(current: float, maximum: float) -> void:
	var lost := _last_health - current
	_last_health = current
	if _age < SETTLE_SECONDS:
		return
	if current <= 0.0:
		# Só na passagem de vivo para morto: o corpo não repete o som.
		if lost > 0.0:
			DinoVoicePool.speak(_dino, DinoVoices.DEATH)
		return
	if _hurt_left > 0.0:
		return
	if lost >= maxf(HURT_MIN, maximum * HURT_MIN_FRACTION):
		_hurt_left = HURT_COOLDOWN
		DinoVoicePool.speak(_dino, DinoVoices.HURT)
