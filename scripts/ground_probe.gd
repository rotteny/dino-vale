class_name GroundProbe
extends RefCounted
## Sonda o chão com consultas de física: onde fica o piso, se um ponto está dentro de
## algo sólido e se cabe um corpo de pé. Serve ao renascimento aleatório e à sacolinha
## de pertences. Só consulta; não mexe em nada.

## Camadas "world", "resource" (árvore, rocha), "structure" e "deck" (teto de madeira): o que é
## chão ou parede.
const SOLID_MASK: int = 1 | 16 | 32 | 128
## Camadas "world", "player", "dino", "resource", "structure" e "roof": o que ocupa o espaço.
const BODY_MASK: int = 1 | 2 | 8 | 16 | 32 | 64 | 128
## Camadas "dino", "resource", "structure" e "roof": chão que não vale para renascer.
const NOT_NATURAL_MASK: int = 8 | 16 | 32 | 64 | 128
## Quanto acima do ponto a sonda começa, e quanto desce no máximo, em metros.
const START_ABOVE: float = 1.0
const MAX_DROP: float = 60.0
## Inclinação mínima do chão para renascer (componente Y da normal): nada de rampa.
const MIN_NORMAL_Y: float = 0.97
## Corpo de pé do jogador, para ver se cabe.
const BODY_RADIUS: float = 0.45
const BODY_HEIGHT: float = 1.8
## Folga do corpo acima do chão, para o piso em si não contar como colisão.
const BODY_LIFT: float = 0.1


## O chão logo abaixo de `at` (sólido de qualquer tipo, menos dino). Vazio se não há.
static func find_floor(space: PhysicsDirectSpaceState3D, at: Vector3, above: float = START_ABOVE) -> Dictionary:
	if space == null or not at.is_finite():
		return {}
	var from := at + Vector3.UP * above
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * (MAX_DROP + above), SOLID_MASK)
	return space.intersect_ray(query)


## O ponto está dentro de algo sólido (rocha, parede, terreno)?
static func is_inside_solid(space: PhysicsDirectSpaceState3D, point: Vector3) -> bool:
	var query := PhysicsPointQueryParameters3D.new()
	query.position = point
	query.collision_mask = SOLID_MASK
	return not space.intersect_point(query, 1).is_empty()


## Cabe um jogador de pé com os pés em `feet`, sem tocar em nada?
static func fits_body(space: PhysicsDirectSpaceState3D, feet: Vector3) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = BODY_RADIUS
	shape.height = BODY_HEIGHT
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP * (BODY_LIFT + BODY_HEIGHT / 2.0))
	query.collision_mask = BODY_MASK
	return space.intersect_shape(query, 1).is_empty()


## Chão natural livre em (x, z) perto de `around_y`: o terreno plano, sem rampa, construção,
## árvore, rocha nem dino, com espaço para o corpo. Devolve o ponto dos pés, ou um
## vetor não finito se o lugar não serve.
static func find_free_ground(space: PhysicsDirectSpaceState3D, around: Vector3) -> Vector3:
	var invalid := Vector3(INF, INF, INF)
	var query := PhysicsRayQueryParameters3D.create(
		around + Vector3.UP * MAX_DROP, around + Vector3.DOWN * MAX_DROP, SOLID_MASK | 8 | 64
	)
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return invalid
	var collider := hit.collider as CollisionObject3D
	if collider == null or (collider.collision_layer & NOT_NATURAL_MASK) != 0:
		return invalid
	if (hit.normal as Vector3).y < MIN_NORMAL_Y:
		return invalid
	var feet: Vector3 = hit.position
	return feet if fits_body(space, feet) else invalid


## Onde a sacolinha pousa: o chão sob a morte. Se o ponto está dentro de algo sólido, ou
## não há chão (buraco, fora do mapa), tenta em anéis ao redor e, no fim, usa `fallback`.
static func find_bag_spot(space: PhysicsDirectSpaceState3D, at: Vector3, fallback: Vector3) -> Vector3:
	var direct := _try_bag_spot(space, at)
	if direct.is_finite():
		return direct
	for ring in range(1, 6):
		for step in 8:
			var offset := Vector3(1.5 * ring, 0.0, 0.0).rotated(Vector3.UP, step * TAU / 8.0)
			var spot := _try_bag_spot(space, at + offset)
			if spot.is_finite():
				return spot
	return fallback


static func _try_bag_spot(space: PhysicsDirectSpaceState3D, at: Vector3) -> Vector3:
	var invalid := Vector3(INF, INF, INF)
	if not at.is_finite() or is_inside_solid(space, at + Vector3.UP * START_ABOVE):
		return invalid
	var hit := find_floor(space, at)
	if hit.is_empty():
		return invalid
	var spot: Vector3 = hit.position
	# Em cima de uma árvore ou rocha alta não dá para pegar: só vale chão de gente.
	if is_inside_solid(space, spot + Vector3.UP * 0.1):
		return invalid
	return spot
