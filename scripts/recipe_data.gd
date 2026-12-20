class_name RecipeData
extends Resource
## Receita de uma construção (result_scene) ou de um item (result_item).

## Chave do nome em data/traducoes/texts.csv.
@export var name_key: String
## Itens gastos e a quantidade de cada um.
@export var ingredients: Dictionary[ItemData, int] = {}
## Cena colocada no mundo quando a receita é feita.
@export var result_scene: PackedScene
## Item fabricado e quantas unidades saem de cada vez.
@export var result_item: ItemData
@export var result_amount: int = 1
