class_name HerdSpacing
extends RefCounted
## Espaço pessoal de um dino no grupo (bloco 226): quem está perto demais empurra de leve, e
## cada seguidor ocupa um lugar próprio em espiral em volta do dono (o primeiro livre).
## Companheiros: o bando (selvagem) ou os domados das células vizinhas (grade do Defender),
## então o custo não cresce com o total de dinos. A conta é refeita a cada REFRESH_SECONDS e
## fica guardada. Só em quem hospeda. Os números por espécie estão na ficha (DinoSpecies).

const REFRESH_SECONDS: float = 0.25
## Variação individual do espaço pessoal, para o grupo não parecer uma formação.
const VARIATION_MIN: float = 0.85
const VARIATION_MAX: float = 1.2
## Parado, sai de perto quando o vizinho está a menos desta fração do espaço, e anda até
## passar da segunda (a folga entre as duas evita ficar indo e voltando).
const STEP_START: float = 0.7
const STEP_STOP: float = 0.9
## Peso do empurrão em quem já está andando: menor que 1, nunca o faz voltar.
const STEER_WEIGHT: float = 0.8
## Ângulo áureo: espalha os lugares em volta do líder sem repetir direção, com qualquer tamanho
## de bando.
const GOLDEN_ANGLE: float = 2.39996
## A espiral põe o vizinho mais próximo um pouco além do espaço pessoal; isto compensa.
const SLOT_SCALE: float = 0.85
## Empurrão para longe dos vizinhos (comprimento até 1).
var push: Vector3 = Vector3.ZERO
## Está saindo de perto de alguém.
var is_stepping: bool = false
## Seguidor que já está no lugar dele.
var is_arrived: bool = false
## Lugar em volta do dono (0, 1, 2...); -1 = sem lugar.
var slot: int = -1

## Lugares ocupados: dono (id da instância) -> {número: dino}. Só no host.
static var _taken: Dictionary[int, Dictionary] = {}

var _dino: Dino
var _variation: float = 1.0
var _left: float = 0.0
var _owner_id: int = 0


func _init(dino: Dino) -> void:
	_dino = dino
	_variation = randf_range(VARIATION_MIN, VARIATION_MAX)
	_left = randf() * REFRESH_SECONDS


## Distância típica que este indivíduo quer dos vizinhos, em metros.
func get_distance() -> float:
	return _dino.species.herd_spacing * _dino.get_growth_scale() * _variation


func refresh(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		_left = REFRESH_SECONDS
		update()


## Refaz a conta agora.
func update() -> void:
	push = Vector3.ZERO
	var nearest := INF
	var mine := get_distance()
	for other in _get_companions(mine):
		if other == _dino:
			continue
		var theirs := other.get_spacing()
		var wanted := (mine + theirs.get_distance()) * 0.5
		var away := _dino.global_position - other.global_position
		away.y = 0.0
		var gap := away.length()
		# A distância descarta quase todos: vem antes das outras contas.
		if gap >= wanted or other.health.is_dead() or other.is_ridden():
			continue
		# Muito maior passa por cima do menor (DinoOverrun): entre eles não há o que afastar.
		if DinoOverrun.can_pass(_dino, other) or DinoOverrun.can_pass(other, _dino):
			continue
		nearest = minf(nearest, gap / wanted)
		if gap < 0.01:
			away = Vector3.RIGHT.rotated(Vector3.UP, float(_dino.get_instance_id() % 628) * 0.01)
		push += away.normalized() * (1.0 - gap / wanted)
	push = push.limit_length(1.0)
	if nearest < STEP_START:
		is_stepping = true
	elif nearest >= STEP_STOP:
		is_stepping = false


## Direção de quem anda para `wanted`, desviando um pouco dos vizinhos.
func steer(wanted: Vector3) -> Vector3:
	return wanted.normalized() + push * STEER_WEIGHT


## Onde o membro número `index` (a partir de 1) do bando quer ficar em volta do líder.
## Varia a cada chamada; nunca além do raio do grupo.
func get_slot_offset(index: int, phase: float) -> Vector3:
	var radius := get_distance() * SLOT_SCALE * sqrt(float(index)) * randf_range(0.9, 1.15)
	radius = minf(radius, _dino.species.herd_radius * 0.85)
	var angle := phase + GOLDEN_ANGLE * index + randf_range(-0.3, 0.3)
	return Vector3(cos(angle), 0.0, sin(angle)) * radius


## O lugar deste seguidor, a partir do dono. O primeiro (número 0) vai direto a ele e para na
## distância de seguir da espécie, como um seguidor sozinho; os outros se espalham em espiral, um espaço pessoal entre vizinhos.
func get_follow_offset(tamer: Player) -> Vector3:
	_claim_slot(tamer.get_instance_id())
	if slot == 0:
		return Vector3.ZERO
	var radius := maxf(_dino.species.follow_distance, get_distance() * SLOT_SCALE * sqrt(float(slot)))
	return Vector3(cos(GOLDEN_ANGLE * slot), 0.0, sin(GOLDEN_ANGLE * slot)) * radius


## Deixou de seguir: o lugar fica livre.
func release_slot() -> void:
	if slot >= 0 and _taken.has(_owner_id):
		_taken[_owner_id].erase(slot)
		if _taken[_owner_id].is_empty():
			_taken.erase(_owner_id)
	slot = -1
	is_arrived = false


func _claim_slot(owner_id: int) -> void:
	if slot >= 0 and _owner_id == owner_id:
		return
	release_slot()
	_owner_id = owner_id
	var places: Dictionary = _taken.get_or_add(owner_id, {})
	var free := 0
	# Lugar de quem saiu do mundo (referência morta) conta como livre.
	while places.has(free) and is_instance_valid(places[free]):
		free += 1
	places[free] = _dino
	slot = free


func _get_companions(mine: float) -> Array[Dino]:
	if _dino.taming.is_tamed():
		# A maior distância entre um par é a média dos dois espaços.
		return Defender.get_tamed_near(_dino.global_position, mine * VARIATION_MAX)
	if _dino.herd != null:
		return _dino.herd.get_members()
	return [] as Array[Dino]
