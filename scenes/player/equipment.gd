class_name Equipment
extends Node
## O que o jogador veste e segura: camisa, calça, botas e a mão esquerda (escudo).
##
## A mão direita não tem cópia aqui: o dono dela é a barra rápida (Hotbar.equipped_id),
## que o golpe, o arco e o boneco já usam. Este nó só a lê.
##
## O item equipado continua no Inventory (o slot guarda só o id, como a barra). Por isso
## ele conta na carga e nada se duplica nem se perde se alguém desconecta. Gastar ou soltar
## a última unidade desequipa.
##
## No co-op, quem hospeda decide: o dono pede (request_equip / request_unequip /
## request_block) e o host confere, guarda e replica pelo StateSync do jogador. A roupa
## (fator do golpe) e o escudo (bloqueio, Vigor) só são calculados no host; o cliente nunca
## decide dano.

## Algum slot mudou, o escudo ergueu/baixou ou a mão direita trocou (o boneco e a interface se redesenham).
signal changed
## Aviso para o dono (chave de texto e, se houver, a chave do nome do item em {item}).
signal notice(text_key: String, item_name_key: String)

## Depois de um gasto de Vigor do escudo, por quanto tempo o host confia mais na própria conta
## do que no Vigor que o dono informou (a rede demora um pouco para trazer o valor novo).
const SPEND_TRUST_MSEC: int = 350

@export var player: Player
@export var inventory: Inventory
@export var hotbar: Hotbar
@export var health: Health

var chest: StringName = &"":
	set(value):
		if chest != value:
			chest = value
			_on_slots_changed()
var legs: StringName = &"":
	set(value):
		if legs != value:
			legs = value
			_on_slots_changed()
var feet: StringName = &"":
	set(value):
		if feet != value:
			feet = value
			_on_slots_changed()
var off_hand: StringName = &"":
	set(value):
		if off_hand != value:
			off_hand = value
			_on_slots_changed()
## Escudo erguido (botão direito pressionado). Quem decide é o host; replicado para todos.
var is_blocking: bool = false:
	set(value):
		if is_blocking != value:
			is_blocking = value
			changed.emit()

var _trusted_vigor: float = 0.0
var _trusted_until_msec: int = 0


func _ready() -> void:
	hotbar.equipped_changed.connect(_on_right_hand_changed)
	if multiplayer.is_server():
		inventory.changed.connect(_on_inventory_changed)
		health.guard = _guard_hit
		health.died.connect(_on_died)
		# O que está vestido ou na mão sai dos lugares da mochila (e volta quando sai).
		changed.connect(_sync_worn)
		# Um save pode ter vestido antes de este nó estar pronto.
		_sync_worn.call_deferred()
		_update_armor()
	else:
		set_physics_process(false)


## Só quem hospeda: o escudo cai sozinho quando deixa de valer (montou, Vigor acabou...).
func _physics_process(_delta: float) -> void:
	if is_blocking and not _can_hold_guard():
		is_blocking = false


# --- Leitura (vale em todos os computadores) ---------------------------------------------

## O item no slot. A mão direita vem da barra e, nos outros computadores, não depende do
## inventário (que ali está vazio): é só o que está na mão.
func get_in_slot(slot: EquipmentRules.Slot) -> ItemData:
	match slot:
		EquipmentRules.Slot.CHEST:
			return _find(chest)
		EquipmentRules.Slot.LEGS:
			return _find(legs)
		EquipmentRules.Slot.FEET:
			return _find(feet)
		EquipmentRules.Slot.OFF_HAND:
			return _find(off_hand)
		EquipmentRules.Slot.RIGHT_HAND:
			return _find(hotbar.equipped_id)
	return null


## O item está vestido ou na mão agora?
func is_equipped(item: ItemData) -> bool:
	if item == null:
		return false
	var slot := EquipmentRules.slot_of(item)
	return slot >= 0 and get_in_slot(slot as EquipmentRules.Slot) == item


## Soma do que as roupas tiram do golpe, já limitada ao teto da armadura.
func get_armor_reduction() -> float:
	var total := 0.0
	for slot: EquipmentRules.Slot in [EquipmentRules.Slot.CHEST, EquipmentRules.Slot.LEGS, EquipmentRules.Slot.FEET]:
		var item := get_in_slot(slot)
		if item != null:
			total += item.damage_reduction
	return minf(total, EquipmentRules.ARMOR_MAX_REDUCTION)


## O escudo na mão esquerda (null se não há), valendo ou não.
func get_shield() -> ItemData:
	var item := get_in_slot(EquipmentRules.Slot.OFF_HAND)
	return item if item != null and item.is_shield() else null


## O que está na mão direita ocupa as duas mãos (arco)? Então o escudo fica suspenso.
func is_shield_suspended() -> bool:
	var right := get_in_slot(EquipmentRules.Slot.RIGHT_HAND)
	return right != null and right.two_handed


## Há escudo na mão esquerda e ele não está suspenso?
func is_shield_active() -> bool:
	return get_shield() != null and not is_shield_suspended()


# --- Pedidos do dono ---------------------------------------------------------------------

## Equipa o item se não está equipado; senão tira. É o que o clique duplo, o botão do detalhe
## e a barra 1 a 9 chamam. Roda no dono do jogador.
func toggle_item(item: ItemData) -> void:
	if item == null or not item.is_equippable():
		return
	if is_equipped(item):
		unequip_slot(EquipmentRules.slot_of(item) as EquipmentRules.Slot)
	else:
		equip_item(item)


## Equipa o item no slot dele. Ferramenta vai para a mão direita (pela barra). Roda no dono.
func equip_item(item: ItemData) -> void:
	if item == null:
		return
	if item.is_tool():
		hotbar.equip_tool(item)
		return
	var slot := EquipmentRules.slot_of(item)
	if slot < 0:
		notice.emit("NOTICE_EQUIP_WRONG_SLOT", "")
		return
	_request_equip.rpc_id(1, EquipmentRules.SLOT_KEYS[slot], item.id)


## Tira o que está no slot (a mão direita fica livre). Roda no dono.
func unequip_slot(slot: EquipmentRules.Slot) -> void:
	if slot == EquipmentRules.Slot.RIGHT_HAND:
		hotbar.unequip_tool()
		return
	_request_equip.rpc_id(1, EquipmentRules.SLOT_KEYS[slot], &"")


## O dono segura ou solta o botão do escudo. O host confere antes de erguer.
func request_block(on: bool) -> void:
	_request_block.rpc_id(1, on)


# --- Host --------------------------------------------------------------------------------

@rpc("authority", "call_local", "reliable")
func _request_equip(slot_key: String, item_id: StringName) -> void:
	if not multiplayer.is_server():
		return
	var slot := EquipmentRules.slot_from_key(slot_key)
	if slot < 0 or slot == EquipmentRules.Slot.RIGHT_HAND or not EquipmentRules.is_sane_id(item_id):
		push_warning("Equipamento: pedido inválido descartado")
		return
	if health.is_dead():
		return
	if item_id == &"":
		var old := get_in_slot(slot as EquipmentRules.Slot)
		_write_slot(slot as EquipmentRules.Slot, &"")
		if old != null:
			_notify(&"NOTICE_EQUIP_OFF", old.name_key)
		return
	var item := Catalog.find_item(item_id)
	if item == null or inventory.get_amount(item) <= 0:
		_notify(&"NOTICE_EQUIP_NOT_FOUND", "")
		return
	if EquipmentRules.slot_of(item) != slot or item.is_tool():
		_notify(&"NOTICE_EQUIP_WRONG_SLOT", "")
		return
	_write_slot(slot as EquipmentRules.Slot, item.id)
	_notify(&"NOTICE_EQUIP_ON", item.name_key)
	if item.is_shield() and is_shield_suspended():
		_notify(&"NOTICE_EQUIP_TWO_HANDED", "")


@rpc("authority", "call_local", "reliable")
func _request_block(on: bool) -> void:
	if not multiplayer.is_server():
		return
	if not on:
		is_blocking = false
		return
	if not is_shield_active():
		is_blocking = false
		if get_shield() != null:
			_notify(&"NOTICE_EQUIP_TWO_HANDED", "")
		return
	if not _can_hold_guard():
		is_blocking = false
		_notify(&"NOTICE_EQUIP_NO_STAMINA_BLOCK", "")
		return
	is_blocking = true


## O escudo pode continuar erguido agora? Escudo valendo, a pé, vivo e com Vigor.
func _can_hold_guard() -> bool:
	if not is_shield_active() or health.is_dead() or player.rider.is_mounted():
		return false
	return _known_vigor() > 0.0 and not _known_exhausted()


## Chamado pela Health a cada golpe com fonte (só no host). Devolve o fator do escudo:
## 1.0 se não bloqueou; o fator do escudo (0,5) se bloqueou e o Vigor aguentou. Sem Vigor a
## guarda quebra: o golpe passa só com a roupa e o escudo cai.
func _guard_hit(amount: float, armor: float, source: Node3D) -> float:
	if not is_blocking or source == null or not is_instance_valid(source):
		return 1.0
	var shield := get_shield()
	if shield == null or not _can_hold_guard():
		is_blocking = false
		return 1.0
	var to_source := source.global_position - player.global_position
	if not EquipmentRules.is_in_block_arc(player.get_facing(), to_source):
		return 1.0
	var factor := 1.0 - shield.block_reduction
	var absorbed := amount * (armor - EquipmentRules.final_multiplier(armor, factor))
	if not _charge_vigor(EquipmentRules.block_cost(absorbed)):
		is_blocking = false
		_notify(&"NOTICE_EQUIP_GUARD_BROKEN", "")
		return 1.0
	return factor


# --- Vigor do dono, visto pelo host ------------------------------------------------------

func _known_vigor() -> float:
	if player.is_multiplayer_authority():
		return player.stamina.get_stamina()
	if Time.get_ticks_msec() < _trusted_until_msec:
		return minf(_trusted_vigor, player.net_stamina)
	return player.net_stamina


func _known_exhausted() -> bool:
	if player.is_multiplayer_authority():
		return not player.stamina.can_sprint()
	return player.net_exhausted


## Gasta o Vigor do escudo. No jogador do próprio host é direto; nos outros, o host manda o
## dono gastar e guarda a conta para o próximo golpe não ver o valor velho.
func _charge_vigor(cost: float) -> bool:
	if player.is_multiplayer_authority():
		return player.stamina.spend_guard(cost)
	var known := _known_vigor()
	var owner_id := player.get_multiplayer_authority()
	if known < cost or _known_exhausted():
		_trusted_vigor = 0.0
		_trusted_until_msec = Time.get_ticks_msec() + SPEND_TRUST_MSEC
		if owner_id in multiplayer.get_peers():
			_receive_guard_cost.rpc_id(owner_id, 0.0, true)
		return false
	_trusted_vigor = known - cost
	_trusted_until_msec = Time.get_ticks_msec() + SPEND_TRUST_MSEC
	if owner_id in multiplayer.get_peers():
		_receive_guard_cost.rpc_id(owner_id, cost, false)
	return true


## No dono do jogador: o host mandou gastar Vigor do escudo (ou quebrar a guarda).
@rpc("any_peer", "reliable")
func _receive_guard_cost(cost: float, broken: bool) -> void:
	if multiplayer.get_remote_sender_id() != 1 or not is_finite(cost):
		return
	if broken:
		player.stamina.spend_guard(INF)
	else:
		player.stamina.spend_guard(clampf(cost, 0.0, 100.0))


# --- Save --------------------------------------------------------------------------------

## O que o save guarda: o nome de cada slot e o id do item. A mão direita fica em hotbar.equipped.
func get_save_data() -> Dictionary:
	return {
		"chest": String(chest),
		"legs": String(legs),
		"feet": String(feet),
		"off_hand": String(off_hand),
	}


## Restaura do save, só no host (os outros recebem pela replicação). Dado de arquivo não é
## confiável: id desconhecido, peça no slot errado ou item que o jogador não tem é descartado,
## sem erro. Escudo com arma de duas mãos fica suspenso, não é descartado.
## Restaure o inventário e a barra antes. Não dispara aviso nenhum.
func load_save_data(data: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	for slot in EquipmentRules.OWN_SLOTS:
		var raw: Variant = data.get(EquipmentRules.SLOT_KEYS[slot], "")
		_write_slot(slot, _validated_id(slot, raw))
	is_blocking = false


func _validated_id(slot: EquipmentRules.Slot, raw: Variant) -> StringName:
	if not EquipmentRules.is_sane_id(raw) or String(raw).is_empty():
		return &""
	var item := Catalog.find_item(StringName(raw))
	if item == null or EquipmentRules.slot_of(item) != slot or item.is_tool():
		return &""
	return item.id if inventory.get_amount(item) > 0 else &""


# --- Interno -----------------------------------------------------------------------------

func _find(id: StringName) -> ItemData:
	return Catalog.find_item(id) if id != &"" else null


func _write_slot(slot: EquipmentRules.Slot, id: StringName) -> void:
	match slot:
		EquipmentRules.Slot.CHEST:
			chest = id
		EquipmentRules.Slot.LEGS:
			legs = id
		EquipmentRules.Slot.FEET:
			feet = id
		EquipmentRules.Slot.OFF_HAND:
			off_hand = id


func _on_slots_changed() -> void:
	if is_inside_tree() and multiplayer.is_server():
		_update_armor()
		if is_blocking and not is_shield_active():
			is_blocking = false
	changed.emit()


func _update_armor() -> void:
	health.armor_multiplier = EquipmentRules.armor_multiplier(get_armor_reduction())


func _on_right_hand_changed() -> void:
	if multiplayer.is_server():
		_update_armor()
		if is_blocking and not is_shield_active():
			is_blocking = false
	# A mão direita mudou: o escudo pode ter ficado suspenso ou voltado a valer.
	if is_multiplayer_authority() and get_shield() != null and is_shield_suspended():
		notice.emit("NOTICE_EQUIP_TWO_HANDED", "")
	changed.emit()


## Só no host: conta à mochila o que está vestido ou na mão (não ocupa lugar).
func _sync_worn() -> void:
	var worn: Array[ItemData] = []
	for slot: EquipmentRules.Slot in EquipmentRules.SLOT_KEYS:
		var item := get_in_slot(slot)
		if item != null and inventory.get_amount(item) > 0:
			worn.append(item)
	inventory.set_worn(worn)


## Só no host: o item acabou no inventário, então sai do corpo.
func _on_inventory_changed() -> void:
	for slot in EquipmentRules.OWN_SLOTS:
		var item := get_in_slot(slot)
		if item != null and inventory.get_amount(item) <= 0:
			_write_slot(slot, &"")
			_notify(&"NOTICE_EQUIP_OFF", item.name_key)


func _on_died() -> void:
	is_blocking = false


## Só no host: avisa o dono do jogador.
func _notify(text_key: StringName, item_name_key: String) -> void:
	var owner_id := player.get_multiplayer_authority()
	if owner_id == multiplayer.get_unique_id():
		notice.emit(String(text_key), item_name_key)
	elif owner_id in multiplayer.get_peers():
		_receive_notice.rpc_id(owner_id, text_key, item_name_key)


@rpc("any_peer", "reliable")
func _receive_notice(text_key: StringName, item_name_key: String) -> void:
	if multiplayer.get_remote_sender_id() != 1 or not String(text_key).begins_with("NOTICE_EQUIP_"):
		return
	notice.emit(String(text_key), item_name_key.left(64))
