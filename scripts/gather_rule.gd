class_name GatherRule
extends Resource
## Uma regra de coleta no golpe: de que fonte a espécie tira material e quanto rende
## cada golpe. A espécie guarda uma lista delas (DinoSpecies.gather_rules) e o
## StrikeGatherer aplica. Spec: docs/specs/coleta-no-golpe.md, seção 3.

## De onde sai o material. Arbusto dá fruta e fibra por regras separadas; o item vem
## do próprio arbusto (cada um tem a sua fruta).
## Carcaça: o item vem do corpo (carne, couro e quitina, o que tiver mais sobrando primeiro).
## Rocha dá sílex e veio dá minério; o item vem da regra, como na árvore.
enum Source { TREE, BUSH_FRUIT, BUSH_FIBER, CARCASS, ROCK, VEIN }

## Cada ponto de Aptidão rende este bônus, até o teto (10 pontos).
const APTITUDE_PER_POINT: float = 0.02
const APTITUDE_MAX_BONUS: float = 0.20

@export var source: Source = Source.TREE
## O item entregue. Vale para árvore, rocha e veio; no arbusto, vem do arbusto.
@export var item: ItemData
## Árvore, rocha e veio: unidades por ponto de poder do golpe (k da spec). Carcaça: fração do corpo cheio
## por ponto de poder. Arbusto não usa: um golpe esvazia (StrikeGatherer).
@export var per_strength: float = 0.0
## Rendimento por unidade tirada da fonte: cada unidade que sai da reserva entrega este tanto
## de itens. A reserva gasta é a mesma; o resto fracionário fica guardado para a unidade
## seguinte (StrikeGatherer). Carcaça e arbusto usam, porque o jogador leva tudo deles com um
## [E] e o dino precisa render 5x isso (carcaça do Carnotauro: 6,25 = 25% acima dos outros).
## A árvore de madeira também usa: o jogador tira 1 madeira por golpe e o dino precisa render
## 5x isso por árvore. Sílex e minério ficam em 1; a palha usa 2,1 para dar 5x o golpe na grama. Faixa segura: 1,0 a 10,0.
@export_range(1.0, 10.0, 0.05) var yield_mult: float = 1.0


## O que um golpe inteiro rende (antes de dividir entre os alvos): unidades na árvore, fração
## do corpo na carcaça.
func get_units(strength: float, aptitude_points: float) -> float:
	return strength * per_strength * (1.0 + get_aptitude_bonus(aptitude_points))


static func get_aptitude_bonus(aptitude_points: float) -> float:
	return clampf(aptitude_points * APTITUDE_PER_POINT, 0.0, APTITUDE_MAX_BONUS)
