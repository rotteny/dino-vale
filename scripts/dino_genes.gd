class_name DinoGenes
extends Resource
## O que torna um dino único: sexo, pontos e qualidade em cada atributo.
##
## O nível não é guardado: é 1 mais a soma dos pontos. Assim os dois nunca se
## contradizem. Na criação, é daqui que os filhotes vão herdar.
##
## Cada nível rende um ganho sorteado entre 40% e 100% do cheio (docs/specs/niveis-unicos.md).
## `values` soma esses ganhos por atributo, em centésimos: 100 = um ponto cheio.
## Sem sorteio (save antigo, mutação), cada ponto vale 100.

enum Sex { FEMALE, MALE }
enum Attribute { HEALTH, STAMINA, STRENGTH, CARRY, APTITUDE }

const MAX_WILD_LEVEL: int = 30
## Teto de qualquer dino, somando doma, criação e treino.
const MAX_LEVEL: int = 90
## Ganho de um nível, em centésimos do ganho cheio: sorteado de MIN_GAIN a FULL_GAIN.
const MIN_GAIN: int = 40
const FULL_GAIN: int = 100

@export var sex: Sex = Sex.FEMALE
## Uma posição por Attribute, na mesma ordem.
@export var points: PackedInt32Array = [0, 0, 0, 0, 0]
## Soma dos ganhos sorteados dos níveis de cada atributo, em centésimos, na mesma
## ordem. Sempre entre MIN_GAIN x pontos e FULL_GAIN x pontos (ver sanitize_values).
@export var values: PackedInt32Array = [0, 0, 0, 0, 0]
## Quantas mutações a linhagem já acumulou (contador herdado, ver breed).
@export var mutations: int = 0
## Atributo que mutou neste dino, ou -1 se ele não é um mutante.
@export var mutated_attr: int = -1

## Chance de o filho receber, em cada atributo, o maior valor dos pais.
const INHERIT_BEST_CHANCE: float = 0.70
## Chance de mutação por atributo (no máximo uma por ovo) e pontos que ela dá.
const MUTATION_CHANCE: float = 0.05
const MUTATION_POINTS: int = 2
## Linhagem com tantas mutações não muta mais.
const MAX_MUTATIONS: int = 10


## Sorteia o sexo e distribui ao acaso os pontos de um nível. Ordem dos sorteios
## (fixa, para o teste com semente): sexo; depois, por nível, atributo e ganho.
## Sem rng, usa um gerador novo e aleatório.
static func roll(level: int, rng: RandomNumberGenerator = null) -> DinoGenes:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var genes := DinoGenes.new()
	genes.sex = Sex.MALE if rng.randf() < 0.5 else Sex.FEMALE
	genes.add_random_points(level - 1, rng)
	return genes


func get_level() -> int:
	var level := 1
	for amount in points:
		level += amount
	return level


func get_points(attribute: Attribute) -> int:
	return points[attribute]


## Valor efetivo de um atributo, em pontos cheios: a soma dos ganhos sorteados
## dividida por 100. É o número que entra nas contas (Vigor, Carga, Aptidão, coleta).
## Dino de save antigo tem 100 por ponto, então devolve exatamente os pontos.
func get_effective_points(attribute: Attribute) -> float:
	return float(values[attribute]) / float(FULL_GAIN)


## Soma dos ganhos de todos os níveis, em pontos cheios: base do ganho automático
## de Vida e Força. Sem sorteio, é nível - 1.
func get_effective_levels() -> float:
	var total := 0
	for amount in values:
		total += amount
	return float(total) / float(FULL_GAIN)


## Cada nível cai em um atributo ao acaso e rende um ganho sorteado (MIN_GAIN a
## FULL_GAIN). Pontos que passariam do nível máximo são perdidos.
func add_random_points(amount: int, rng: RandomNumberGenerator = null) -> void:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	for i in mini(amount, MAX_LEVEL - get_level()):
		var attribute := rng.randi() % points.size()
		points[attribute] += 1
		values[attribute] += rng.randi_range(MIN_GAIN, FULL_GAIN)


## Cruza mãe e pai e devolve os genes do filho. Ordem dos sorteios (fixa, para o
## teste com semente repetir o mesmo resultado): sexo, um por atributo para a
## herança e, se a linhagem ainda pode mutar, um por atributo para a mutação.
## Sem rng, usa um gerador novo e aleatório.
static func breed(mother: DinoGenes, father: DinoGenes, rng: RandomNumberGenerator = null) -> DinoGenes:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var child := DinoGenes.new()
	child.sex = Sex.MALE if rng.randf() < 0.5 else Sex.FEMALE
	for i in child.points.size():
		var father_best := _is_father_better(mother, father, i)
		var best := father if father_best else mother
		var worst := mother if father_best else father
		var source := best if rng.randf() < INHERIT_BEST_CHANCE else worst
		# O filho recebe o par (pontos, qualidade) de um dos pais, nunca uma mistura.
		child.points[i] = source.points[i]
		child.values[i] = source.values[i]
	# A herança sozinha pode passar do teto: corta antes da mutação.
	child.trim_to_max_level()
	var lineage := maxi(mother.mutations, father.mutations)
	child.mutations = lineage
	if lineage < MAX_MUTATIONS:
		for i in child.points.size():
			if rng.randf() < MUTATION_CHANCE:
				child.mutated_attr = i
				child.mutations = lineage + 1
				# Pontos que passariam do nível máximo são cortados.
				var added := mini(MUTATION_POINTS, maxi(MAX_LEVEL - child.get_level(), 0))
				child.points[i] += added
				# A mutação dá o ganho cheio, sem sorteio.
				child.values[i] += FULL_GAIN * added
				break
	return child


## O pai é o "melhor" no atributo se tem maior qualidade somada (values); empate,
## o de mais pontos; ainda empate, a mãe.
static func _is_father_better(mother: DinoGenes, father: DinoGenes, index: int) -> bool:
	if father.values[index] != mother.values[index]:
		return father.values[index] > mother.values[index]
	return father.points[index] > mother.points[index]


## Se a soma passou do nível máximo, tira pontos do maior atributo, levando junto
## o ganho médio de um ponto dele (divisão inteira): os values nunca passam do teto.
func trim_to_max_level() -> void:
	while get_level() > MAX_LEVEL:
		var largest := 0
		for i in points.size():
			if points[i] > points[largest]:
				largest = i
		@warning_ignore("integer_division")
		values[largest] -= values[largest] / points[largest]
		points[largest] -= 1


## Converte dado de fora em inteiro, ou devolve o valor padrão.
static func to_int(value: Variant, fallback: int) -> int:
	if value is int:
		return value
	if value is float and is_finite(value):
		return int(value)
	return fallback


## Ajusta dados de fora (save, rede) a valores possíveis: 5 pontos entre 0 e o
## teto, com a soma dentro do nível máximo. Dado de fora não é confiável.
static func sanitize_points(raw: Variant) -> PackedInt32Array:
	var genes := DinoGenes.new()
	if raw is Array or raw is PackedInt32Array:
		for i in mini(genes.points.size(), raw.size()):
			genes.points[i] = clampi(to_int(raw[i], 0), 0, MAX_LEVEL - 1)
	genes.trim_to_max_level()
	return genes.points


## Ajusta o ganho sorteado de cada atributo aos pontos já saneados. Lista ausente, de
## tamanho errado, ou posição de tipo errado/não finita vira o ganho cheio (100 por
## ponto, como antes do sorteio); número vira o mais próximo entre 40 e 100 por ponto.
static func sanitize_values(raw: Variant, sanitized_points: PackedInt32Array) -> PackedInt32Array:
	var result := PackedInt32Array()
	var is_valid_list: bool = (raw is Array or raw is PackedInt32Array) and raw.size() == sanitized_points.size()
	for i in sanitized_points.size():
		var full := FULL_GAIN * sanitized_points[i]
		var value: int = full
		if is_valid_list and (raw[i] is int or (raw[i] is float and is_finite(raw[i]))):
			value = clampi(int(clampf(float(raw[i]), 0.0, float(full))), MIN_GAIN * sanitized_points[i], full)
		result.append(value)
	return result


## Valores que chegam do host pela rede: só confere tamanho e faixa possível. Não cruza
## com os pontos porque a ordem de chegada entre os dois não é garantida.
static func sanitize_net_values(raw: Variant) -> PackedInt32Array:
	var result := PackedInt32Array([0, 0, 0, 0, 0])
	if raw is Array or raw is PackedInt32Array:
		for i in mini(result.size(), raw.size()):
			result[i] = clampi(to_int(raw[i], 0), 0, FULL_GAIN * (MAX_LEVEL - 1))
	return result


static func sex_to_name(value: Sex) -> String:
	return Sex.keys()[value]


## Sexo salvo pelo nome. Nome desconhecido vira fêmea.
static func sex_from_name(sex_name: Variant) -> Sex:
	if sex_name is String and Sex.has(sex_name):
		return Sex[sex_name] as Sex
	return Sex.FEMALE


## Genes em tipos que o JSON entende. O enum vai pelo nome.
func to_dict() -> Dictionary:
	return {
		"sex": sex_to_name(sex),
		"points": Array(points),
		"values": Array(values),
		"mutations": mutations,
		"mutated_attr": mutated_attr,
	}


## Lê o que to_dict gravou, descartando o que não for válido.
static func from_dict(data: Dictionary) -> DinoGenes:
	var genes := DinoGenes.new()
	genes.sex = sex_from_name(data.get("sex"))
	genes.points = sanitize_points(data.get("points"))
	genes.values = sanitize_values(data.get("values"), genes.points)
	genes.mutations = clampi(to_int(data.get("mutations"), 0), 0, MAX_MUTATIONS)
	var attr := to_int(data.get("mutated_attr"), -1)
	genes.mutated_attr = attr if attr >= 0 and attr < genes.points.size() else -1
	return genes
