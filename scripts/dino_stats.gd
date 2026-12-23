class_name DinoStats
extends RefCounted
## Contas puras dos atributos de um dino a partir da espécie e dos genes (sem nó, sem
## tela): o host usa para aplicar, e o painel, em qualquer computador, para mostrar.
## Os ganhos por nível e por ponto usam a qualidade sorteada (DinoGenes.values).


static func get_health(species: DinoSpecies, genes: DinoGenes) -> float:
	return species.max_health * (
		1.0 + species.health_per_level * genes.get_effective_levels()
		+ species.health_per_point * genes.get_effective_points(DinoGenes.Attribute.HEALTH)
	)


static func get_strength(species: DinoSpecies, genes: DinoGenes) -> float:
	return species.strength * (
		1.0 + species.strength_per_level * genes.get_effective_levels()
		+ species.strength_per_point * genes.get_effective_points(DinoGenes.Attribute.STRENGTH)
	)


static func get_stamina(species: DinoSpecies, genes: DinoGenes) -> float:
	return species.max_stamina * (
		1.0 + species.stamina_per_point * genes.get_effective_points(DinoGenes.Attribute.STAMINA)
	)


## Capacidade da bolsa em kg, ou 0 se a espécie não tem bolsa.
static func get_bag_capacity(species: DinoSpecies, genes: DinoGenes) -> float:
	if species.bag_capacity <= 0.0:
		return 0.0
	var effective := clampf(genes.get_effective_points(DinoGenes.Attribute.CARRY), 0.0, float(DinoGenes.MAX_LEVEL))
	return species.bag_capacity * (1.0 + species.bag_per_point * effective)


## Raio do alerta em metros, ou 0 se a espécie não alerta.
static func get_alert_radius(species: DinoSpecies, genes: DinoGenes) -> float:
	if species.alert_radius <= 0.0:
		return 0.0
	return AlertRules.get_radius(species.alert_radius, genes.get_effective_points(DinoGenes.Attribute.APTITUDE))


## Estrelas (1 a 5) do atributo: o perfil da espécie, onde ela é forte e onde é fraca. São
## dados da ficha (DinoSpecies, grupo Estrelas): iguais em todo dino da espécie, em qualquer
## nível. Só informam; a sorte individual aparece no valor e nos pontos.
static func get_stars(species: DinoSpecies, attribute: DinoGenes.Attribute) -> int:
	match attribute:
		DinoGenes.Attribute.HEALTH:
			return species.health_stars
		DinoGenes.Attribute.STAMINA:
			return species.stamina_stars
		DinoGenes.Attribute.STRENGTH:
			return species.strength_stars
		DinoGenes.Attribute.CARRY:
			return species.carry_stars
	return species.aptitude_stars
