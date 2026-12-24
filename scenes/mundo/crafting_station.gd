class_name CraftingStation
extends StaticBody3D
## Estação de trabalho do jogador (bancada rústica; depois forno, forja...).
##
## Entra no grupo `crafting_stations` com um `station_id`. Uma receita com
## `requires_station` só pode ser criada com uma estação do mesmo id a até REACH
## metros do jogador. Quem hospeda confere isso de novo ao criar.
## Cada bancada tem o seu inventário (BenchStorage): vai no save com ela e cai se ela quebrar.

## Produto de receita que não coube na bancada nem na mochila: o mundo solta ao lado.
signal overflowed(contents: Dictionary)

const GROUP: StringName = &"crafting_stations"
## Distância máxima do jogador até a estação, em metros.
const REACH: float = 4.0

## Qual estação é esta ("rustic_workbench"...). Combina com RecipeData.requires_station.
@export var station_id: StringName = &""
## Chave do nome em data/traducoes/texts.csv (usada no aviso "Usar ...").
@export var name_key: String = ""

@onready var storage: BenchStorage = $Storage


## Há uma estação deste tipo a até REACH metros do ponto?
static func is_in_reach(tree: SceneTree, wanted_id: StringName, point: Vector3) -> bool:
	return find_nearest(tree, wanted_id, point) != null


## A estação deste tipo mais perto do ponto, a até REACH metros, ou null.
static func find_nearest(tree: SceneTree, wanted_id: StringName, point: Vector3) -> CraftingStation:
	var nearest: CraftingStation = null
	var best := REACH
	for station: CraftingStation in tree.get_nodes_in_group(GROUP):
		var distance := station.global_position.distance_to(point)
		if station.station_id == wanted_id and distance <= best:
			nearest = station
			best = distance
	return nearest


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
