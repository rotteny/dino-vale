class_name ItemData
extends Resource
## Descrição de um tipo de item (galho, pedra, fruta...).
##
## É só a "ficha" do item. Quantos o jogador tem fica no Inventory.

## Identificador único e estável. Será usado em saves e na rede.
@export var id: StringName
## Chave do nome em data/traducoes/texts.csv.
@export var name_key: String
## Peso de uma unidade, em quilos.
@export var weight: float = 1.0
## Forma mostrada quando o item está no chão.
@export var world_mesh: Mesh
## Quanto este item mata a fome de um dino. Com 0, não é comida.
@export var food_value: float = 0.0
