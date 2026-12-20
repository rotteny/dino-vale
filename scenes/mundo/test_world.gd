extends Node3D
## Mundo de teste do protótipo cinza: chão, rampas, árvores e pedras.

## Abaixo dessa altura o jogador caiu para fora do mapa e volta ao início.
const FALL_LIMIT_Y: float = -20.0

@onready var _player: Player = $Player
@onready var _player_hud: PlayerHud = $PlayerHud
@onready var _spawn_point: Marker3D = $SpawnPoint
@onready var _structures: Node3D = $Structures


func _ready() -> void:
	_player_hud.bind_player(_player)
	_player.builder.structure_built.connect(_on_structure_built)
	_player.dart_thrower.dart_thrown.connect(_on_dart_thrown)
	_player.health.died.connect(_on_player_died)
	_respawn_player()


func _physics_process(_delta: float) -> void:
	if _player.global_position.y < FALL_LIMIT_Y:
		_respawn_player()


func _respawn_player() -> void:
	_player.rider.dismount()
	_player.velocity = Vector3.ZERO
	_player.global_position = _spawn_point.global_position


func _on_structure_built(scene: PackedScene, at: Vector3) -> void:
	var structure := scene.instantiate() as Node3D
	_structures.add_child(structure)
	structure.global_position = at


func _on_dart_thrown(scene: PackedScene, from: Vector3, direction: Vector3) -> void:
	var dart := scene.instantiate() as Dart
	add_child(dart)
	dart.global_position = from
	dart.launch(_player, direction)


## No protótipo, morrer só leva de volta ao início, com a vida cheia.
func _on_player_died() -> void:
	_player.health.reset(_player.health.max_health)
	_respawn_player()
