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


## Cria a sacolinha em todos os computadores (só o host chama). O conteúdo fica no host.
func drop_bag(owner_name: String, at: Vector3, pack: Dictionary) -> LootBag:
	if LootRules.is_empty(pack) or not at.is_finite():
		return null
	var bag := _spawner.spawn({"owner": owner_name, "position": at}) as LootBag
	if bag != null:
		bag.fallback_position = _get_bag_fallback()
		bag.set_pack(pack)
	return bag


## As sacolinhas que existem agora.
func get_bags() -> Array[LootBag]:
	var bags: Array[LootBag] = []
	for bag: Node in get_tree().get_nodes_in_group(LootBag.GROUP):
		if bag is LootBag and not bag.is_queued_for_deletion():
			bags.append(bag as LootBag)
	return bags


func get_save_data() -> Array:
	var saved: Array = []
	for bag in get_bags():
		saved.append(bag.get_save_data())
	return saved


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
		if drop_bag(data["owner"], spot, LootRules.sanitize(data.get("pack"))) != null:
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
	var position: Variant = data.get("position")
	bag.position = position if position is Vector3 and (position as Vector3).is_finite() else Vector3.ZERO
	return bag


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
