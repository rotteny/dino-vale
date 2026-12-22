class_name GardenConfig
extends Resource
## Números da horta, das flores e das sementes (data/horta/horta.tres), para o host ajustar.
## Spec: docs/specs/horta.md.

const PATH: String = "res://data/horta/horta.tres"

@export var crops: Array[CropData] = []
## Velocidade de crescimento sem água, em fração da velocidade com água.
@export_range(0.0, 1.0) var dry_growth_factor: float = 0.5
## Valores por servidor: multiplicam o crescimento e as chances de semente.
@export var garden_growth_mult: float = 1.0
@export var seed_chance_mult: float = 1.0

@export_group("Flores")
@export_range(0.0, 1.0) var flower_seed_chance: float = 0.5
## Depois de tantas falhas seguidas do mesmo jogador, a flor seguinte dá semente.
@export var flower_pity: int = 2
## Cor da flor -> semente.
@export var flower_seeds: Dictionary[StringName, ItemData] = {}
## Cor da flor -> {id da zona (ou "rest" = resto do mapa): quantas}.
@export var flower_spawns: Dictionary = {}

@export_group("Frutas")
@export_range(0.0, 1.0) var fruit_seed_chance: float = 0.08
## Id da fruta silvestre -> semente.
@export var fruit_seeds: Dictionary[StringName, ItemData] = {}
## Frutas com chance própria (a laranja). As outras usam `fruit_seed_chance`.
@export var fruit_seed_chances: Dictionary[StringName, float] = {}

static var _default: GardenConfig


static func get_default() -> GardenConfig:
	if _default == null:
		_default = load(PATH) as GardenConfig
	return _default


func get_fruit_seed_chance(fruit_id: StringName) -> float:
	return fruit_seed_chances.get(fruit_id, fruit_seed_chance)


func get_crop(crop_id: StringName) -> CropData:
	for crop in crops:
		if crop != null and crop.id == crop_id:
			return crop
	return null


## A cultura que esta semente planta, ou null.
func get_crop_for_seed(seed_id: StringName) -> CropData:
	for crop in crops:
		if crop != null and crop.seed_item.id == seed_id:
			return crop
	return null
