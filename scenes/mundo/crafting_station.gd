class_name CraftingStation
extends StaticBody3D
## Estação de trabalho do jogador (bancada rústica; depois forno, forja...).
##
## É só uma marca: entra no grupo `crafting_stations` com um `station_id`. Uma
## receita com `requires_station` só pode ser criada com uma estação do mesmo id
## a até REACH metros do jogador. Quem hospeda confere isso de novo ao criar.

const GROUP: StringName = &"crafting_stations"
## Distância máxima do jogador até a estação, em metros.
const REACH: float = 4.0

## Qual estação é esta ("rustic_workbench"...). Combina com RecipeData.requires_station.
@export var station_id: StringName = &""
## Chave do nome em data/traducoes/texts.csv (usada no aviso "Usar ...").
@export var name_key: String = ""


## Há uma estação deste tipo a até REACH metros do ponto?
static func is_in_reach(tree: SceneTree, wanted_id: StringName, point: Vector3) -> bool:
	for station: CraftingStation in tree.get_nodes_in_group(GROUP):
		if station.station_id == wanted_id and station.global_position.distance_to(point) <= REACH:
			return true
	return false


func _ready() -> void:
	add_to_group(GROUP)
