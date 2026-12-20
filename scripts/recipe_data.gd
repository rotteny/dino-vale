class_name RecipeData
extends Resource
## Receita de algo que se constrói no mundo, como a fogueira.

## Chave do nome em data/traducoes/texts.csv.
@export var name_key: String
## Itens gastos e a quantidade de cada um.
@export var ingredients: Dictionary[ItemData, int] = {}
## Cena colocada no mundo quando a receita é feita.
@export var result_scene: PackedScene
