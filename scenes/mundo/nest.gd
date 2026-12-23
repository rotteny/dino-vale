class_name Nest
extends Node3D
## Ninho selvagem com um ovo (docs/specs/ovo-selvagem.md). Enquanto está aqui a mãe cuida:
## o ovo não envelhece, não choca e não perde integridade. Quem conta o tempo e apaga o
## ninho é o NestManager, só no host; os outros computadores veem só a espécie e o lugar.
## Pegar ([E]) transforma o ovo num ovo comum (bloco 90), novo e de quem pegou.

## Só no host: um jogador levou o ovo.
signal egg_taken(player: Player)

var species_id: StringName
## Só no host: zona (chave do limite), genes do ovo (têm o potencial, nunca vão pela rede),
## segundos que faltam para o ninho sumir, a mãe e o bando dela.
var zone_id: StringName
var genes: DinoGenes
var left: float = 0.0
var mother: Dino
var herd: Herd

var _is_taken: bool = false


func _ready() -> void:
	if not Catalog.has_species(species_id):
		return
	NestMesh.build(self, Catalog.get_species(species_id).egg_color)


func get_key() -> String:
	return NestRules.key_of(zone_id, species_id)


## Só quem hospeda: o ovo vai para o inventário com o relógio zerado e passa a ser de quem
## pegou. Só o primeiro pedido leva; sem espaço na mochila, o ninho fica como está.
func take_egg(player: Player) -> void:
	if _is_taken or is_queued_for_deletion() or genes == null or not is_multiplayer_authority():
		return
	var state := {
		"species": String(species_id),
		"genes": genes.to_dict(),
		"owner": player.player_name,
		"age": 0.0,
		"incubation": 0.0,
		"integrity": 100.0,
	}
	if player.inventory.add_egg(state):
		_is_taken = true
		egg_taken.emit(player)


## Só no host: a mãe passeia perto do ninho e o bando dela o usa como centro.
func bind_mother(dino: Dino, radius: float) -> void:
	mother = dino
	dino.nest_spot = global_position
	dino.nest_radius = radius
	dino.settle_on_nest()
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
