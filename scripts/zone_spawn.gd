class_name ZoneSpawn
extends Resource
## Uma espécie selvagem de uma zona: quantos vivem lá e em que faixa de nível nascem.

@export var species_id: StringName = &""
## População alvo: quantos selvagens desta espécie a zona mantém (vivos mais vagas esperando).
@export_range(0, 64) var target: int = 1
@export_range(1, 30) var level_min: int = 1
@export_range(1, 30) var level_max: int = 10
