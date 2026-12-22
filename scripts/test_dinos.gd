class_name TestDinos
extends RefCounted
## Mundo de teste: põe perto do jogador um dino adulto de cada espécie, já domado por ele,
## com sela (quem tem) e na ordem "ficar". Serve só para experimentar sem domar um por um.
##
## A lista sai do Catalog: espécie nova entra aqui sozinha.

const LEVEL: int = 15
## Os dinos procuram lugar em anéis em volta do jogador, do mais perto ao mais longe.
const FIRST_RING: float = 6.0
const RING_STEP: float = 2.0
const RINGS: int = 8
const SPOTS_PER_RING: int = 16
## Folga entre um corpo e outro, em metros.
const GAP: float = 0.6
## Altura do teste de espaço livre: acima do chão, senão ele mesmo contaria como obstáculo.
const PROBE_HEIGHT: float = 1.6
const PROBE_LIFT: float = 0.3


## Só em quem hospeda. Espera a física conhecer o mapa antes de procurar espaço.
static func spawn_around(world: Node3D, player: Player) -> Array[Dino]:
	var tree := world.get_tree()
	var dinos: Array[Dino] = []
	for species in Catalog.SPECIES:
		# Espécie só selvagem não vem domada no mundo de teste.
		if not species.tameable:
			continue
		# Dois quadros: o dino anterior também já precisa ocupar o lugar dele.
		await tree.physics_frame
		await tree.physics_frame
		if not is_instance_valid(player) or not player.is_inside_tree():
			return dinos
		var spot := _find_spot(player, species.body_length * 0.5 + GAP)
		var dino := world.spawn_dino(species, LEVEL, Transform3D(Basis(), spot)) as Dino
		dino.taming.adopt(player.player_name)
		if species.saddle != null:
			dino.saddle_level = 1
		# A primeira ordem depois de "seguir" é "ficar".
		dino.change_order()
		dinos.append(dino)
	return dinos


static func _find_spot(player: Player, radius: float) -> Vector3:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = PROBE_HEIGHT
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	var center := player.global_position
	var space := player.get_world_3d().direct_space_state
	for ring in RINGS:
		var distance := FIRST_RING + ring * RING_STEP
		for i in SPOTS_PER_RING:
			var spot := center + Vector3.FORWARD.rotated(Vector3.UP, i * TAU / SPOTS_PER_RING) * distance
			query.transform = Transform3D(Basis(), spot + Vector3.UP * (PROBE_LIFT + PROBE_HEIGHT * 0.5))
			if space.intersect_shape(query, 1).is_empty():
				return spot
	push_warning("Mundo de teste: sem espaço livre perto do jogador.")
	return center + Vector3.FORWARD * FIRST_RING
