class_name ToolYield
extends Resource
## O que uma ferramenta rende num tipo de alvo: a cada `hits` golpes, 1 `item`.
##
## Uma ferramenta tem uma lista destas (ItemData.tool_yields), uma por tipo de alvo.

## Grupo do alvo: "trees" (árvores), "rocks" (rochas) ou "ore_veins" (veios).
@export var target_group: StringName = &"trees"
## O que sai.
@export var item: ItemData
## Quantos golpes no alvo rendem 1 unidade.
@export var hits: int = 10
