class_name RecipeData
extends Resource
## Receita feita no inventário. Sempre gera um item: dardos, rações, ferramentas
## ou o kit de uma construção (que depois é instalado como uma ação separada).

## Chave do nome em data/traducoes/texts.csv.
@export var name_key: String
## Itens gastos e a quantidade de cada um.
@export var ingredients: Dictionary[ItemData, int] = {}
## Item fabricado e quantas unidades saem de cada vez.
@export var result_item: ItemData
@export var result_amount: int = 1
## Estação de trabalho que precisa estar por perto (veja CraftingStation).
## Vazio = dá para fazer na mão, em qualquer lugar.
@export var requires_station: StringName = &""


## É a receita de um kit de construção?
func is_building() -> bool:
	return result_item != null and result_item.is_kit()


## É a receita de uma ferramenta (machado, picareta)?
func is_tool() -> bool:
	return result_item != null and result_item.is_tool()
