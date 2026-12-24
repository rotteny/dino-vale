class_name Breeding
extends Node
## Acasalamento, gravidez e postura do ovo de um dino domado.
##
## O dono pede com a fêmea (ver DinoInteraction); ela procura o macho elegível
## mais perto. Os dois ficam parados mate_seconds. Passado o tempo, cada um
## gasta comida e entra em descanso, e a fêmea fica grávida. Quando a gestação
## acaba, ela bota um ovo fértil (ver FertileEgg) com os genes já sorteados.
##
## Só quem hospeda roda a lógica (tick). Os outros computadores recebem só o
## status, para a interface.

## Pedido de ovo: quem escuta (o mundo) cria o FertileEgg.
signal egg_laid(egg: Dictionary)
## O status mudou (para a interface do dono).
signal status_changed

## READY pode acasalar; RESTING está no descanso depois de acasalar.
enum Status { READY, MATING, PREGNANT, RESTING }

## Fração da comida máxima que cada um gasta ao acasalar, e mínima para tentar.
const FOOD_COST: float = 0.2
const MIN_FOOD: float = 0.5
## Distância, ao lado da fêmea, em que o ovo cai, além do raio do corpo.
const EGG_SIDE_GAP: float = 0.8
## Estados em que um dino aceita parar para acasalar.
const MATE_STATES: Array[Dino.State] = [
	Dino.State.IDLE, Dino.State.WANDER, Dino.State.FOLLOW, Dino.State.STAY, Dino.State.FORAGE
]

@export var dino: Dino

## O que a rede envia para a interface. Na lógica, use is_pregnant() etc.
var status: Status = Status.READY
## Sorteios da herança. Os testes trocam por um com semente.
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _cooldown_left: float = 0.0
var _mate_left: float = 0.0
var _partner: Dino
var _is_pregnant: bool = false
var _gestation_left: float = 0.0
var _father_points: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0])
var _father_values: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0])
var _father_potential: PackedInt32Array = PackedInt32Array()
var _father_mutations: int = 0


func _ready() -> void:
	rng.randomize()
	if not is_multiplayer_authority():
		set_physics_process(false)


func _physics_process(delta: float) -> void:
	tick(delta)


## Avança um passo: descanso, acasalamento e gestação.
func tick(delta: float) -> void:
	if dino.health.is_dead():
		return
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	if status == Status.MATING:
		_tick_mating(delta)
	if _is_pregnant:
		_gestation_left -= delta
		if _gestation_left <= 0.0:
			_lay_egg()
	_refresh_status()


func is_pregnant() -> bool:
	return _is_pregnant


func get_cooldown_left() -> float:
	return _cooldown_left


func get_gestation_left() -> float:
	return _gestation_left


## Pedido do dono, só em quem hospeda. Devolve vazio se o acasalamento começou,
## ou a chave do aviso que explica por que não deu.
func request_mate(player: Player) -> String:
	if not dino.taming.is_owned_by(player) or dino.genes.sex != DinoGenes.Sex.FEMALE:
		return "NOTICE_MATE_NOT_READY"
	var reason := get_block_reason()
	if not reason.is_empty():
		return reason
	var male := find_partner()
	if male == null:
		return "NOTICE_MATE_NO_PARTNER"
	start_mating(male)
	return ""


## Por que este dino não pode acasalar agora (chave do aviso), ou vazio.
func get_block_reason() -> String:
	var species := dino.species
	if species.mate_radius <= 0.0 or not dino.taming.is_tamed() or dino.health.is_dead():
		return "NOTICE_MATE_NOT_READY"
	if not dino.is_adult() or _is_pregnant or _cooldown_left > 0.0 or status == Status.MATING:
		return "NOTICE_MATE_NOT_READY"
	if not dino.get_state() in MATE_STATES:
		return "NOTICE_MATE_NOT_READY"
	if dino.get_food_fraction() < MIN_FOOD:
		return "NOTICE_MATE_HUNGRY"
	return ""


## O macho elegível mais perto, ou null. Vale para a fêmea.
func find_partner() -> Dino:
	var nearest: Dino = null
	var nearest_distance := INF
	for being in get_tree().get_nodes_in_group(Dino.BEINGS_GROUP):
		var other := being as Dino
		if other == null or not can_mate_with(other):
			continue
		var distance := dino.global_position.distance_to(other.global_position)
		if distance < nearest_distance:
			nearest = other
			nearest_distance = distance
	return nearest


## Esta fêmea e o outro dino podem acasalar: mesma espécie, sexos opostos,
## mesmo dono, ambos prontos e dentro do raio.
func can_mate_with(other: Dino) -> bool:
	if other == dino or other.species != dino.species:
		return false
	if dino.genes.sex != DinoGenes.Sex.FEMALE or other.genes.sex != DinoGenes.Sex.MALE:
		return false
	if other.taming.get_owner_name() != dino.taming.get_owner_name():
		return false
	if not other.breeding.get_block_reason().is_empty():
		return false
	return dino.global_position.distance_to(other.global_position) <= dino.species.mate_radius


## Os dois param por mate_seconds. Chamado depois de can_mate_with.
func start_mating(male: Dino) -> void:
	_mate_left = dino.species.mate_seconds
	_begin(male)
	male.breeding._begin(dino)


## Para o acasalamento dos dois, sem custo nem descanso.
func cancel() -> void:
	if status != Status.MATING:
		return
	var other := _partner
	_end()
	if is_instance_valid(other) and other.breeding.status == Status.MATING:
		other.breeding._end()


## O dino levou dano: ele para de acasalar.
func on_damaged(_source: Node3D) -> void:
	cancel()


func get_save_data() -> Dictionary:
	return {
		"cooldown": _cooldown_left,
		"pregnant": _is_pregnant,
		"gestation_left": _gestation_left,
		"father_points": Array(_father_points),
		"father_values": Array(_father_values),
		"father_potential": Array(_father_potential),
		"father_mutations": _father_mutations,
	}


## Saves antigos não têm estes campos: sem descanso e sem gravidez. O que
## vier de fora é limitado a valores possíveis.
func load_save_data(data: Dictionary) -> void:
	_cooldown_left = _read_seconds(data.get("cooldown"), 3600.0)
	_is_pregnant = data.get("pregnant") is bool and data["pregnant"]
	_gestation_left = _read_seconds(data.get("gestation_left"), 3600.0)
	_father_points = DinoGenes.sanitize_points(data.get("father_points"))
	# Gravidez de save antigo não tem a qualidade do pai: cada ponto vale o cheio.
	_father_values = DinoGenes.sanitize_values(data.get("father_values"), _father_points)
	_father_potential = DinoGenes.sanitize_potential(data.get("father_potential"))
	_father_mutations = clampi(DinoGenes.to_int(data.get("father_mutations"), 0), 0, DinoGenes.MAX_MUTATIONS)
	_set_status(Status.READY)
	_refresh_status()


func _begin(partner: Dino) -> void:
	_partner = partner
	_set_status(Status.MATING)
	dino.begin_mating()


func _end() -> void:
	_partner = null
	_set_status(Status.READY)
	_refresh_status()
	dino.end_mating()


func _tick_mating(delta: float) -> void:
	if not _is_partner_valid():
		cancel()
		return
	# Só a fêmea conta o tempo e conclui; o macho acompanha.
	if dino.genes.sex != DinoGenes.Sex.FEMALE:
		return
	_mate_left -= delta
	if _mate_left <= 0.0:
		_finish_mating()


func _is_partner_valid() -> bool:
	if not is_instance_valid(_partner) or _partner.health.is_dead():
		return false
	if dino.get_state() != Dino.State.MATE or _partner.get_state() != Dino.State.MATE:
		return false
	return dino.global_position.distance_to(_partner.global_position) <= dino.species.mate_radius


func _finish_mating() -> void:
	var male := _partner
	for being: Dino in [dino, male]:
		being.food = maxf(being.food - being.species.max_food * FOOD_COST, 0.0)
	male.breeding._cooldown_left = male.species.mate_cooldown_male
	_cooldown_left = dino.species.mate_cooldown_female
	_is_pregnant = true
	_gestation_left = dino.species.gestation_seconds
	# Do pai vão os status iniciais: o que ele treinou não passa ao filhote.
	_father_points = male.genes.get_base_points().duplicate()
	_father_values = male.genes.get_base_values().duplicate()
	_father_potential = male.genes.potential.duplicate()
	_father_mutations = male.genes.mutations
	_end()
	male.breeding._end()


func _lay_egg() -> void:
	_is_pregnant = false
	var father := DinoGenes.new()
	father.points = _father_points
	father.values = _father_values
	father.potential = _father_potential
	father.mutations = _father_mutations
	var child := DinoGenes.breed(dino.genes, father, rng)
	var side := dino.global_basis.x * (dino.species.body_radius + EGG_SIDE_GAP)
	egg_laid.emit({
		"species": String(dino.species.id),
		"genes": child.to_dict(),
		"owner": dino.taming.get_owner_name(),
		"position": dino.global_position + Vector3(side.x, 0.0, side.z),
	})


func _refresh_status() -> void:
	if status == Status.MATING:
		return
	if _is_pregnant:
		_set_status(Status.PREGNANT)
	elif _cooldown_left > 0.0:
		_set_status(Status.RESTING)
	else:
		_set_status(Status.READY)


func _set_status(value: Status) -> void:
	if status != value:
		status = value
		status_changed.emit()


## Tempo vindo de fora (save): só números finitos, entre 0 e o máximo.
func _read_seconds(value: Variant, maximum: float) -> float:
	if (value is float or value is int) and is_finite(float(value)):
		return clampf(float(value), 0.0, maximum)
	return 0.0
