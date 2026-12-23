class_name Brooder
extends Node
## Choco: um dino com species.brood_radius (o Citipati) cuida dos ovos férteis mais perto
## enquanto está na ordem "ficar", sem combustível.
##
## Só quem hospeda decide. Regras: domado, vivo, adulto, acordado, não montado, na ordem
## ficar e com comida. Segura até species.brood_max_eggs ovos no raio; cada ovo usa um só
## chocador (o mais rápido). Quem avança o ovo é o FertileEgg; quem gasta comida em dobro
## é o Dino (is_brooding).

## De quanto em quanto tempo a lista de ovos é refeita, em segundos.
const CHECK_SECONDS: float = 0.5

var dino: Dino
## Sem tipo nos laços: um ovo que chocou já pode ter sido liberado.
var _held: Array = []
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


## Está em posição de chocar? Sem a comida, que só o host conhece: serve também no cliente
## (anel e ícones).
static func is_able(sitter: Dino) -> bool:
	return (
		sitter.species.brood_radius > 0.0 and sitter.taming.is_tamed()
		and not sitter.health.is_dead() and not sitter.taming.is_asleep() and sitter.is_adult()
		and sitter.get_order() == Dino.State.STAY
		and not sitter.get_state() in [Dino.State.MOUNTED, Dino.State.UNCONSCIOUS, Dino.State.DEAD]
	)


func is_active() -> bool:
	return is_instance_valid(dino) and is_able(dino) and dino.food > 0.0


## Quanto a incubação anda por segundo com ele: 1, mais o bônus de Aptidão (o da coleta).
func get_speed() -> float:
	return 1.0 + GatherRule.get_aptitude_bonus(dino.genes.get_effective_points(DinoGenes.Attribute.APTITUDE))


## Este chocador está aquecendo o ovo agora?
func holds(egg: FertileEgg) -> bool:
	return is_active() and egg.brooder == self and _held.has(egg) and _is_in_range(egg)


## Há algum ovo sob cuidado (a fome anda em dobro).
func is_brooding() -> bool:
	if not is_active():
		return false
	for egg: Variant in _held:
		if is_instance_valid(egg) and holds(egg):
			return true
	return false


## Refaz a lista de ovos: os mais perto, até o limite. Público para os testes.
func tick() -> void:
	var near: Array = []
	if is_active():
		for egg: FertileEgg in dino.get_tree().get_nodes_in_group(FertileEgg.EGGS_GROUP):
			if _can_take(egg):
				near.append(egg)
		near.sort_custom(func(a: FertileEgg, b: FertileEgg) -> bool:
			return a.global_position.distance_squared_to(dino.global_position) < b.global_position.distance_squared_to(dino.global_position))
	_held = near.slice(0, dino.species.brood_max_eggs)
	for egg: FertileEgg in _held:
		egg.brooder = self


func _is_in_range(egg: FertileEgg) -> bool:
	return egg.global_position.distance_to(dino.global_position) <= dino.species.brood_radius


## Um ovo já aquecido por outro só muda de chocador se este for mais rápido.
func _can_take(egg: FertileEgg) -> bool:
	if egg.is_queued_for_deletion() or not _is_in_range(egg):
		return false
	var other := egg.get_brooder()
	return other == null or other == self or get_speed() > other.get_speed()
