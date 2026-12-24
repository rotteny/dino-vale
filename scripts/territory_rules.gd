class_name TerritoryRules
extends RefCounted
## Espaço pessoal do selvagem territorial (Therizino): quem conta como intruso. Jogador a pé e
## carnívoro (menos os de `territorial_ignores`) contam; herbívoro, quem está montado (a montaria
## responde por ele), morto e nocauteado não. Spec: docs/specs/therizino.md, seção 3.


## Este ser é um intruso para a espécie `species`, a qualquer distância?
static func is_intruder(species: DinoSpecies, being: Node3D) -> bool:
	if Health.of(being).is_dead():
		return false
	if being is Player:
		return not (being as Player).rider.is_mounted()
	var dino := being as Dino
	return (
		dino != null and dino.species != species and dino.species.diet == &"carnivore"
		and not species.territorial_ignores.has(dino.species.id) and not dino.is_helpless()
	)


## É intruso e está dentro do raio de `owner`?
static func is_inside(owner: Dino, being: Node3D) -> bool:
	return (
		owner.global_position.distance_to(being.global_position) <= owner.species.territorial_range
		and is_intruder(owner.species, being)
	)


## O intruso mais perto dentro do raio de `owner`, ou null.
static func find_intruder(owner: Dino) -> Node3D:
	var nearest: Node3D = null
	var nearest_distance := INF
	for being: Node3D in owner.get_tree().get_nodes_in_group(Dino.BEINGS_GROUP):
		var distance := owner.global_position.distance_to(being.global_position)
		if being != owner and distance < nearest_distance and is_inside(owner, being):
			nearest = being
			nearest_distance = distance
	return nearest
