class_name DinoGenes
extends Resource
## O que torna um dino único: sexo e pontos em cada atributo.
##
## O nível não é guardado: é 1 mais a soma dos pontos. Assim os dois nunca se
## contradizem. Na criação, é daqui que os filhotes vão herdar.

enum Sex { FEMALE, MALE }
enum Attribute { HEALTH, STAMINA, STRENGTH, CARRY, APTITUDE }

const MAX_WILD_LEVEL: int = 30
## Teto de qualquer dino, somando doma, criação e treino.
const MAX_LEVEL: int = 90

@export var sex: Sex = Sex.FEMALE
## Uma posição por Attribute, na mesma ordem.
@export var points: PackedInt32Array = [0, 0, 0, 0, 0]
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


## Sorteia o sexo e distribui ao acaso os pontos de um nível.
static func roll(level: int) -> DinoGenes:
	var genes := DinoGenes.new()
	genes.sex = Sex.MALE if randf() < 0.5 else Sex.FEMALE
	genes.add_random_points(level - 1)
	return genes


func get_level() -> int:
	var level := 1
	for amount in points:
		level += amount
	return level


func get_points(attribute: Attribute) -> int:
	return points[attribute]


## Pontos que passariam do nível máximo são perdidos.
func add_random_points(amount: int) -> void:
	for i in mini(amount, MAX_LEVEL - get_level()):
		points[randi() % points.size()] += 1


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
		var best := maxi(mother.points[i], father.points[i])
		var worst := mini(mother.points[i], father.points[i])
		child.points[i] = best if rng.randf() < INHERIT_BEST_CHANCE else worst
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
				child.points[i] += mini(MUTATION_POINTS, maxi(MAX_LEVEL - child.get_level(), 0))
				break
	return child


## Se a soma passou do nível máximo, tira pontos do maior atributo.
func trim_to_max_level() -> void:
	while get_level() > MAX_LEVEL:
		var largest := 0
		for i in points.size():
			if points[i] > points[largest]:
				largest = i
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
		"mutations": mutations,
		"mutated_attr": mutated_attr,
	}


## Lê o que to_dict gravou, descartando o que não for válido.
static func from_dict(data: Dictionary) -> DinoGenes:
	var genes := DinoGenes.new()
	genes.sex = sex_from_name(data.get("sex"))
	genes.points = sanitize_points(data.get("points"))
	genes.mutations = clampi(to_int(data.get("mutations"), 0), 0, MAX_MUTATIONS)
	var attr := to_int(data.get("mutated_attr"), -1)
	genes.mutated_attr = attr if attr >= 0 and attr < genes.points.size() else -1
	return genes
