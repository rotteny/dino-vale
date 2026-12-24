class_name FallTracker
extends RefCounted
## Velocidade de queda livre de um corpo, medida por quem o move (bloco 171). O `velocity.y` do
## corpo não serve sozinho: deslizando numa encosta íngreme a engine não o reduz e ele cresce
## como numa queda. Aqui, encostar em qualquer superfície inclinada recomeça a conta, então
## descer o relevo nunca vira queda.

## Acima disto (componente vertical da normal) o que se toca ainda segura o corpo (~78 graus).
const SLOPE_NORMAL_Y: float = 0.2

var _speed: float = 0.0
## Altura, em metros, já caída antes desta conta (queda que começou na sela).
var _carried: float = 0.0
## Velocidade horizontal no último passo no ar (o pouso já pode ter mexido nela).
var _drift := Vector2.ZERO


func reset() -> void:
	_speed = 0.0
	_carried = 0.0


## Continua uma queda em andamento: velocidade de descida atual e altura já caída além dela.
func seed(speed: float, carried: float) -> void:
	_speed = maxf(speed, 0.0)
	_carried = maxf(carried, 0.0)


## Altura já caída na queda em andamento, em metros.
func get_height(gravity: float) -> float:
	return _carried + FallRules.get_height(_speed, gravity)


## Chamar logo depois do move_and_slide. Devolve a velocidade do pouso, em m/s, no passo em que
## o corpo chega ao chão; nos outros, 0.
func step(body: CharacterBody3D, gravity: float, delta: float) -> float:
	if body.is_on_floor():
		if _speed <= 0.0 and _carried <= 0.0:
			return 0.0
		# O passo do próprio pouso também acelerou.
		var landed := _speed + gravity * delta
		landed = maxf(landed - _get_downhill_speed(body.get_floor_normal()), 0.0)
		# Soma as alturas (h = v² / 2g), não as velocidades.
		landed = sqrt(landed * landed + 2.0 * gravity * _carried)
		reset()
		return landed
	if body.velocity.y >= 0.0 or _is_on_slope(body):
		reset()
	else:
		_speed = minf(_speed + gravity * delta, -body.velocity.y)
	_drift = Vector2(body.velocity.x, body.velocity.z)
	return 0.0


## Quanto o chão do pouso "foge" para baixo de quem vem descendo a ladeira, em m/s. Correndo
## encosta abaixo o corpo sai do chão e volta a ele em saltos: o que bate é só o que sobra.
## No plano é zero, e subindo a ladeira não aumenta o impacto.
func _get_downhill_speed(normal: Vector3) -> float:
	if normal.y <= 0.0:
		return 0.0
	return maxf(_drift.dot(Vector2(normal.x, normal.z)) / normal.y, 0.0)


func _is_on_slope(body: CharacterBody3D) -> bool:
	for i in body.get_slide_collision_count():
		if body.get_slide_collision(i).get_normal().y > SLOPE_NORMAL_Y:
			return true
	return false
