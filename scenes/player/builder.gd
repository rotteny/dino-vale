class_name Builder
extends Node3D
## Constrói receitas na frente do jogador: fogueira, comedouro, serraria, galinheiro e panela.
##
## O dono do jogador confere antes, para avisar na hora, e pede. Quem hospeda
## confere de novo, gasta os itens e avisa o mundo, que coloca a construção.

signal structure_built(scene: PackedScene, at: Vector3)
## Emitido quando não deu para construir, com a chave do texto do motivo.
signal build_failed(reason_key: String)

## Camada de física "world".
const WORLD_MASK: int = 1
## Camadas "world" e "dino": o que impede uma construção.
const OBSTACLE_MASK: int = 9

@export var player: Player
@export var campfire_recipe: RecipeData
@export var feeder_recipe: RecipeData
@export var sawmill_recipe: RecipeData
@export var henhouse_recipe: RecipeData
@export var cooking_pot_recipe: RecipeData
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
	elif event.is_action_pressed("build_feeder"):
		build(feeder_recipe)
	elif event.is_action_pressed("build_sawmill"):
		build(sawmill_recipe)
	elif event.is_action_pressed("build_henhouse"):
		build(henhouse_recipe)
	elif event.is_action_pressed("build_cooking_pot"):
		build(cooking_pot_recipe)


func build_campfire() -> void:
	build(campfire_recipe)


func build(recipe: RecipeData) -> void:
	if not player.inventory.has_items(recipe.ingredients):
		build_failed.emit("NOTICE_MISSING_ITEMS")
	elif _find_free_ground(player.get_facing()).is_empty():
		build_failed.emit("NOTICE_NO_SPACE")
	else:
		_request_build.rpc_id(1, _get_recipes().find(recipe), player.get_facing())


@rpc("authority", "call_local", "reliable")
func _request_build(index: int, facing: Vector3) -> void:
	var recipes := _get_recipes()
	if not multiplayer.is_server() or not facing.is_finite() or index < 0 or index >= recipes.size():
		return
	var recipe := recipes[index]
	var ground := _find_free_ground(facing.normalized())
	if not ground.is_empty() and player.inventory.spend(recipe.ingredients):
		structure_built.emit(recipe.result_scene, ground.position)


## A ordem desta lista é o número que viaja pela rede no pedido.
func _get_recipes() -> Array[RecipeData]:
	return [campfire_recipe, feeder_recipe, sawmill_recipe, henhouse_recipe, cooking_pot_recipe]


## O chão à frente do jogador, ou vazio se não couber uma construção ali.
func _find_free_ground(facing: Vector3) -> Dictionary:
	var ground := _find_ground(global_position + facing * build_distance)
	# O corpo de um dino é chão para pisar, mas não para construir.
	if ground.is_empty() or ground.collider is Dino or not _is_clear(ground.position):
		return {}
	return ground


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
