class_name SaddleData
extends Resource
## A sela de uma espécie: uma só por espécie, melhorada em níveis.
##
## A sela também é armadura. A redução de dano cresce com o nível, mas nunca
## passa de MAX_REDUCTION (regra do autor: no máximo 30%), mesmo que um dado
## tenha um número maior.

## Teto da redução de dano de qualquer sela.
const MAX_REDUCTION: float = 0.30

## Do nível 1 em diante: levels[0] é o nível 1.
@export var levels: Array[SaddleLevel] = []


func get_max_level() -> int:
	return levels.size()


## O nível pedido (1 em diante), ou null se não existe (inclusive o 0, sem sela).
func get_level(level: int) -> SaddleLevel:
	if level < 1 or level > levels.size():
		return null
	return levels[level - 1]


## Fração do dano cortada neste nível, entre 0 e MAX_REDUCTION. Sem sela, 0.
func get_reduction(level: int) -> float:
	var entry := get_level(level)
	if entry == null:
		return 0.0
	return clampf(entry.damage_reduction, 0.0, MAX_REDUCTION)


## Fator que multiplica o dano recebido (0,9 com 10% de redução).
## É um fator à parte para outros bônus (casal) multiplicarem sem sobrescrever.
func get_multiplier(level: int) -> float:
	return 1.0 - get_reduction(level)


## O item deste nível, ou null.
func get_item(level: int) -> ItemData:
	var entry := get_level(level)
	return entry.item if entry else null
