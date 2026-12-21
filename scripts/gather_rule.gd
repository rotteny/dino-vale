class_name GatherRule
extends Resource
## Uma regra de coleta no golpe: de que fonte a espécie tira material e quanto rende
## cada golpe. A espécie guarda uma lista delas (DinoSpecies.gather_rules) e o
## StrikeGatherer aplica. Spec: docs/specs/coleta-no-golpe.md, seção 3.

## De onde sai o material. Arbusto dá fruta e fibra por regras separadas; o item vem
## do próprio arbusto (cada um tem a sua fruta).
## Carcaça: o item vem do corpo (carne, couro e quitina, o que tiver mais sobrando primeiro).
enum Source { TREE, BUSH_FRUIT, BUSH_FIBER, CARCASS }

## Cada ponto de Aptidão rende este bônus, até o teto (10 pontos).
const APTITUDE_PER_POINT: float = 0.02
const APTITUDE_MAX_BONUS: float = 0.20

@export var source: Source = Source.TREE
## O item entregue. Só vale para a árvore; no arbusto, vem do arbusto.
@export var item: ItemData
## Unidades por ponto de Força e por golpe (k da spec). Com 0, usa só fixed_units.
@export var per_strength: float = 0.0
## Unidades por golpe que não dependem da Força (arbusto: 1).
@export var fixed_units: float = 0.0
## Rendimento por unidade tirada da fonte: cada unidade que sai da reserva entrega este tanto
## de itens (carcaça do Carnotauro: 1,25 = 25% a mais de carne e de couro). A reserva gasta é a
## mesma; o resto fracionário fica guardado para a unidade seguinte (StrikeGatherer). Só a
## carcaça usa. Faixa segura: 1,0 a 2,0.
@export_range(1.0, 2.0, 0.05) var yield_mult: float = 1.0


## Unidades que um golpe inteiro rende (antes de dividir entre os alvos).
func get_units(strength: float, aptitude_points: float) -> float:
	if per_strength > 0.0:
		return strength * per_strength * (1.0 + get_aptitude_bonus(aptitude_points))
	return fixed_units


static func get_aptitude_bonus(aptitude_points: float) -> float:
	return clampf(aptitude_points * APTITUDE_PER_POINT, 0.0, APTITUDE_MAX_BONUS)
