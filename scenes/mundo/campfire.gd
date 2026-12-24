class_name Campfire
extends Interactable
## Fogueira: queima por um tempo, assa carne e legumes e, com madeira, deixa carvão vegetal.
##
## O [E] abre o painel (CampfirePanel): combustível (palha e madeira), comida (carne crua e o que há
## em `recipes`, na mesma fila, até `queue_capacity`) e a saída (assados, carvão e o que apodreceu). O combustível soma segundos
## no mesmo reservatório (teto `max_seconds`); palha só acende, madeira também dá carvão (1 a cada 3).
## Só o fogo aceso assa: apagou, o assado pausa sem perder o progresso, a comida nem o que já saiu.
##
## Só quem hospeda altera o estado (relógio, fila, saída); os outros recebem pela rede. Os
## dicionários são trocados por novos a cada mudança, para o StateSync perceber. O pedido do cliente
## (`request_move`) é conferido de novo aqui: quem pede, distância, tipo, quantidade e espaço.
## A carne que fica dentro continua estragando (grupo `spoilers`, veja SpoilRules).

## Aviso ou recusa para o jogador (chave de texts.csv).
signal notice(text_key: String)
## O estado mudou (nos dois lados): o painel se atualiza.
signal changed

## Os painéis abertos neste computador ouvem este grupo (`open_for`).
const PANEL_GROUP: StringName = &"campfire_panels"
const KIND_FUEL_PREFIX: String = "fuel:"
const KIND_MEAT: String = "meat"
const KIND_ALL: String = "all"
## Comida de `recipes`: "cook:<id>" (a carne usa KIND_MEAT).
const KIND_COOK_PREFIX: String = "cook:"
const MAX_REQUEST_AMOUNT: int = 1000

## Combustíveis aceitos.
@export var fuels: Array[FuelEntry] = []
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
## Quantas unidades somadas cabem na saída (assada, carvão e podre). Cheia: pausa o assado e o carvão.
@export var output_capacity: int = 12
## Quantas madeiras postas dão 1 carvão.
@export var wood_per_charcoal: int = 3

var _seconds_left: float = 0.0
## Comida crua esperando para assar (em ordem de chegada do tipo) e saída, como {id: quantidade}. Só o host altera.
var queue: Dictionary = {}
var output: Dictionary = {}
## Quantas de cada são velhas (só no host; veja SpoilRules).
var queue_old: Dictionary = {}
var output_old: Dictionary = {}
## Segundos de fogo já gastos na unidade que está assando.
var cook_progress: float = 0.0
## Madeiras postas que ainda não viraram carvão (o carvão sai quando há lugar na saída).
var charcoal_acc: int = 0
## Último segundo inteiro mostrado no prompt (para só reatualizar quando mudar).
var _shown_second: int = -1

@onready var _fire: Node3D = $Fire
## Calor que a fogueira dá em volta (ver Climate).
@onready var _heat: HeatSource = $HeatSource


func _ready() -> void:
	# Aquece ovos férteis por perto enquanto estiver acesa (ver FertileEgg).
	add_to_group(FertileEgg.HEAT_GROUP)
	add_to_group(SpoilClock.GROUP)
	$StateSync.delta_synchronized.connect(_on_synchronized)
	if is_multiplayer_authority():
		_set_seconds_left(initial_seconds)
	else:
		set_physics_process(false)
		_refresh_fire()


func _physics_process(delta: float) -> void:
	tick(delta)


## Anda o relógio: queima, assa e deixa carvão. Público para os testes não esperarem quadros.
func tick(delta: float) -> void:
	if not is_multiplayer_authority() or delta <= 0.0 or not is_finite(delta):
		return
	_make_charcoal()
	if not is_lit():
		return
	var burn := minf(delta, _seconds_left)
	_cook(burn)
	_set_seconds_left(_seconds_left - burn)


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


## Só quem hospeda (o Interactor confere a distância): manda abrir o painel no computador de quem apertou E.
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


## Abre o painel deste computador (se o HUD criou um) para esta fogueira.
func open_here() -> void:
	get_tree().call_group(PANEL_GROUP, "open_for", self)


## "m:ss" de uma quantidade de segundos (arredonda para cima).
static func format_time(seconds: float) -> String:
	var total := ceili(maxf(seconds, 0.0))
	return "%d:%02d" % [total / 60, total % 60]


## Os combustíveis aceitos (para o painel listar).
func get_fuels() -> Array[FuelEntry]:
	var list: Array[FuelEntry] = []
	for entry in fuels:
		if entry != null and entry.item != null:
			list.append(entry)
	return list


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


## O tipo de pedido de um cru.
func get_kind_of(raw: ItemData) -> String:
	return KIND_MEAT if raw == raw_item else KIND_COOK_PREFIX + String(raw.id)


## Pedido do jogador: pôr combustível ou comida crua (`into_fire`), tirar comida crua ou pegar a saída.
## `kind`: "fuel:<id>", "meat", "cook:<id>", id de algo da saída, ou "all" (pegar tudo). Tudo é conferido aqui.
@rpc("any_peer", "call_local", "reliable")
func request_move(kind: String, amount: int, into_fire: bool) -> void:
	if not multiplayer.is_server():
		return
	var sender := _get_sender()
	var player := _find_player(sender)
	if player == null or player.health.is_dead() or not player.is_near(self):
		_reply(sender, "NOTICE_CAMPFIRE_NOT_NOW")
		return
	if amount < 1 or amount > MAX_REQUEST_AMOUNT or kind.length() > 40:
		print("[campfire] pedido descartado de %d: fora da faixa (quantidade %d)" % [sender, amount])
		return
	var reason := apply_move(player, kind, amount, into_fire)
	if not reason.is_empty():
		_reply(sender, reason)


## Só no host: faz a troca e devolve "" ou a chave do motivo da recusa. Público para os testes.
func apply_move(player: Player, kind: String, amount: int, into_fire: bool) -> String:
	if kind == KIND_ALL:
		return "" if into_fire else _take_all(player)
	if kind.begins_with(KIND_FUEL_PREFIX):
		if not into_fire:
			return ""
		return _put_fuel(player, StringName(kind.trim_prefix(KIND_FUEL_PREFIX)), amount)
	if kind == KIND_MEAT or kind.begins_with(KIND_COOK_PREFIX):
		for raw in get_raw_items():
			if get_kind_of(raw) == kind:
				return _put_food(player, raw, amount) if into_fire else _take_from(player, queue, queue_old, String(raw.id), amount, true)
		print("[campfire] pedido descartado: %s não se assa" % kind)
		return ""
	if into_fire:
		print("[campfire] pedido descartado: tipo %s não entra" % kind)
		return ""
	return _take_from(player, output, output_old, kind, amount, false)


func _put_fuel(player: Player, id: StringName, amount: int) -> String:
	var entry: FuelEntry = null
	for each in get_fuels():
		if each.item.id == id:
			entry = each
	if entry == null:
		return ""
	var have := player.inventory.get_amount(entry.item)
	if have < 1:
		return "NOTICE_MISSING_ITEMS"
	var count := 0
	while count < mini(amount, have) and _seconds_left + entry.seconds * (count + 1) <= max_seconds:
		count += 1
	if count <= 0:
		return "NOTICE_CAMPFIRE_FULL"
	var cost: Dictionary[ItemData, int] = {entry.item: count}
	if not player.inventory.spend(cost):
		return "NOTICE_MISSING_ITEMS"
	if entry.gives_charcoal:
		charcoal_acc += count
	_set_seconds_left(_seconds_left + entry.seconds * count)
	_make_charcoal()
	return ""


func _put_food(player: Player, raw: ItemData, amount: int) -> String:
	var have := player.inventory.get_amount(raw)
	if have < 1:
		return "NOTICE_MISSING_ITEMS"
	var count := mini(mini(amount, have), queue_capacity - get_queue_total())
	if count <= 0:
		return "NOTICE_CAMPFIRE_QUEUE_FULL"
	var old_part := mini(player.inventory.get_old_amount(raw), count)
	var cost: Dictionary[ItemData, int] = {raw: count}
	if not player.inventory.spend(cost):
		return "NOTICE_MISSING_ITEMS"
	var new_queue := queue.duplicate()
	var new_old := queue_old.duplicate()
	var id := String(raw.id)
	SpoilRules.add_fresh(new_queue, id, count)
	if old_part > 0:
		new_old[id] = SpoilRules.old_of(new_queue, new_old, id) + old_part
	queue = new_queue
	queue_old = new_old
	_changed()
	# Sem fogo, a comida entra e espera.
	return "" if is_lit() else "NOTICE_CAMPFIRE_NEEDS_FIRE"


## Tira `amount` de `source` (fila ou saída) para a mochila; o que não couber fica.
func _take_from(player: Player, source: Dictionary, source_old: Dictionary, id: String, amount: int, is_queue: bool) -> String:
	var item := Catalog.find_item(StringName(id))
	var count := mini(amount, int(source.get(id, 0)))
	if item == null or count <= 0:
		return ""
	var old_part := mini(SpoilRules.old_of(source, source_old, id), count)
	var accepted := player.inventory.add_item_split(item, count, old_part)
	if accepted <= 0:
		return ""
	var new_source := source.duplicate()
	var new_old := source_old.duplicate()
	SpoilRules.take(new_source, new_old, id, accepted)
	_store(is_queue, new_source, new_old)
	_changed()
	return ""


func _take_all(player: Player) -> String:
	for id: String in output.keys():
		_take_from(player, output, output_old, id, int(output[id]), false)
	return ""


## Troca a fila (ou a saída) pelo dicionário novo, para a rede perceber.
func _store(is_queue: bool, new_dict: Dictionary, new_old: Dictionary) -> void:
	if is_queue:
		queue = new_dict
		queue_old = new_old
	else:
		output = new_dict
		output_old = new_old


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


## O primeiro tipo da fila (a velha primeiro) sai assado e fresco: assar renova a comida.
func _finish_one() -> void:
	var new_queue := queue.duplicate()
	var new_old := queue_old.duplicate()
	var raw_id: String = new_queue.keys()[0]
	SpoilRules.take(new_queue, new_old, raw_id, 1)
	queue = new_queue
	queue_old = new_old
	var new_output := output.duplicate()
	SpoilRules.add_fresh(new_output, String(get_cooked(Catalog.find_item(StringName(raw_id))).id), 1)
	output = new_output


## Deixa o carvão das madeiras postas, enquanto houver lugar na saída.
func _make_charcoal() -> void:
	if charcoal_acc < wood_per_charcoal or is_output_full():
		return
	var new_output := output.duplicate()
	while charcoal_acc >= wood_per_charcoal and _total_of(new_output) < output_capacity:
		charcoal_acc -= wood_per_charcoal
		SpoilRules.add_fresh(new_output, String(charcoal_item.id), 1)
	output = new_output
	_changed()


## Virada de época (SpoilClock): a carne velha apodrece. A podre da fila vai para a saída, de
## onde se pega para o narcótico.
func on_epoch_turned(item: ItemData) -> void:
	if not multiplayer.is_server() or not item.is_perishable():
		return
	var id := String(item.id)
	var rotten_id := String(item.spoils_into.id)
	var new_queue := queue.duplicate()
	var new_queue_old := queue_old.duplicate()
	var new_output := output.duplicate()
	var new_output_old := output_old.duplicate()
	SpoilRules.turn(new_queue, new_queue_old, id, rotten_id)
	var from_queue := int(new_queue.get(rotten_id, 0))
	if from_queue > 0:
		new_queue.erase(rotten_id)
		SpoilRules.add_fresh(new_output, rotten_id, from_queue)
	SpoilRules.turn(new_output, new_output_old, id, rotten_id)
	queue = new_queue
	queue_old = new_queue_old
	output = new_output
	output_old = new_output_old
	_changed()


## O que está dentro, como {id: quantidade}, para cair no chão se a fogueira quebrar.
func get_drop_contents() -> Dictionary:
	var drops := queue.duplicate()
	for id: String in output:
		drops[id] = int(drops.get(id, 0)) + int(output[id])
	return drops


## Quantas das unidades de get_drop_contents já são velhas.
func get_drop_old() -> Dictionary:
	var drops := queue_old.duplicate()
	for id: String in output_old:
		drops[id] = int(drops.get(id, 0)) + int(output_old[id])
	return drops


func get_save_data() -> Dictionary:
	return {
		"seconds_left": _seconds_left,
		"queue": queue, "queue_old": queue_old,
		"output": output, "output_old": output_old,
		"cook_progress": cook_progress, "charcoal_acc": charcoal_acc,
	}


## Save é dado não confiável: tudo é cortado na faixa. Save antigo (só `seconds_left`) carrega
## sem fila nem saída.
func load_save_data(data: Dictionary) -> void:
	_seconds_left = clampf(_read_float(data.get("seconds_left")), 0.0, max_seconds)
	var raws := get_raw_items()
	var made: Array = [charcoal_item]
	for raw in raws:
		made.append(get_cooked(raw))
	# Cru e assado que estragaram na fogueira (carne podre, comida estragada) ficam na saída.
	for item: ItemData in raws + made.slice(1):
		if item.is_perishable() and not made.has(item.spoils_into):
			made.append(item.spoils_into)
	queue = _read_counts(data.get("queue"), queue_capacity, raws)
	queue_old = SpoilRules.sanitize(queue, _read_counts(data.get("queue_old"), queue_capacity, raws))
	output = _read_counts(data.get("output"), output_capacity + 12, made)
	output_old = SpoilRules.sanitize(output, _read_counts(data.get("output_old"), output_capacity + 12, made))
	cook_progress = clampf(_read_float(data.get("cook_progress")), 0.0, cook_seconds)
	charcoal_acc = clampi(DinoGenes.to_int(data.get("charcoal_acc"), 0), 0, 1000)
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


func _get_sender() -> int:
	var sender := multiplayer.get_remote_sender_id()
	return multiplayer.get_unique_id() if sender == 0 else sender


func _find_player(peer_id: int) -> Player:
	for player: Player in get_tree().get_nodes_in_group(Player.PLAYERS_GROUP):
		if player.get_multiplayer_authority() == peer_id:
			return player
	return null


## Avisa quem mexe: no próprio host é direto, nos outros vai pela rede.
func _reply(peer_id: int, text_key: String) -> void:
	if peer_id == multiplayer.get_unique_id():
		notice.emit(text_key)
	elif peer_id in multiplayer.get_peers():
		_receive_notice.rpc_id(peer_id, text_key)


@rpc("authority", "call_remote", "reliable")
func _receive_notice(text_key: String) -> void:
	if multiplayer.get_remote_sender_id() == 1 and text_key.begins_with("NOTICE_"):
		notice.emit(text_key)
