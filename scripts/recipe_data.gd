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
## Estação de trabalho em cuja tela a receita é fabricada (veja CraftingStation).
## Vazio = dá para fazer na mão, em qualquer lugar.
@export var requires_station: StringName = &""
## Goles de água do cantil que a panela gasta junto dos ingredientes (ensopado).
@export var water_sips: int = 0
## Nível mínimo de quem fabrica (0 = sem trava). Só trava a criação: usar e instalar o item não
## pede nível. O host confere no pedido.
@export var required_level: int = 0


## Quem está neste nível já pode fabricar?
func is_unlocked(level: int) -> bool:
	return level >= required_level


## É a receita de um kit de construção?
func is_building() -> bool:
	return result_item != null and result_item.is_kit()


## É a receita de uma ferramenta (machado, picareta)?
func is_tool() -> bool:
	return result_item != null and result_item.is_tool()


@export_group("Mistura (pilão)")
## Segundos que um lote leva no pilão. Receita com 0 não é de mistura. A bancada química (futuro)
## divide por 2 (estação melhor = metade do tempo).
@export var process_seconds: float = 0.0
## Receita desligada existe só como dado (pólvora, pasta de cimento): o pilão ignora.
@export var enabled: bool = true


func is_mix() -> bool:
	return process_seconds > 0.0
