class_name Dart
extends Node3D
## Dardo sonífero em voo. Ao acertar um dino, aumenta o torpor dele.
##
## A cada passo, lança um raio do ponto antigo ao novo. Assim um objeto rápido
## não atravessa o alvo entre um passo e outro.
##
## Todos os computadores calculam o mesmo voo. O efeito e o fim do dardo são
## decididos por quem hospeda.

## Camadas "world" e "dino".
const HIT_MASK: int = 9

@export var speed: float = 30.0
## Queda do dardo, em metros por segundo ao quadrado.
@export var drop: float = 5.0
@export var torpor: float = 25.0
@export var lifetime: float = 4.0

var _velocity: Vector3
var _thrower: Player


func _ready() -> void:
	look_at(global_position + _velocity)


func _physics_process(delta: float) -> void:
	lifetime -= delta
	if lifetime <= 0.0:
		_finish()
		return
	_velocity += Vector3.DOWN * drop * delta
	var next := global_position + _velocity * delta
	var query := PhysicsRayQueryParameters3D.create(global_position, next, HIT_MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		look_at(next)
		global_position = next
		return
	if multiplayer.is_server() and hit.collider is Dino and is_instance_valid(_thrower):
		(hit.collider as Dino).receive_dart(torpor, _thrower)
	_finish()


## Nos outros computadores só some da vista; quem hospeda é que apaga.
func _finish() -> void:
	if multiplayer.is_server():
		queue_free()
	else:
		visible = false
		set_physics_process(false)


## Chamado antes de o dardo entrar no mundo.
func launch(thrower: Player, direction: Vector3) -> void:
	_thrower = thrower
	_velocity = direction * speed
