class_name PreyRules
extends RefCounted
## Regra de alvo do caçador selvagem oportunista (o Nychus): quem ele escolhe e de quem se
## afasta. Lógica pura, sem nó: os dados vêm da DinoSpecies. Spec: decisões de 2026-12-21.
##
## O jogador é sempre alvo. Espécie em `never_hunts` nunca é. Dino com `avoid_mass_ratio` vezes
## a massa do caçador ou mais é evitado, a menos que tenha atacado o caçador, esteja indefeso
## (nocauteado ou dormindo na doma) ou gravemente ferido.

## Vida abaixo desta fração (da máxima) é "gravemente ferido": o oportunista não perde a chance.
const WEAK_HEALTH_FRACTION: float = 0.25
## Quantos agressores o caçador lembra ao mesmo tempo (o mais antigo sai primeiro).
const MAX_REMEMBERED_ATTACKERS: int = 8
## Segundos que ele lembra de quem o atacou.
const ATTACKER_MEMORY_SECONDS: float = 60.0


## Quantas vezes o alvo é mais pesado que o caçador.
static func mass_ratio(hunter: DinoSpecies, other: DinoSpecies) -> float:
	return other.body_mass / maxf(hunter.body_mass, 0.001)


## O caçador trata este porte como "muito maior"?
static func is_much_bigger(hunter: DinoSpecies, other: DinoSpecies) -> bool:
	return hunter.avoid_mass_ratio > 0.0 and mass_ratio(hunter, other) >= hunter.avoid_mass_ratio


## Vale como alvo? `attacked_hunter`: o alvo já atacou este caçador. `is_helpless`: nocauteado
## ou dormindo na doma. `health_fraction`: vida atual / máxima do alvo.
## `max_health`: Vida máxima do alvo, para a faixa de presa do caçador (0 = não conferir).
static func can_hunt(
	hunter: DinoSpecies, prey: DinoSpecies, attacked_hunter: bool, is_helpless: bool,
	health_fraction: float, max_health: float = 0.0
) -> bool:
	if hunter.never_hunts.has(prey.id):
		return false
	var is_opening := attacked_hunter or is_helpless or health_fraction < WEAK_HEALTH_FRACTION
	if not is_opening and not is_in_prey_range(hunter, max_health):
		return false
	return is_opening or not is_much_bigger(hunter, prey)


## A Vida máxima da presa cabe na faixa que este caçador procura?
static func is_in_prey_range(hunter: DinoSpecies, max_health: float) -> bool:
	if max_health <= 0.0:
		return true
	if hunter.prey_min_health > 0.0 and max_health < hunter.prey_min_health:
		return false
	return hunter.prey_max_health <= 0.0 or max_health <= hunter.prey_max_health


## Vale evitar (afastar-se de) este dino? Mesma regra da escolha de presa, só que o indefeso
## ou ferido já não é ameaça, e quem já atacou o caçador não o faz fugir de novo.
static func should_avoid(
	hunter: DinoSpecies, other: DinoSpecies, attacked_hunter: bool, is_helpless: bool, health_fraction: float
) -> bool:
	return is_much_bigger(hunter, other) and not can_hunt(hunter, other, attacked_hunter, is_helpless, health_fraction)
