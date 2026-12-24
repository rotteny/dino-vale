class_name Dismantler
extends Node
## Desmonta peças da grade (palha ou madeira): segurar [X] por 1 s olhando para a peça.
## Também conserta a peça ou o móvel ferido que está na mira: um toque em [Z] (ação "repair").
##
## O dono do jogador mira e conta o tempo; quem hospeda confere de novo (distância,
## o que a peça sustenta e se o kit cabe na carga) e devolve o kit inteiro. Qualquer
## jogador desmonta qualquer peça (sem dono), como decidido para o co-op.

## Emitido no dono quando a peça mirada muda (null = nenhuma).
signal target_changed(piece: Structure)
## Emitido no dono quando o móvel ferido na mira muda (null = nenhum).
signal furniture_target_changed(furniture: Durability)
## Emitido no dono quando o canteiro mirado muda (null = nenhum).
signal bed_target_changed(bed: GardenBed)
## Quanto do tempo de segurar já passou (0 a 1).
signal progress_changed(ratio: float)
## O pedido foi recusado, com a chave do texto do motivo (ou do aviso de sucesso).
signal dismantle_notice(notice_key: String)

## Quanto tempo segurar a tecla, em segundos.
const HOLD_SECONDS: float = 1.0
## Alcance da mira, em metros, do jogador até o ponto mirado.
const AIM_REACH: float = 4.5
## Distância máxima aceita por quem hospeda, do jogador ao centro da peça.
const MAX_REQUEST_DISTANCE: float = 7.0
## Comprimento do raio da mira: alcança o topo de um salão alto.
const RAISED_RAY: float = 30.0
## Camadas "structure" e "roof": o que a mira de desmontar acerta.
const PICK_MASK: int = 96

@export var player: Player

var _target: Structure
var _furniture: Durability
var _bed: GardenBed
var _held: float = 0.0
## Depois de pedir, só um novo aperto pede de novo.
var _spent: bool = false


func _ready() -> void:
	if not is_multiplayer_authority():
		set_physics_process(false)


func _physics_process(delta: float) -> void:
	var furniture := _pick_furniture()
	if furniture != _furniture:
		_furniture = furniture
		furniture_target_changed.emit(_furniture)
	# Móvel ferido na frente tapa a peça de trás.
	var piece: Structure = null if furniture != null else _pick()
	if piece != _target:
		_target = piece
		_reset_hold()
		target_changed.emit(_target)
	var bed: GardenBed = _pick_bed() if piece == null and furniture == null else null
	if bed != _bed:
		_bed = bed
		_reset_hold()
		bed_target_changed.emit(_bed)
	if _target != null and _target.is_damaged() and Input.is_action_just_pressed("repair"):
		_request_repair.rpc_id(1, _target.get_path(), _target.tier)
	if _furniture != null and Input.is_action_just_pressed("repair"):
		_request_repair.rpc_id(1, _furniture.get_path(), _furniture.tier)
	if not Input.is_action_pressed("dismantle"):
		_spent = false
	if (_target == null and _bed == null) or _spent or not Input.is_action_pressed("dismantle"):
		_reset_hold()
		return
	_held += delta
	progress_changed.emit(clampf(_held / HOLD_SECONDS, 0.0, 1.0))
	if _held >= HOLD_SECONDS:
		_spent = true
		if _target != null:
			_request_dismantle.rpc_id(1, _target.get_path(), _target.tier)
		else:
			_request_dismantle.rpc_id(1, _bed.get_path())
		_reset_hold()


func get_target() -> Structure:
	return _target


func get_furniture_target() -> Durability:
	return _furniture if is_instance_valid(_furniture) else null


## Quem hospeda confere tudo de novo: o pedido veio da rede e não é confiável.
@rpc("authority", "call_local", "reliable")
func _request_dismantle(piece_path: NodePath, expected_tier: int = -1) -> void:
	if not multiplayer.is_server() or player.is_dead():
		return
	var bed := get_node_or_null(piece_path) as GardenBed
	if bed != null:
		_dismantle_bed(bed)
		return
	var piece := get_node_or_null(piece_path) as Structure
	if piece == null or piece.is_queued_for_deletion() or not piece.is_in_group(StructureRules.GROUP):
		return
	if _distance_to(piece, piece.global_position) > MAX_REQUEST_DISTANCE:
		return
	# A peça melhorada fica com o MESMO nome (e caminho) da velha: quem mirou a de palha e
	# chega depois da melhoria não pode desmontar, sem querer, a de madeira que acabou de nascer.
	if expected_tier >= 0 and piece.tier != expected_tier:
		_report.rpc_id(get_multiplayer_authority(), "NOTICE_STRUCT_CHANGED")
		return
	if piece.is_under_attack():
		_report.rpc_id(get_multiplayer_authority(), "NOTICE_DISMANTLE_COMBAT")
		return
	# Vida cheia devolve o kit; peça ferida, 40% dos ingredientes (a mesma conta da melhoria).
	var refund := piece.get_refund()
	if refund.is_empty():
		return
	var reason := StructureRules.check_dismantle(get_tree(), piece)
	if reason.is_empty() and not player.inventory.has_room_after_exchange({}, refund):
		reason = "NOTICE_STRUCT_FULL"
	if not reason.is_empty():
		_report.rpc_id(get_multiplayer_authority(), reason)
		return
	# O que está instalado sobre a fundação quebra junto (sem devolver kit).
	var world := get_tree().get_first_node_in_group(Network.WORLD_GROUP)
	if world != null and world.has_method("break_items_on"):
		world.break_items_on(piece)
	for item in refund:
		player.inventory.add_item(item, refund[item])
	# Sai já: outro pedido para a mesma peça (desmontar ou melhorar) não a encontra mais.
	piece.release()
	_report.rpc_id(get_multiplayer_authority(), "NOTICE_STRUCT_DISMANTLED")


## Só quem hospeda: confere o pedido de reparo, cobra o material e devolve a vida toda.
@rpc("authority", "call_local", "reliable")
func _request_repair(piece_path: NodePath, expected_tier: int = -1) -> void:
	if not multiplayer.is_server() or player.is_dead() or player.rider.is_mounted():
		return
	var node := get_node_or_null(piece_path)
	if node is Durability:
		_repair_furniture(node as Durability)
		return
	var piece := node as Structure
	if piece == null or piece.is_queued_for_deletion() or not piece.is_in_group(StructureRules.GROUP):
		return
	if _distance_to(piece, piece.global_position) > MAX_REQUEST_DISTANCE:
		return
	if expected_tier >= 0 and piece.tier != expected_tier:
		_report.rpc_id(get_multiplayer_authority(), "NOTICE_STRUCT_CHANGED")
		return
	# Sem vida a peça já está caindo; inteira, não há o que cobrar.
	if piece.health <= 0.0:
		return
	var cost := piece.get_repair_cost()
	if cost.is_empty() or not _pay_repair(cost, piece.is_under_attack()):
		return
	piece.health = piece.max_health
	_report.rpc_id(get_multiplayer_authority(), "NOTICE_STRUCT_REPAIRED")


## Só quem hospeda.
func _repair_furniture(furniture: Durability) -> void:
	if not furniture.is_inside_tree() or furniture.health <= 0.0 \
			or player.global_position.distance_to(furniture.global_position) > MAX_REQUEST_DISTANCE:
		return
	var cost := furniture.get_repair_cost()
	if cost.is_empty() or not _pay_repair(cost, furniture.is_under_attack()):
		return
	furniture.health = furniture.max_health
	_report.rpc_id(get_multiplayer_authority(), "NOTICE_STRUCT_REPAIRED")


## Cobra o material, se não está sob ataque e ele existe. Avisa o motivo da recusa.
func _pay_repair(cost: Dictionary[ItemData, int], is_under_attack: bool) -> bool:
	if is_under_attack:
		_report.rpc_id(get_multiplayer_authority(), "NOTICE_REPAIR_COMBAT")
		return false
	if not player.inventory.spend(cost):
		_report.rpc_id(get_multiplayer_authority(), "NOTICE_REPAIR_NO_MATERIAL")
		return false
	return true


## Só quem hospeda: o canteiro devolve o kit; a planta se perde.
func _dismantle_bed(bed: GardenBed) -> void:
	if bed.is_queued_for_deletion() or player.global_position.distance_to(bed.global_position) > MAX_REQUEST_DISTANCE:
		return
	var kit := Catalog.get_item(GardenRules.KIT_ID)
	var gains: Dictionary[ItemData, int] = {kit: 1}
	if not player.inventory.has_room_after_exchange({}, gains):
		_report.rpc_id(get_multiplayer_authority(), "NOTICE_STRUCT_FULL")
		return
	player.inventory.add_item(kit, 1)
	bed.release()
	_report.rpc_id(get_multiplayer_authority(), "NOTICE_STRUCT_DISMANTLED")


@rpc("any_peer", "call_local", "reliable")
func _report(notice_key: String) -> void:
	if multiplayer.get_remote_sender_id() in [0, 1] and notice_key.begins_with("NOTICE_"):
		dismantle_notice.emit(notice_key)


## A peça da grade para onde a mira aponta, ao alcance.
func _pick() -> Structure:
	if player.is_ui_busy() or player.rider.is_mounted():
		return null
	var hit := player.get_aim_hit(PICK_MASK, RAISED_RAY)
	if hit.is_empty() or not hit.collider is Structure:
		return null
	var piece := hit.collider as Structure
	if _distance_to(piece, hit.position) > AIM_REACH:
		return null
	return piece


## O móvel ferido na mira, ao alcance. Móvel inteiro não conta: a mira segue para a peça.
func _pick_furniture() -> Durability:
	if player.is_ui_busy() or player.rider.is_mounted():
		return null
	var hit := player.get_aim_hit(PICK_MASK | Durability.LAYER, RAISED_RAY, true)
	var furniture := hit.get("collider") as Durability
	if furniture == null or not furniture.is_damaged() \
			or player.global_position.distance_to(hit.position) > AIM_REACH:
		return null
	return furniture


## Distância do jogador ao ponto da peça; na peça empilhada no alto, só no plano.
func _distance_to(piece: Structure, point: Vector3) -> float:
	var offset := point - player.global_position
	if StructureRules.is_raised(get_tree(), piece):
		offset.y = 0.0
	return offset.length()


## O canteiro na célula para onde a mira aponta no chão, ao alcance.
func _pick_bed() -> GardenBed:
	if player.is_ui_busy() or player.rider.is_mounted():
		return null
	var hit := player.get_aim_hit(GardenRules.GROUND_MASK, 12.0)
	if hit.is_empty() or player.global_position.distance_to(hit.position) > AIM_REACH:
		return null
	return GardenRules.bed_at(get_tree(), hit.position)


func _reset_hold() -> void:
	if _held != 0.0:
		_held = 0.0
		progress_changed.emit(0.0)
