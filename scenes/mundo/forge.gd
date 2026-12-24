class_name Forge
extends Machine
## Forja: máquina no molde da serraria. O jogador abastece a entrada, escolhe o modo e
## recolhe a saída por um painel (MachinePanel); ela trabalha sozinha e só com o mundo aberto.
## Nenhum dino a opera. Fundir: minério + carvão -> lingote. Carvoejar: madeira -> carvão.
## Enquanto carvoeja, não funde. O carvão é um depósito só: saída do carvoejar e
## combustível do fundir.
##
## Só quem hospeda decide: modo, conversão, relógio, distância e quantidades. Os outros
## recebem tudo pela rede. O material só sai da entrada quando o produto fica pronto, então
## trocar de modo ou tirar a entrada nunca perde nada (só o progresso do lote).

enum Mode { SMELT, CHARCOAL }

const GROUP: StringName = &"forges"

const KIND_ORE: String = "ore"
const KIND_WOOD: String = "wood"
const KIND_COAL: String = "coal"
const KIND_INGOTS: String = "ingots"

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
	super()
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


func get_title_key() -> String:
	return "FORGE_TITLE"


func get_notice_prefix() -> String:
	return "FORGE"


## Lingote só sai.
func can_store(item: ItemData) -> bool:
	return item == ore_item or item == coal_item or item == wood_item


func get_input_title() -> String:
	var parts: PackedStringArray = []
	for kind in _input_kinds():
		parts.append("%s %d/%d" % [tr(get_item(kind).name_key), get_amount(kind), get_capacity(kind)])
	return tr("FORGE_INPUT_TITLE").format({"list": ", ".join(parts)})


func get_output_title() -> String:
	var kind := _output_kind()
	return tr("FORGE_OUTPUT_TITLE").format({
		"item": tr(get_item(kind).name_key), "current": get_amount(kind), "max": get_capacity(kind),
	})


## Tudo o que está guardado fica à mão, mesmo o que o modo atual não usa.
func get_input_stacks() -> Array:
	return _stacks_for([KIND_ORE, KIND_COAL, KIND_WOOD].filter(_is_input_kind))


func get_output_stacks() -> Array:
	return _stacks_for([KIND_ORE, KIND_COAL, KIND_WOOD, KIND_INGOTS].filter(
			func(kind: String) -> bool: return not _is_input_kind(kind)))


func get_bars() -> Array:
	return [["", progress, get_batch_seconds()]]


func get_state_text() -> String:
	var missing := get_missing_item()
	if is_output_full():
		return tr("FORGE_FULL")
	if missing != null:
		return tr("FORGE_NEEDS").format({"item": tr(missing.name_key)})
	return tr("FORGE_WORKING").format({"seconds": "%.0f" % ceilf(get_batch_seconds() - progress)})


func apply_move(player: Player, item: ItemData, amount: int, into: bool) -> String:
	var kind := ""
	for each: String in [KIND_ORE, KIND_WOOD, KIND_COAL, KIND_INGOTS]:
		if get_item(each) == item:
			kind = each
	if kind.is_empty() or (into and kind == KIND_INGOTS):
		print("[forge] pedido descartado: tipo ou sentido inválido")
		return ""
	if into:
		var count := mini(mini(amount, player.inventory.get_amount(item)), get_capacity(kind) - get_amount(kind))
		if count <= 0:
			return "NOTICE_FORGE_FULL" if player.inventory.get_amount(item) > 0 else ""
		var cost: Dictionary[ItemData, int] = {item: count}
		if player.inventory.spend(cost):
			_add(kind, count)
	else:
		var count := mini(amount, get_amount(kind))
		if count > 0:
			# Inventário cheio: só sai o que cabe.
			_add(kind, -player.inventory.add_item(item, count))
	_refresh()
	return ""


func _input_kinds() -> Array[String]:
	var kinds: Array[String] = []
	kinds.assign([KIND_ORE, KIND_COAL] if mode == Mode.SMELT else [KIND_WOOD])
	return kinds


## Fora a saída do modo (e os lingotes), o resto é entrada.
func _is_input_kind(kind: String) -> bool:
	return kind != KIND_INGOTS and kind != _output_kind()


func _output_kind() -> String:
	return KIND_INGOTS if mode == Mode.SMELT else KIND_COAL


func _stacks_for(kinds: Array) -> Array:
	var stacks: Array = []
	for kind: String in kinds:
		if get_amount(kind) > 0:
			stacks.append([get_item(kind), get_amount(kind)])
	return stacks


## Pedido para trocar de modo. Zera o progresso do lote; nada de material se perde.
@rpc("any_peer", "call_local", "reliable")
func request_mode(wanted: int) -> void:
	if not multiplayer.is_server():
		return
	if _get_user() == null:
		return
	if wanted < 0 or wanted >= Mode.size():
		print("[forge] pedido descartado: modo desconhecido (%d)" % wanted)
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
