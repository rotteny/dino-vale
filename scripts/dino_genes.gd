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
##
## O potencial (host e save apenas, nunca na rede) é um viés escondido por atributo, de 0 a 100,
## fixo desde o nascimento selvagem: ele desloca a faixa onde cai o ganho de cada nível daquele
## atributo, sempre dentro de 40 a 100. Potencial vazio (dino de save antigo) sorteia uniforme.

enum Sex { FEMALE, MALE }
enum Attribute { HEALTH, STAMINA, STRENGTH, CARRY, APTITUDE }

const MAX_WILD_LEVEL: int = 30
## Máximo absoluto de qualquer dino. O teto de cada um é get_level_cap().
const MAX_LEVEL: int = 150
## Ganho de um nível, em centésimos do ganho cheio: sorteado de MIN_GAIN a FULL_GAIN.
const MIN_GAIN: int = 40
const FULL_GAIN: int = 100
## Potencial por atributo: de 0 a 100. A faixa do ganho tem GAIN_WINDOW + 1 valores e sobe
## com o potencial, de 40..49 (potencial 0) até 91..100 (potencial 100); a média de um
## potencial sorteado uniforme continua 70.
const MAX_POTENTIAL: int = 100
const GAIN_WINDOW: int = 9
## Quanto o filho desvia do potencial do pai escolhido, para mais ou para menos.
const POTENTIAL_DRIFT: int = 5

@export var sex: Sex = Sex.FEMALE
## Uma posição por Attribute, na mesma ordem.
@export var points: PackedInt32Array = [0, 0, 0, 0, 0]
## Soma dos ganhos sorteados dos níveis de cada atributo, em centésimos, na mesma
## ordem. Sempre entre MIN_GAIN x pontos e FULL_GAIN x pontos (ver sanitize_values).
@export var values: PackedInt32Array = [0, 0, 0, 0, 0]
## Status iniciais (bloco 205): a foto de points e values de quando o dino começou (sorteio
## selvagem, fim da doma ou nascimento). Só eles passam aos filhotes; treino não muda.
## Vazios = os atuais valem (genes montados à mão, que nunca treinaram).
@export var base_points: PackedInt32Array = []
@export var base_values: PackedInt32Array = []
## Viés de cada atributo, na mesma ordem, de 0 a MAX_POTENTIAL; vazio = sem potencial
## (sorteio uniforme). Só o host e o save conhecem: não replica.
var potential: PackedInt32Array = PackedInt32Array()
## Treino por uso (TrainingRules): XP acumulado para o próximo nível e níveis ganhos por XP
## desde a doma ou o nascimento (nível atual menos o inicial). Só o host calcula; o dono
## recebe por RPC. Não vão no spawn.
var xp: int = 0
var trained: int = 0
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


## Sorteia o sexo, o potencial e distribui ao acaso os pontos de um nível. Ordem dos
## sorteios (fixa, para o teste com semente): sexo; 5 potenciais; depois, por nível,
## atributo e ganho. Sem rng, usa um gerador novo e aleatório.
static func roll(level: int, rng: RandomNumberGenerator = null) -> DinoGenes:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var genes := DinoGenes.new()
	genes.sex = Sex.MALE if rng.randf() < 0.5 else Sex.FEMALE
	for i in genes.points.size():
		genes.potential.append(rng.randi_range(0, MAX_POTENTIAL))
	genes.add_random_points(level - 1, rng)
	genes.freeze_base()
	return genes


func has_potential() -> bool:
	return potential.size() == points.size()


## Ganho de um nível no atributo, de MIN_GAIN a FULL_GAIN: na faixa do potencial dele ou,
## sem potencial, uniforme em toda a faixa.
func roll_gain(attribute: int, rng: RandomNumberGenerator) -> int:
	if not has_potential():
		return rng.randi_range(MIN_GAIN, FULL_GAIN)
	return get_gain_floor(potential[attribute]) + rng.randi_range(0, GAIN_WINDOW)


## Piso da faixa de ganho de um potencial (0 a 100): de 40 a 91.
static func get_gain_floor(potential_value: int) -> int:
	var span := FULL_GAIN - MIN_GAIN - GAIN_WINDOW
	return MIN_GAIN + roundi(float(span * clampi(potential_value, 0, MAX_POTENTIAL)) / float(MAX_POTENTIAL))


func get_level() -> int:
	var level := 1
	for amount in points:
		level += amount
	return level


## Nível com que começou (doma ou nascimento). Sai de `trained`, e não dos status iniciais,
## porque o cliente do dono recebe só o primeiro.
func get_initial_level() -> int:
	return maxi(get_level() - trained, 1)


## Até que nível o XP leva este dino.
func get_level_cap() -> int:
	return TrainingRules.level_cap(get_initial_level(), mutations)


## Chegou ao teto (ou já veio acima dele): não ganha mais XP. O nível nunca baixa.
func is_at_level_cap() -> bool:
	return get_level() >= get_level_cap()


func has_base() -> bool:
	return base_points.size() == points.size() and base_values.size() == values.size()


## Os atuais passam a ser os status iniciais.
func freeze_base() -> void:
	base_points = points.duplicate()
	base_values = values.duplicate()
	trained = 0
	xp = 0


func get_base_points() -> PackedInt32Array:
	return base_points if has_base() else points


func get_base_values() -> PackedInt32Array:
	return base_values if has_base() else values


## Status iniciais vindos de fora (save), lidos depois de points, values e trained. Cada
## posição fica entre 0 e o valor atual. Sem a lista (save antigo), ver _estimate_base.
func load_base(data: Dictionary) -> void:
	var raw: Variant = data.get("base_points")
	if not ((raw is Array or raw is PackedInt32Array) and raw.size() == points.size()):
		_estimate_base()
		return
	base_points = sanitize_points(raw)
	for i in points.size():
		base_points[i] = mini(base_points[i], points[i])
	base_values = sanitize_values(data.get("base_values"), base_points)
	for i in values.size():
		base_values[i] = mini(base_values[i], values[i])
	var initial_level := 1
	for amount in base_points:
		initial_level += amount
	trained = get_level() - initial_level


## Migração: os atuais menos os níveis de treino, tirados do maior atributo. O save antigo
## não diz onde o treino caiu: o nível inicial fica exato, a divisão é aproximada.
func _estimate_base() -> void:
	var initial := DinoGenes.new()
	initial.points = points.duplicate()
	initial.values = values.duplicate()
	for i in trained:
		if initial.get_level() <= 1:
			break
		initial._drop_from_largest()
	base_points = initial.points
	base_values = initial.values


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
		values[attribute] += roll_gain(attribute, rng)


## Cruza mãe e pai e devolve os genes do filho. Só os status iniciais dos pais passam
## (get_base_points): o que treinaram depois não conta. Ordem dos sorteios (fixa, para o
## teste com semente repetir o mesmo resultado): sexo, um por atributo para a
## herança e, se a linhagem ainda pode mutar, um por atributo para a mutação; por último,
## o desvio do potencial de cada atributo (e, só se o pai escolhido não tem potencial, o
## sorteio uniforme que o substitui).
## Sem rng, usa um gerador novo e aleatório.
static func breed(mother: DinoGenes, father: DinoGenes, rng: RandomNumberGenerator = null) -> DinoGenes:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var child := DinoGenes.new()
	child.sex = Sex.MALE if rng.randf() < 0.5 else Sex.FEMALE
	var sources: Array[DinoGenes] = []
	for i in child.points.size():
		var father_best := _is_father_better(mother, father, i)
		var best := father if father_best else mother
		var worst := mother if father_best else father
		var source := best if rng.randf() < INHERIT_BEST_CHANCE else worst
		sources.append(source)
		# O filho recebe o par (pontos, qualidade) de um dos pais, nunca uma mistura.
		child.points[i] = source.get_base_points()[i]
		child.values[i] = source.get_base_values()[i]
	var lineage := maxi(mother.mutations, father.mutations)
	# A herança sozinha pode passar do teto: corta antes da mutação.
	child.trim_to(TrainingRules.lineage_cap(lineage))
	child.mutations = lineage
	if lineage < MAX_MUTATIONS:
		for i in child.points.size():
			if rng.randf() < MUTATION_CHANCE:
				child.mutated_attr = i
				child.mutations = lineage + 1
				# Pontos que passariam do nível máximo são cortados.
				var room := TrainingRules.lineage_cap(child.mutations) - child.get_level()
				var added := mini(MUTATION_POINTS, maxi(room, 0))
				child.points[i] += added
				# A mutação dá o ganho cheio, sem sorteio.
				child.values[i] += FULL_GAIN * added
				break
	child._inherit_potential(sources, rng)
	# O que o filhote traz do ovo (mutação incluída) são os status iniciais dele.
	child.freeze_base()
	return child


## O potencial de cada atributo vem do pai que deu o atributo, com um desvio pequeno.
## Pai sem potencial (save antigo) dá um potencial sorteado uniforme.
func _inherit_potential(sources: Array[DinoGenes], rng: RandomNumberGenerator) -> void:
	potential = PackedInt32Array()
	for i in points.size():
		var drift := rng.randi_range(-POTENTIAL_DRIFT, POTENTIAL_DRIFT)
		var base := sources[i].potential[i] if sources[i].has_potential() else rng.randi_range(0, MAX_POTENTIAL)
		potential.append(clampi(base + drift, 0, MAX_POTENTIAL))


## O pai é o "melhor" no atributo se tem maior qualidade somada (values); empate,
## o de mais pontos; ainda empate, a mãe.
static func _is_father_better(mother: DinoGenes, father: DinoGenes, index: int) -> bool:
	var father_value := father.get_base_values()[index]
	var mother_value := mother.get_base_values()[index]
	if father_value != mother_value:
		return father_value > mother_value
	return father.get_base_points()[index] > mother.get_base_points()[index]


## Se a soma passou do nível máximo, tira pontos do maior atributo, levando junto
## o ganho médio de um ponto dele (divisão inteira): os values nunca passam do teto.
func trim_to_max_level() -> void:
	trim_to(MAX_LEVEL)


func trim_to(level_limit: int) -> void:
	while get_level() > level_limit:
		_drop_from_largest()


## Tira um ponto do maior atributo (empate: o primeiro), com o ganho médio dele.
func _drop_from_largest() -> void:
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


## Potencial vindo de fora (só save): vazio se ausente ou de tamanho errado; cada posição
## vira número entre 0 e 100 (tipo errado ou não finito vira 50).
static func sanitize_potential(raw: Variant) -> PackedInt32Array:
	var result := PackedInt32Array()
	if not ((raw is Array or raw is PackedInt32Array) and raw.size() == 5):
		return result
	for i in 5:
		result.append(clampi(to_int(raw[i], MAX_POTENTIAL / 2), 0, MAX_POTENTIAL))
	return result


## Níveis de XP vindos de fora (save, rede): inteiro entre 0 e o máximo; o resto vira 0.
static func sanitize_trained(raw: Variant) -> int:
	return clampi(to_int(raw, 0), 0, MAX_LEVEL - 1)


## XP vindo de fora: entre 0 e um a menos do que o próximo nível pede.
static func sanitize_xp(raw: Variant, trained_levels: int) -> int:
	return clampi(to_int(raw, 0), 0, maxi(TrainingRules.xp_for_next(trained_levels) - 1, 0))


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
		"base_points": Array(get_base_points()),
		"base_values": Array(get_base_values()),
		"potential": Array(potential),
		"xp": xp,
		"trained": trained,
		"mutations": mutations,
		"mutated_attr": mutated_attr,
	}


## Lê o que to_dict gravou, descartando o que não for válido.
static func from_dict(data: Dictionary) -> DinoGenes:
	var genes := DinoGenes.new()
	genes.sex = sex_from_name(data.get("sex"))
	genes.points = sanitize_points(data.get("points"))
	genes.values = sanitize_values(data.get("values"), genes.points)
	genes.potential = sanitize_potential(data.get("potential"))
	genes.trained = sanitize_trained(data.get("trained"))
	genes.load_base(data)
	genes.xp = sanitize_xp(data.get("xp"), genes.trained)
	genes.mutations = clampi(to_int(data.get("mutations"), 0), 0, MAX_MUTATIONS)
	var attr := to_int(data.get("mutated_attr"), -1)
	genes.mutated_attr = attr if attr >= 0 and attr < genes.points.size() else -1
	return genes
