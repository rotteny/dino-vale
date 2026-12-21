class_name DinoStats
extends RefCounted
## Contas puras dos atributos de um dino a partir da espécie e dos genes (sem nó, sem
## tela): o host usa para aplicar, e o painel, em qualquer computador, para mostrar.
## Os ganhos por nível e por ponto usam a qualidade sorteada (DinoGenes.values).

## Níveis mínimos para a qualidade dizer alguma coisa: com poucos níveis, é só acaso.
const MIN_QUALITY_LEVEL: int = 10
## Ganho médio de um ponto cheio por nível (0,20 de chance x 0,70 de ganho médio) e
## desvio por raiz de nível (docs/specs/niveis-unicos.md, seção 9). A spec mediu 0,37 já com
## o potencial por atributo (bloco 3); só com o sorteio do bloco 1 o desvio real é 0,29
## (conta: raiz de 0,2 x E[f2] - 0,14^2 = 0,2905). Ao entrar o potencial, medir de novo.
const QUALITY_MEAN_PER_LEVEL: float = 0.14
const QUALITY_DEVIATION: float = 0.29
## Limites de z entre uma estrela e a seguinte (1 a 5 estrelas).
const QUALITY_STEPS: Array[float] = [-1.0, -0.4, 0.4, 1.0]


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


## Estrelas de qualidade (1 a 5) do atributo para o nível do dino, ou 0 se o nível ainda
## é baixo demais para dizer. A avaliação junta a sorte nos pontos e nos sorteios.
static func get_quality(genes: DinoGenes, attribute: DinoGenes.Attribute) -> int:
	var level := genes.get_level()
	if level < MIN_QUALITY_LEVEL:
		return 0
	var gained := float(level - 1)
	var z := (genes.get_effective_points(attribute) - QUALITY_MEAN_PER_LEVEL * gained) / (QUALITY_DEVIATION * sqrt(gained))
	var stars := 1
	for step in QUALITY_STEPS:
		if z >= step:
			stars += 1
	return stars
