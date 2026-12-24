class_name Arrow
extends Node3D
## Flecha em voo. Ao acertar um dino, causa o dano e/ou o torpor do item de munição.
##
## A cada passo, lança um raio do ponto antigo ao novo. Assim um objeto rápido
## não atravessa o alvo entre um passo e outro.
##
## Todos os computadores calculam o mesmo voo. O efeito e o fim da flecha são
## decididos por quem hospeda. Flecha que bate no cenário avisa por `missed`,
## e o mundo decide se ela vira um item no chão.

## Emitido só em quem hospeda, quando a flecha bate em algo que não é um dino.
signal missed(item: ItemData, at: Vector3)

## Camadas "world", "dino" e "structure" (o teto não pára a flecha).
const HIT_MASK: int = 169

@export var speed: float = 30.0
## Até esta distância a flecha voa reta: acerta onde a mira está. Sem isso ela caía 1,7 m aos
## 25 m (4 m aos 40 m) e batia no chão antes do dino.
@export var flat_range: float = 45.0
## Queda da flecha depois disso, em metros por segundo ao quadrado.
@export var drop: float = 5.0
@export var lifetime: float = 4.0

## A munição que esta flecha é (dá o dano, o torpor e a forma).
var item: ItemData

var _velocity: Vector3
var _travelled: float = 0.0
var _shooter: Player
## A montaria de quem atirou: a flecha passa por ela.
var _mount: Dino

@onready var _mesh: MeshInstance3D = $Mesh


func _ready() -> void:
	if item:
		_mesh.mesh = item.world_mesh
	look_at(global_position + _velocity, _up_for(_velocity))


func _physics_process(delta: float) -> void:
	lifetime -= delta
	if lifetime <= 0.0:
		_finish()
		return
	if _travelled > flat_range:
		_velocity += Vector3.DOWN * drop * delta
	var next := global_position + _velocity * delta
	_travelled += _velocity.length() * delta
	DinoHurtbox.follow_near(get_tree(), global_position, next)
	var query := PhysicsRayQueryParameters3D.create(global_position, next, HIT_MASK)
	query.exclude = _get_mount_rids()
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	hit = _closer_hurtbox_hit(global_position, next, hit)
	if hit.is_empty():
		look_at(next, _up_for(_velocity))
		global_position = next
		return
	if multiplayer.is_server():
		if hit.collider is Dino:
			_hit_dino(hit.collider as Dino, hit.position)
		else:
			missed.emit(item, hit.position)
	_finish()


## Os gigantes em pé têm uma área à parte (pescoço e traseiro). Vale o que a flecha tocar antes.
func _closer_hurtbox_hit(from: Vector3, to: Vector3, hit: Dictionary) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, Dino.HURTBOX_LAYER)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	query.exclude = _get_mount_rids()
	var area_hit := get_world_3d().direct_space_state.intersect_ray(query)
	if area_hit.is_empty():
		return hit
	if not hit.is_empty() and from.distance_squared_to(hit.position) <= from.distance_squared_to(area_hit.position):
		return hit
	return {"collider": (area_hit.collider as Node).get_parent(), "position": area_hit.position}


## O corpo e a área de flecha da própria montaria (vazio se atirou a pé).
func _get_mount_rids() -> Array[RID]:
	var rids: Array[RID] = []
	if is_instance_valid(_mount):
		rids.append(_mount.get_rid())
		var area := _mount.get_node_or_null(^"Hurtbox") as Area3D
		if area != null:
			rids.append(area.get_rid())
	return rids


## Dano e torpor do item. Dino domado não é ferido por engano.
func _hit_dino(dino: Dino, point: Vector3) -> void:
	if not is_instance_valid(_shooter) or item == null or dino.taming.is_tamed():
		return
	if item.ammo_damage > 0.0:
		# Um passo para trás no voo, para o efeito não nascer dentro do corpo.
		dino.health.take_damage(item.ammo_damage, _shooter, point - _velocity.normalized() * 0.15)
	if item.ammo_torpor > 0.0:
		dino.receive_torpor(item.ammo_torpor, _shooter)


## Eixo "para cima" do look_at: o mundial, ou outro quando a flecha voa quase na vertical.
func _up_for(direction: Vector3) -> Vector3:
	return Vector3.UP if absf(direction.normalized().y) < 0.99 else Vector3.RIGHT


## Nos outros computadores só some da vista; quem hospeda é que apaga.
func _finish() -> void:
	if multiplayer.is_server():
		queue_free()
	else:
		visible = false
		set_physics_process(false)


## Chamado antes de a flecha entrar no mundo.
func launch(shooter: Player, direction: Vector3, ammo: ItemData, mount: Dino = null) -> void:
	_shooter = shooter
	_mount = mount
	item = ammo
	_velocity = direction * speed
