class_name Hotbar
extends Node
## Barra rápida do jogador: 9 slots (teclas 1 a 9) com o id de um item cada.
##
## A barra só guarda "atalhos": quem tem os itens de verdade é o Inventory.
## Usar um slot:
## - ferramenta: equipa (usar de novo desequipa);
## - kit de construção e ovo: entram no modo de posicionamento (Builder.start_placement);
## - flecha (a de sono é o antigo dardo): vira a munição ativa e põe o arco na mão (select_ammo);
## - comida e cantil: comem ou bebem (PlayerNeeds);
## - outros itens: nada por enquanto.
## Slot cujo item não está no inventário fica "apagado" (a interface mostra esmaecido).
##
## O dono do jogador escolhe os slots e avisa quem hospeda, que confere e guarda
## (o host precisa dos slots para salvar e da ferramenta equipada para o golpe).
## `equipped_id` é replicado para todos pelo StateSync do jogador, para a
## ferramenta aparecer na mão em todas as telas.

## Os slots ou a quantidade de algum item mudaram (a interface se redesenha).
signal changed
## A ferramenta equipada mudou (inclusive vazia = mão livre).
signal equipped_changed
## Não deu para pôr na barra, com a chave do texto do motivo.
signal assign_failed(reason_key: String)
## Não deu para usar o item do slot, com a chave do texto do motivo.
signal use_failed(reason_key: String)

const SLOT_COUNT: int = 9
## Ações do Input Map, na ordem dos slots.
const SLOT_ACTIONS: Array[StringName] = [
	&"hotbar_1", &"hotbar_2", &"hotbar_3", &"hotbar_4", &"hotbar_5",
	&"hotbar_6", &"hotbar_7", &"hotbar_8", &"hotbar_9",
]

@export var player: Player
@export var inventory: Inventory

## Id da ferramenta na mão (vazio = mão livre). Replicado pela rede.
var equipped_id: StringName = &"":
	set(value):
		if equipped_id == value:
			return
		equipped_id = value
		equipped_changed.emit()
		changed.emit()
## Slot que o controle (D-pad) está apontando.
var selected_slot: int = 0
## Munição que o jogador escolheu (vazio = a padrão). Só o dono do jogador precisa saber:
## o disparo leva o id no pedido e quem hospeda confere.
var ammo_id: StringName = &""

var _slots: Array[StringName] = []


func _init() -> void:
	_slots.resize(SLOT_COUNT)
	_slots.fill(&"")


func _ready() -> void:
	set_process_unhandled_input(is_multiplayer_authority())
	inventory.changed.connect(_on_inventory_changed)


func _unhandled_input(event: InputEvent) -> void:
	if player.is_ui_busy():
		return
	for index in SLOT_COUNT:
		if event.is_action_pressed(SLOT_ACTIONS[index]):
			use_slot(index)
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed(&"hotbar_next"):
		select_slot(selected_slot + 1)
	elif event.is_action_pressed(&"hotbar_prev"):
		select_slot(selected_slot - 1)
	elif event.is_action_pressed(&"hotbar_use"):
		use_slot(selected_slot)
	else:
		return
	get_viewport().set_input_as_handled()


## O item do slot (null se vazio ou desconhecido).
func get_slot_item(index: int) -> ItemData:
	if index < 0 or index >= SLOT_COUNT or _slots[index] == &"":
		return null
	return Catalog.find_item(_slots[index])


## O slot que guarda o item, ou -1.
func find_slot_of(item: ItemData) -> int:
	return _slots.find(item.id) if item != null else -1


## O primeiro slot livre, ou -1 se a barra está cheia.
func find_free_slot() -> int:
	return _slots.find(&"")


## O slot tem item e o jogador ainda o tem no inventário?
func is_slot_available(index: int) -> bool:
	var item := get_slot_item(index)
	return item != null and inventory.get_amount(item) > 0


## A ferramenta na mão agora, ou null (mão livre). Só vale se o item ainda está no
## inventário: quem hospeda usa isto para decidir o golpe.
func get_equipped_tool() -> ItemData:
	if equipped_id == &"":
		return null
	var item := Catalog.find_item(equipped_id)
	if item == null or not item.is_tool() or inventory.get_amount(item) <= 0:
		return null
	return item


## A munição que a arma equipada dispara agora (do tipo que ela aceita). A escolhida, se o jogador ainda a tem; senão a
## primeira que ele tiver, na ordem do catálogo (flecha simples antes da de sono).
func get_active_ammo() -> ItemData:
	var weapon := get_equipped_tool()
	if weapon == null:
		return null
	var chosen := Catalog.find_item(ammo_id) if ammo_id != &"" else null
	if chosen != null and chosen.is_ammo_for(weapon) and inventory.get_amount(chosen) > 0:
		return chosen
	for item in Catalog.get_items():
		if item.is_ammo_for(weapon) and inventory.get_amount(item) > 0:
			return item
	return null


## Move o cursor do controle (dá a volta nas pontas).
func select_slot(index: int) -> void:
	selected_slot = posmod(index, SLOT_COUNT)
	changed.emit()


## Põe o item num slot. Com index = -1, no primeiro livre. Cada item ocupa um
## número só: se já estava em outro slot, sai de lá. Roda no dono do jogador.
func assign(index: int, item: ItemData) -> void:
	if item == null:
		return
	if index == -1:
		if find_slot_of(item) >= 0:
			return
		index = find_free_slot()
		if index < 0:
			assign_failed.emit("NOTICE_HOTBAR_FULL")
			return
	if index < 0 or index >= SLOT_COUNT:
		return
	var ids: Array[StringName] = _slots.duplicate()
	for i in SLOT_COUNT:
		if ids[i] == item.id:
			ids[i] = &""
	ids[index] = item.id
	_commit_slots(ids)


## Esvazia um slot. Roda no dono do jogador.
func clear_slot(index: int) -> void:
	if index < 0 or index >= SLOT_COUNT or _slots[index] == &"":
		return
	var ids: Array[StringName] = _slots.duplicate()
	ids[index] = &""
	_commit_slots(ids)


## Usa o slot (tecla 1 a 9, botão do controle). Roda no dono do jogador.
func use_slot(index: int) -> void:
	if index < 0 or index >= SLOT_COUNT:
		return
	selected_slot = index
	changed.emit()
	if not is_slot_available(index):
		return
	var item := get_slot_item(index)
	if item.is_tool():
		_equip(&"" if equipped_id == item.id else item.id)
	elif item.is_wearable():
		player.equipment.toggle_item(item)
	elif item.is_placeable():
		player.builder.start_placement(item)
	elif item.is_ammo():
		select_ammo(item)
	elif item.resets_points:
		# Chá da memória: a tela pede a confirmação antes de gastar.
		player.progress.ask_reset(item)
	elif item.narcotic_torpor > 0.0:
		# Narcótico: o host acha o dino selvagem que dorme perto (NarcoticApplier).
		player.narcotic_applier.request_apply(item)
	elif item.is_canteen() or item.is_edible_by_player():
		# Comer e beber: o host confere e gasta (PlayerNeeds).
		player.needs.request_use(item)


## Põe a ferramenta na mão pela mochila, sem passar pela tecla: se ela não está na barra,
## entra no primeiro slot livre (a mão direita é sempre um item da barra). Roda no dono.
func equip_tool(item: ItemData) -> void:
	if item == null or not item.is_tool() or inventory.get_amount(item) <= 0:
		return
	if find_slot_of(item) < 0:
		assign(-1, item)
		if find_slot_of(item) < 0:
			return
	_equip(item.id)


## Escolhe a munição e, se a arma na mão não a dispara, equipa uma que dispare (nunca
## desequipa: repetir a tecla só mantém). Sem arma na mochila, avisa. Roda no dono.
func select_ammo(ammo: ItemData) -> void:
	if ammo == null or not ammo.is_ammo() or inventory.get_amount(ammo) <= 0:
		return
	ammo_id = ammo.id
	changed.emit()
	if ammo.is_ammo_for(get_equipped_tool()):
		return
	var weapon := _find_weapon_for(ammo)
	if weapon == null:
		use_failed.emit("NOTICE_NO_BOW")
		return
	equip_tool(weapon)


## Deixa a mão direita livre. Roda no dono.
func unequip_tool() -> void:
	if equipped_id != &"":
		_equip(&"")


## O que o save guarda: os ids dos slots (texto), a ferramenta equipada e a munição escolhida.
func get_save_data() -> Dictionary:
	var ids: Array = []
	for id in _slots:
		ids.append(String(id))
	return {"slots": ids, "equipped": String(equipped_id), "ammo": String(ammo_id)}


## Restaura do save. Dado de arquivo não é confiável: id desconhecido, repetido
## ou que não seja texto vira slot vazio. Roda em todos os computadores com os
## mesmos dados, então não usa rede. Restaure o inventário antes.
func load_save_data(data: Dictionary) -> void:
	var ids := _sanitize(data.get("slots", []))
	_slots = ids
	var wanted := StringName(str(data.get("equipped", "")))
	equipped_id = wanted if _is_valid_equipped(wanted) else &""
	var ammo := Catalog.find_item(StringName(str(data.get("ammo", ""))))
	ammo_id = ammo.id if ammo != null and ammo.is_ammo() else &""
	changed.emit()


## Só quem hospeda: troca a disposição da barra de uma vez (a morte esvazia, a sacolinha
## devolve). Vale no host e no dono, que é quem guarda os slots; quem falta preencher
## vira slot vazio. Não passa pelos outros computadores, que não conhecem o inventário.
func set_layout_from_host(ids: Array) -> void:
	if not multiplayer.is_server():
		return
	_apply_slots(_sanitize(ids))
	var owner_id := get_multiplayer_authority()
	if owner_id != multiplayer.get_unique_id() and owner_id in multiplayer.get_peers():
		_receive_layout.rpc_id(owner_id, PackedStringArray(_slots))


@rpc("any_peer", "reliable")
func _receive_layout(raw: PackedStringArray) -> void:
	if multiplayer.get_remote_sender_id() == 1 and raw.size() == SLOT_COUNT:
		_apply_slots(_sanitize(raw))


func _commit_slots(ids: Array[StringName]) -> void:
	_apply_slots(ids)
	_request_slots.rpc_id(1, PackedStringArray(ids))


func _equip(id: StringName) -> void:
	equipped_id = id
	_request_equip.rpc_id(1, id)


## Troca os slots e solta a ferramenta cujo slot sumiu.
func _apply_slots(ids: Array[StringName]) -> void:
	_slots = ids
	if not _is_valid_equipped(equipped_id):
		equipped_id = &""
	changed.emit()


## Só os ids que existem no catálogo, sem repetir, com exatamente SLOT_COUNT slots.
func _sanitize(raw: Variant) -> Array[StringName]:
	var ids: Array[StringName] = []
	ids.resize(SLOT_COUNT)
	ids.fill(&"")
	if not raw is Array and not raw is PackedStringArray:
		return ids
	var source: Array = Array(raw)
	for index in mini(source.size(), SLOT_COUNT):
		if not source[index] is String and not source[index] is StringName:
			continue
		var item := Catalog.find_item(StringName(source[index]))
		# O id canônico: um item antigo (dardo) entra como o que o substituiu.
		if item != null and not ids.has(item.id):
			ids[index] = item.id
	return ids


## A arma da mochila que dispara a munição: primeiro a que já está na barra. Null sem nenhuma.
func _find_weapon_for(ammo: ItemData) -> ItemData:
	var fallback: ItemData = null
	for item in Catalog.get_items():
		if not ammo.is_ammo_for(item) or inventory.get_amount(item) <= 0:
			continue
		if find_slot_of(item) >= 0:
			return item
		if fallback == null:
			fallback = item
	return fallback


## A ferramenta equipada precisa estar na barra e no inventário.
func _is_valid_equipped(id: StringName) -> bool:
	if id == &"":
		return true
	var item := Catalog.find_item(id)
	return item != null and item.is_tool() and _slots.has(id) and inventory.get_amount(item) > 0


func _on_inventory_changed() -> void:
	# Só o dono e quem hospeda conhecem o inventário de verdade; nos outros
	# computadores ele está vazio e soltaria a ferramenta por engano.
	if (is_multiplayer_authority() or multiplayer.is_server()) and not _is_valid_equipped(equipped_id):
		equipped_id = &""
	changed.emit()


## Quem hospeda guarda os slots enviados pelo dono, depois de conferir.
@rpc("authority", "call_local", "reliable")
func _request_slots(raw: PackedStringArray) -> void:
	if not multiplayer.is_server() or raw.size() != SLOT_COUNT:
		return
	var ids := _sanitize(raw)
	# Se algo foi descartado, o pedido tinha lixo: ignora tudo.
	for index in SLOT_COUNT:
		if String(ids[index]) != raw[index]:
			push_warning("Barra rápida: pedido inválido descartado")
			return
	_apply_slots(ids)


## Quem hospeda confere se a ferramenta é de verdade antes de pôr na mão.
@rpc("authority", "call_local", "reliable")
func _request_equip(id: StringName) -> void:
	if multiplayer.is_server() and _is_valid_equipped(id):
		equipped_id = id
