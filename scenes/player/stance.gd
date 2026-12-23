class_name Stance
extends Node
## O botão direito (ação `aim_guard`): mira em primeira pessoa ou ergue o escudo, só enquanto
## está pressionado.
##
## Prioridade, decidida no aperto:
## 1. instalando uma peça: o botão cancela (o Builder engole o evento antes de chegar aqui,
##    então o mesmo aperto não ergue escudo nem mira);
## 2. arma de disparo na mão (arco, hoje): mira;
## 3. escudo valendo na mão esquerda: ergue;
## 4. senão, nada. Montado se mira (o arco atira da sela), mas não se ergue o escudo.
##
## Soltar o botão, trocar de item, montar, desmontar, morrer, abrir um painel ou perder o foco da janela
## saem da mira. Depois de sair por outro motivo que não soltar o botão, só um novo aperto volta.
## Só existe no computador do dono; quem confere o escudo é o host (Equipment).

## A mira (primeira pessoa) começou ou terminou.
signal aiming_changed(on: bool)

enum Mode { NONE, AIM, GUARD }

## Segundos entre uma tentativa e outra de erguer o escudo com o botão ainda pressionado
## (o host pode recusar por falta de Vigor).
const RETRY_SECONDS: float = 0.25

@export var player: Player

var _mode: Mode = Mode.NONE
var _aim_item: StringName = &""
var _retry_left: float = 0.0


func _ready() -> void:
	if not is_multiplayer_authority():
		set_process_unhandled_input(false)
		set_physics_process(false)
		return
	player.died.connect(release)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"aim_guard"):
		_press()
	elif event.is_action_released(&"aim_guard"):
		release()


func _physics_process(delta: float) -> void:
	if _mode == Mode.NONE:
		return
	# Soltou (o evento pode ter sido engolido por um painel), abriu painel...
	# Montar e desmontar também saem (o Player liga os sinais da montaria a `release`).
	if not Input.is_action_pressed(&"aim_guard") or player.is_ui_busy():
		release()
		return
	if _mode == Mode.AIM:
		if player.hotbar.equipped_id != _aim_item or not _has_ranged_weapon():
			release()
		return
	if player.rider.is_mounted() or not player.equipment.is_shield_active():
		release()
		return
	_keep_guard(delta)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		release()


func get_mode() -> Mode:
	return _mode


func is_aiming() -> bool:
	return _mode == Mode.AIM


func is_guarding() -> bool:
	return _mode == Mode.GUARD


## Sai da mira ou baixa o escudo (se estavam ativos).
func release() -> void:
	var old := _mode
	_mode = Mode.NONE
	if old == Mode.AIM:
		player.set_aiming(false)
		aiming_changed.emit(false)
	elif old == Mode.GUARD:
		player.equipment.request_block(false)


func _press() -> void:
	if _mode != Mode.NONE or player.is_ui_busy():
		return
	if _has_ranged_weapon():
		_mode = Mode.AIM
		_aim_item = player.hotbar.equipped_id
		player.set_aiming(true)
		aiming_changed.emit(true)
	elif not player.rider.is_mounted() and player.equipment.is_shield_active():
		_mode = Mode.GUARD
		_retry_left = RETRY_SECONDS
		if player.stamina.can_sprint():
			player.equipment.request_block(true)
		else:
			player.equipment.notice.emit("NOTICE_EQUIP_NO_STAMINA_BLOCK", "")


## Arma de disparo na mão (aceita munição): arco hoje; besta, rifle e pistola depois.
func _has_ranged_weapon() -> bool:
	var weapon := player.hotbar.get_equipped_tool()
	return weapon != null and weapon.accepts_ammo != &""


## Escudo pedido mas ainda não erguido (o host recusou por Vigor ou a rede demorou): tenta de novo.
func _keep_guard(delta: float) -> void:
	if player.equipment.is_blocking:
		return
	_retry_left -= delta
	if _retry_left <= 0.0 and player.stamina.can_sprint():
		_retry_left = RETRY_SECONDS
		player.equipment.request_block(true)
