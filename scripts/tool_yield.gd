class_name ToolYield
extends Resource
## O que uma ferramenta rende num tipo de alvo: a cada `hits` golpes, `amount` de `item`.
## Madeira na árvore, pedra na rocha e a carcaça saem a cada golpe (hits = 1).
##
## Uma ferramenta tem uma lista destas (ItemData.tool_yields), uma por tipo de alvo.

## O que a ferramenta puxa da carcaça. Enum próprio: citar Carcass aqui fecha um ciclo de
## carga (Carcass -> Dino -> ItemData -> ToolYield) e os itens deixam de abrir.
enum CarcassPart { MEAT, HIDE }

## Grupo do alvo: "trees" (árvores), "rocks" (rochas), "ore_veins" (veios) ou "carcasses".
@export var target_group: StringName = &"trees"
## O que sai.
@export var item: ItemData
## Quantos golpes no alvo rendem a entrega.
@export var hits: int = 10
## Unidades por entrega. Na carcaça, as unidades do tipo da ferramenta (carcass_part).
@export_range(1, 20) var amount: int = 1
## Só na carcaça: o tipo que a ferramenta puxa. Couro leva junto a quitina.
@export var carcass_part: CarcassPart = CarcassPart.HIDE
## Só na carcaça: unidades dos outros tipos no mesmo golpe (nunca mais que o principal).
@export_range(0, 20) var side_amount: int = 0
