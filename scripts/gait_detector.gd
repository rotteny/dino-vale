class_name GaitDetector
extends RefCounted
## Diz se um corpo está mesmo saindo do lugar, medindo a posição e não a velocidade pedida:
## quem empurra uma parede tem velocidade e não anda, e no cliente de rede não há velocidade.
##
## Mede o deslocamento horizontal líquido numa janela curta, para um empurrão de vai e vem não
## contar. Entre os dois limiares vale o que já era (histerese), para a animação não piscar.

## Janela de medição, em segundos. Cobre vários quadros de quem anda a 30 Hz (DinoLod).
const WINDOW: float = 0.2
## Começa a andar a partir desta velocidade, e só para abaixo da outra (m/s).
const START_SPEED: float = 0.3
const STOP_SPEED: float = 0.15

var is_moving: bool = false
var _anchor := Vector3.INF
var _elapsed: float = 0.0


## Chamado a cada quadro de física com a posição atual. Devolve true se `is_moving` mudou.
func tick(position: Vector3, delta: float) -> bool:
	if not _anchor.is_finite():
		_anchor = position
		return false
	_elapsed += delta
	if _elapsed < WINDOW - 0.001:
		return false
	var offset := position - _anchor
	var speed := Vector2(offset.x, offset.z).length() / _elapsed
	_anchor = position
	_elapsed = 0.0
	var was_moving := is_moving
	is_moving = speed >= (STOP_SPEED if was_moving else START_SPEED)
	return is_moving != was_moving
