class_name BowShooter
extends Node3D
## Dispara flechas com o arco equipado, na direção da mira.
##
## O MeleeAttack chama `shoot` quando o botão de ataque é apertado com o arco na mão.
## O dono do jogador gasta o Vigor e pede; quem hospeda confere o arco, a munição e a
## recarga, gasta 1 flecha e avisa o mundo, que cria a flecha em voo.
## Não dispara montado nem com a interface aberta.

signal arrow_shot(scene: PackedScene, ammo: ItemData, from: Vector3, direction: Vector3)
## Emitido quando não deu para disparar, com a chave do texto do motivo.
signal shoot_failed(reason_key: String)

@export var player: Player
@export var arrow_scene: PackedScene
## Segundos entre um disparo e outro.
@export var cooldown: float = 1.0
## Vigor gasto por disparo.
@export var stamina_cost: float = 6.0

var _cooldown_left: float = 0.0
## Contado por quem hospeda, para ninguém disparar mais rápido que o permitido.
var _server_cooldown_left: float = 0.0


func _ready() -> void:
	set_physics_process(is_multiplayer_authority() or multiplayer.is_server())


func _physics_process(delta: float) -> void:
	_cooldown_left -= delta
	_server_cooldown_left -= delta


## Roda no dono do jogador.
func shoot() -> void:
	if _cooldown_left > 0.0 or player.rider.is_mounted() or player.is_ui_busy():
		return
	var ammo := player.hotbar.get_active_ammo()
	if ammo == null:
		shoot_failed.emit("NOTICE_NO_ARROWS")
		return
	if not player.stamina.spend_stamina(stamina_cost):
		return
	_cooldown_left = cooldown
	var direction := player.get_aim_direction(global_position)
	player.face(direction)
	_request_shot.rpc_id(1, direction, ammo.id)


@rpc("authority", "call_local", "reliable")
func _request_shot(direction: Vector3, ammo_id: StringName) -> void:
	if not multiplayer.is_server() or player.is_dead() or _server_cooldown_left > 0.0 or not direction.is_finite():
		return
	# Quem hospeda decide pelo que ele mesmo sabe: arco na mão, a pé, munição de verdade.
	var bow := player.hotbar.get_equipped_tool()
	if bow == null or bow.tool_kind != &"bow" or player.rider.is_mounted():
		return
	var ammo := Catalog.find_item(ammo_id)
	if ammo == null or not ammo.is_ammo_for(bow) or direction.is_zero_approx():
		return
	if not player.inventory.spend({ammo: 1}):
		return
	# A folga evita recusar um pedido legítimo que a rede entregou adiantado.
	_server_cooldown_left = cooldown * 0.8
	direction = direction.normalized()
	arrow_shot.emit(arrow_scene, ammo, global_position + direction * 0.5, direction)
