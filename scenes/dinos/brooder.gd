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
## A distância vem primeiro: _can_take só roda no ovo que entraria na lista.
func tick() -> void:
	var near: Array = []
	var gaps: Array[float] = []
	if is_active():
		var at := dino.global_position
		var radius := dino.species.brood_radius
		var most := dino.species.brood_max_eggs
		for egg: FertileEgg in FertileEgg.find_near(at, radius):
			var gap := egg.global_position.distance_squared_to(at)
			if gap > radius * radius or (gaps.size() >= most and gap >= gaps[-1]) or not _can_take(egg):
				continue
			var index := gaps.bsearch(gap, false)
			gaps.insert(index, gap)
			near.insert(index, egg)
			if gaps.size() > most:
				gaps.pop_back()
				near.pop_back()
	_held = near
	for egg: FertileEgg in _held:
		egg.brooder = self


func _is_in_range(egg: FertileEgg) -> bool:
	var radius := dino.species.brood_radius
	return egg.global_position.distance_squared_to(dino.global_position) <= radius * radius


## Um ovo já aquecido por outro só muda de chocador se este for mais rápido.
## O raio é conferido antes, no tick.
func _can_take(egg: FertileEgg) -> bool:
	if egg.is_queued_for_deletion():
		return false
	var other := egg.get_brooder()
	return other == null or other == self or get_speed() > other.get_speed()
