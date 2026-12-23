class_name Nest
extends Node3D
## Ninho selvagem com um ovo (docs/specs/ovo-selvagem.md). Enquanto está aqui a mãe cuida:
## o ovo não envelhece, não choca e não perde integridade. Quem conta o tempo e apaga o
## ninho é o NestManager, só no host; os outros computadores veem só a espécie e o lugar.

var species_id: StringName
## Só no host: zona (chave do limite), genes do ovo (têm o potencial, nunca vão pela rede),
## segundos que faltam para o ninho sumir, a mãe e o bando dela.
var zone_id: StringName
var genes: DinoGenes
var left: float = 0.0
var mother: Dino
var herd: Herd


func _ready() -> void:
	if not Catalog.has_species(species_id):
		return
	NestMesh.build(self, Catalog.get_species(species_id).egg_color)


func get_key() -> String:
	return NestRules.key_of(zone_id, species_id)


## Só no host: a mãe passeia perto do ninho e o bando dela o usa como centro.
func bind_mother(dino: Dino, radius: float) -> void:
	mother = dino
	dino.nest_spot = global_position
	dino.nest_radius = radius
	herd = dino.herd
	if herd != null:
		herd.nest_spot = global_position


## Só no host: o ninho sumiu, a mãe e o bando voltam ao normal.
func release_mother() -> void:
	if is_instance_valid(mother):
		mother.nest_spot = Vector3.INF
	if herd != null:
		herd.nest_spot = Vector3.INF
	mother = null
	herd = null
