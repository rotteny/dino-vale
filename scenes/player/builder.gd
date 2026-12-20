class_name Builder
extends Node3D
## Constrói receitas na frente do jogador. Por enquanto só a fogueira.
##
## Ele confere o lugar, gasta os itens e avisa. Quem coloca a construção no
## mundo é o próprio mundo, que no co-op será controlado por quem hospeda.

signal structure_built(scene: PackedScene, at: Vector3)
## Emitido quando não deu para construir, com a chave do texto do motivo.
signal build_failed(reason_key: String)

## Camada de física "world".
const WORLD_MASK: int = 1
## Camadas "world" e "dino": o que impede uma construção.
const OBSTACLE_MASK: int = 9

@export var player: Player
@export var campfire_recipe: RecipeData
## Distância do jogador até a construção, em metros.
@export var build_distance: float = 1.6
## Raio livre necessário em volta da construção.
@export var clearance: float = 0.5


func _ready() -> void:
	if not is_multiplayer_authority():
		set_process_unhandled_input(false)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("build_campfire"):
		build(campfire_recipe)


func build(recipe: RecipeData) -> void:
	if not player.inventory.has_items(recipe.ingredients):
		build_failed.emit("NOTICE_MISSING_ITEMS")
		return
	var spot := global_position + player.get_facing() * build_distance
	var ground := _find_ground(spot)
	if ground.is_empty() or not _is_clear(ground.position):
		build_failed.emit("NOTICE_NO_SPACE")
		return
	player.inventory.spend(recipe.ingredients)
	structure_built.emit(recipe.result_scene, ground.position)


## Lança um raio para baixo e devolve o ponto do chão, ou vazio se não houver.
func _find_ground(spot: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(
		spot + Vector3.UP, spot + Vector3.DOWN, WORLD_MASK
	)
	return get_world_3d().direct_space_state.intersect_ray(query)


func _is_clear(ground: Vector3) -> bool:
	var shape := SphereShape3D.new()
	shape.radius = clearance
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	# Um pouco acima do chão, para o próprio chão não contar como obstáculo.
	query.transform.origin = ground + Vector3.UP * (clearance + 0.1)
	query.collision_mask = OBSTACLE_MASK
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()
