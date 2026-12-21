class_name DinoStats
extends RefCounted
## Contas puras dos atributos de um dino a partir da espécie e dos genes (sem nó, sem
## tela): o host usa para aplicar, e o painel, em qualquer computador, para mostrar.
## Os ganhos por nível e por ponto usam a qualidade sorteada (DinoGenes.values).

## Níveis mínimos para a qualidade dizer alguma coisa: com poucos níveis, é só acaso.
const MIN_QUALITY_LEVEL: int = 10
## Ganho médio de um ponto cheio por nível (0,20 de chance x 0,70 de ganho médio).
const QUALITY_MEAN_PER_LEVEL: float = 0.14
## Variância da qualidade (em pontos cheios) de um atributo depois de g = nível - 1 níveis,
## com o potencial por atributo (bloco 3): LINEAR x g + QUADRATIC x g^2. O termo linear vem
## dos sorteios (a chance de cada nível cair e o ganho dentro da faixa); o quadrático, do
## potencial, que é fixo e por isso soma por nível, não por raiz de nível. Conta confirmada por
## simulação de 20 000 dinos (desvio por raiz de nível: 0,30 no nível 10, 0,33 no 30, 0,34 no
## 45, 0,40 no 90). Um desvio único erraria o extremo: no nível 90 daria 22% de Fraco.
const QUALITY_VARIANCE_LINEAR: float = 0.082
const QUALITY_VARIANCE_QUADRATIC: float = 0.000867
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
	var deviation := sqrt(QUALITY_VARIANCE_LINEAR * gained + QUALITY_VARIANCE_QUADRATIC * gained * gained)
	var z := (genes.get_effective_points(attribute) - QUALITY_MEAN_PER_LEVEL * gained) / deviation
	var stars := 1
	for step in QUALITY_STEPS:
		if z >= step:
			stars += 1
	return stars
