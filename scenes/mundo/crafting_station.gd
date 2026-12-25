class_name CraftingStation
extends StaticBody3D
## Estação de trabalho do jogador (bancada rústica; depois forno, forja...).
##
## Entra no grupo `crafting_stations` com um `station_id`. Uma receita com
## `requires_station` só é criada na tela de uma estação do mesmo id, aberta com [E]; estar perto
## dela não basta. Quem hospeda confere isso ao criar.
## Cada bancada tem o seu inventário (BenchStorage): vai no save com ela e cai se ela quebrar.

## Produto de receita que não coube na bancada: o mundo solta ao lado.
signal overflowed(contents: Dictionary)

const GROUP: StringName = &"crafting_stations"
## Além desta distância (m), a tela aberta da bancada fecha.
const REACH: float = 4.0

## Qual estação é esta ("rustic_workbench"...). Combina com RecipeData.requires_station.
@export var station_id: StringName = &""
## Chave do nome em data/traducoes/texts.csv (usada no aviso "Usar ...").
@export var name_key: String = ""

@onready var storage: BenchStorage = $Storage


func _ready() -> void:
	add_to_group(GROUP)


func get_save_data() -> Dictionary:
	return storage.get_save_data()


## Save antigo não tem o inventário: a bancada volta vazia.
func load_save_data(data: Dictionary) -> void:
	storage.load_save_data(data)


func get_drop_contents() -> Dictionary:
	return storage.get_drop_contents()


func get_drop_stacks() -> Array:
	return storage.get_drop_stacks()
