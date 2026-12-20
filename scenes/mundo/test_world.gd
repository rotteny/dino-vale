extends Node3D
## Mundo de teste do protótipo cinza: chão, rampas, árvores e pedras.

## Abaixo dessa altura o jogador caiu para fora do mapa e volta ao início.
const FALL_LIMIT_Y: float = -20.0

@onready var _player: Player = $Player
@onready var _player_hud: PlayerHud = $PlayerHud
@onready var _spawn_point: Marker3D = $SpawnPoint


func _ready() -> void:
	_player_hud.bind_stats(_player.stats)
	_respawn_player()


func _physics_process(_delta: float) -> void:
	if _player.global_position.y < FALL_LIMIT_Y:
		_respawn_player()


func _respawn_player() -> void:
	_player.velocity = Vector3.ZERO
	_player.global_position = _spawn_point.global_position
