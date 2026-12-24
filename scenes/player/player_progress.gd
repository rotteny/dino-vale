class_name PlayerProgress
extends Node
## Progressão de um jogador: nível, XP, pontos e os atributos que sobem com eles (Vida, Vigor
## e Carga). Spec: `docs/specs/progressao-jogador.md`; os números ficam em ProgressionConfig.
##
## Só quem hospeda decide. O XP é sempre concedido aqui, pelo host, nunca informado pelo
## cliente; o pedido de gastar ponto vem do dono e o host confere tudo. O dono recebe o estado
## completo a cada mudança (é dele a Carga e o Vigor máximo, que o computador dele calcula).
## Tudo o que chega por rede ou save é limitado antes de valer.

## O estado mudou (nível, XP, pontos): a tela refaz as linhas.
signal changed
## Subiu de nível (só em quem hospeda).
signal leveled_up(level: int)
## Só no host: os fatos de jogo, antes de qualquer conta de XP (cota ou nível máximo não os
## escondem). Os primeiros passos ouvem.
signal recipe_crafted(recipe: RecipeData)
signal scene_built(scene_path: String)
signal dino_tamed(dino: Dino)
## No dono: usou o Chá da memória e há pontos gastos; a tela pede a confirmação.
signal reset_asked(item: ItemData)
## No dono: resultado do pedido de restituição ("" = pontos devolvidos, ou a chave do motivo).
signal reset_result(notice_key: String)

## Maior quantidade de pontos aceita num pedido de gasto.
const MAX_SPEND_REQUEST: int = 25
## Tamanho de uma lista de ids que o save ou a rede pode trazer (receitas, espécies, domas).
const MAX_TRACKED_IDS: int = 2000
const MAX_ID_LENGTH: int = 64
## Segundos entre uma procura de espécie nova por perto.
const DISCOVERY_SCAN_SECONDS: float = 1.0

@export var player: Player

var level: int = 1
## XP dentro do nível atual.
var xp: int = 0
var free_points: int = 0

var _config: ProgressionConfig
var _spent: Dictionary[StringName, int] = {
	ProgressionConfig.ATTR_HEALTH: 0,
	ProgressionConfig.ATTR_STAMINA: 0,
	ProgressionConfig.ATTR_CARRY: 0,
}
## Só no host: relógio de jogo e contadores das cotas da hora atual.
var _clock: float = 0.0
var _gather_xp: float = 0.0
var _build_xp: float = 0.0
var _passive_xp: float = 0.0
var _craft_counts: Dictionary = {}
var _kill_counts: Dictionary = {}
## Receitas já fabricadas, espécies já vistas e dinos já domados (por nome), para o bônus único.
var _crafted: Dictionary = {}
var _species_seen: Dictionary = {}
var _tamed_ids: Dictionary = {}
## Fração de XP que sobrou de uma conta com cota (para não sumir meio ponto a cada vez).
var _xp_fraction: float = 0.0
var _scan_left: float = 0.0


func _ready() -> void:
	_config = ProgressionConfig.get_default()
	# Os nós irmãos só estão prontos depois do _ready do Player.
	if player != null:
		player.ready.connect(_apply_attributes, CONNECT_ONE_SHOT)
	set_physics_process(multiplayer.is_server())


func _physics_process(delta: float) -> void:
	tick(delta)


func get_config() -> ProgressionConfig:
	return _config if _config != null else ProgressionConfig.get_default()


## Anda o relógio de jogo `delta` segundos (só no host): zera as cotas a cada hora e procura
## espécies novas por perto. Público para os testes não esperarem quadros.
func tick(delta: float) -> void:
	if not multiplayer.is_server():
		return
	_clock += delta
	if _clock >= get_config().hour_seconds:
		_clock = fmod(_clock, get_config().hour_seconds)
		_reset_quotas()
	_scan_left -= delta
	if _scan_left <= 0.0:
		_scan_left = DISCOVERY_SCAN_SECONDS
		scan_discoveries()


# --- Leitura --------------------------------------------------------------------------------


func get_points(attr: StringName) -> int:
	return _spent.get(attr, 0)


func get_attribute_value(attr: StringName) -> float:
	return get_config().attribute_value(attr, get_points(attr))


## O atributo já está no teto de pontos?
func is_capped(attr: StringName) -> bool:
	return get_points(attr) >= get_config().max_points_per_attribute


func is_max_level() -> bool:
	return level >= get_config().max_level


func get_xp_needed() -> int:
	return get_config().xp_to_next(level)


## XP gasto de uma cota da hora (para os testes e a tela).
func get_quota_used(kind: StringName) -> float:
	match kind:
		&"gather":
			return _gather_xp
		&"build":
			return _build_xp
		&"passive":
			return _passive_xp
	return 0.0


# --- XP: concessão (só no host) ---------------------------------------------------------------


## Dá XP inteiro, sem cota, e sobe de nível o que der. Devolve o XP dado. Base de todas as
## fontes e o "comando manual" dos testes.
func add_xp(amount: int) -> int:
	if not multiplayer.is_server() or amount <= 0 or is_max_level():
		return 0
	xp += amount
	var gained := 0
	while not is_max_level() and xp >= get_xp_needed():
		xp -= get_xp_needed()
		level += 1
		free_points += get_config().points_per_level
		gained += 1
	if is_max_level():
		xp = 0
	if gained > 0:
		leveled_up.emit(level)
		if player != null:
			player.send_activity(&"gain", "LOG_LEVEL_UP", str(level))
	_publish()
	return amount


## Coleta (à mão ou com ferramenta), com a cota de coleta por hora.
func award_gather(_item: ItemData, amount: int, by_tool: bool) -> int:
	var config := get_config()
	var raw := float((config.gather_tool_xp if by_tool else config.gather_hand_xp) * maxi(amount, 0))
	return _grant(_apply_quota(raw, &"gather", config.gather_quota_xp, config.gather_over_rate))


## Fabricar: 4 + 2 x tier, cheio nas 5 primeiras vezes da receita na hora; e +50 na primeira
## vez que o personagem fabrica a receita.
func award_craft(recipe: RecipeData) -> int:
	if recipe == null or recipe.result_item == null:
		return 0
	recipe_crafted.emit(recipe)
	var config := get_config()
	var id := String(recipe.result_item.id)
	var count: int = _craft_counts.get(id, 0)
	var raw := float(config.craft_base_xp + config.craft_tier_xp * get_recipe_tier(recipe))
	var amount := raw if count < config.craft_full_per_recipe else raw * config.craft_over_rate
	if _craft_counts.size() < MAX_TRACKED_IDS:
		_craft_counts[id] = count + 1
	if not _crafted.has(id) and _crafted.size() < MAX_TRACKED_IDS:
		_crafted[id] = true
		amount += float(config.first_craft_xp)
	return _grant(amount)


## Tier da receita (1 palha, 2 madeira, 3 pedra): pelo material do item fabricado (kit_thatch_wall
## é palha) e, sem material no nome, pelo maior tier entre os ingredientes.
func get_recipe_tier(recipe: RecipeData) -> int:
	for word: String in get_config().material_tiers:
		if String(recipe.result_item.id).contains(word):
			return get_config().material_tiers[word]
	var tier := 1
	for ingredient: ItemData in recipe.ingredients:
		tier = maxi(tier, int(get_config().item_tiers.get(String(ingredient.id), 1)))
	return tier


## Peça posta: o XP vem do material (prefixo do nome da cena), com a cota de construção.
func award_build(scene_path: String) -> int:
	scene_built.emit(scene_path)
	var config := get_config()
	var material := scene_path.get_file().get_basename().get_slice("_", 0)
	var raw := float(config.build_xp.get(material, 0))
	return _grant(_apply_quota(raw, &"build", config.build_quota_xp, config.build_over_rate))


## Doma: 80 + 6 x nível do dino, uma vez por dino (pelo nome dele).
func award_tame(dino: Dino) -> int:
	if dino == null:
		return 0
	dino_tamed.emit(dino)
	var key := String(dino.name)
	if _tamed_ids.has(key) or _tamed_ids.size() >= MAX_TRACKED_IDS:
		return 0
	_tamed_ids[key] = true
	var config := get_config()
	return _grant(float(config.tame_base_xp + config.tame_per_level_xp * dino.taming.get_level()))


## Morte de um selvagem: 10 + 3 x nível, com a trava de repetir a espécie e de base por perto.
## `share` reduz o ganho (dino do jogador, ver award_dino_kill). Devolve o XP dado.
func award_kill(victim: Dino, share: float = 1.0) -> int:
	return _grant(_take_kill_value(victim) * share)


## Esfolar uma carcaça: 8 a 40 pelo tamanho do corpo, uma vez por corpo e nunca de dino domado.
func award_carcass(body: Dino) -> int:
	if body == null or body.taming.is_tamed() or body.has_meta(&"xp_carcass_paid"):
		return 0
	body.set_meta(&"xp_carcass_paid", true)
	var config := get_config()
	var span := maxf(config.carcass_large_length - config.carcass_small_length, 0.001)
	var size := clampf((body.species.body_length - config.carcass_small_length) / span, 0.0, 1.0)
	return _grant(lerpf(float(config.carcass_min_xp), float(config.carcass_max_xp), size))


## Espécies novas a menos de 30 m: +40 uma vez por espécie. Chamada pelo `tick`.
func scan_discoveries() -> int:
	if player == null or player.is_dead():
		return 0
	var config := get_config()
	var radius_squared := config.discovery_radius * config.discovery_radius
	var total := 0
	for being: Node in get_tree().get_nodes_in_group(Dino.BEINGS_GROUP):
		var dino := being as Dino
		if dino == null or dino.health.is_dead() or dino.species == null:
			continue
		var key := String(dino.species.id)
		if _species_seen.has(key) or _species_seen.size() >= MAX_TRACKED_IDS:
			continue
		if player.global_position.distance_squared_to(dino.global_position) > radius_squared:
			continue
		_species_seen[key] = true
		total += _grant(float(config.discovery_xp))
	return total


# --- XP passivo dos dinos (P4) ---------------------------------------------------------------


## O dino do jogador coletou no golpe (`gained` é {item: quantidade}): 25% do valor da coleta,
## se o dono está a até 80 m. Só conta no teto passivo.
func award_dino_gather(dino: Dino, gained: Dictionary) -> int:
	if not _is_near_for_passive(dino):
		return 0
	var config := get_config()
	var raw := 0.0
	for item: ItemData in gained:
		var per_unit := config.gather_hand_xp if _is_hand_item(item) else config.gather_tool_xp
		raw += float(per_unit * int(gained[item]))
	return _grant_passive(raw * config.passive_gather_share)


## O dino do jogador matou um selvagem: 75% do XP de matar com o dono montado nele, 25% fora
## da sela, 0 além de 80 m. Passa pelas mesmas travas de matar e pelo teto passivo.
func award_dino_kill(dino: Dino, victim: Dino) -> int:
	if not _is_near_for_passive(dino) or victim == null:
		return 0
	var config := get_config()
	var mounted := player.rider.get_mount() == dino
	var share := config.passive_kill_mounted_share if mounted else config.passive_kill_free_share
	return _grant_passive(_take_kill_value(victim) * share)


## Quem hospeda: um dino morreu. Quem causou pelo menos 20% do dano recebe o XP cheio (cada um,
## sem dividir); dino domado que causou o dano paga ao dono pela regra passiva.
static func on_dino_killed(victim: Dino) -> void:
	var share := ProgressionConfig.get_default().kill_min_damage_share
	var sources := victim.health.get_damage_shares(share)
	for source: Node3D in sources:
		if source is Player:
			(source as Player).progress.award_kill(victim)
		elif source is Dino:
			var owner_player := (source as Dino).taming.get_tamer()
			if owner_player != null:
				owner_player.progress.award_dino_kill(source as Dino, victim)


## Quem hospeda: o dino coletou no golpe. O dono (se estiver na partida) ganha o XP passivo.
static func on_dino_gathered(dino: Dino, gained: Dictionary) -> void:
	var owner_player := dino.taming.get_tamer()
	if owner_player != null:
		owner_player.progress.award_dino_gather(dino, gained)


## Receitas (ids de item) que o personagem já fabricou.
func get_crafted_ids() -> Array:
	return _crafted.keys()


# --- Gastar pontos ----------------------------------------------------------------------------


## No dono: pede ao host para gastar pontos num atributo. O pedido é só intenção.
func request_spend_point(attr: StringName, qty: int = 1) -> void:
	_request_spend.rpc_id(1, String(attr), qty)


@rpc("any_peer", "call_local", "reliable")
func _request_spend(attr: String, qty: int) -> void:
	if not multiplayer.is_server() or attr.length() > MAX_ID_LENGTH:
		return
	if not accepts_sender(multiplayer.get_remote_sender_id()):
		push_warning("Gastar ponto: pedido de quem não é o dono descartado")
		return
	spend_point(StringName(attr), qty)


## O pedido de gastar ponto só vale vindo do próprio dono (ou da chamada local do host).
func accepts_sender(sender: int) -> bool:
	return sender == 0 or sender == player.get_multiplayer_authority()


## Só no host: gasta até `qty` pontos (o que sobrar, se pedir mais) no atributo. Atributo
## inválido, sem pontos ou no teto: recusa. Devolve quantos pontos gastou.
func spend_point(attr: StringName, qty: int = 1) -> int:
	if not multiplayer.is_server() or not get_config().is_attribute(attr):
		return 0
	if qty < 1 or qty > MAX_SPEND_REQUEST or free_points < 1 or player.is_dead():
		return 0
	var room := get_config().max_points_per_attribute - get_points(attr)
	var amount := mini(mini(qty, free_points), room)
	if amount < 1:
		return 0
	_spent[attr] = get_points(attr) + amount
	free_points -= amount
	_publish()
	return amount


## Só no host: devolve todos os pontos gastos ao saldo (o Chá da memória chama isto, via
## reset_with_item). Nível e XP não mudam. Devolve quantos pontos voltaram.
func reset_points() -> int:
	if not multiplayer.is_server():
		return 0
	var back := 0
	for attr: StringName in _spent:
		back += _spent[attr]
		_spent[attr] = 0
	free_points += back
	_publish()
	return back


# --- Chá da memória (restituir pontos) ------------------------------------------------------


## No dono: o item foi usado. Pede a confirmação na tela (o HUD ouve `reset_asked`); sem nada
## gasto, avisa direto e não pergunta. O pedido ao host só sai depois do "sim".
func ask_reset(item: ItemData) -> void:
	if item == null or not item.resets_points:
		return
	if get_spent_total() < 1:
		reset_result.emit("NOTICE_RESET_NOTHING")
		return
	reset_asked.emit(item)


## No dono: confirmou. O pedido é só intenção (o id do item); o host confere e gasta.
func request_reset(item: ItemData) -> void:
	if item != null and item.resets_points:
		_request_reset.rpc_id(1, String(item.id))


@rpc("any_peer", "call_local", "reliable")
func _request_reset(item_id: String) -> void:
	if not multiplayer.is_server() or item_id.length() > MAX_ID_LENGTH:
		return
	if not accepts_sender(multiplayer.get_remote_sender_id()):
		push_warning("Chá da memória: pedido de quem não é o dono descartado")
		return
	var item := Catalog.find_item(StringName(item_id))
	_report_reset.rpc_id(player.get_multiplayer_authority(), reset_with_item(item))


## Só no host: gasta 1 item de restituição e devolve todos os pontos. Devolve "" se deu certo
## ou a chave do motivo da recusa (sem gastar o item). Público para os testes.
func reset_with_item(item: ItemData) -> String:
	if not multiplayer.is_server() or item == null or not item.resets_points or player.is_dead():
		return "NOTICE_NOT_EDIBLE"
	if player.inventory.get_amount(item) < 1:
		return "NOTICE_MISSING_ITEMS"
	if get_spent_total() < 1:
		return "NOTICE_RESET_NOTHING"
	var cost: Dictionary[ItemData, int] = {item: 1}
	if not player.inventory.spend(cost):
		return "NOTICE_MISSING_ITEMS"
	reset_points()
	return ""


@rpc("authority", "call_local", "reliable")
func _report_reset(notice_key: String) -> void:
	if multiplayer.get_remote_sender_id() in [0, 1]:
		reset_result.emit(notice_key)


## Soma dos pontos gastos nos três atributos.
func get_spent_total() -> int:
	var total := 0
	for attr: StringName in _spent:
		total += _spent[attr]
	return total


# --- Estado, rede e save -----------------------------------------------------------------------


func get_state() -> Dictionary:
	return {
		"level": level,
		"xp": xp,
		"free_points": free_points,
		"spent": {
			"health": get_points(ProgressionConfig.ATTR_HEALTH),
			"stamina": get_points(ProgressionConfig.ATTR_STAMINA),
			"carry": get_points(ProgressionConfig.ATTR_CARRY),
		},
	}


## O que o save do jogador guarda: o estado e, só no save, os contadores das cotas.
func get_save_data() -> Dictionary:
	var data := get_state()
	data["quota"] = {
		"clock": _clock,
		"gather": _gather_xp,
		"build": _build_xp,
		"passive": _passive_xp,
		"crafts": _craft_counts.duplicate(),
		"kills": _kill_counts.duplicate(),
		"crafted": _crafted.keys(),
		"species": _species_seen.keys(),
		"tamed": _tamed_ids.keys(),
	}
	return data


## Restaura o estado do save. Save antigo não tem a chave: fica no nível 1. Dado de arquivo não
## é confiável, então tudo é limitado. Roda em todos os computadores com os mesmos dados.
func load_save_data(data: Variant) -> void:
	_apply_state(data if data is Dictionary else {})
	var quota: Variant = (data as Dictionary).get("quota") if data is Dictionary else null
	if quota is Dictionary:
		var q := quota as Dictionary
		_clock = _clean_float(q.get("clock"), 0.0, get_config().hour_seconds)
		_gather_xp = _clean_float(q.get("gather"), 0.0, 1000000.0)
		_build_xp = _clean_float(q.get("build"), 0.0, 1000000.0)
		_passive_xp = _clean_float(q.get("passive"), 0.0, 1000000.0)
		_craft_counts = _clean_counts(q.get("crafts"))
		_kill_counts = _clean_counts(q.get("kills"))
		_crafted = _clean_ids(q.get("crafted"))
		_species_seen = _clean_ids(q.get("species"))
		_tamed_ids = _clean_ids(q.get("tamed"))
	_apply_attributes()
	changed.emit()


## O host manda o estado completo ao dono depois de cada mudança.
@rpc("authority", "call_remote", "reliable")
func _receive_state(data: Dictionary) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	_apply_state(data)
	_apply_attributes()
	changed.emit()


func _publish() -> void:
	_apply_attributes()
	changed.emit()
	var owner_id := player.get_multiplayer_authority()
	if owner_id != multiplayer.get_unique_id() and owner_id in multiplayer.get_peers():
		_receive_state.rpc_id(owner_id, get_state())


## Põe o estado, limitando cada número: nível 1 a max, XP abaixo do que falta, pontos no teto.
func _apply_state(data: Dictionary) -> void:
	var config := get_config()
	level = clampi(_clean_int(data.get("level"), 1), 1, config.max_level)
	xp = clampi(_clean_int(data.get("xp"), 0), 0, maxi(config.xp_to_next(level) - 1, 0))
	var spent: Variant = data.get("spent")
	var raw: Dictionary = spent if spent is Dictionary else {}
	for attr: StringName in ProgressionConfig.ATTRIBUTES:
		_spent[attr] = clampi(_clean_int(raw.get(String(attr)), 0), 0, config.max_points_per_attribute)
	# Os pontos livres nunca passam do que os níveis deram menos o que já foi gasto.
	var earned := (level - 1) * config.points_per_level
	var used := 0
	for attr: StringName in _spent:
		used += _spent[attr]
	free_points = clampi(_clean_int(data.get("free_points"), 0), 0, maxi(earned - used, 0))


## Põe Vida, Vigor e Carga máximos pelo que os pontos valem. Idempotente: roda em quem hospeda
## (que manda a Vida e valida a Carga) e no dono (Vigor e Carga do computador dele).
func _apply_attributes() -> void:
	if player == null or player.health == null:
		return
	if multiplayer.is_server():
		var health_max := get_attribute_value(ProgressionConfig.ATTR_HEALTH)
		if not is_equal_approx(player.health.max_health, health_max):
			player.health.set_max(health_max)
	var stamina_max := get_attribute_value(ProgressionConfig.ATTR_STAMINA)
	if not is_equal_approx(player.stamina.max_stamina, stamina_max):
		player.stamina.set_max(stamina_max)
	var carry := get_attribute_value(ProgressionConfig.ATTR_CARRY)
	if not is_equal_approx(player.inventory.max_weight, carry):
		player.inventory.max_weight = carry
		player.inventory.changed.emit()


# --- Internos ---------------------------------------------------------------------------------


func _can_award() -> bool:
	return multiplayer.is_server() and player != null and not player.is_dead()


## Soma fracionada: guarda a sobra e dá o inteiro. Só no host, só com jogador vivo.
func _grant(amount: float) -> int:
	if not _can_award() or amount <= 0.0:
		return 0
	_xp_fraction += amount
	var whole := floori(_xp_fraction + 0.000001)
	_xp_fraction -= float(whole)
	return add_xp(whole)


## XP passivo dos dinos: respeita o teto de 300 por hora.
func _grant_passive(raw: float) -> int:
	if not _can_award() or raw <= 0.0:
		return 0
	var room := maxf(float(get_config().passive_cap_xp) - _passive_xp, 0.0)
	var amount := minf(raw, room)
	_passive_xp += amount
	return _grant(amount)


## Aplica uma cota por hora: o que cabe na cota entra cheio, o resto na taxa reduzida.
func _apply_quota(raw: float, kind: StringName, quota: int, over_rate: float) -> float:
	var used := get_quota_used(kind)
	var full := minf(raw, maxf(float(quota) - used, 0.0))
	var over := raw - full
	match kind:
		&"gather":
			_gather_xp += full
		&"build":
			_build_xp += full
	return full + over * over_rate


func _reset_quotas() -> void:
	_gather_xp = 0.0
	_build_xp = 0.0
	_passive_xp = 0.0
	_craft_counts.clear()
	_kill_counts.clear()


## O XP cheio de matar este selvagem (10 + 3 x nível) com a trava de repetir a espécie, e conta a
## morte. 0 para dino domado ou morto perto de uma base.
func _take_kill_value(victim: Dino) -> float:
	if victim == null or victim.taming.is_tamed() or _is_near_base(victim.global_position):
		return 0.0
	var config := get_config()
	var key := String(victim.species.id)
	var count: int = _kill_counts.get(key, 0)
	var factor := maxf(1.0 - config.kill_repeat_penalty * count, config.kill_repeat_floor)
	if _kill_counts.size() < MAX_TRACKED_IDS:
		_kill_counts[key] = count + 1
	return float(config.kill_base_xp + config.kill_per_level_xp * victim.genes.get_level()) * factor


func _is_near_for_passive(dino: Dino) -> bool:
	if not _can_award() or dino == null:
		return false
	var range_limit := get_config().passive_range
	return player.global_position.distance_squared_to(dino.global_position) <= range_limit * range_limit


func _is_hand_item(item: ItemData) -> bool:
	return item.is_fruit or String(item.id) in ["fiber", "thatch", "herb"]


## Há peça de construção a menos de `kill_base_radius` do ponto? (Onde o selvagem renasce.)
func _is_near_base(point: Vector3) -> bool:
	var limit := get_config().kill_base_radius
	for piece: Node in get_tree().get_nodes_in_group(StructureRules.GROUP):
		if piece is Node3D and (piece as Node3D).global_position.distance_to(point) <= limit:
			return true
	return false


static func _clean_int(value: Variant, fallback: int) -> int:
	if (value is int) or (value is float and is_finite(value)):
		return clampi(int(value), -1000000000, 1000000000)
	return fallback


static func _clean_float(value: Variant, low: float, high: float) -> float:
	if (value is float or value is int) and is_finite(float(value)):
		return clampf(float(value), low, high)
	return low


static func _clean_counts(value: Variant) -> Dictionary:
	var result := {}
	if not value is Dictionary:
		return result
	for key: Variant in value:
		if result.size() >= MAX_TRACKED_IDS:
			break
		if key is String and (key as String).length() <= MAX_ID_LENGTH:
			result[key] = clampi(_clean_int(value[key], 0), 0, 1000000)
	return result


static func _clean_ids(value: Variant) -> Dictionary:
	var result := {}
	if not value is Array:
		return result
	for key: Variant in value:
		if result.size() >= MAX_TRACKED_IDS:
			break
		if key is String and (key as String).length() <= MAX_ID_LENGTH:
			result[key] = true
	return result
