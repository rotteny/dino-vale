class_name ZoneSpawn
extends Resource
## Uma espécie selvagem de uma zona: quantos bandos vivem lá e em que faixa de nível nascem.
## O tamanho de cada bando é da espécie (DinoSpecies).

@export var species_id: StringName = &""
## Faixa da quantidade de bandos que a zona mantém. Cada mundo sorteia um número uma vez e
## guarda no save (bandos com alguém mais vagas esperando).
@export_range(0, 64) var herds_min: int = 1
@export_range(0, 64) var herds_max: int = 1
@export_range(1, 30) var level_min: int = 1
@export_range(1, 30) var level_max: int = 10
