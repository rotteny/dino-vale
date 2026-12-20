class_name DinoGenes
extends Resource
## O que torna um dino único: sexo e pontos em cada atributo.
##
## O nível não é guardado: é 1 mais a soma dos pontos. Assim os dois nunca se
## contradizem. Na criação, é daqui que os filhotes vão herdar.

enum Sex { FEMALE, MALE }
enum Attribute { HEALTH, STAMINA, STRENGTH, CARRY, APTITUDE }

const MAX_WILD_LEVEL: int = 30

@export var sex: Sex = Sex.FEMALE
## Uma posição por Attribute, na mesma ordem.
@export var points: PackedInt32Array = [0, 0, 0, 0, 0]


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


func add_random_points(amount: int) -> void:
	for i in amount:
		points[randi() % points.size()] += 1
