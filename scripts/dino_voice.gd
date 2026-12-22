class_name DinoVoice
extends RefCounted
## Quando um dino solta a voz neste computador: chamado calmo de tempos em tempos, ameaça ao
## partir para o ataque e dor ao perder vida. Lê só o que já chega pela rede (estado e vida),
## então vale igual em quem hospeda e em quem entrou, sem mensagem nova. Quem toca é o
## DinoVoicePool. Sem nó: o dino chama tick() no _process.

## Estados em que ele emite o chamado calmo.
const IDLE_STATES: Array[Dino.State] = [
	Dino.State.IDLE, Dino.State.WANDER, Dino.State.CURIOUS, Dino.State.FOLLOW, Dino.State.STAY,
	Dino.State.EAT, Dino.State.FORAGE, Dino.State.WORK,
]
const AGGRO_STATES: Array[Dino.State] = [Dino.State.CHASE, Dino.State.ATTACK]
## Descanso entre uma ameaça e outra e entre um grito e outro, em segundos.
const AGGRO_COOLDOWN: float = 8.0
const HURT_COOLDOWN: float = 1.2
## Vida perdida de uma vez para contar como golpe (a fome tira bem menos que isso).
const HURT_MIN: float = 0.5
const HURT_MIN_FRACTION: float = 0.005
## Ao nascer ou chegar pela rede a vida ainda se acerta: sem som de dor neste começo.
const SETTLE_SECONDS: float = 1.0

var _dino: Dino
var _idle_left: float = 0.0
var _aggro_left: float = 0.0
var _hurt_left: float = 0.0
var _age: float = 0.0
var _last_state: Dino.State = Dino.State.IDLE
var _last_health: float = 0.0


func _init(dino: Dino) -> void:
	_dino = dino
	# Cada um começa num ponto diferente do intervalo, sem coro na entrada.
	_idle_left = randf() * dino.species.voice_interval_max
	dino.health.changed.connect(_on_health_changed)


func tick(delta: float) -> void:
	_age += delta
	_aggro_left -= delta
	_hurt_left -= delta
	_idle_left -= delta
	var state := _dino.get_state()
	if state != _last_state:
		if state in AGGRO_STATES and not _last_state in AGGRO_STATES and _aggro_left <= 0.0:
			_aggro_left = AGGRO_COOLDOWN
			DinoVoicePool.speak(_dino, DinoVoices.AGGRO)
		_last_state = state
	if _idle_left > 0.0:
		return
	_idle_left = randf_range(_dino.species.voice_interval_min, _dino.species.voice_interval_max)
	if state in IDLE_STATES and not _dino.health.is_dead():
		DinoVoicePool.speak(_dino, DinoVoices.IDLE)


func _on_health_changed(current: float, maximum: float) -> void:
	var lost := _last_health - current
	_last_health = current
	if _age < SETTLE_SECONDS or _hurt_left > 0.0 or current <= 0.0:
		return
	if lost >= maxf(HURT_MIN, maximum * HURT_MIN_FRACTION):
		_hurt_left = HURT_COOLDOWN
		DinoVoicePool.speak(_dino, DinoVoices.HURT)
