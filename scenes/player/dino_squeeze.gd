class_name DinoSqueeze
extends Node
## Saída para quem está cercado por dinos pequenos (Comp, dodô, filhotes): andando contra um deles,
## o jogador passa e o empurra para o lado. Parado, o corpo continua sólido, e dino grande não cede.
##
## O movimento é do dono do personagem, então é ele que ignora a colisão; a posição do dino é do
## host, então o empurrão vai por RPC.

## Folga, além do encontro dos corpos, que o host aceita num pedido de empurrão (atraso da rede).
const HOST_SLACK: float = 1.0

var _player: Player
var _radius: float = 0.0
## Dinos com quem a colisão está desligada até os corpos se separarem.
var _passing: Array[Dino] = []
## No host: último passo de física em que cada dino foi empurrado por este jogador.
var _pushed_frame: Dictionary[int, int] = {}


## Chame antes de add_child().
func setup(player: Player, radius: float) -> void:
	name = "DinoSqueeze"
	_player = player
	_radius = radius
	set_multiplayer_authority(player.get_multiplayer_authority())


## Só no dono, depois do move_and_slide a pé. `direction`: para onde o jogador quer andar.
func tick(direction: Vector3, delta: float) -> void:
	if not direction.is_zero_approx():
		_let_through_blockers()
	for index: int in range(_passing.size() - 1, -1, -1):
		var dino: Dino = _passing[index]
		if not is_instance_valid(dino):
			_passing.remove_at(index)
		elif not dino.is_pushable() or dino.is_clear_of(_player.global_position, _radius):
			_player.remove_collision_exception_with(dino)
			_passing.remove_at(index)
		elif multiplayer.is_server():
			dino.shove(_player.global_position, delta)
		else:
			_request_shove.rpc_id(1, dino.get_path())


func is_passing(dino: Dino) -> bool:
	return dino in _passing


func _let_through_blockers() -> void:
	for index: int in _player.get_slide_collision_count():
		var collision := _player.get_slide_collision(index)
		for body: int in collision.get_collision_count():
			var dino := collision.get_collider(body) as Dino
			if dino != null and not dino in _passing and dino.is_pushable():
				_player.add_collision_exception_with(dino)
				_passing.append(dino)


## No host. Dado de cliente: só empurra dino pequeno encostado nele, uma vez por passo.
@rpc("authority", "call_remote", "unreliable")
func _request_shove(path: NodePath) -> void:
	if not multiplayer.is_server():
		return
	var dino := get_node_or_null(path) as Dino
	if dino == null or not dino.is_pushable() or dino.is_clear_of(_player.global_position, _radius + HOST_SLACK):
		return
	var frame := Engine.get_physics_frames()
	if _pushed_frame.get(dino.get_instance_id(), -1) == frame:
		return
	_pushed_frame[dino.get_instance_id()] = frame
	dino.shove(_player.global_position, 1.0 / Engine.physics_ticks_per_second)
