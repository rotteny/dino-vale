class_name NestRules
extends RefCounted
## Regras puras de quem bota ovo na natureza (docs/specs/ovo-selvagem.md). Sem nó nem mundo.


## Um ninho por zona e espécie: é esta a chave.
static func key_of(zone_id: StringName, species_id: StringName) -> String:
	return "%s/%s" % [zone_id, species_id]


## Fêmea selvagem adulta, viva, acordada e fora de briga, de espécie domável que faz ninho.
static func can_lay(species: DinoSpecies, sex: DinoGenes.Sex, is_adult: bool, is_dead: bool,
		is_asleep: bool, is_tamed: bool, is_fighting: bool) -> bool:
	return species.tameable and species.wild_nest and sex == DinoGenes.Sex.FEMALE and is_adult and not is_dead \
			and not is_asleep and not is_tamed and not is_fighting


## Macho selvagem adulto e vivo: sem ele não há ninho (não existe ovo estéril).
static func can_father(sex: DinoGenes.Sex, is_adult: bool, is_dead: bool, is_tamed: bool) -> bool:
	return sex == DinoGenes.Sex.MALE and is_adult and not is_dead and not is_tamed


## Os genes do ovo: nível da mãe, sorteados de novo, sem mutação (mutação é prêmio de quem cria).
static func roll_egg_genes(mother_level: int, rng: RandomNumberGenerator) -> DinoGenes:
	return DinoGenes.roll(clampi(mother_level, 1, TrainingRules.BASE_LEVEL_CAP), rng)
