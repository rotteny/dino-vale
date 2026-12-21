class_name Caretaker
extends Node
## Cuidado de filhotes: um dino com species.cares_for_young (o Parasauro) acelera o
## crescimento dos filhotes e jovens do mesmo dono dentro do raio dele.
##
## Só quem hospeda decide. Regras: cuidador domado, vivo, adulto, acordado e não
## montado; o efeito é um multiplicador fixo (não soma entre cuidadores); cada
## cuidador segura no máximo care_max_young; um filhote já seguro por outro cuidador
## que ainda o atende não é tomado. Quem cresce é o Dino (get_care_multiplier).

## De quanto em quanto tempo a lista é refeita, em segundos.
const CHECK_SECONDS: float = 0.5

var dino: Dino
var _held: Array[Dino] = []
var _left: float = 0.0


func _ready() -> void:
	dino = get_parent() as Dino
	_left = randf() * CHECK_SECONDS


func _physics_process(delta: float) -> void:
	_left -= delta
	if _left > 0.0:
		return
	_left += CHECK_SECONDS
	tick()


## Pode cuidar agora?
func is_active() -> bool:
	return (
		is_instance_valid(dino) and dino.species.cares_for_young and dino.taming.is_tamed()
		and not dino.health.is_dead() and not dino.taming.is_asleep() and dino.is_adult()
		and not dino.get_state() in [Dino.State.MOUNTED, Dino.State.UNCONSCIOUS, Dino.State.DEAD]
	)


## Este cuidador está atendendo o dino agora?
func holds(young: Dino) -> bool:
	return is_active() and _held.has(young)


func get_held() -> Array[Dino]:
	return _held


## Refaz a lista de quem é cuidado. Público para os testes.
func tick() -> void:
	var wanted: Array[Dino] = []
	if is_active():
		wanted = _pick_young()
	_held = wanted
	for young in wanted:
		young.caretaker = self


## Os mais perto, dentro do raio, até o limite.
func _pick_young() -> Array[Dino]:
	var near: Array[Dino] = []
	for being: Node3D in dino.get_tree().get_nodes_in_group(Dino.BEINGS_GROUP):
		var young := being as Dino
		if young != null and _can_take(young):
			near.append(young)
	near.sort_custom(func(a: Dino, b: Dino) -> bool:
		return a.global_position.distance_squared_to(dino.global_position) < b.global_position.distance_squared_to(dino.global_position))
	return near.slice(0, dino.species.care_max_young)


func _can_take(young: Dino) -> bool:
	if young == dino or young.is_adult() or young.health.is_dead() or not young.taming.is_tamed():
		return false
	if young.taming.get_owner_name() != dino.taming.get_owner_name():
		return false
	if young.global_position.distance_to(dino.global_position) > dino.species.care_radius:
		return false
	var other := young.caretaker
	return other == null or other == self or not is_instance_valid(other) or not other.holds(young)
