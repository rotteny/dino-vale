class_name ZoneData
extends Resource
## Uma zona do mapa: um círculo com dinos selvagens e recursos próprios. Só dados; quem lê
## são o terreno, o espalhador de recursos e a população selvagem.

@export var id: StringName = &""
@export var name_key: String = ""
## Centro no plano do chão (x, z), em metros, com o ponto de início em (0, 0).
@export var center: Vector2 = Vector2.ZERO
@export var radius: float = 40.0
@export var spawns: Array[ZoneSpawn] = []
## Maior perigo (`DinoSpecies.danger`) que pode nascer aqui: zona fácil não recebe predador forte.
@export_range(1, 5) var max_danger: int = 5
## Recursos espalhados dentro da zona.
@export var trees: int = 0
@export var rocks: int = 0
@export var bushes: int = 0
## Zona sem árvore nem rocha (planície do Bronto): nada nasce nela, nem no resto do mapa.
@export var keep_clear: bool = false
## O relevo some dentro dela (chão plano para construir ou para bicho grande).
@export var flat: bool = false
## Os recursos abertos se juntam em montes também aqui dentro (ResourceClumps).
@export var clumped: bool = false
## Calor somado ao ambiente dentro da zona (negativo esfria): gancho para neve e deserto.
@export var ambient_heat: float = 0.0
## Os recursos desta zona vêm da cena (a clareira inicial): o chão fica reservado, sem
## pedregulho nem veio. Os dinos nascem pela população, como nas outras.
@export var scene_seeded: bool = false
## Quanto o chão da zona puxa para terra e para cascalho (0 a 1), só visual.
@export_range(0.0, 1.0) var ground_dirt: float = 0.0
@export_range(0.0, 1.0) var ground_gravel: float = 0.0


func contains(point: Vector3, margin: float = 0.0) -> bool:
	return Vector2(point.x, point.z).distance_to(center) <= radius + margin


## A zona mantém esta espécie?
func get_spawn(species_id_wanted: StringName) -> ZoneSpawn:
	for entry in spawns:
		if entry.species_id == species_id_wanted:
			return entry
	return null
