class_name Campfire
extends Machine
## Fogueira: queima por um tempo, assa carne e legumes e, da madeira e tábua queimadas, deixa carvão.
##
## O [E] abre o painel (MachinePanel): combustível (a FuelTable, a mesma da panela e da forja), comida (carne crua e o que há
## em `recipes`, na mesma fila, até `queue_capacity`) e a saída (assados, carvão e o que apodreceu). O combustível soma segundos
## no mesmo reservatório (teto `max_seconds`); cada madeira ou tábua que termina de queimar põe 1
## carvão na saída (cheia, ele se perde). Veja FireBox.
## Só o fogo aceso assa: apagou, o assado pausa sem perder o progresso, a comida nem o que já saiu.
##
## Só quem hospeda altera o estado (relógio, fila, saída); os outros recebem pela rede. Os
## dicionários são trocados por novos a cada mudança, para o StateSync perceber. O pedido do cliente
## é conferido de novo (veja Machine): quem pede, distância, tipo, quantidade e espaço.
## A carne que fica dentro continua estragando, 1 unidade por vez (SpoilRules); o podre vai para a
## saída e, sem lugar, some.

## Segundos de fogo ao ser construída.
@export var initial_seconds: float = 120.0
@export var max_seconds: float = 300.0
## Carne crua que entra e a que sai assada, e o carvão da madeira.
@export var raw_item: ItemData
@export var cooked_item: ItemData
@export var charcoal_item: ItemData
## Outras receitas de assar: cru -> assado (batata, milho). Mesma fila e mesmo tempo da carne.
@export var recipes: Dictionary[ItemData, ItemData] = {}
## Segundos de fogo para assar uma unidade (em fila, só com fogo aceso).
@export var cook_seconds: float = 15.0
## Quantas unidades de comida cabem esperando para assar.
@export var queue_capacity: int = 6
## Quantas unidades somadas cabem na saída (assada, carvão e podre). Cheia: pausa o assado.
@export var output_capacity: int = 12

var _fire_box := FireBox.new()
var _seconds_left: float:
	get:
		return _fire_box.seconds
	set(value):
		_fire_box.seconds = value
## Comida crua esperando para assar (em ordem de chegada do tipo) e saída, como {id: quantidade}. Só o host altera.
var queue: Dictionary = {}
var output: Dictionary = {}
## Segundos até cada pilha perder 1 unidade, {id: segundos} (só no host; veja SpoilRules).
var queue_left: Dictionary = {}
var output_left: Dictionary = {}
## Segundos de fogo já gastos na unidade que está assando.
var cook_progress: float = 0.0
## Último segundo inteiro mostrado no prompt (para só reatualizar quando mudar).
var _shown_second: int = -1

@onready var _fire: Node3D = $Fire
## Calor que a fogueira dá em volta (ver Climate).
@onready var _heat: HeatSource = $HeatSource


func _ready() -> void:
	super()
	$StateSync.delta_synchronized.connect(_on_synchronized)
	if is_multiplayer_authority():
		_set_seconds_left(initial_seconds)
	else:
		set_physics_process(false)
		_refresh_fire()


func _physics_process(delta: float) -> void:
	tick(delta)


## Anda o relógio: assa, queima e deixa carvão. Público para os testes não esperarem quadros.
func tick(delta: float) -> void:
	if not is_multiplayer_authority() or delta <= 0.0 or not is_finite(delta):
		return
	tick_spoil(delta)
	if not is_lit():
		return
	_cook(minf(delta, _seconds_left))
	_add_charcoal(_fire_box.burn(delta))
	_refresh_fire()


func is_lit() -> bool:
	return _seconds_left > 0.0


## Segundos de fogo que restam.
func get_seconds_left() -> float:
	return _seconds_left


func get_queue_total() -> int:
	return _total_of(queue)


func get_output_total() -> int:
	return _total_of(output)


## Quantas unidades da fila estão assando ou esperando (o número do prompt).
func get_cooking_count() -> int:
	return get_queue_total()


func is_output_full() -> bool:
	return get_output_total() >= output_capacity


## "Fogueira acesa 2:15, 3 assando" (ou apagada).
func get_prompt() -> String:
	var status := tr("CAMPFIRE_STATUS_LIT").format({"time": format_time(_seconds_left)}) \
			if is_lit() else tr("CAMPFIRE_STATUS_OUT")
	return tr("PROMPT_CAMPFIRE_OPEN").format({"status": status, "n": get_queue_total()})


## "m:ss" de uma quantidade de segundos (arredonda para cima).
static func format_time(seconds: float) -> String:
	var total := ceili(maxf(seconds, 0.0))
	return "%d:%02d" % [total / 60, total % 60]


## Tudo o que a fogueira assa: a carne e as receitas.
func get_raw_items() -> Array[ItemData]:
	var list: Array[ItemData] = [raw_item]
	for item: ItemData in recipes:
		if item != null and recipes[item] != null and item != raw_item:
			list.append(item)
	return list


## O que sai do fogo a partir deste cru, ou null se não se assa.
func get_cooked(raw: ItemData) -> ItemData:
	if raw == raw_item:
		return cooked_item
	return recipes.get(raw)


func get_title_key() -> String:
	return "CAMPFIRE_TITLE"


func get_notice_prefix() -> String:
	return "CAMPFIRE"


func can_store(item: ItemData) -> bool:
	return FireBox.find(item) != null or get_cooked(item) != null


func get_input_title() -> String:
	return tr("CAMPFIRE_FOOD").format({"current": get_queue_total(), "max": queue_capacity})


func get_output_title() -> String:
	return tr("CAMPFIRE_OUTPUT").format({"current": get_output_total(), "max": output_capacity})


func get_input_stacks() -> Array:
	return stacks_of(queue)


func get_output_stacks() -> Array:
	return stacks_of(output)


func get_bars() -> Array:
	return [
		[tr("CAMPFIRE_FUEL").format({"time": format_time(_seconds_left)}), _seconds_left, max_seconds],
		["", cook_progress, cook_seconds],
	]


func get_state_text() -> String:
	if is_output_full() and get_queue_total() > 0:
		return tr("CAMPFIRE_STATE_FULL")
	if not is_lit() and get_queue_total() > 0:
		return tr("CAMPFIRE_NEEDS_FIRE")
	return ""


## Combustível vira segundos de fogo, comida crua entra na fila; sai a crua da fila ou o que
## está pronto.
func apply_move(player: Player, item: ItemData, amount: int, into: bool) -> String:
	if into:
		var fuel := FireBox.find(item)
		if fuel != null:
			return _put_fuel(player, fuel, amount)
		if get_cooked(item) != null:
			return _put_food(player, item, amount)
		print("[campfire] pedido descartado: %s não entra" % item.id)
		return ""
	var id := String(item.id)
	if queue.has(id):
		return _take_from(player, queue, queue_left, id, amount, true)
	return _take_from(player, output, output_left, id, amount, false)


func _put_fuel(player: Player, entry: FuelEntry, amount: int) -> String:
	var count := _fire_box.put(player, entry, amount, max_seconds)
	if count < 0:
		return "NOTICE_MISSING_ITEMS"
	if count == 0:
		return "NOTICE_CAMPFIRE_FULL"
	_refresh_fire()
	return ""


func _put_food(player: Player, raw: ItemData, amount: int) -> String:
	var have := player.inventory.get_amount(raw)
	if have < 1:
		return "NOTICE_MISSING_ITEMS"
	var count := mini(mini(amount, have), queue_capacity - get_queue_total())
	if count <= 0:
		return "NOTICE_CAMPFIRE_QUEUE_FULL"
	var portions := player.inventory.take_portions(raw, count)
	if portions.is_empty():
		return "NOTICE_MISSING_ITEMS"
	var new_queue := queue.duplicate()
	var id := String(raw.id)
	for portion: Array in portions:
		SpoilRules.put_count(new_queue, queue_left, id, portion[0], portion[1])
	queue = new_queue
	_changed()
	# Sem fogo, a comida entra e espera.
	return "" if is_lit() else "NOTICE_CAMPFIRE_NEEDS_FIRE"


## Tira `amount` de `source` (fila ou saída) para a mochila; o que não couber fica.
func _take_from(player: Player, source: Dictionary, source_left: Dictionary, id: String, amount: int, is_queue: bool) -> String:
	var item := Catalog.find_item(StringName(id))
	var count := mini(amount, int(source.get(id, 0)))
	if item == null or count <= 0:
		return ""
	var accepted := player.inventory.add_item(item, count, float(source_left.get(id, -1.0)))
	if accepted <= 0:
		return ""
	var new_source := source.duplicate()
	SpoilRules.take_count(new_source, source_left, id, accepted)
	if is_queue:
		queue = new_source
	else:
		output = new_source
	_changed()
	return ""


## Assa com `seconds` de fogo: uma unidade a cada `cook_seconds`, em fila, com a saída livre.
func _cook(seconds: float) -> void:
	var left := seconds
	var changed_state := false
	while left > 0.0:
		if get_queue_total() <= 0:
			if cook_progress != 0.0:
				cook_progress = 0.0
				changed_state = true
			break
		if is_output_full():
			break
		var need := cook_seconds - cook_progress
		if left + 0.00001 >= need:
			left = maxf(left - need, 0.0)
			cook_progress = 0.0
			_finish_one()
			changed_state = true
		else:
			cook_progress += left
			left = 0.0
	if changed_state:
		_changed()


## O primeiro tipo da fila sai assado e fresco: assar renova a comida.
func _finish_one() -> void:
	var new_queue := queue.duplicate()
	var raw_id: String = new_queue.keys()[0]
	SpoilRules.take_count(new_queue, queue_left, raw_id, 1)
	queue = new_queue
	var cooked := get_cooked(Catalog.find_item(StringName(raw_id)))
	var new_output := output.duplicate()
	SpoilRules.put_count(new_output, output_left, String(cooked.id), 1, SpoilRules.full_left(cooked))
	output = new_output


## Os carvões que acabaram de sair do fogo; o que não couber na saída se perde.
func _add_charcoal(amount: int) -> void:
	var count := mini(amount, output_capacity - get_output_total())
	if count <= 0:
		return
	var new_output := output.duplicate()
	SpoilRules.put_count(new_output, output_left, String(charcoal_item.id), count, -1.0)
	output = new_output
	_changed()


## Só no host: a comida de dentro estraga. O podre (da fila e da saída) vai para a saída, de onde
## se pega para o narcótico; sem lugar, some. Público para os testes.
func tick_spoil(delta: float) -> void:
	var new_queue := queue.duplicate()
	var new_output := output.duplicate()
	# A saída primeiro: o que apodrece na fila chega agora e não envelhece no mesmo passo.
	var rotted_output := SpoilRules.tick_counts(new_output, output_left, delta)
	var rotted := SpoilRules.tick_counts(new_queue, queue_left, delta)
	for item: ItemData in rotted_output:
		rotted[item] = int(rotted.get(item, 0)) + rotted_output[item]
	if rotted.is_empty():
		return
	for item: ItemData in rotted:
		var into := item.spoils_into
		if into != null:
			var count := mini(rotted[item], output_capacity - _total_of(new_output))
			SpoilRules.put_count(new_output, output_left, String(into.id), count, SpoilRules.full_left(into))
	queue = new_queue
	output = new_output
	_changed()


## O que está dentro, como {id: quantidade}, para cair no chão se a fogueira quebrar.
func get_drop_contents() -> Dictionary:
	var drops := queue.duplicate()
	for id: String in output:
		drops[id] = int(drops.get(id, 0)) + int(output[id])
	return drops


## As pilhas de get_drop_contents, com o tempo de estrago de cada.
func get_drop_stacks() -> Array:
	var stacks: Array = []
	for side: Array in [[queue, queue_left], [output, output_left]]:
		for id: String in side[0]:
			stacks.append({"id": id, "n": side[0][id], "left": (side[1] as Dictionary).get(id, -1.0)})
	return stacks


func get_save_data() -> Dictionary:
	return {
		"seconds_left": _seconds_left,
		"queue": queue, "queue_left": queue_left,
		"output": output, "output_left": output_left,
		"cook_progress": cook_progress, "charcoal_marks": _fire_box.get_marks_save(),
	}


## Save é dado não confiável: tudo é cortado na faixa. Save antigo (só `seconds_left`) carrega
## sem fila nem saída.
func load_save_data(data: Dictionary) -> void:
	_fire_box.load_state(data.get("seconds_left"), data.get("charcoal_marks"), max_seconds)
	var raws := get_raw_items()
	var made: Array = [charcoal_item]
	for raw in raws:
		made.append(get_cooked(raw))
	# Cru e assado que estragaram na fogueira (carne podre, comida estragada) ficam na saída.
	for item: ItemData in raws + made.slice(1):
		if item.is_perishable() and item.spoils_into != null and not made.has(item.spoils_into):
			made.append(item.spoils_into)
	queue = _read_counts(data.get("queue"), queue_capacity, raws)
	queue_left = SpoilRules.read_lefts(queue, data.get("queue_left"), data.get("queue_old"))
	output = _read_counts(data.get("output"), output_capacity + 12, made)
	output_left = SpoilRules.read_lefts(output, data.get("output_left"), data.get("output_old"))
	cook_progress = clampf(_read_float(data.get("cook_progress")), 0.0, cook_seconds)
	_shown_second = -1
	_refresh_fire()
	changed.emit()


static func _read_float(value: Variant) -> float:
	if (value is float or value is int) and is_finite(float(value)):
		return float(value)
	return 0.0


## Lê {id: quantidade} só dos itens permitidos, com o total limitado a `limit`.
func _read_counts(value: Variant, limit: int, allowed: Array) -> Dictionary:
	var result := {}
	if not value is Dictionary:
		return result
	var total := 0
	for item: Variant in allowed:
		var id := String((item as ItemData).id)
		var raw: Variant = (value as Dictionary).get(id)
		if raw is int or raw is float:
			var amount := clampi(int(raw), 0, limit - total)
			if amount > 0:
				result[id] = amount
				total += amount
	return result


func _total_of(amounts: Dictionary) -> int:
	var total := 0
	for id: String in amounts:
		total += int(amounts[id])
	return total


func _set_seconds_left(value: float) -> void:
	_seconds_left = maxf(value, 0.0)
	_refresh_fire()


func _changed() -> void:
	changed.emit()
	_shown_second = -1
	_refresh_fire()


func _on_synchronized() -> void:
	_refresh_fire()
	changed.emit()


func _refresh_fire() -> void:
	_fire.visible = is_lit()
	_heat.active = is_lit()
	var second := ceili(_seconds_left)
	if second != _shown_second:
		_shown_second = second
		prompt_changed.emit()
