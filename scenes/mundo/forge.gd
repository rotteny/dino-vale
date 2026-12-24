class_name Forge
extends Interactable
## Forja: máquina no molde da serraria. O jogador abastece a entrada, escolhe o modo e
## recolhe a saída por um painel (ForgePanel); ela trabalha sozinha e só com o mundo aberto.
## Nenhum dino a opera. Fundir: minério + carvão -> lingote. Carvoejar: madeira -> carvão.
## Enquanto carvoeja, não funde. O carvão é um depósito só: saída do carvoejar e
## combustível do fundir.
##
## Só quem hospeda decide: modo, conversão, relógio, distância e quantidades. Os outros
## recebem tudo pela rede. O material só sai da entrada quando o produto fica pronto, então
## trocar de modo ou tirar a entrada nunca perde nada (só o progresso do lote).

## Aviso ou recusa para o jogador (chave de texts.csv).
signal notice(text_key: String)
## O estado mudou (nos dois lados): o painel e o texto se atualizam.
signal changed

enum Mode { SMELT, CHARCOAL }

const GROUP: StringName = &"forges"
## Os painéis abertos neste computador ouvem este grupo (`open_for`).
const PANEL_GROUP: StringName = &"forge_panels"
const KIND_ORE: String = "ore"
const KIND_WOOD: String = "wood"
const KIND_COAL: String = "coal"
const KIND_INGOTS: String = "ingots"
## Maior quantidade aceita em um pedido. Acima disso o pedido é descartado.
const MAX_REQUEST_AMOUNT: int = 1000
const EPSILON: float = 0.00001
## Cor da lâmpada (boca do forno): trabalhando, saída cheia e parada.
const LAMP_WORKING: Color = Color(1.0, 0.55, 0.12)
const LAMP_FULL: Color = Color(1.0, 0.2, 0.15)
const LAMP_IDLE: Color = Color(0.12, 0.1, 0.09)

@export var ore_item: ItemData
@export var wood_item: ItemData
@export var coal_item: ItemData
@export var ingot_item: ItemData
@export_group("Fundir")
@export var ore_per_ingot: int = 2
@export var coal_per_ingot: int = 1
@export var smelt_seconds: float = 20.0
@export_group("Carvoejar")
@export var wood_per_coal: int = 2
@export var charcoal_seconds: float = 10.0
@export_group("Capacidade")
@export var ore_capacity: int = 40
@export var wood_capacity: int = 40
@export var coal_capacity: int = 20
@export var ingot_capacity: int = 20

## Só quem hospeda altera; os outros recebem.
var mode: int = Mode.SMELT
var ore: int = 0
var wood: int = 0
var coal: int = 0
var ingots: int = 0
## Segundos já trabalhados do lote atual.
var progress: float = 0.0

var _shown: Array = []

@onready var _count_label: Label3D = $CountLabel
@onready var _smoke: CPUParticles3D = $Smoke
@onready var _lamp: MeshInstance3D = $Lamp
## Calor que a forja dá em volta enquanto trabalha (ver Climate).
@onready var _heat: HeatSource = $HeatSource


func _ready() -> void:
	add_to_group(GROUP)
	$StateSync.delta_synchronized.connect(_refresh)
	set_physics_process(multiplayer.is_server())
	_refresh()


func _physics_process(delta: float) -> void:
	tick(delta)


## Só quem hospeda: anda o relógio do forno. Público para os testes não esperarem quadros.
func tick(delta: float) -> void:
	if not multiplayer.is_server() or delta <= 0.0 or not is_finite(delta):
		return
	var left := delta
	var before := [ore, wood, coal, ingots, progress]
	while left > 0.0:
		if not _has_input():
			# Falta material para o próximo lote: o que estava andado não vale.
			progress = 0.0
			break
		if is_output_full():
			# Saída cheia: pausa e guarda o ponto.
			break
		var need := get_batch_seconds() - progress
		if left + EPSILON >= need:
			left = maxf(left - need, 0.0)
			progress = 0.0
			_finish_batch()
		else:
			progress += left
			left = 0.0
	if before != [ore, wood, coal, ingots, progress]:
		_refresh()


func get_batch_seconds() -> float:
	return smelt_seconds if mode == Mode.SMELT else charcoal_seconds


func is_output_full() -> bool:
	return ingots >= ingot_capacity if mode == Mode.SMELT else coal >= coal_capacity


## O item que falta para o próximo lote, ou null se há material.
func get_missing_item() -> ItemData:
	if mode == Mode.CHARCOAL:
		return wood_item if wood < wood_per_coal else null
	if ore < ore_per_ingot:
		return ore_item
	return coal_item if coal < coal_per_ingot else null


func is_working() -> bool:
	return _has_input() and not is_output_full()


func get_amount(kind: String) -> int:
	match kind:
		KIND_ORE:
			return ore
		KIND_WOOD:
			return wood
		KIND_COAL:
			return coal
		KIND_INGOTS:
			return ingots
	return 0


func get_capacity(kind: String) -> int:
	match kind:
		KIND_ORE:
			return ore_capacity
		KIND_WOOD:
			return wood_capacity
		KIND_COAL:
			return coal_capacity
		KIND_INGOTS:
			return ingot_capacity
	return 0


func get_item(kind: String) -> ItemData:
	match kind:
		KIND_ORE:
			return ore_item
		KIND_WOOD:
			return wood_item
		KIND_COAL:
			return coal_item
		KIND_INGOTS:
			return ingot_item
	return null


func get_prompt() -> String:
	return tr("PROMPT_FORGE").format({"count": ingots})


## Só quem hospeda (o Interactor confere a distância): manda abrir o painel no
## computador de quem apertou E.
func interact(player: Player) -> void:
	if player == null or player.health.is_dead():
		return
	var peer := player.get_multiplayer_authority()
	if peer == multiplayer.get_unique_id():
		open_here()
	elif peer in multiplayer.get_peers():
		_receive_open.rpc_id(peer)


@rpc("authority", "call_remote", "reliable")
func _receive_open() -> void:
	if multiplayer.get_remote_sender_id() == 1:
		open_here()


func open_here() -> void:
	get_tree().call_group(PANEL_GROUP, "open_for", self)


## Pedido do jogador para pôr material na entrada ou tirar de um depósito. O pedido é dado
## de fora: tudo é conferido aqui (quem, distância, tipo, quantidade e espaço), e a troca é
## um passo só, então dois pedidos juntos não duplicam item.
@rpc("any_peer", "call_local", "reliable")
func request_move(kind: String, amount: int, into_forge: bool) -> void:
	if not multiplayer.is_server():
		return
	var sender := _get_sender()
	var player := _check_user(sender)
	if player == null:
		return
	if amount < 1 or amount > MAX_REQUEST_AMOUNT or kind.length() > 16:
		print("[forge] pedido descartado de %d: fora da faixa (quantidade %d)" % [sender, amount])
		return
	var item := get_item(kind)
	# Lingote só sai.
	if item == null or (into_forge and kind == KIND_INGOTS):
		print("[forge] pedido descartado de %d: tipo ou sentido inválido" % sender)
		return
	if into_forge:
		var count := mini(mini(amount, player.inventory.get_amount(item)), get_capacity(kind) - get_amount(kind))
		if count <= 0:
			if player.inventory.get_amount(item) > 0:
				_reply(sender, "NOTICE_FORGE_FULL")
			return
		var cost: Dictionary[ItemData, int] = {item: count}
		if player.inventory.spend(cost):
			_add(kind, count)
	else:
		var count := mini(amount, get_amount(kind))
		if count <= 0:
			return
		# Inventário cheio: só sai o que cabe.
		_add(kind, -player.inventory.add_item(item, count))
	_refresh()


## Pedido para trocar de modo. Zera o progresso do lote; nada de material se perde.
@rpc("any_peer", "call_local", "reliable")
func request_mode(wanted: int) -> void:
	if not multiplayer.is_server():
		return
	var sender := _get_sender()
	if _check_user(sender) == null:
		return
	if wanted < 0 or wanted >= Mode.size():
		print("[forge] pedido descartado de %d: modo desconhecido (%d)" % [sender, wanted])
		return
	set_mode(wanted as Mode)


## Só quem hospeda.
func set_mode(wanted: Mode) -> void:
	if wanted == mode:
		return
	mode = wanted
	progress = 0.0
	_refresh()


func _has_input() -> bool:
	return get_missing_item() == null


func _finish_batch() -> void:
	if mode == Mode.SMELT:
		ore -= ore_per_ingot
		coal -= coal_per_ingot
		ingots += 1
	else:
		wood -= wood_per_coal
		coal += 1


func _add(kind: String, count: int) -> void:
	match kind:
		KIND_ORE:
			ore += count
		KIND_WOOD:
			wood += count
		KIND_COAL:
			coal += count
		KIND_INGOTS:
			ingots += count


func _check_user(sender: int) -> Player:
	for player: Player in get_tree().get_nodes_in_group(Player.PLAYERS_GROUP):
		if player.get_multiplayer_authority() != sender:
			continue
		if not player.health.is_dead() and player.is_near(self):
			return player
		break
	_reply(sender, "NOTICE_FORGE_NOT_NOW")
	return null


func _get_sender() -> int:
	var sender := multiplayer.get_remote_sender_id()
	return multiplayer.get_unique_id() if sender == 0 else sender


func _reply(peer_id: int, text_key: String) -> void:
	if peer_id == multiplayer.get_unique_id():
		notice.emit(text_key)
	elif peer_id in multiplayer.get_peers():
		_receive_notice.rpc_id(peer_id, text_key)


@rpc("authority", "call_remote", "reliable")
func _receive_notice(text_key: String) -> void:
	if multiplayer.get_remote_sender_id() == 1 and text_key.begins_with("NOTICE_FORGE_"):
		notice.emit(text_key)


## O que está guardado, como {id: quantidade}, para cair no chão se a forja quebrar.
func get_drop_contents() -> Dictionary:
	var drops := {}
	for kind: String in [KIND_ORE, KIND_WOOD, KIND_COAL, KIND_INGOTS]:
		if get_amount(kind) > 0:
			drops[String(get_item(kind).id)] = get_amount(kind)
	return drops


func get_save_data() -> Dictionary:
	return {"mode": Mode.keys()[mode], "ore": ore, "wood": wood, "coal": coal, "ingots": ingots, "progress": progress}


## Dado de fora (save): corta tudo na faixa. Não dispara aviso nenhum.
func load_save_data(data: Dictionary) -> void:
	var saved_mode: Variant = data.get("mode")
	mode = Mode.SMELT
	if saved_mode is String and Mode.has(saved_mode):
		mode = Mode[saved_mode]
	ore = clampi(DinoGenes.to_int(data.get("ore"), 0), 0, ore_capacity)
	wood = clampi(DinoGenes.to_int(data.get("wood"), 0), 0, wood_capacity)
	coal = clampi(DinoGenes.to_int(data.get("coal"), 0), 0, coal_capacity)
	ingots = clampi(DinoGenes.to_int(data.get("ingots"), 0), 0, ingot_capacity)
	var saved_progress: Variant = data.get("progress")
	var seconds := float(saved_progress) if (saved_progress is float or saved_progress is int) else 0.0
	progress = clampf(seconds, 0.0, get_batch_seconds()) if is_finite(seconds) else 0.0
	_refresh()


## Atualiza texto, fumaça, boca do forno e painel. O relógio anda a cada quadro e não conta.
func _refresh() -> void:
	var now := [mode, ore, wood, coal, ingots]
	if now == _shown:
		return
	_shown = now
	_smoke.emitting = is_working()
	_heat.active = is_working()
	_set_lamp(LAMP_WORKING if is_working() else (LAMP_FULL if is_output_full() else LAMP_IDLE))
	var product := ingot_item if mode == Mode.SMELT else coal_item
	var kind := KIND_INGOTS if mode == Mode.SMELT else KIND_COAL
	_count_label.text = "%s %d/%d" % [tr(product.name_key), get_amount(kind), get_capacity(kind)]
	changed.emit()
	prompt_changed.emit()


func _set_lamp(color: Color) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = color != LAMP_IDLE
	material.emission = color
	_lamp.material_override = material
