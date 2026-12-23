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
## A zona fica livre de pedregulho por causa desta espécie. Falso para espécie que entrou numa
## zona depois: reservar o chão mudaria os pedregulhos (e o que se desvia deles) de um save antigo.
@export var reserves_ground: bool = true
## Em zona semeada pela cena (a clareira), esta espécie não está na cena: a população a semeia.
@export var seeded_by_population: bool = false
## Inclinação máxima do chão onde o bando nasce, em graus (90 = qualquer uma).
@export_range(0.0, 90.0) var max_slope: float = 90.0
