class_name DeathManager
extends Node
## Morte e renascimento dos jogadores, do lado de quem hospeda: guarda os pertences numa
## sacolinha no ponto da morte, escolhe onde o jogador renasce e confere cada pedido.
##
## O mundo cria este nó (código, sem cena) e liga os jogadores com `watch_player`. A tela
## de morte é do dono do jogador (PlayerHud); aqui só chega o pedido de renascer, já
## filtrado pelo Player (só o dono, só morto, só tipos conhecidos).

const BAG_SCENE: PackedScene = preload("res://scenes/mundo/loot_bag.tscn")
## Quantas sacolinhas um save pode trazer (dado de arquivo não é confiável).
const MAX_SAVED_BAGS: int = 500

## Item largado: a que distância à frente ele cai, em metros.
const DROP_DISTANCE: float = 1.2
## Largados do mesmo item e dono a menos disto se juntam num só.
const DROP_MERGE_RADIUS: float = 1.0
## Alturas dos raios que procuram parede entre o jogador e o lugar da queda.
const DROP_RAY_HEIGHTS: Array[float] = [0.3, 1.0]

## Raio do sorteio ao redor do ponto de início, em metros.
var random_radius: float = 25.0
## Distância mínima de um caçador selvagem no lugar sorteado, em metros.
var hunter_clearance: float = 20.0
## Sorteio próprio e semeável (os testes fixam a semente).
var rng := RandomNumberGenerator.new()
## O mundo, para a física e o ponto de início.
var world: Node3D
var spawn_point: Marker3D
## Lugar seguro de um jogador quando o sorteio falha: (Player) -> Vector3.
var safe_spot_for: Callable = Callable()

var _bags_root: Node3D
var _spawner: MultiplayerSpawner


func _enter_tree() -> void:
	rng.randomize()
	_bags_root = Node3D.new()
	_bags_root.name = "LootBags"
	add_child(_bags_root)
	_spawner = MultiplayerSpawner.new()
	_spawner.name = "LootBagSpawner"
	add_child(_spawner)
	_spawner.spawn_path = NodePath("../LootBags")
	_spawner.spawn_function = _create_bag


## Só no host: liga um jogador novo à morte e ao pedido de renascer.
func watch_player(player: Player) -> void:
	player.health.died.connect(_on_player_died.bind(player))
	player.respawn_requested.connect(_on_respawn_requested.bind(player))
	player.inventory.drop_requested.connect(_on_drop_requested.bind(player))


## Cria a sacolinha em todos os computadores (só o host chama). O conteúdo fica no host.
## `debris_id` é o kit da construção quebrada de onde o conteúdo saiu (vazio no resto).
func drop_bag(owner_name: String, at: Vector3, pack: Dictionary, item_id: StringName = &"",
		debris_id: StringName = &"") -> LootBag:
	if LootRules.is_empty(pack) or not at.is_finite():
		return null
	var bag := _spawner.spawn({"owner": owner_name, "position": at, "item": String(item_id),
			"debris": String(debris_id)}) as LootBag
	if bag != null:
		bag.fallback_position = _get_bag_fallback()
		bag.set_pack(pack)
	return bag


## Só no host: tira da mochila e põe no chão, à frente do jogador. As velhas saem primeiro e
## continuam velhas; ovo leva o estado junto. Devolve a sacolinha, ou null se nada saiu.
func drop_item(player: Player, item: ItemData, amount: int) -> LootBag:
	if not multiplayer.is_server() or player.is_dead() or item == null:
		return null
	var inventory := player.inventory
	# Uma sacolinha não guarda mais que isto de um item: o resto fica na mochila.
	amount = mini(amount, LootRules.MAX_STACK)
	if amount < 1 or amount > inventory.get_amount(item):
		return null
	var spot := find_drop_spot(player)
	var merged := _find_drop_near(player.player_name, item.id, spot, amount)
	var pack := merged.get_pack() if merged != null else LootRules.empty_pack()
	var items: Dictionary = pack["items"]
	var id := String(item.id)
	if item.is_egg():
		var eggs: Array = pack["eggs"]
		for i in amount:
			var egg := inventory.take_egg(item.egg_species)
			if egg.is_empty():
				break
			eggs.append(egg)
			items[id] = int(items.get(id, 0)) + 1
	else:
		var old_taken := mini(inventory.get_old_amount(item), amount)
		var cost: Dictionary[ItemData, int] = {item: amount}
		if not inventory.spend(cost):
			return null
		items[id] = int(items.get(id, 0)) + amount
		if old_taken > 0:
			var old: Dictionary = pack["old"]
			old[id] = int(old.get(id, 0)) + old_taken
	if merged != null:
		merged.set_pack(pack)
		return merged
	return drop_bag(player.player_name, spot, LootRules.sanitize(pack), item.id)


## Onde o item largado cai: à frente do jogador, sem atravessar parede, rocha ou árvore; se não
## houver lugar, mais perto, até os pés dele. Montado, mede do chão da montaria.
func find_drop_spot(player: Player) -> Vector3:
	var space := world.get_world_3d().direct_space_state
	var origin := player.global_position
	var mount := player.rider.get_mount()
	if mount != null:
		origin = mount.global_position
	var forward := player.get_facing()
	forward.y = 0.0
	forward = forward.normalized()
	for distance: float in [DROP_DISTANCE, DROP_DISTANCE * 0.5]:
		var spot := origin + forward * distance
		if _is_path_blocked(space, origin, spot):
			continue
		var floor_hit := GroundProbe.find_floor(space, spot)
		if not floor_hit.is_empty() \
				and not GroundProbe.is_inside_solid(space, floor_hit.position + Vector3.UP * 0.1):
			return floor_hit.position
	return GroundProbe.find_bag_spot(space, origin, _get_safe_spot(player))


## As sacolinhas que existem agora.
func get_bags() -> Array[LootBag]:
	var bags: Array[LootBag] = []
	for bag: Node in get_tree().get_nodes_in_group(LootBag.GROUP):
		if bag is LootBag and not bag.is_queued_for_deletion():
			bags.append(bag as LootBag)
	return bags


func get_save_data() -> Array:
	# Os pertences de quem morreu vêm antes: o teto na carga nunca os troca por item largado.
	var saved: Array = []
	var dropped: Array = []
	for bag in get_bags():
		(saved if bag.dropped_item == &"" else dropped).append(bag.get_save_data())
	return saved + dropped


## Recria as sacolinhas do save. Tudo é conferido: dono, posição e pacote.
func load_save_data(raw: Variant) -> void:
	if not raw is Array:
		return
	var count := 0
	for entry: Variant in raw:
		if count >= MAX_SAVED_BAGS or not entry is Dictionary:
			continue
		var data := entry as Dictionary
		var position: Variant = data.get("position")
		if not position is Array or (position as Array).size() != 3 or not data.get("owner") is String:
			continue
		var spot := SaveGame.to_vector(position)
		if not spot.is_finite():
			continue
		var raw_item: Variant = data.get("item")
		var item := Catalog.find_item(StringName(raw_item)) if raw_item is String else null
		var item_id: StringName = item.id if item != null else &""
		var raw_debris: Variant = data.get("debris")
		var debris := Catalog.find_item(StringName(raw_debris)) if raw_debris is String else null
		var debris_id: StringName = debris.id if debris != null else &""
		if drop_bag(data["owner"], spot, LootRules.sanitize(data.get("pack")), item_id, debris_id) != null:
			count += 1


## O sorteio de um lugar livre ao redor do ponto de início.
func pick_random_spot(player: Player) -> Vector3:
	return RespawnRules.pick_random_spot(
		world.get_world_3d().direct_space_state, get_tree(), spawn_point.global_position,
		random_radius, rng, hunter_clearance, _get_safe_spot(player),
	)


func _create_bag(data: Dictionary) -> Node:
	var bag := BAG_SCENE.instantiate() as LootBag
	var owner_value: Variant = data.get("owner")
	bag.owner_name = owner_value if owner_value is String else ""
	var item_value: Variant = data.get("item")
	if item_value is String and Catalog.find_item(StringName(item_value)) != null:
		bag.dropped_item = StringName(item_value)
	var debris_value: Variant = data.get("debris")
	if debris_value is String and Catalog.find_item(StringName(debris_value)) != null:
		bag.debris_id = StringName(debris_value)
	var position: Variant = data.get("position")
	bag.position = position if position is Vector3 and (position as Vector3).is_finite() else Vector3.ZERO
	return bag


func _on_drop_requested(item: ItemData, amount: int, player: Player) -> void:
	if is_instance_valid(player) and not player.is_queued_for_deletion():
		drop_item(player, item, amount)


func _find_drop_near(owner_name: String, item_id: StringName, spot: Vector3, amount: int) -> LootBag:
	for bag in get_bags():
		if bag.dropped_item == item_id and bag.owner_name == owner_name \
				and bag.global_position.distance_to(spot) <= DROP_MERGE_RADIUS \
				and LootRules.count_units(bag.get_pack()) + amount <= LootRules.MAX_STACK:
			return bag
	return null


func _is_path_blocked(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> bool:
	for height in DROP_RAY_HEIGHTS:
		var query := PhysicsRayQueryParameters3D.create(
			from + Vector3.UP * height, to + Vector3.UP * height, GroundProbe.SOLID_MASK
		)
		if not space.intersect_ray(query).is_empty():
			return true
	return false


func _on_player_died(player: Player) -> void:
	if not is_instance_valid(player) or player.is_queued_for_deletion():
		return
	# Montado, desce antes: a sacolinha cai no chão, não na sela.
	player.rider.dismount()
	var pack := LootRules.take_all(player)
	var spot := GroundProbe.find_bag_spot(
		world.get_world_3d().direct_space_state, player.global_position, _get_safe_spot(player)
	)
	drop_bag(player.player_name, spot, pack)
	player.send_death()


func _on_respawn_requested(kind: StringName, player: Player) -> void:
	if not is_instance_valid(player) or player.is_queued_for_deletion() or not player.is_dead():
		return
	var spot: Vector3
	if kind == RespawnRules.KIND_RANDOM:
		spot = pick_random_spot(player)
	else:
		spot = RespawnRules.get_point_position(get_tree(), kind, player.player_name)
	if not spot.is_finite():
		# O saco sumiu enquanto a tela estava aberta: continua morto, com o motivo.
		player.refuse_respawn("DEATH_REFUSED")
		return
	player.revive_at(spot)


func _get_safe_spot(player: Player) -> Vector3:
	if safe_spot_for.is_valid():
		return safe_spot_for.call(player)
	return spawn_point.global_position


func _get_bag_fallback() -> Vector3:
	return spawn_point.global_position + Vector3.UP * 0.1
