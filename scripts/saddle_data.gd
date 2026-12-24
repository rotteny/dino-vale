class_name SaddleData
extends Resource
## As selas de uma espécie: a de combate e a de carga, cada uma melhorada em níveis.
## A de carga protege bem menos (`cargo_armor_share` da de combate do mesmo nível) e aumenta o
## peso que o dino carrega; os espaços da bolsa de cada tipo estão na ficha da espécie.
##
## A sela também é armadura. A redução de dano cresce com o nível, mas nunca
## passa de MAX_REDUCTION (regra do autor: no máximo 30%), mesmo que um dado
## tenha um número maior.

## Teto da redução de dano de qualquer sela.
const MAX_REDUCTION: float = 0.30

## Sela de combate, do nível 1 em diante: levels[0] é o nível 1.
@export var levels: Array[SaddleLevel] = []
## Sela de carga, do nível 1 em diante.
@export var cargo_levels: Array[SaddleLevel] = []
## Quanto da armadura da sela de combate do mesmo nível a de carga dá.
@export_range(0.0, 1.0) var cargo_armor_share: float = 1.0 / 3.0


func get_max_level(kind: ItemData.SaddleKind = ItemData.SaddleKind.COMBAT) -> int:
	return _list(kind).size()


## O nível pedido (1 em diante), ou null se não existe (inclusive o 0, sem sela).
func get_level(level: int, kind: ItemData.SaddleKind = ItemData.SaddleKind.COMBAT) -> SaddleLevel:
	var list := _list(kind)
	if level < 1 or level > list.size():
		return null
	return list[level - 1]


## Fração do dano cortada neste nível, entre 0 e MAX_REDUCTION. Sem sela, 0.
func get_reduction(level: int, kind: ItemData.SaddleKind = ItemData.SaddleKind.COMBAT) -> float:
	if get_level(level, kind) == null:
		return 0.0
	var entry := get_level(level)
	var combat := clampf(entry.damage_reduction, 0.0, MAX_REDUCTION) if entry != null else 0.0
	return combat * clampf(cargo_armor_share, 0.0, 1.0) if kind == ItemData.SaddleKind.CARGO else combat


## Fator que multiplica o dano recebido (0,9 com 10% de redução).
## É um fator à parte para outros bônus (casal) multiplicarem sem sobrescrever.
func get_multiplier(level: int, kind: ItemData.SaddleKind = ItemData.SaddleKind.COMBAT) -> float:
	return 1.0 - get_reduction(level, kind)


## Aumento da capacidade de peso deste nível (só a de carga tem).
func get_capacity_bonus(level: int, kind: ItemData.SaddleKind) -> float:
	var entry := get_level(level, kind)
	if entry == null or kind != ItemData.SaddleKind.CARGO:
		return 0.0
	return clampf(entry.capacity_bonus, 0.0, 1.0)


## O maior aumento de peso que alguma sela desta espécie dá.
func get_max_capacity_bonus() -> float:
	var best := 0.0
	for level in range(1, cargo_levels.size() + 1):
		best = maxf(best, get_capacity_bonus(level, ItemData.SaddleKind.CARGO))
	return best


## O item deste nível, ou null.
func get_item(level: int, kind: ItemData.SaddleKind = ItemData.SaddleKind.COMBAT) -> ItemData:
	var entry := get_level(level, kind)
	return entry.item if entry else null


func _list(kind: ItemData.SaddleKind) -> Array[SaddleLevel]:
	return cargo_levels if kind == ItemData.SaddleKind.CARGO else levels
