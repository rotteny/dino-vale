class_name Health
extends Node
## Vida de qualquer ser vivo, jogador ou dino. Único lugar que altera a vida.
## No co-op, só quem hospeda chama take_damage e reset.

signal changed(current: float, maximum: float)
## Emitido a cada golpe. O source é quem causou o dano.
signal damaged(source: Node3D)
## Emitido logo antes de `died` quando um golpe com fonte mata de uma vez (`damaged` não sai
## nesse caso). Serve a quem reage a quem foi atacado, como os defensores.
signal fatal_hit(source: Node3D)
## Emitido a cada golpe com fonte que tirou vida, inclusive o fatal, antes de `changed`.
## Serve aos efeitos do acerto (número e sangue). `point` é Vector3.INF sem ponto conhecido.
signal struck(amount: float, source: Node3D, point: Vector3)
signal died

@export var max_health: float = 100.0

## Fator do dano de um golpe (de quem tem source), por causa da sela. Cada fator
## é multiplicado com o do casal, e o produto nunca fica abaixo de BonusRules.RECEIVE_FLOOR.
var saddle_multiplier: float = 1.0
## Fator do dano de um golpe por causa do bônus de casal.
var pair_multiplier: float = 1.0
## Fator do vínculo com o dono (BonusRules.bond_receive_factor). Só dinos usam.
var bond_multiplier: float = 1.0
## Fator do dano de um golpe por causa da roupa (só o jogador; vem do Equipment, em quem hospeda).
var armor_multiplier: float = 1.0
## Pergunta ao escudo, a cada golpe com fonte: (dano, fator da roupa, fonte) -> fator do escudo
## (1.0 = não bloqueou). Sem ligação, ninguém bloqueia. Só quem hospeda liga.
var guard: Callable = Callable()
## Só o jogador liga: um golpe de dino nunca tira mais que BonusRules.PLAYER_MAX_HIT_FRACTION
## da Vida máxima de uma vez (depois da roupa e do escudo). Não vale para dano contra dino.
var caps_dino_hits: bool = false
## Proteção ao nascer (só o jogador): enquanto ligada, golpe de dino não tira vida. Só quem
## hospeda liga.
var immune_to_dinos: bool = false

## Quantas fontes de golpe a vida lembra (para dividir o crédito de uma morte).
const MAX_TRACKED_SOURCES: int = 16

var _health: float = 0.0
## Quanto cada fonte de golpe tirou desta vida, pelo id da instância (só em quem hospeda).
var _damage_by: Dictionary = {}


## Acha a vida de um ser vivo. Jogador e dinos têm um nó chamado Health.
static func of(being: Node3D) -> Health:
	return being.get_node("Health") as Health


func _ready() -> void:
	# Nos outros computadores, a vida chega de quem hospeda.
	if is_multiplayer_authority():
		_health = max_health


func get_health() -> float:
	return _health


func get_fraction() -> float:
	return _health / max_health


func is_dead() -> bool:
	return _health <= 0.0


## Define a vida máxima e enche a vida. Também serve para reviver o jogador.
func reset(maximum: float) -> void:
	max_health = maximum
	_health = maximum
	changed.emit(_health, max_health)


## Sobe a vida máxima e soma à vida atual só o ganho: subir de nível não cura (quem já morreu
## continua morto).
func raise_max(maximum: float) -> void:
	var gain := maxf(maximum - max_health, 0.0)
	max_health = maximum
	if not is_dead():
		_health = minf(_health + gain, max_health)
	changed.emit(_health, max_health)


## Troca a vida máxima para um valor exato (o nível do jogador manda). Sobe como raise_max;
## se desce (pontos restituídos), a vida atual é cortada no novo máximo.
func set_max(maximum: float) -> void:
	if maximum >= max_health:
		raise_max(maximum)
		return
	max_health = maximum
	_health = minf(_health, max_health)
	changed.emit(_health, max_health)


## Põe a vida num valor, sem passar do máximo. Usado ao carregar o mundo.
func set_health(value: float) -> void:
	_health = clampf(value, 0.0, max_health)
	changed.emit(_health, max_health)


## Avisa a interface depois que a vida chega pela rede.
func notify_changed() -> void:
	changed.emit(_health, max_health)


## Cura até o máximo e devolve quanto curou. Quem morreu continua morto (morte é permanente)
## e valor negativo ou inválido não faz nada. Só quem hospeda chama.
func heal(amount: float) -> float:
	if is_dead() or not is_finite(amount) or amount <= 0.0:
		return 0.0
	var healed := minf(amount, max_health - _health)
	if healed <= 0.0:
		return 0.0
	_health += healed
	changed.emit(_health, max_health)
	return healed


## Aplica dano e devolve true se este golpe matou.
func take_damage(amount: float, source: Node3D, point: Vector3 = Vector3.INF) -> bool:
	if is_dead() or (immune_to_dinos and source is Dino):
		return false
	# Só golpe tem fonte: fome e outros danos sem fonte passam inteiros.
	if source != null:
		amount *= BonusRules.receive_multiplier([saddle_multiplier, pair_multiplier, bond_multiplier])
		amount *= _get_protection(amount, source)
		# Trava contra jogador: depois da roupa e do escudo, sobre a Vida máxima.
		if caps_dino_hits and source is Dino:
			amount = BonusRules.cap_player_hit(amount, max_health)
	var dealt := minf(amount, _health)
	_record_damage(dealt, source)
	_health = maxf(_health - amount, 0.0)
	if source != null and dealt > 0.0:
		struck.emit(dealt, source, point)
	changed.emit(_health, max_health)
	if is_dead():
		if source != null:
			fatal_hit.emit(source)
		died.emit()
		return true
	damaged.emit(source)
	return false


## Quanto do golpe passa depois da roupa e do escudo. Os dois se multiplicam, mas o
## golpe nunca fica abaixo do teto total (EquipmentRules).
func _get_protection(amount: float, source: Node3D) -> float:
	if is_equal_approx(armor_multiplier, 1.0) and not guard.is_valid():
		return 1.0
	var shield := 1.0
	if guard.is_valid():
		shield = float(guard.call(amount, armor_multiplier, source))
	return EquipmentRules.final_multiplier(armor_multiplier, shield)


func _record_damage(amount: float, source: Node3D) -> void:
	if source == null or amount <= 0.0:
		return
	var id := source.get_instance_id()
	if not _damage_by.has(id) and _damage_by.size() >= MAX_TRACKED_SOURCES:
		_damage_by.erase(_damage_by.keys()[0])
	_damage_by[id] = float(_damage_by.get(id, 0.0)) + amount


## Quem causou pelo menos `min_share` (0 a 1) do dano guardado, com a fração de cada um
## ({fonte: fração}). Fontes que já saíram da cena ficam de fora.
func get_damage_shares(min_share: float) -> Dictionary:
	var total := 0.0
	for id: int in _damage_by:
		total += _damage_by[id]
	var shares := {}
	if total <= 0.0:
		return shares
	for id: int in _damage_by:
		var share: float = _damage_by[id] / total
		var source := instance_from_id(id) as Node3D
		if share >= min_share - 0.000001 and source != null and is_instance_valid(source):
			shares[source] = share
	return shares
