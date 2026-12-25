class_name PlayerNeeds
extends Node
## Fome e sede do jogador, mais os goles de água do cantil. Specs: `progressao-jogador.md` (seção 4)
## e `fogueira-comida-pilao.md` (A2); os números ficam em NeedsConfig.
##
## Só quem hospeda decide: ele faz as duas barras caírem, aplica o dano em 0 (fome e sede somam,
## sem piso: dão dano até a morte) e confere cada pedido de comer ou beber. O dono recebe o
## estado completo quando um valor inteiro muda e mostra as barras. Dado de rede ou de save é
## limitado antes de valer. Aqui não há tela nem tecla: a interface só escuta os sinais.

## Qualquer valor mudou (a interface refaz as barras e as linhas).
signal changed
## Aviso para o dono (chave de texts.csv): "Com fome", "Sem fome"...
signal notice(text_key: String)
## Comeu um alimento (só no host; beber do cantil não conta).
signal ate(item: ItemData)

## Maior tamanho de id de item aceito num pedido.
const MAX_ID_LENGTH: int = 64
## Teto de goles aceito da rede (o dono ainda pode estar sem o inventário novo).
const MAX_NET_SIPS: int = 100000
const CAUSE_HUNGER: StringName = &"hunger"
const CAUSE_THIRST: StringName = &"thirst"
const CAUSE_BOTH: StringName = &"both"

@export var player: Player

var hunger: float = 100.0
var thirst: float = 100.0
## Goles de água nos cantis do jogador (no máximo `canteen_sips` por cantil que ele tem).
var canteen_sips: int = 0
## Só no host: o que matou por último a fome, a sede ou as duas (vazio se não foi isso).
var last_damage_cause: StringName = &""

var _config: NeedsConfig
var _use_left: float = 0.0
var _well_left: float = 0.0
var _damage_left: float = 0.0
var _damage_cause: StringName = &""
## Último valor inteiro enviado ao dono (só manda de novo quando muda).
var _sent_key: Vector3i = Vector3i(-1, -1, -1)
## Último aviso de cada barra (0 normal; fome: 1 baixa, 2 zerada; sede: 1 baixa, 2 crítica,
## 3 zerada), para avisar uma vez por cruzamento.
var _hunger_level: int = 0
var _thirst_level: int = 0


func _ready() -> void:
	_config = NeedsConfig.get_default()
	hunger = _config.hunger_start
	thirst = _config.thirst_start
	# Os nós irmãos só estão prontos depois do _ready do Player.
	if player != null:
		player.ready.connect(_on_player_ready, CONNECT_ONE_SHOT)
	set_physics_process(multiplayer.is_server())


func _physics_process(delta: float) -> void:
	tick(delta)


func get_config() -> NeedsConfig:
	return _config if _config != null else NeedsConfig.get_default()


## Anda o tempo `delta` segundos (só no host): as barras caem e, em 0, a vida cai em pedaços.
## Parado enquanto o jogador está morto. Público para os testes não esperarem quadros.
func tick(delta: float) -> void:
	if not multiplayer.is_server() or player == null or player.is_dead():
		return
	var config := get_config()
	_use_left = maxf(_use_left - delta, 0.0)
	_well_left = maxf(_well_left - delta, 0.0)
	hunger = maxf(hunger - delta * config.max_hunger / config.hunger_full_to_empty, 0.0)
	thirst = maxf(thirst - delta * config.max_thirst / config.thirst_full_to_empty, 0.0)
	_apply_starvation(delta)
	_check_warnings()
	_publish_if_changed()


# --- Leitura ----------------------------------------------------------------------------------


func get_hunger_fraction() -> float:
	return hunger / get_config().max_hunger


func get_thirst_fraction() -> float:
	return thirst / get_config().max_thirst


## Quantos goles cabem nos cantis que o jogador tem agora.
func get_sip_capacity() -> int:
	var total := 0
	for item in player.inventory.get_items():
		if item.is_canteen():
			total += item.canteen_sips * player.inventory.get_amount(item)
	return total


# --- Comer e beber -----------------------------------------------------------------------------


## No dono: pede ao host para usar um item (comer a fruta, beber do cantil). Só intenção.
func request_use(item: ItemData) -> void:
	if item != null:
		_request_use.rpc_id(1, String(item.id))


@rpc("any_peer", "call_local", "reliable")
func _request_use(item_id: String) -> void:
	if not multiplayer.is_server() or item_id.length() > MAX_ID_LENGTH:
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender != 0 and sender != player.get_multiplayer_authority():
		push_warning("Comer: pedido de quem não é o dono descartado")
		return
	var item := Catalog.find_item(StringName(item_id))
	if item != null:
		use_item(item)


## Só no host: usa uma unidade do item. Devolve "" se deu certo, ou a chave do motivo da recusa
## (o dono também recebe o aviso). Recusa gasta nada.
func use_item(item: ItemData) -> String:
	if not multiplayer.is_server() or player.is_dead() or item == null:
		return "NOTICE_NOT_EDIBLE"
	if player.inventory.get_amount(item) < 1:
		return "NOTICE_MISSING_ITEMS"
	if _use_left > 0.0:
		return "NOTICE_WAIT"
	var reason := _check_use(item)
	if not reason.is_empty():
		_notify(reason)
		return reason
	if item.is_canteen():
		canteen_sips -= 1
		thirst = minf(thirst + get_config().sip_value, get_config().max_thirst)
	else:
		player.inventory.spend({item: 1})
		hunger = minf(hunger + item.player_food, get_config().max_hunger)
		thirst = minf(thirst + item.player_thirst, get_config().max_thirst)
	_use_left = get_config().use_cooldown
	_check_warnings()
	_publish()
	if not item.is_canteen():
		ate.emit(item)
	return ""


## O motivo de não poder usar o item agora, ou "" se pode.
func _check_use(item: ItemData) -> String:
	var config := get_config()
	if item.is_canteen():
		if canteen_sips < 1:
			return "NOTICE_CANTEEN_EMPTY"
		if thirst >= config.refuse_at:
			return "NOTICE_NOT_THIRSTY"
		return ""
	if not item.is_edible_by_player():
		return "NOTICE_NOT_EDIBLE"
	var helps_hunger := item.player_food > 0.0 and hunger < config.refuse_at
	var helps_thirst := item.player_thirst > 0.0 and thirst < config.refuse_at
	if not helps_hunger and not helps_thirst:
		return "NOTICE_NOT_HUNGRY" if item.player_food > 0.0 else "NOTICE_NOT_THIRSTY"
	return ""


## Só no host: gasta 1 gole fora do corpo (regar). Falso sem água; com cantil vazio, avisa.
func spend_sip() -> bool:
	if not multiplayer.is_server() or player.is_dead():
		return false
	if canteen_sips < 1:
		if get_sip_capacity() > 0:
			_notify("NOTICE_CANTEEN_EMPTY")
		return false
	canteen_sips -= 1
	_publish()
	return true


## Só no host: o poço enche o cantil (um cantil por uso) ou, sem cantil nenhum, mata a sede de
## uma vez. Devolve "" se deu certo ou a chave do motivo. Um uso a cada `well_cooldown` s por jogador.
func use_well() -> String:
	if not multiplayer.is_server() or player.is_dead():
		return "NOTICE_NOT_EDIBLE"
	var config := get_config()
	if _well_left > 0.0:
		_notify("NOTICE_WELL_WAIT")
		return "NOTICE_WELL_WAIT"
	var capacity := get_sip_capacity()
	if capacity > 0:
		if canteen_sips >= capacity:
			_notify("NOTICE_CANTEEN_FULL")
			return "NOTICE_CANTEEN_FULL"
		canteen_sips = mini(canteen_sips + config.canteen_sips, capacity)
	else:
		# Sem cantil não há como levar água: bebe direto, para a sede nunca ficar sem saída.
		if thirst >= config.refuse_at:
			_notify("NOTICE_NOT_THIRSTY")
			return "NOTICE_NOT_THIRSTY"
		thirst = config.max_thirst
	_well_left = config.well_cooldown
	_check_warnings()
	_publish()
	return ""


## Só no host: o jogador renasceu. Fome e sede voltam ao valor do respawn; os goles se perdem
## com os cantis (que vão para a sacolinha).
func reset_for_respawn() -> void:
	if not multiplayer.is_server():
		return
	hunger = get_config().respawn_value
	thirst = get_config().respawn_value
	canteen_sips = mini(canteen_sips, get_sip_capacity())
	_use_left = 0.0
	_well_left = 0.0
	_damage_left = 0.0
	_damage_cause = &""
	_hunger_level = 0
	_thirst_level = 0
	_publish()


# --- Estado, rede e save -----------------------------------------------------------------------


func get_state() -> Dictionary:
	return {"hunger": hunger, "thirst": thirst, "sips": canteen_sips}


func get_save_data() -> Dictionary:
	return get_state()


## Restaura do save. Save antigo não tem a chave: fome e sede começam cheias (100), para o
## jogador de um mundo antigo não entrar com fome. Dado de arquivo não é confiável: limitado.
## Não dispara aviso nem dano. Restaure o inventário antes (os goles dependem dos cantis).
func load_save_data(data: Variant) -> void:
	_apply_state(data if data is Dictionary else {}, get_config().max_hunger, get_config().max_thirst, get_sip_capacity())
	_hunger_level = _level_of(hunger)
	_thirst_level = _thirst_level_of(thirst)
	_sync_water_weight()
	_sent_key = Vector3i(-1, -1, -1)
	changed.emit()


@rpc("authority", "call_remote", "reliable")
func _receive_state(data: Dictionary) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	_apply_state(data, hunger, thirst, MAX_NET_SIPS)
	_sync_water_weight()
	changed.emit()


@rpc("authority", "call_remote", "reliable")
func _receive_notice(text_key: String) -> void:
	if multiplayer.get_remote_sender_id() == 1 and text_key.begins_with("NOTICE_") and text_key.length() <= 40:
		notice.emit(text_key)


func _apply_state(data: Dictionary, default_hunger: float, default_thirst: float, sip_limit: int) -> void:
	var config := get_config()
	hunger = _clean_float(data.get("hunger"), default_hunger, config.max_hunger)
	thirst = _clean_float(data.get("thirst"), default_thirst, config.max_thirst)
	var raw: Variant = data.get("sips")
	var sips := int(raw) if (raw is float or raw is int) and is_finite(float(raw)) else 0
	canteen_sips = clampi(sips, 0, sip_limit)


func _clean_float(value: Variant, fallback: float, upper: float) -> float:
	if (value is float or value is int) and is_finite(float(value)):
		return clampf(float(value), 0.0, upper)
	return fallback


# --- Internos ----------------------------------------------------------------------------------


func _apply_starvation(delta: float) -> void:
	var config := get_config()
	var rate := config.damage_rate(hunger, thirst)
	if rate <= 0.0:
		_damage_left = 0.0
		return
	_damage_cause = CAUSE_BOTH if hunger <= 0.0 and thirst <= 0.0 else (CAUSE_HUNGER if hunger <= 0.0 else CAUSE_THIRST)
	_damage_left += delta
	if _damage_left >= config.damage_interval:
		var chunk := _damage_left
		_damage_left = 0.0
		last_damage_cause = _damage_cause
		# Sem fonte: o dano passa inteiro (sem roupa, escudo ou teto de golpe de dino).
		player.health.take_damage(rate * chunk, null)


func _check_warnings() -> void:
	var hunger_level := _level_of(hunger)
	if hunger_level != _hunger_level:
		if hunger_level > _hunger_level:
			_notify("NOTICE_STARVING" if hunger_level == 2 else "NOTICE_HUNGRY")
		_hunger_level = hunger_level
	var thirst_level := _thirst_level_of(thirst)
	if thirst_level != _thirst_level:
		if thirst_level > _thirst_level:
			_notify(["NOTICE_THIRSTY", "NOTICE_VERY_THIRSTY", "NOTICE_DEHYDRATED"][thirst_level - 1])
		_thirst_level = thirst_level


## 0 normal, 1 baixo (no aviso ou abaixo), 2 zerado.
func _level_of(value: float) -> int:
	if value <= 0.0:
		return 2
	return 1 if value <= get_config().warn_at else 0


## 0 normal, 1 baixa, 2 crítica, 3 zerada.
func _thirst_level_of(value: float) -> int:
	if value <= 0.0:
		return 3
	if value <= get_config().thirst_critical_at:
		return 2
	return 1 if value <= get_config().thirst_warn_at else 0


func _notify(text_key: String) -> void:
	notice.emit(text_key)
	var owner_id := player.get_multiplayer_authority()
	if owner_id != multiplayer.get_unique_id() and owner_id in multiplayer.get_peers():
		_receive_notice.rpc_id(owner_id, text_key)


func _publish_if_changed() -> void:
	var key := Vector3i(roundi(hunger), roundi(thirst), canteen_sips)
	if key != _sent_key:
		_publish()


func _publish() -> void:
	_sent_key = Vector3i(roundi(hunger), roundi(thirst), canteen_sips)
	canteen_sips = mini(canteen_sips, get_sip_capacity())
	_sync_water_weight()
	changed.emit()
	var owner_id := player.get_multiplayer_authority()
	if owner_id != multiplayer.get_unique_id() and owner_id in multiplayer.get_peers():
		_receive_state.rpc_id(owner_id, get_state())


## A água do cantil pesa (conta na Carga).
func _sync_water_weight() -> void:
	if player != null and player.inventory != null:
		player.inventory.extra_weight = canteen_sips * get_config().sip_weight


## Perdeu um cantil (soltou, morreu, guardou): os goles que sobram não cabem em lugar nenhum.
func _on_inventory_changed() -> void:
	if not multiplayer.is_server():
		return
	if canteen_sips > get_sip_capacity():
		_publish()


func _on_player_ready() -> void:
	player.inventory.changed.connect(_on_inventory_changed)
