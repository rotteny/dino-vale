class_name Forge
extends Machine
## Forja: máquina no molde da serraria. O jogador abastece a entrada, escolhe o modo e
## recolhe a saída por um painel (MachinePanel); ela trabalha sozinha e só com o mundo aberto.
## Nenhum dino a opera. Fundir: 2 minérios -> 1 lingote, só com o fogo aceso. Carvoejar:
## madeira -> carvão (a própria madeira é o material; não pede combustível). Enquanto carvoeja,
## não funde. O carvão é só produto (é para a pólvora): nunca entra nem queima aqui.
##
## Combustível como o da fogueira (`FuelEntry`): vira segundos de fogo, que correm mesmo sem
## minério; apagada, a fundição pausa sem perder o progresso e a forja para de aquecer. A madeira
## arrastada no modo carvoejar vai para a entrada; no modo fundir, para o fogo.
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
@export var smelt_seconds: float = 20.0
@export_group("Carvoejar")
@export var wood_per_coal: int = 2
@export var charcoal_seconds: float = 10.0
@export_group("Combustível")
## Combustíveis aceitos e quantos segundos de fogo cada unidade dá.
@export var fuels: Array[FuelEntry] = []
## Teto do reservatório de fogo.
@export var max_fuel_seconds: float = 300.0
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
## Segundos de fogo que restam.
var fuel_seconds: float = 0.0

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
	var before := [ore, wood, coal, ingots, progress, fuel_seconds]
	# O fogo queima com ou sem minério; fundir só anda o tempo em que ele esteve aceso.
	var burn := minf(delta, fuel_seconds)
	fuel_seconds -= burn
	if fuel_seconds < EPSILON:
		fuel_seconds = 0.0
	var left := burn if mode == Mode.SMELT else delta
	if not _has_input():
		# Falta material para o próximo lote: o que estava andado não vale.
		progress = 0.0
	while left > 0.0:
		if not _has_input():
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
	if before != [ore, wood, coal, ingots, progress, fuel_seconds]:
		_refresh()


func get_batch_seconds() -> float:
	return smelt_seconds if mode == Mode.SMELT else charcoal_seconds


func is_output_full() -> bool:
	return ingots >= ingot_capacity if mode == Mode.SMELT else coal >= coal_capacity


## Há fogo?
func is_lit() -> bool:
	return fuel_seconds > 0.0


## O item que falta para o próximo lote, ou null se há material.
func get_missing_item() -> ItemData:
	if mode == Mode.CHARCOAL:
		return wood_item if wood < wood_per_coal else null
	return ore_item if ore < ore_per_ingot else null


func is_working() -> bool:
	return _has_input() and not is_output_full() and (mode == Mode.CHARCOAL or is_lit())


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


## Lingote e carvão só saem.
func can_store(item: ItemData) -> bool:
	return item == ore_item or item == wood_item or _find_fuel(item) != null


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
	return _stacks_for([KIND_ORE, KIND_WOOD])


## O carvão sai em qualquer modo (inclusive o que um save antigo guardava como combustível).
func get_output_stacks() -> Array:
	return _stacks_for([KIND_COAL, KIND_INGOTS])


func get_bars() -> Array:
	return [
		[tr("CAMPFIRE_FUEL").format({"time": Campfire.format_time(fuel_seconds)}), fuel_seconds, max_fuel_seconds],
		["", progress, get_batch_seconds()],
	]


func get_state_text() -> String:
	var missing := get_missing_item()
	if is_output_full():
		return tr("FORGE_FULL")
	if missing != null:
		return tr("FORGE_NEEDS").format({"item": tr(missing.name_key)})
	if not is_working():
		return tr("FORGE_NO_FUEL")
	return tr("FORGE_WORKING").format({"seconds": "%.0f" % ceilf(get_batch_seconds() - progress)})


func apply_move(player: Player, item: ItemData, amount: int, into: bool) -> String:
	# No carvoejar a madeira é material; fora dele, o que for combustível vai para o fogo.
	var fuel := _find_fuel(item)
	if into and fuel != null and not (mode == Mode.CHARCOAL and item == wood_item):
		var reason := _put_fuel(player, fuel, amount)
		_refresh()
		return reason
	var kind := ""
	for each: String in [KIND_ORE, KIND_WOOD, KIND_COAL, KIND_INGOTS]:
		if get_item(each) == item:
			kind = each
	if kind.is_empty() or (into and (kind == KIND_INGOTS or kind == KIND_COAL)):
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
	kinds.assign([KIND_ORE] if mode == Mode.SMELT else [KIND_WOOD])
	return kinds


func _output_kind() -> String:
	return KIND_INGOTS if mode == Mode.SMELT else KIND_COAL


func _find_fuel(item: ItemData) -> FuelEntry:
	for entry in fuels:
		if entry != null and entry.item != null and entry.item == item:
			return entry
	return null


## Só quantas unidades couberem inteiras sob o teto; o resto fica na mochila.
func _put_fuel(player: Player, entry: FuelEntry, amount: int) -> String:
	var have := player.inventory.get_amount(entry.item)
	if have < 1:
		return "NOTICE_MISSING_ITEMS"
	var count := 0
	while count < mini(amount, have) and fuel_seconds + entry.seconds * (count + 1) <= max_fuel_seconds + EPSILON:
		count += 1
	if count <= 0:
		return "NOTICE_FORGE_FUEL_FULL"
	var cost: Dictionary[ItemData, int] = {entry.item: count}
	if not player.inventory.spend(cost):
		return "NOTICE_MISSING_ITEMS"
	fuel_seconds = minf(fuel_seconds + entry.seconds * count, max_fuel_seconds)
	return ""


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
	return {"mode": Mode.keys()[mode], "ore": ore, "wood": wood, "coal": coal, "ingots": ingots, "progress": progress, "fuel": fuel_seconds}


## Dado de fora (save): corta tudo na faixa. Não dispara aviso nenhum. Save antigo não tem
## `fuel`: a forja carrega apagada e o carvão que era combustível fica na saída.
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
	var saved_fuel: Variant = data.get("fuel")
	var fuel := float(saved_fuel) if (saved_fuel is float or saved_fuel is int) else 0.0
	fuel_seconds = clampf(fuel, 0.0, max_fuel_seconds) if is_finite(fuel) else 0.0
	_refresh()


## Atualiza texto, fumaça, boca do forno e painel. O relógio anda a cada quadro e não conta.
func _refresh() -> void:
	var now := [mode, ore, wood, coal, ingots, is_lit()]
	if now == _shown:
		return
	_shown = now
	var burning := is_lit() or is_working()
	_smoke.emitting = burning
	_heat.active = is_lit()
	_set_lamp(LAMP_FULL if is_output_full() else (LAMP_WORKING if burning else LAMP_IDLE))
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
