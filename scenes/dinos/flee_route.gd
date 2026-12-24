class_name FleeRoute
extends RefCounted
## Trajeto de fuga de um dino (bloco 238): cada um demora um pouco para reagir, corre de lado em
## relação à ameaça (nunca no sentido oposto exato), em zigue-zague, com velocidade própria e por
## um tempo mínimo. Só em quem hospeda: os clientes recebem a posição pela rede.

## Atraso de reação, em segundos.
const REACTION_MIN: float = 0.05
const REACTION_MAX: float = 0.6
## Desvio sorteado a cada trecho, em graus a partir do sentido oposto à ameaça. Os trechos
## alternam entre a faixa fechada (MIN a SPLIT) e a aberta (SPLIT a MAX).
const ANGLE_MIN: float = 35.0
const ANGLE_SPLIT: float = 57.0
const ANGLE_MAX: float = 80.0
## Limites do desvio depois de somar o afastamento dos companheiros, em graus.
const ANGLE_FLOOR: float = 30.0
const ANGLE_CEILING: float = 100.0
## Quanto o espaço pessoal do bando (HerdSpacing) pode torcer o rumo, em graus.
const SPACING_MAX_DEGREES: float = 25.0
## Duração de cada trecho, em segundos.
const LEG_MIN: float = 0.6
const LEG_MAX: float = 1.8
## Chance de um trecho ir para o lado contrário ao preferido do indivíduo. Menor que 0,5: no
## saldo ele foge para um lado, e o perseguidor não o conduz em linha reta.
const CROSS_CHANCE: float = 0.2
## Velocidade da curva entre um trecho e outro, em graus por segundo.
const CURVE_DEGREES_PER_SECOND: float = 150.0
## Multiplicador da velocidade de corrida, sorteado por fuga.
const SPEED_MIN: float = 0.85
const SPEED_MAX: float = 1.1
## Duração mínima: DURATION_MULT vezes o tempo de correr o forget_distance em linha reta (o que a
## fuga durava antes), nunca menos que DURATION_FLOOR, vezes um sorteio até DURATION_SPREAD.
const DURATION_MULT: float = 2.0
const DURATION_FLOOR: float = 12.0
const DURATION_SPREAD: float = 1.5

var rng := RandomNumberGenerator.new()
var speed_factor: float = 1.0

var _duration_left: float = 0.0
var _reaction_left: float = 0.0
var _leg_left: float = 0.0
var _side: float = 1.0
var _wide: bool = false
## Desvio pedido pelo trecho e o que já está valendo, em radianos com sinal (o lado).
var _wanted: float = 0.0
var _current: float = 0.0


func start(species: DinoSpecies) -> void:
	_reaction_left = rng.randf_range(REACTION_MIN, REACTION_MAX)
	_side = 1.0 if rng.randf() < 0.5 else -1.0
	_wide = rng.randf() < 0.5
	speed_factor = rng.randf_range(SPEED_MIN, SPEED_MAX)
	_duration_left = 0.0
	extend(species)
	_next_leg(_side)
	_current = _wanted


## Apanhou de novo já fugindo: o tempo recomeça, sem parar nem trocar de lado.
func extend(species: DinoSpecies) -> void:
	_duration_left = maxf(_duration_left, get_min_seconds(species) * rng.randf_range(1.0, DURATION_SPREAD))


static func get_min_seconds(species: DinoSpecies) -> float:
	return maxf(DURATION_MULT * species.forget_distance / species.run_speed, DURATION_FLOOR)


## Já fugiu o tempo sorteado: daí em diante quem decide é a distância até a ameaça.
func is_over() -> bool:
	return _duration_left <= 0.0


## Avança os relógios. Devolve false enquanto o dino ainda não reagiu.
func tick(delta: float) -> bool:
	_duration_left -= delta
	if _reaction_left > 0.0:
		_reaction_left -= delta
		return false
	_leg_left -= delta
	if _leg_left <= 0.0:
		_next_leg(-_side if rng.randf() < CROSS_CHANCE else _side)
	return true


## Rumo deste quadro. `away` aponta da ameaça para o dino; `push` é o afastamento do bando.
func steer(away: Vector3, push: Vector3, delta: float) -> Vector3:
	var base := away.normalized() if not away.is_zero_approx() else Vector3.FORWARD
	var heading := base.rotated(Vector3.UP, _current)
	var goal := _wanted
	var pushed := heading + push * HerdSpacing.STEER_WEIGHT
	if not push.is_zero_approx() and not pushed.is_zero_approx():
		var limit := deg_to_rad(SPACING_MAX_DEGREES)
		goal += clampf(heading.signed_angle_to(pushed, Vector3.UP), -limit, limit)
	var side := signf(_wanted)
	goal = side * clampf(goal * side, deg_to_rad(ANGLE_FLOOR), deg_to_rad(ANGLE_CEILING))
	_current = move_toward(_current, goal, deg_to_rad(CURVE_DEGREES_PER_SECOND) * delta)
	return base.rotated(Vector3.UP, _current)


func _next_leg(side: float) -> void:
	_wide = not _wide
	var low := ANGLE_SPLIT if _wide else ANGLE_MIN
	var high := ANGLE_MAX if _wide else ANGLE_SPLIT
	_wanted = side * deg_to_rad(rng.randf_range(low, high))
	_leg_left = rng.randf_range(LEG_MIN, LEG_MAX)
