class_name Scratching
extends RefCounted
## De vez em quando o dino parado se coça. É só visual: cada computador decide o seu (nada vai
## pela rede), com um sorteio próprio de cada dino, e o servidor dedicado nem cria isto.
## Longe da câmera (DinoLod com passo reduzido) nenhuma coçada começa.

const MIN_WAIT: float = 8.0
const MAX_WAIT: float = 20.0
const CLIP_SUFFIX := "Scratch"
## Estados em que um dino parado pode se coçar. Comer, caçar, dormir e cruzar ficam de fora.
const STATES: Array[Dino.State] = [
	Dino.State.IDLE, Dino.State.FOLLOW, Dino.State.STAY, Dino.State.MOUNTED, Dino.State.WORK,
]

var is_active: bool = false
var _dino: Dino
var _rng := RandomNumberGenerator.new()
var _left: float = 0.0


func _init(dino: Dino) -> void:
	_dino = dino
	_left = _rng.randf_range(1.0, MAX_WAIT)


## Chamado a cada quadro. Devolve true se começou ou parou (o dino troca a animação).
func tick(delta: float, can_start: bool) -> bool:
	_left -= delta
	if is_active:
		if _left > 0.0 and can_scratch():
			return false
		stop()
		return true
	if _left > 0.0:
		return false
	_left = _rng.randf_range(MIN_WAIT, MAX_WAIT)
	if not can_start or not can_scratch():
		return false
	start()
	return true


func start() -> void:
	is_active = true
	_left = ScratchClip.LENGTH


func stop() -> void:
	if not is_active:
		return
	is_active = false
	_left = _rng.randf_range(MIN_WAIT, MAX_WAIT)


## Parado de verdade, acordado, vivo e sem estar chocando.
func can_scratch() -> bool:
	return (
		_dino.is_standing_still() and _dino.get_state() in STATES
		and not _dino.health.is_dead() and not _dino.taming.is_asleep() and not _is_brooding()
	)


## A lista de ovos do Brooder só existe no host; aqui vale para todos: em posição de chocar e
## com ovo no raio.
func _is_brooding() -> bool:
	return (
		Brooder.is_able(_dino)
		and not FertileEgg.find_near(_dino.global_position, _dino.species.brood_radius).is_empty()
	)
