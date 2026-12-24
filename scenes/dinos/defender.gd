class_name Defender
extends Node
## Modo de comportamento do dino domado: passivo ou defensor.
##
## O defensor ataca quem fere o dono, ele mesmo ou um aliado (outro dino do mesmo dono) até
## HELP_RADIUS dele, e desiste se a briga o leva além de LEAVE_RADIUS do dono (seguindo) ou do
## ponto onde ficou (em "ficar"). O passivo nunca entra em briga, nem revida.
##
## Sem varredura por quadro: quem apanha (ou morre de um golpe) avisa (report_hurt) e só aí se
## olham os dinos domados, e só os das células vizinhas de uma grade de CELL_SIZE m mantida pelos
## próprios domados, então o custo não cresce com o total. Não há teto de dinos. A decisão é só
## de quem hospeda; o dono troca o modo por RPC e o host confere quem pediu.

enum Mode { PASSIVE, DEFENDER }

## Até onde o defensor enxerga um aliado ferido, em metros, a partir do próprio corpo.
const HELP_RADIUS: float = 15.0
## Além desta distância do dono (ou do ponto onde ficou) o defensor desiste da briga.
const LEAVE_RADIUS: float = 25.0
## Chegou ao ponto de "ficar" quando está a esta distância dele.
const RETURN_STOP: float = 1.5
## Acima desta distância do ponto, o dino corre de volta em vez de andar.
const RETURN_RUN_DISTANCE: float = 8.0
## Tempo máximo, em segundos, tentando voltar ao ponto (algo no caminho não trava para sempre).
const RETURN_TIMEOUT: float = 30.0
## Grupo de todos os dinos domados (só no host): onde o aviso de golpe procura defensores.
const GROUP: StringName = &"tamed_dinos"
const NODE_NAME: String = "Defender"
## Lado de cada célula da grade, em metros. Maior que HELP_RADIUS: as 3x3 células em volta da
## vítima cobrem todo defensor a até HELP_RADIUS dela.
const CELL_SIZE: float = 16.0

## Grade dos domados (só no host): célula -> {id da instância: dino}.
static var _cells: Dictionary[Vector2i, Dictionary] = {}

var dino: Dino

var _anchor: Vector3 = Vector3.ZERO
var _has_anchor: bool = false
var _is_fighting: bool = false
var _return_left: float = 0.0
var _cell: Vector2i = Vector2i.ZERO
var _in_grid: bool = false


static func create() -> Defender:
	var defender := Defender.new()
	defender.name = NODE_NAME
	return defender


## Nome do modo para o save: o enum nunca vai salvo pelo número.
static func mode_name(mode: Mode) -> String:
	return Mode.keys()[mode]


## Modo salvo pelo nome. Ausente (save antigo) ou inválido vira defensor.
static func mode_from_name(value: Variant) -> Mode:
	if value is String and Mode.has(value):
		return Mode[value] as Mode
	return Mode.DEFENDER


## Modo vindo da rede: -1 se não é um valor do enum.
static func sanitize_mode(value: Variant) -> int:
	if typeof(value) != TYPE_INT:
		return -1
	return value if value in Mode.values() else -1


## Só no host. Quem apanhou (jogador ou dino domado) avisa os defensores perto dele.
## `attacker` é quem causou o dano: só dino conta (dino domado não luta com jogador).
static func report_hurt(victim: Node3D, attacker: Node3D) -> void:
	if victim == null or not attacker is Dino or not victim.is_inside_tree():
		return
	# Só as 3x3 células em volta da vítima: o custo não depende de quantos domados existem.
	var center := _cell_of(victim.global_position)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var bucket: Dictionary = _cells.get(Vector2i(center.x + dx, center.y + dz), {})
			for member: Variant in bucket.values():
				var defender := member as Dino
				# Quem apanha ele mesmo já revida por conta própria (Dino._on_damaged).
				if defender != null and is_instance_valid(defender) and defender != victim \
						and defender.behavior == Mode.DEFENDER and defender.defender != null:
					defender.defender.consider(victim, attacker as Dino)


static func _cell_of(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / CELL_SIZE), floori(point.z / CELL_SIZE))


## Domados das células que tocam o quadrado de `reach` m em volta do ponto. Vêm também alguns de
## fora do alcance: meça a distância.
static func get_tamed_near(point: Vector3, reach: float) -> Array[Dino]:
	var found: Array[Dino] = []
	var from := _cell_of(point - Vector3(reach, 0.0, reach))
	var to := _cell_of(point + Vector3(reach, 0.0, reach))
	for x in range(from.x, to.x + 1):
		for z in range(from.y, to.y + 1):
			var bucket: Dictionary = _cells.get(Vector2i(x, z), {})
			for member: Variant in bucket.values():
				if is_instance_valid(member):
					found.append(member as Dino)
	return found


## Quantos domados a grade guarda (para teste e medição).
static func grid_size() -> int:
	var total := 0
	for bucket: Dictionary in _cells.values():
		total += bucket.size()
	return total


## Só no host: mantém o dino no grupo de domados e na grade (a placa e o save mudam o dono).
func refresh_membership() -> void:
	if dino.taming.is_tamed():
		dino.add_to_group(GROUP)
		_enter_grid()
	else:
		dino.remove_from_group(GROUP)
		_leave_grid()


## Chamado pelo dino depois de andar: troca de célula se cruzou a divisa (só 2 contas por quadro).
func update_cell() -> void:
	if _in_grid and _cell_of(dino.global_position) != _cell:
		_leave_grid()
		_enter_grid()


func _enter_grid() -> void:
	if _in_grid or not dino.is_inside_tree():
		return
	_cell = _cell_of(dino.global_position)
	var bucket: Dictionary = _cells.get(_cell, {})
	bucket[dino.get_instance_id()] = dino
	_cells[_cell] = bucket
	_in_grid = true


func _leave_grid() -> void:
	if not _in_grid:
		return
	_in_grid = false
	var bucket: Dictionary = _cells.get(_cell, {})
	bucket.erase(dino.get_instance_id())
	if bucket.is_empty():
		_cells.erase(_cell)


func _exit_tree() -> void:
	_leave_grid()


## Este ser é aliado do dino. O jogo é cooperativo (sem luta entre jogadores): todo
## jogador e todo dino domado, de qualquer dono, é aliado.
func is_ally(being: Node3D) -> bool:
	if being is Player:
		return true
	var other := being as Dino
	return other != null and other.taming.is_tamed()


## O aliado `victim` foi ferido por `foe`: o defensor decide se entra na briga.
func consider(victim: Node3D, foe: Dino) -> void:
	if dino.behavior != Mode.DEFENDER or foe == dino:
		return
	# A distância do aliado é a conta mais barata e descarta quase todos.
	if dino.global_position.distance_to(victim.global_position) > HELP_RADIUS or not is_ally(victim):
		return
	if foe.health.is_dead() or is_ally(foe) or not dino.can_defend():
		return
	if dino.global_position.distance_to(victim.global_position) > HELP_RADIUS:
		return
	# Briga que já nasce fora do limite não vale a pena (e voltaria a cada golpe).
	if dino.global_position.distance_to(foe.global_position) > LEAVE_RADIUS \
			or get_leash_origin().distance_to(foe.global_position) > LEAVE_RADIUS:
		return
	dino.start_defense(foe)


## O ponto de onde o defensor não se afasta: o dono (seguindo) ou o ponto onde ficou.
func get_leash_origin() -> Vector3:
	if dino.get_order() == Dino.State.FOLLOW:
		var tamer := dino.taming.get_tamer()
		if tamer != null:
			return tamer.global_position
	return _anchor if _has_anchor else dino.global_position


## A briga foi longe demais do dono (ou do ponto)? Vale para qualquer briga de dino domado.
func is_out_of_leash() -> bool:
	return dino.global_position.distance_to(get_leash_origin()) > LEAVE_RADIUS


## Uma briga começa: lembra onde o dino estava (em "ficar"), se ainda não lembrava.
func begin_fight() -> void:
	_is_fighting = true
	if not _has_anchor:
		_anchor = dino.global_position
		_has_anchor = true
		_return_left = RETURN_TIMEOUT


## A briga acabou. Em "ficar" fora do ponto, ele volta andando; senão esquece o ponto.
func end_fight() -> void:
	if not _is_fighting:
		return
	_is_fighting = false
	_return_left = RETURN_TIMEOUT
	if dino.get_order() != Dino.State.STAY:
		clear_anchor()


## Uma ordem nova (E ou assobio) cancela a volta.
func clear_anchor() -> void:
	_has_anchor = false


## Em "ficar": para onde o dino deve andar de volta, ou null se já está no lugar.
## Chamado a cada quadro de quem está em "ficar".
func get_return_target(delta: float) -> Variant:
	if not _has_anchor or _is_fighting:
		return null
	_return_left -= delta
	var flat := Vector2(_anchor.x - dino.global_position.x, _anchor.z - dino.global_position.z)
	if _return_left <= 0.0 or flat.length() <= RETURN_STOP:
		clear_anchor()
		return null
	return _anchor


## Pedido do dono de trocar o modo. No host aplica direto; no cliente pede ao host.
func request_mode(mode: Mode) -> void:
	if multiplayer.is_server():
		apply_request(multiplayer.get_unique_id(), mode)
	else:
		_request_mode.rpc_id(1, mode)


## Só no host: aplica o pedido de `sender` se ele é o dono do dino e o valor é válido.
## Dado de rede não é confiável: tipo, faixa e dono são conferidos. Devolve true se mudou.
func apply_request(sender: int, value: Variant) -> bool:
	var mode := sanitize_mode(value)
	if mode < 0 or not multiplayer.is_server() or not is_instance_valid(dino):
		return false
	var owner_player := dino.taming.get_tamer()
	if owner_player == null or owner_player.get_multiplayer_authority() != sender:
		return false
	if dino.health.is_dead() or not owner_player.is_near(dino):
		return false
	dino.set_behavior(mode as Mode)
	return true


@rpc("any_peer", "call_remote", "reliable")
func _request_mode(value: int) -> void:
	if multiplayer.is_server():
		apply_request(multiplayer.get_remote_sender_id(), value)
