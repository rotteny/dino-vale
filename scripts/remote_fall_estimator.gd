class_name RemoteFallEstimator
extends RefCounted
## Queda livre de um corpo que o host não move (o jogador de um cliente), medida só pelas
## posições que chegam pela rede. Vale a diferença de altura entre o último ponto apoiado (ou o
## mais alto) e o pouso, sem depender do tempo entre os pacotes. A regra de encosta é a do
## FallTracker: tocar uma face íngreme recomeça a conta, e pousando numa ladeira desconta-se o
## quanto o chão desce sob quem vinha correndo.

## Até onde se procura chão sob os pés, em metros.
const SUPPORT_REACH: float = 0.2
## Entre duas posições, confere o caminho a cada tanto: um pacote atrasado numa ladeira não
## pode parecer queda.
const PATH_STEP: float = 0.4
const MAX_PATH_STEPS: int = 60
## Rapidez horizontal máxima considerada no desconto da ladeira, em m/s.
const MAX_DRIFT: float = 12.0
## Salto entre duas posições a partir do qual o host não viu o caminho (pacotes atrasados ou
## perdidos): a reta entre elas passa por cima de uma ladeira côncava e parece queda.
const GAP_DISTANCE: float = 2.0

var _has_sample: bool = false
var _airborne: bool = false
var _supported: bool = false
## Houve salto entre posições desde o ponto mais alto da queda em andamento.
var _gap: bool = false
## Se o último pouso devolvido por step() foi visto por inteiro.
var _certain: bool = true
var _last: Vector3
var _peak: Vector3
## Corpos que não seguram (o dino de que se saltou), até o primeiro apoio.
var _excluded: Array[RID] = []


func reset() -> void:
	_has_sample = false
	_airborne = false
	_supported = false
	_gap = false
	_excluded.clear()


## Começa já caindo desde a altura `peak_y`.
func seed(peak_y: float, at: Vector3, exclude: RID) -> void:
	_has_sample = true
	_airborne = true
	_supported = false
	_gap = false
	_last = at
	_peak = Vector3(at.x, maxf(peak_y, at.y), at.z)
	_excluded = [exclude]


func is_supported() -> bool:
	return _supported


## Se o último pouso foi visto por inteiro. Senão, a altura é só o máximo possível.
func is_certain() -> bool:
	return _certain


## Recebe a posição de agora. Devolve a altura da queda, em metros, quando ela termina num
## pouso; senão, 0.
func step(body: CharacterBody3D, at: Vector3, gravity: float) -> float:
	if not _has_sample:
		_has_sample = true
		_last = at
		_peak = at
		return 0.0
	if at.is_equal_approx(_last):
		return 0.0
	var count := clampi(ceili(_last.distance_to(at) / PATH_STEP), 1, MAX_PATH_STEPS)
	var from := _last
	var gapped := from.distance_to(at) > GAP_DISTANCE
	_last = at
	var height := 0.0
	for i in range(1, count + 1):
		var point := from.lerp(at, float(i) / count)
		var normal := _find_support(body, point)
		_supported = normal != Vector3.ZERO
		if not _supported:
			_airborne = true
			_gap = _gap or gapped
			if point.y >= _peak.y:
				_peak = point
				_gap = false
			continue
		if _airborne and normal.y >= cos(body.floor_max_angle):
			var landing := _get_landing_height(point, normal, gravity)
			if landing > height:
				height = landing
				_certain = not (_gap or gapped)
		_airborne = false
		_gap = false
		_excluded.clear()
		_peak = point
	return height


func _get_landing_height(at: Vector3, normal: Vector3, gravity: float) -> float:
	var height := _peak.y - at.y
	if height <= 0.0:
		return 0.0
	var fall_seconds := sqrt(2.0 * height / gravity)
	var drift := (Vector2(at.x - _peak.x, at.z - _peak.z) / fall_seconds).limit_length(MAX_DRIFT)
	var downhill := maxf(drift.dot(Vector2(normal.x, normal.z)) / normal.y, 0.0)
	var speed := maxf(sqrt(2.0 * gravity * height) - downhill, 0.0)
	return speed * speed / (2.0 * gravity)


## Normal do que segura o corpo neste ponto, ou zero.
func _find_support(body: CharacterBody3D, at: Vector3) -> Vector3:
	var query := PhysicsTestMotionParameters3D.new()
	query.from = Transform3D(body.global_basis, at)
	query.motion = Vector3.DOWN * SUPPORT_REACH
	query.recovery_as_collision = true
	query.max_collisions = 4
	query.exclude_bodies = _excluded
	var result := PhysicsTestMotionResult3D.new()
	var best := Vector3.ZERO
	if PhysicsServer3D.body_test_motion(body.get_rid(), query, result):
		for i in result.get_collision_count():
			var normal := result.get_collision_normal(i)
			if normal.y > FallTracker.SLOPE_NORMAL_Y and normal.y > best.y:
				best = normal
	return best
