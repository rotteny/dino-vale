extends Node3D
## Mundo de teste do protótipo cinza: chão, rampas, árvores e pedras.
##
## Quem hospeda (ou joga sozinho) cria tudo que muda: jogadores, dinos, itens,
## construções e flechas. Os MultiplayerSpawner repetem cada criação nos outros
## computadores, inclusive para quem entra no meio da partida.

## Abaixo dessa altura o jogador caiu para fora do mapa e volta ao início.
const FALL_LIMIT_Y: float = -20.0
const DURABILITY_SCENE: PackedScene = preload("res://scenes/mundo/durability.tscn")
const PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")
const DINO_SCENE: PackedScene = preload("res://scenes/dinos/dino.tscn")
## Galhos espalhados fora da clareira (WorldScatter.scatter_supplies).
const SUPPLY_BRANCH_PREFIX: String = "BranchW"
const SUPPLY_BRANCH_AMOUNT: int = 4
## Pedras soltas espalhadas fora da clareira (WorldScatter.scatter_stones).
const SUPPLY_STONE_PREFIX: String = "StoneW"
const SUPPLY_CLEARANCE: float = 4.0
const PICKUP_SCENE: PackedScene = preload("res://scenes/mundo/pickup.tscn")
const EGG_SCENE: PackedScene = preload("res://scenes/mundo/fertile_egg.tscn")
const MAX_NAME_LENGTH: int = 20
## Segundos que quem teve a entrada recusada tem para sair antes de a conexão ser fechada.
const REFUSED_GRACE: float = 3.0
## Segundos entre um salvamento automático e outro.
const AUTOSAVE_SECONDS: float = 300.0
## Espécies que já existiam no mapa quando o save ainda não anotava "map_species".
const LEGACY_MAP_SPECIES: Array[String] = ["triceratops", "deinonychus", "compsognathus"]
## Segundos de espera quando a zona não tem lugar que sirva (jogador ou construção perto).
const RESPAWN_RETRY_SECONDS: float = 60.0
## Limites do que um save de fora pode trazer de reposições.
const MAX_RESPAWNS: int = 256
const MAX_RESPAWN_SECONDS: float = 86400.0

## Raio, em metros, do sorteio de "lugar aleatório" ao renascer, ao redor do ponto de início.
@export var random_respawn_radius: float = 100.0
## Distância mínima, em metros, de um predador selvagem no lugar sorteado.
@export var respawn_hunter_clearance: float = 40.0

## Dinos e itens colocados no editor, guardados até o mundo ficar pronto.
var _initial_dinos: Array[Dictionary] = []
var _initial_pickups: Array[Dictionary] = []
## Disposição dos recursos deste mundo (ResourceClumps.EVEN ou CLUMPED) e quem os juntou.
var _scatter_version: int = ResourceClumps.CLUMPED
var _clumps: ResourceClumps
## O que o save guarda de cada jogador, pelo nome, inclusive de quem saiu.
var _player_saves: Dictionary = {}
## Donos que ainda não souberam que o calor dos ovos mudou (nome -> true). Vai no save.
var _egg_heat_notices: Dictionary = {}
var _chat: ChatRelay
var _ready_peers: ReadyPeers
var _garden: GardenManager
var _dung: DungManager
## Volta da madeira, pedra e erva do mapa (só quem hospeda usa).
var pickup_returns: PickupReturns
## Ninhos selvagens (a lógica é só do host).
var nests: NestManager
## Morte, sacolinha de pertences e renascimento (só quem hospeda decide).
var _deaths: DeathManager
## Relógio global de estrago (carne apodrece). Só anda no host.
## Só no host: potencial e treino que não podem ir pela rede (ver HostSecrets).
var _secrets := HostSecrets.new()
var _autosave_left: float = AUTOSAVE_SECONDS
## Reposições de selvagens que morreram: {species, position, left}. Só quem hospeda usa. Vão no
## save, senão a vaga se perderia ao fechar o mundo (espécie já conhecida não renasce sozinha).
var pending_respawns: Array[Dictionary] = []
## O mapa (terreno e zonas) e a população de selvagens por zona. A população só existe em quem hospeda.
var layout: MapLayout
var population: WildPopulation

@onready var _player_hud: PlayerHud = $PlayerHud
@onready var _spawn_point: Marker3D = $SpawnPoint
@onready var _players: Node3D = $Players
@onready var _player_spawner: MultiplayerSpawner = $PlayerSpawner
@onready var _dino_spawner: MultiplayerSpawner = $DinoSpawner
@onready var _pickup_spawner: MultiplayerSpawner = $PickupSpawner
@onready var _structure_spawner: MultiplayerSpawner = $StructureSpawner
@onready var _arrow_spawner: MultiplayerSpawner = $ArrowSpawner
@onready var _egg_spawner: MultiplayerSpawner = $EggSpawner


func _enter_tree() -> void:
	add_to_group(Network.WORLD_GROUP)
	_ready_peers = ReadyPeers.new()
	_ready_peers.name = "ReadyPeers"
	_ready_peers.players = $Players
	add_child(_ready_peers)
	_chat = ChatRelay.new()
	_chat.name = "ChatRelay"
	_chat.name_resolver = _get_player_name
	add_child(_chat)
	_deaths = DeathManager.new()
	_deaths.name = "DeathManager"
	_deaths.world = self
	_deaths.spawn_point = $SpawnPoint
	_deaths.random_radius = random_respawn_radius
	_deaths.hunter_clearance = respawn_hunter_clearance
	_deaths.safe_spot_for = func(player: Player) -> Vector3: return _get_spawn_position(player.get_index())
	add_child(_deaths)
	# Relógio de estrago de um save anterior às pilhas (vazio em mundo novo).
	SpoilRules.set_legacy_clock(null)
	_garden = GardenManager.new()
	_garden.name = "GardenManager"
	add_child(_garden)
	_dung = DungManager.new()
	_dung.name = "DungManager"
	_dung.dinos = $Dinos
	_dung.pickups = $Pickups
	_dung.spawn_pickup = spawn_pickup
	add_child(_dung)
	pickup_returns = PickupReturns.new()
	pickup_returns.players = $Players
	pickup_returns.pickups = $Pickups
	pickup_returns.spawn_pickup = spawn_pickup
	add_child(pickup_returns)
	nests = NestManager.new()
	add_child(nests)
	$PlayerSpawner.spawn_function = _create_player
	$DinoSpawner.spawn_function = _create_dino
	$PickupSpawner.spawn_function = _create_pickup
	$StructureSpawner.spawn_function = _create_structure
	$ArrowSpawner.spawn_function = _create_arrow
	$EggSpawner.spawn_function = _create_egg
	_take_initial_nodes()
	_build_map()


## Marcadores das zonas e os recursos de cada uma. Roda em todo computador, antes do primeiro
## `_ready`: o chão pinta o mapa de misturas com a posição das árvores e rochas, e o save e a
## rede acham cada fonte pelo nome (a semente do mapa dá os mesmos nomes em todo lugar).
func _build_map() -> void:
	layout = MapLayout.load_default()
	var zones_root := Node3D.new()
	zones_root.name = "Zones"
	add_child(zones_root)
	for zone in layout.zones:
		var marker := MapZone.new()
		marker.name = String(zone.id)
		marker.data = zone
		marker.position = layout.ground_point(zone.center.x, zone.center.y)
		zones_root.add_child(marker)
	var scatter := WorldScatter.new(layout)
	scatter.scatter_into($Trees, $Rocks, $Bushes)
	var boulders := Node3D.new()
	boulders.name = "Boulders"
	add_child(boulders)
	scatter.scatter_boulders(boulders)
	var flowers := Node3D.new()
	flowers.name = "Flowers"
	add_child(flowers)
	scatter.scatter_flowers(flowers, GardenConfig.get_default(), [$Trees, $Rocks])
	# Fora de $Bushes (nomes e contagem das zonas não mudam), mas salvas junto com os arbustos.
	var oranges := Node3D.new()
	oranges.name = "OrangeTrees"
	add_child(oranges)
	scatter.scatter_orange_trees(oranges, [$Trees, $Rocks, $Bushes, flowers])
	# Por último, com gerador próprio: não muda o lugar de nenhuma fonte dos saves antigos.
	var ores := Node3D.new()
	ores.name = "Ores"
	add_child(ores)
	scatter.scatter_ores(ores, [$Trees, $Rocks, $Bushes, oranges])
	# Galhos e grama fora da clareira (depois de tudo, com gerador próprio).
	var branches := scatter.scatter_supplies($Grass, [$Trees, $Rocks, $Bushes, flowers, oranges, ores])
	for index in branches.size():
		_initial_pickups.append({
			"name": SUPPLY_BRANCH_PREFIX + str(index),
			"item": &"wood",
			"amount": SUPPLY_BRANCH_AMOUNT,
			"transform": Transform3D(Basis(Vector3.UP, float(index)), branches[index]),
		})
	# Mundo salvo antes dos montes mantém tudo onde estava. Quem não hospeda supõe o mundo novo e
	# volta atrás se o dono disser que não é (`_set_scatter_version`).
	_scatter_version = _saved_scatter_version() if multiplayer.is_server() else ResourceClumps.CLUMPED
	var extra_stones: Array[Vector3] = []
	if _scatter_version == ResourceClumps.CLUMPED:
		extra_stones = _gather_clumps(scatter, [boulders, $Bushes, flowers, oranges, ores])
	var placed_stones: Array[Vector3] = []
	for data in _initial_pickups:
		if data["item"] == &"stone":
			placed_stones.append((data["transform"] as Transform3D).origin)
	placed_stones.append_array(extra_stones)
	# No mundo antigo só os galhos espalhados entram, como antes: nenhuma pedra muda de lugar.
	var branch_spots := branches
	if _scatter_version == ResourceClumps.CLUMPED:
		branch_spots = []
		for data in _initial_pickups:
			if data["item"] == &"wood":
				branch_spots.append((data["transform"] as Transform3D).origin)
	var stones := extra_stones
	stones.append_array(scatter.scatter_stones(placed_stones, branch_spots, [$Trees, $Rocks, $Bushes, flowers, oranges, ores, $Grass]))
	for index in stones.size():
		_initial_pickups.append({
			"name": SUPPLY_STONE_PREFIX + str(index),
			"item": &"stone",
			"amount": 1,
			"transform": Transform3D(Basis(Vector3.UP, float(index)), stones[index]),
		})


func _saved_scatter_version() -> int:
	var saved := SaveGame.read()
	if saved.is_empty():
		return ResourceClumps.CLUMPED
	var value: Variant = saved.get("scatter")
	if (value is float or value is int) and int(value) == ResourceClumps.CLUMPED:
		return ResourceClumps.CLUMPED
	return ResourceClumps.EVEN


## Junta árvores, rochas, grama, galhos e pedras das áreas abertas em montes. Devolve os lugares
## das pedras soltas novas.
func _gather_clumps(scatter: WorldScatter, fixed: Array) -> Array[Vector3]:
	_clumps = ResourceClumps.new(layout, scatter)
	for container: Node3D in fixed:
		for node: Node3D in container.get_children():
			var boulder := node as Boulder
			var clearance := boulder.size * WorldScatter.BOULDER_HALF_WIDTH + 2.0 if boulder != null else 2.5
			_clumps.block(node.position.x, node.position.z, clearance)
	for data in _initial_dinos:
		var at: Vector3 = (data["transform"] as Transform3D).origin
		_clumps.block(at.x, at.z, 5.0)
	for data in _initial_pickups:
		if data["item"] == &"herb":
			var at: Vector3 = (data["transform"] as Transform3D).origin
			_clumps.block(at.x, at.z, 1.5)
	_clumps.block(ROUGH_AREA_CENTER.x, ROUGH_AREA_CENTER.z, 15.0)
	var branches: Array[Dictionary] = []
	var stones: Array[Dictionary] = []
	for data in _initial_pickups:
		if data["item"] == &"wood":
			branches.append(data)
		elif data["item"] == &"stone":
			stones.append(data)
	var start := ($SpawnPoint as Node3D).position
	return _clumps.gather($Trees, $Rocks, $Grass, branches, stones, Vector2(start.x, start.z))


## Só o dono manda: o mundo dele é o de antes dos montes.
@rpc("authority", "call_remote", "reliable")
func _set_scatter_version(version: int) -> void:
	if version != ResourceClumps.EVEN or _clumps == null:
		return
	_scatter_version = version
	_clumps.restore()
	get_tree().call_group(GroundSplat.GROUP, "paint")


## Só quem hospeda: liga a população por zona e semeia o que o save não trouxe.
## Em save antigo, as zonas novas ganham seus selvagens; o que já vivia no mapa fica onde estava.
func _start_population(is_new_world: bool) -> void:
	population.adopt_strays(get_tree(), is_new_world)
	# Os jogadores ainda não entraram: quem está no save volta onde estava, e nada nasce ali.
	for saved: Variant in _player_saves.values():
		if saved is Dictionary and _is_valid_position((saved as Dictionary).get("position")):
			population.keep_away.append(SaveGame.to_vector(saved["position"]))
	population.seed_zones(get_tree(), pending_respawns)
	population.keep_away.clear()


func spawn_dino_by_id(species_id: StringName, level: int, at: Transform3D) -> Dino:
	return _dino_spawner.spawn({"species": species_id, "level": level, "transform": at}) as Dino


## Área de terreno irregular, longe do resto, para testar fundações: rampas suaves e
## ressaltos de 0,5 e 1,0 m. Feita em código para não mexer na cena do mapa.
const ROUGH_AREA_CENTER: Vector3 = Vector3(-30.0, 0.0, -30.0)


func _build_rough_terrain() -> void:
	var root := Node3D.new()
	root.name = "RoughTerrain"
	root.position = ROUGH_AREA_CENTER
	add_child(root)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.5, 0.44, 0.34)
	# [posição local, tamanho, giro em X (graus)]: topos a 0,5 m, a 1,0 m e duas rampas.
	for block: Array in [
		[Vector3(0.0, 0.25, 0.0), Vector3(6.0, 0.5, 6.0), 0.0],
		[Vector3(6.0, 0.5, 0.0), Vector3(6.0, 1.0, 6.0), 0.0],
		[Vector3(-4.0, 0.0, 7.0), Vector3(8.0, 1.0, 5.0), 0.0],
		[Vector3(3.0, 0.0, 9.0), Vector3(10.0, 0.4, 5.0), 10.0],
		[Vector3(-3.0, -0.2, -6.0), Vector3(6.0, 0.6, 6.0), -12.0],
	]:
		var body := StaticBody3D.new()
		body.position = block[0]
		body.rotation_degrees.x = block[2]
		var mesh_node := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = block[1]
		mesh_node.mesh = mesh
		mesh_node.material_override = material
		body.add_child(mesh_node)
		var shape_node := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = block[1]
		shape_node.shape = shape
		body.add_child(shape_node)
		root.add_child(body)


func _ready() -> void:
	_build_rough_terrain()
	if not Network.is_dedicated:
		_player_hud.bind_chat(_chat)
		add_child(WorldMusic.new())
	# Sair para o menu pela pausa: Network.leave salva (quem hospeda) e fecha a partida.
	_player_hud.quit_requested.connect(Network.leave)
	if not multiplayer.is_server():
		_player_hud.show_connecting()
		multiplayer.connected_to_server.connect(_on_connected_to_server)
		# Carga lenta: a conexão pode ter terminado antes de o mundo entrar na árvore, e o
		# sinal já passou. Sem isto o pedido de entrada nunca saía.
		if multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
			_on_connected_to_server()
		return
	population = WildPopulation.new(layout, spawn_dino_by_id, _players)
	population.start_point = _spawn_point.position
	nests.prepare(layout)
	_prepare_pickup_returns()
	var saved := SaveGame.read()
	if saved.is_empty():
		for data in _initial_dinos:
			_dino_spawner.spawn(data)
		for data in _initial_pickups:
			pickup_returns.adopt(_pickup_spawner.spawn(data) as Pickup, StringName(data["name"]))
	else:
		_load_world(saved)
	_start_population(saved.is_empty())
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	if Network.is_dedicated:
		_player_hud.queue_free()
	else:
		_add_player(1, Network.player_name, Network.player_gender)
		if SaveGame.is_test_world and saved.is_empty():
			TestDinos.spawn_around(self, _players.get_node("1") as Player)
			nests.place_test_nest(self, population, _spawn_point.position)


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	_autosave_left -= delta
	if _autosave_left <= 0.0:
		save_world()
	tick_respawns(delta)
	for player: Player in _players.get_children():
		if player.global_position.y < FALL_LIMIT_Y:
			_respawn_player(player)


## Cada item posto no mapa vira uma vaga que volta depois de coletada.
func _prepare_pickup_returns() -> void:
	pickup_returns.layout = layout
	for container_name: String in ["Trees", "Rocks", "Ores", "Bushes", "OrangeTrees"]:
		var container := get_node_or_null(container_name)
		if container != null:
			pickup_returns.obstacles.append(container)
	pickup_returns.companions.append($Grass)
	for data in _initial_pickups:
		pickup_returns.define_slot(StringName(data["name"]), Catalog.get_item(data["item"]), int(data["amount"]),
				(data["transform"] as Transform3D).origin)


## Anda o relógio das reposições e traz de volta o selvagem cuja vez chegou. Público para os testes.
func tick_respawns(delta: float) -> void:
	for entry in pending_respawns.duplicate():
		entry["left"] = float(entry["left"]) - delta
		if float(entry["left"]) > 0.0:
			continue
		# A zona escolhe o lugar (longe de jogador e de construção); sem lugar agora, a vaga espera.
		if population.fill_vacancy(get_tree(), entry):
			pending_respawns.erase(entry)
		else:
			entry["left"] = RESPAWN_RETRY_SECONDS


func spawn_dino(species: DinoSpecies, level: int, at: Transform3D) -> Dino:
	return _dino_spawner.spawn({"species": species.id, "level": level, "transform": at}) as Dino


func spawn_pickup(item: ItemData, amount: int, at: Transform3D) -> Pickup:
	return _pickup_spawner.spawn({"item": item.id, "amount": amount, "transform": at}) as Pickup


## Tira da cena os dinos e itens do editor, anotando como eram. Só quem
## hospeda cria eles de novo; os outros recebem os que ainda existirem.
func _take_initial_nodes() -> void:
	for container: Node in [get_node_or_null("Dinos"), get_node_or_null("Pickups")]:
		for child: Node3D in container.get_children():
			var data := {"name": String(child.name), "transform": child.transform}
			if child is Dino:
				data["species"] = (child as Dino).species.id
				data["level"] = (child as Dino).wild_level
				_initial_dinos.append(data)
			elif child is Pickup:
				data["item"] = (child as Pickup).item.id
				data["amount"] = (child as Pickup).amount
				_initial_pickups.append(data)
			child.free()


func _add_player(peer_id: int, wanted_name: String, gender: StringName) -> void:
	if _players.has_node(str(peer_id)):
		return
	var player_name := _make_free_name(wanted_name)
	var data := {
		"peer_id": peer_id,
		"name": player_name,
		"gender": String(gender),
		"position": _get_spawn_position(_players.get_child_count()),
	}
	# Quem já jogou neste mundo volta onde estava, com os mesmos itens.
	if _player_saves.has(player_name):
		# Os ovos têm os genes (segredo do host): não vão no pedido de spawn, o host os
		# devolve depois e o dono recebe só o resumo.
		var public_save: Dictionary = (_player_saves[player_name] as Dictionary).duplicate()
		public_save.erase("eggs")
		data["save"] = public_save
		data["position"] = SaveGame.to_vector(_player_saves[player_name]["position"])
	var player := _player_spawner.spawn(data) as Player
	if player != null and _player_saves.has(player_name):
		player.inventory.load_egg_save_data((_player_saves[player_name] as Dictionary).get("eggs"))
	if peer_id != 1:
		_chat.announce("CHAT_JOINED", player_name)


## Nome do jogador de uma conexão, para o chat. Vazio se ela ainda não tem jogador.
func _get_player_name(peer_id: int) -> String:
	var player := _players.get_node_or_null(str(peer_id)) as Player
	return player.player_name if player else ""


## Dois jogadores com o mesmo nome se confundiriam, porque o nome marca o dono
## de cada dino.
func _make_free_name(wanted: String) -> String:
	var base := wanted.strip_edges().strip_escapes().left(MAX_NAME_LENGTH)
	if base.is_empty():
		base = tr("DEFAULT_PLAYER_NAME")
	var free_name := base
	var number := 2
	while Player.find_by_name(get_tree(), free_name) != null:
		free_name = "%s %d" % [base, number]
		number += 1
	return free_name


## O primeiro nasce no ponto; os outros em volta, para ninguém nascer dentro de outro.
func _get_spawn_position(index: int) -> Vector3:
	if index == 0:
		return _spawn_point.position
	var ring := ceilf(index / 8.0)
	return _spawn_point.position + Vector3(0.0, 0.0, 1.5 * ring).rotated(Vector3.UP, index * TAU / 8.0)


## Leva o jogador de volta: ao saco de dormir dele, se ainda existir; senão ao ponto de início.
func _respawn_player(player: Player) -> void:
	player.rider.dismount()
	var bag := SleepingBag.find_for(get_tree(), player.player_name)
	if bag:
		player.move_to(bag.get_respawn_position())
	else:
		player.move_to(_get_spawn_position(player.get_index()))


## As funções _create_ rodam em todos os computadores, com os mesmos dados.
func _create_player(data: Dictionary) -> Node:
	var player := PLAYER_SCENE.instantiate() as Player
	player.name = str(data["peer_id"])
	player.player_name = data["name"]
	player.gender = StringName(data["gender"])
	player.show_avatar = not Network.is_dedicated
	player.position = data["position"]
	player.ready.connect(_on_player_ready.bind(player), CONNECT_ONE_SHOT)
	if data.has("save"):
		player.ready.connect(_restore_player.bind(player, data["save"]), CONNECT_ONE_SHOT)
	return player


func _create_dino(data: Dictionary) -> Node:
	if multiplayer.is_server():
		data = _secrets.reveal(data)
	var dino := DINO_SCENE.instantiate() as Dino
	dino.name = data.get("name", "Dino")
	dino.species = Catalog.get_species(data["species"])
	dino.wild_level = data["level"]
	dino.transform = data["transform"]
	# Filhote que acabou de chocar: os genes e o dono vêm do ovo.
	if data.has("birth"):
		dino.birth_data = data["birth"]
	if multiplayer.is_server():
		dino.ready.connect(_watch_dino.bind(dino), CONNECT_ONE_SHOT)
	if data.has("save") and multiplayer.is_server():
		dino.ready.connect(dino.load_save_data.bind(data["save"]), CONNECT_ONE_SHOT)
	return dino


## O ovo é criado em todos os computadores, mas só quem hospeda o faz chocar.
func _create_egg(data: Dictionary) -> Node:
	if multiplayer.is_server():
		data = _secrets.reveal(data)
	var egg := EGG_SCENE.instantiate() as FertileEgg
	var position: Variant = data.get("position")
	egg.position = position if position is Vector3 else Vector3.ZERO
	# Dado inválido não pode travar o spawn: o ovo nasce e some no mesmo quadro.
	if not egg.load_data(data):
		egg.ready.connect(egg.queue_free, CONNECT_ONE_SHOT)
	elif multiplayer.is_server():
		egg.hatched.connect(_on_egg_hatched.bind(egg))
		egg.warned.connect(_tell_egg_owner.bind(egg))
		egg.spoiled.connect(func() -> void: _tell_egg_owner(egg.get_loss_key(), egg))
	return egg


func _create_pickup(data: Dictionary) -> Node:
	var pickup := PICKUP_SCENE.instantiate() as Pickup
	pickup.name = data.get("name", "Pickup")
	pickup.item = Catalog.get_item(data["item"])
	pickup.amount = data["amount"]
	pickup.age = clampf(float(data.get("age", 0.0)), 0.0, 100000.0) if (data.get("age") is float or data.get("age") is int) else 0.0
	pickup.life_left = float(data.get("life", 0.0))
	pickup.zone_id = StringName(data.get("zone", &""))
	pickup.transform = data["transform"]
	return pickup


func _create_structure(data: Dictionary) -> Node:
	var structure := (load(data["scene"]) as PackedScene).instantiate() as Node3D
	structure.position = data["position"]
	# Construções antigas (e pedidos sem giro) não têm "yaw": ficam sem girar.
	structure.rotation.y = SaveGame.get_yaw(data)
	structure.add_to_group(Bush.STRUCTURES_GROUP)
	if structure is Structure:
		_name_piece(structure as Structure, data)
	elif structure is GardenBed:
		structure.name = GardenRules.bed_name(StructureRules.cell_of(structure.position))
	if not structure is Structure:
		_add_durability(structure, data)
	if data.has("save") and multiplayer.is_server():
		# Save antigo de serraria: o que não cabe na entrada cai ao lado (nada se perde).
		if structure is Sawmill:
			(structure as Sawmill).overflowed.connect(_drop_beside.bind(structure))
		if structure.has_method("load_save_data"):
			structure.ready.connect(structure.load_save_data.bind(data["save"]), CONNECT_ONE_SHOT)
	if structure is CraftingStation and multiplayer.is_server():
		(structure as CraftingStation).overflowed.connect(_drop_beside.bind(structure))
	# A construção ocupa o lugar: os arbustos ali somem e não renascem.
	if multiplayer.is_server():
		# Cerca, portão e coluna ficam no terreno: não apagam arbusto (só a fundação o impede de renascer).
		if not (structure is Structure and ((structure as Structure).level > 0 or (structure as Structure).kind in [&"fence", &"gate", &"gate_giant", &"column"])):
			Bush.clear_around.call_deferred(get_tree(), structure.position)
		if structure is ThatchFloor and not data.has("save"):
			_lift_items_onto.call_deferred(structure as ThatchFloor)
	return structure


## Móvel, bancada e baú ganham vida (dados no kit). Igual em todos os computadores.
func _add_durability(structure: Node3D, data: Dictionary) -> void:
	var kit := Catalog.find_kit_for_scene(data["scene"])
	if kit == null or kit.durability <= 0.0:
		return
	var durability := DURABILITY_SCENE.instantiate() as Durability
	var builder_name: Variant = data.get("built_by", "")
	durability.setup(kit, (builder_name as String).left(MAX_NAME_LENGTH) if builder_name is String else "",
			structure is StaticBody3D or structure.get_node_or_null("Body") != null)
	if multiplayer.is_server():
		var saved: Variant = data.get("save")
		if saved is Dictionary:
			durability.load_save_data((saved as Dictionary).get("durability"))
		durability.broken.connect(_on_furniture_broken.bind(structure, durability))
	structure.add_child(durability)


## Só quem hospeda: um dino zerou a vida do móvel. O que estava guardado vai para uma sacolinha.
func _on_furniture_broken(structure: Node3D, durability: Durability) -> void:
	if not is_instance_valid(structure) or structure.is_queued_for_deletion():
		return
	var at := structure.global_position
	_drop_debris(structure)
	_show_break.rpc(at + Vector3.UP * 0.5)
	HitEffects.report_break(get_tree(), at + Vector3.UP * 0.5, durability.tier)
	# Sai já: outro golpe ou um reparo neste quadro não o encontra mais.
	structure.get_parent().remove_child(structure)
	structure.queue_free()


## Só quem hospeda: o conteúdo guardado numa construção que vai quebrar vira uma sacolinha.
func _drop_debris(structure: Node3D) -> void:
	var kit := Catalog.find_kit_for_scene(structure.scene_file_path)
	if kit == null or not structure.has_method("get_drop_contents"):
		return
	var pack := LootRules.empty_pack()
	pack["items"] = structure.get_drop_contents()
	if structure.has_method("get_drop_stacks"):
		pack["stacks"] = structure.get_drop_stacks()
	_deaths.drop_bag("", structure.global_position + Vector3.UP * 0.1, LootRules.sanitize(pack), &"", kit.id)


## Só quem hospeda: solta `contents` ({id: quantidade}) em volta da construção, um item
## para cada lado. Item desconhecido ou fora da faixa é ignorado.
func _drop_beside(contents: Dictionary, structure: Node3D) -> void:
	if not is_instance_valid(structure):
		return
	var at := structure.position
	var index := 0
	for id: Variant in contents:
		var item := Catalog.find_item(StringName(str(id)))
		var amount := clampi(int(contents[id]), 0, 100000)
		if item == null or amount <= 0:
			continue
		var offset := Vector3(1.8, 0.3, -1.0 + 1.0 * index).rotated(Vector3.UP, structure.rotation.y)
		_spawn_pickup_later.call_deferred(item, amount, at + offset)
		index += 1


func _spawn_pickup_later(item: ItemData, amount: int, at: Vector3) -> void:
	spawn_pickup(item, amount, Transform3D(Basis.IDENTITY, at))


## Quem estava no chão dentro da célula (pickup, saco de dormir) ficaria enterrado na base
## alta: sobe para o topo do piso novo.
func _lift_items_onto(floor_piece: ThatchFloor) -> void:
	if not is_instance_valid(floor_piece) or not floor_piece.is_inside_tree():
		return
	var top := floor_piece.global_position.y + StructureRules.FLOOR_HEIGHT
	var candidates: Array[Node] = get_tree().get_nodes_in_group(Bush.STRUCTURES_GROUP)
	candidates.append_array(get_node("Pickups").get_children())
	for item in candidates:
		var node := item as Node3D
		if node == null or node is Structure or node.is_queued_for_deletion():
			continue
		var offset := node.global_position - floor_piece.global_position
		if absf(offset.x) <= StructureRules.CELL / 2.0 and absf(offset.z) <= StructureRules.CELL / 2.0 and node.global_position.y < top - 0.02:
			node.global_position.y = top


## Peça da grade: nome fixo (igual em todos os computadores) e o dono que a instalou.
func _name_piece(piece: Structure, data: Dictionary) -> void:
	# O andar (e a forma da escada) vem do pedido novo ou do save; decide o lugar na grade.
	var saved: Dictionary = data["save"] if data.get("save") is Dictionary else {}
	piece.apply_level(data.get("level", saved.get("level", 0)))
	if piece is WoodStairs:
		(piece as WoodStairs).apply_shape(data if data.has("rise") else saved)
	piece.locate_on_grid()
	piece.name = StructureRules.piece_name(piece.kind, piece.cell, piece.edge, piece.level)
	var builder_name: Variant = data.get("built_by", "")
	if builder_name is String:
		piece.built_by = (builder_name as String).left(MAX_NAME_LENGTH)
	# A profundidade do piso vem no pedido (novo) ou no save (carregado); vale em todos os computadores.
	var depth: Variant = data.get("depth")
	if depth == null and data.get("save") is Dictionary:
		depth = (data["save"] as Dictionary).get("depth")
	if (depth is float or depth is int) and is_finite(float(depth)):
		piece.apply_depth(float(depth))


func _create_arrow(data: Dictionary) -> Node:
	var arrow := (load(data["scene"]) as PackedScene).instantiate() as Arrow
	arrow.position = data["position"]
	arrow.launch(
		_players.get_node_or_null(data["shooter"]) as Player,
		data["direction"],
		Catalog.get_item(data["ammo"]),
		get_node_or_null(String(data.get("mount", ""))) as Dino,
	)
	if multiplayer.is_server():
		arrow.missed.connect(_on_arrow_missed)
	return arrow


## Só quem hospeda: a fundação (piso) sumiu ou vai sumir, e tudo o que estava instalado
## sobre ela quebra junto: some com um efeito simples, sem devolver o kit. O que estava
## guardado dentro (comida do comedouro, produto do posto) cai como item no chão.
## Função única: o desmonte usa agora e a destruição da etapa B usará a mesma.
## Devolve quantas construções quebraram. Derrubada por dino (`as_bag`), o conteúdo vai para uma
## sacolinha; no desmonte pelo jogador, cai como item solto.
func break_items_on(foundation: Structure, as_bag: bool = false) -> int:
	var broken := 0
	for item in StructureRules.get_items_on(get_tree(), foundation):
		var at := item.global_position
		if as_bag:
			_drop_debris(item)
		elif item.has_method("get_drop_contents"):
			var contents: Dictionary = item.get_drop_contents()
			for id: String in contents:
				var drop := Catalog.find_item(StringName(id))
				var amount := clampi(int(contents[id]), 0, 9999)
				if drop != null and amount > 0:
					spawn_pickup(drop, amount, Transform3D(Basis.IDENTITY, at + Vector3(0.0, 0.3, 0.0)))
		_show_break.rpc(at)
		item.queue_free()
		broken += 1
	return broken


## O efeito do quebrar: um punhado de farpas que sobe e cai. Só visual.
@rpc("authority", "call_local", "unreliable")
func _show_break(at: Vector3) -> void:
	if DisplayServer.get_name() == "headless" or not at.is_finite():
		return
	var burst := CPUParticles3D.new()
	burst.one_shot = true
	burst.emitting = true
	burst.amount = 16
	burst.lifetime = 0.8
	burst.explosiveness = 1.0
	burst.direction = Vector3.UP
	burst.spread = 60.0
	burst.initial_velocity_min = 2.0
	burst.initial_velocity_max = 4.0
	burst.gravity = Vector3(0.0, -9.0, 0.0)
	burst.color = Color(0.7, 0.55, 0.3)
	var bit := BoxMesh.new()
	bit.size = Vector3(0.08, 0.08, 0.08)
	burst.mesh = bit
	add_child(burst)
	burst.global_position = at
	get_tree().create_timer(1.5).timeout.connect(burst.queue_free)


## Só quem hospeda: uma fêmea que botou um ovo cria o ovo no mundo.
func _watch_dino(dino: Dino) -> void:
	dino.wild_place_vacated.connect(_on_wild_place_vacated)
	dino.breeding.egg_laid.connect(_on_dino_laid_egg.bind(dino))
	dino.taming.tamed.connect(_on_dino_tamed.bind(dino))
	if dino.ground_layer != null:
		dino.ground_layer.laid.connect(_on_ground_egg.bind(dino))


## Só no host: o ovo da fêmea selvagem vai para o chão, se a zona dela não está no teto.
func _on_ground_egg(dino: Dino) -> void:
	if dino.herd == null or dino.herd.zone_id.is_empty():
		return
	var zone_id := dino.herd.zone_id
	var count := 0
	for pickup: Pickup in $Pickups.get_children():
		if pickup.zone_id == zone_id and pickup.item == dino.species.ground_egg and not pickup.is_queued_for_deletion():
			count += 1
	if count >= GroundEggLayer.ZONE_CAP:
		return
	var side := dino.global_basis.x * (dino.species.body_radius + 0.4)
	_pickup_spawner.spawn({
		"item": dino.species.ground_egg.id,
		"amount": 1,
		"transform": Transform3D(Basis.IDENTITY, dino.global_position + Vector3(side.x, 0.1, side.z)),
		"life": GroundEggLayer.EGG_LIFE_SECONDS,
		"zone": zone_id,
	})


## Um bando acabou (o último corpo sumiu ou o último foi domado), ou um selvagem sem bando saiu:
## a vaga volta depois do tempo da espécie, contado daqui e uma vez só.
func _on_wild_place_vacated(species: DinoSpecies, home: Vector3) -> void:
	if species.respawn_seconds <= 0.0:
		return
	pending_respawns.append({"species": String(species.id), "position": home, "left": species.respawn_seconds})


## Avisa o dono (no log de atividades dele) que o dino foi domado.
func _on_dino_tamed(dino: Dino) -> void:
	var owner_player := dino.taming.get_tamer()
	if owner_player:
		owner_player.send_activity(&"gain", "LOG_TAMED", dino.species.name_key)
		owner_player.progress.award_tame(dino)


## Um ovo novo no mundo: botado por uma fêmea ou colocado por um jogador.
func _on_egg_laid(egg: Dictionary) -> void:
	_egg_spawner.spawn(_secrets.hide(egg))


## A fêmea domada botou: o ovo nasce no mundo e só o dono é avisado, no registro, de como
## está o calor onde ele caiu. Só a postura passa aqui (ovo posto por jogador ou restaurado
## do save não avisa). Dono fora da partida: nada a avisar.
func _on_dino_laid_egg(egg: Dictionary, dino: Dino) -> void:
	var node := _egg_spawner.spawn(_secrets.hide(egg)) as FertileEgg
	var owner_player := dino.taming.get_tamer()
	if node == null or owner_player == null:
		return
	var key := EggRules.laid_log_key(node.read_temperature())
	owner_player.send_activity(&"warn", key, dino.species.name_key)


## Avisa o dono do ovo (se está na partida): perigo, perda ou nascimento. Sem isto o ovo some
## do mundo sem explicação.
func _tell_egg_owner(key: String, egg: FertileEgg) -> void:
	var owner_player := Player.find_by_name(get_tree(), egg.owner_name)
	if owner_player != null:
		owner_player.send_activity(&"gain" if key == "LOG_EGG_HATCHED" else &"warn", key, String(egg.species_id))


## O ovo chocou: o filhote nasce no lugar dele, já domado.
func _on_egg_hatched(birth: Dictionary, egg: FertileEgg) -> void:
	_tell_egg_owner("LOG_EGG_HATCHED", egg)
	_dino_spawner.spawn(_secrets.hide({
		"species": StringName(birth["species"]),
		"level": 1,
		"transform": Transform3D(Basis.IDENTITY, egg.global_position),
		"birth": birth,
	}))


func _on_player_ready(player: Player) -> void:
	if player.is_multiplayer_authority():
		_player_hud.bind_player(player)
		if not multiplayer.is_server():
			_ready_peers.confirm()
	if multiplayer.is_server():
		player.builder.structure_built.connect(_on_structure_built.bind(player))
		player.builder.structure_replaced.connect(_on_structure_replaced)
		player.builder.egg_placed.connect(_on_egg_laid)
		player.bow_shooter.arrow_shot.connect(_on_arrow_shot.bind(player))
		_deaths.watch_player(player)
		if _egg_heat_notices.erase(player.player_name):
			player.send_activity(&"warn", "LOG_EGG_HEAT_CHANGED")


func _on_structure_built(scene: PackedScene, at: Vector3, yaw: float, depth: float, shape: Dictionary, player: Player) -> void:
	player.progress.award_build(scene.resource_path)
	var data := {
		"scene": scene.resource_path,
		"position": at,
		"yaw": yaw,
		"built_by": player.player_name,
		"depth": depth,
	}
	# Andar e, na escada, percurso, altura e andar de chegada.
	data.merge(shape)
	var piece := _structure_spawner.spawn(data)
	_claim_first_bed(piece as SleepingBag, player)


## O primeiro saco ou cama que o jogador instala, sem ter nenhum ponto, já vale para renascer.
func _claim_first_bed(bag: SleepingBag, player: Player) -> void:
	if bag == null or SleepingBag.find_for(get_tree(), player.player_name) != null:
		return
	if bag.bind(player.player_name):
		player.send_activity(&"info", "LOG_SPAWN_AUTO")


## Só quem hospeda: a peça quebrada por um dino sai do mundo, com o que está sobre ela e as
## peças que ficariam no ar (StructureRules.get_dependents, peça a peça: nada de varrer a base).
## Devolve quantas peças caíram.
func destroy_structure(broken: Structure) -> int:
	var fallen := 0
	var pending: Array[Structure] = [broken]
	while not pending.is_empty():
		var piece: Structure = pending.pop_back()
		if not is_instance_valid(piece) or not piece.is_inside_tree() or piece.is_queued_for_deletion():
			continue
		var dependents := StructureRules.get_dependents(get_tree(), piece)
		if piece.is_walkable():
			break_items_on(piece, true)
		var at := piece.global_position + Vector3.UP * 0.5
		_show_break.rpc(at)
		# Numa queda em cadeia bastam os primeiros: dezenas de estrondos juntos viram ruído.
		if fallen < HitEffects.MAX_BREAK_SOUNDS:
			HitEffects.report_break(get_tree(), at, piece.tier)
		piece.release()
		fallen += 1
		pending.append_array(dependents)
	return fallen


## Só quem hospeda: troca uma peça por outra de material melhor, no mesmo lugar. A nova herda
## posição, giro, dono, profundidade e porta aberta ou fechada (`get_inherited_state`). Nada
## sobre a peça velha quebra nem se move: não passa por `break_items_on`, e a peça nova
## leva um "save" para o `_create_structure` não erguer itens do chão (eles já estão no topo).
func _on_structure_replaced(scene: PackedScene, previous: Structure) -> void:
	if not is_instance_valid(previous) or previous.is_queued_for_deletion():
		return
	var state := previous.get_inherited_state()
	var data := {
		"scene": scene.resource_path,
		"position": previous.position,
		"yaw": previous.rotation.y,
		"built_by": previous.built_by,
		"save": state,
	}
	if state.has("depth"):
		data["depth"] = state["depth"]
	if state.has("level"):
		data["level"] = state["level"]
	previous.release()
	_structure_spawner.spawn(data)


func _on_arrow_shot(scene: PackedScene, ammo: ItemData, from: Vector3, direction: Vector3, player: Player) -> void:
	_arrow_spawner.spawn({
		"scene": scene.resource_path,
		"ammo": ammo.id,
		"position": from,
		"direction": direction,
		"shooter": String(player.name),
		"mount": player.rider.mount_path,
	})


## A flecha bateu no cenário: se for do tipo recuperável, vira 1 item no chão no ponto do impacto.
func _on_arrow_missed(item: ItemData, at: Vector3) -> void:
	if item != null and item.ammo_recoverable:
		spawn_pickup(item, 1, Transform3D(Basis.IDENTITY, at))


func _on_connected_to_server() -> void:
	_request_join.rpc_id(1, Network.player_name, String(Network.player_gender))


@rpc("any_peer", "reliable")
func _request_join(wanted_name: String, gender: String) -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	# Dado de rede não é confiável: só os modelos conhecidos entram. Quem manda outra
	# coisa recebe o motivo e sai; se não sair sozinho, a conexão é fechada.
	if not PlayerAppearance.is_valid(gender):
		push_warning("Aparência recusada de %d: '%s'." % [peer_id, gender.left(30)])
		_refuse_join.rpc_id(peer_id, "NET_REFUSED")
		get_tree().create_timer(REFUSED_GRACE).timeout.connect(_drop_peer.bind(peer_id))
		return
	_set_scatter_version.rpc_id(peer_id, _scatter_version)
	_add_player(peer_id, wanted_name, StringName(gender))
	_garden.send_full(peer_id)


## Só quem hospeda manda: a entrada foi recusada. Quem recebe volta ao menu com o motivo.
@rpc("authority", "call_remote", "reliable")
func _refuse_join(reason_key: String) -> void:
	if multiplayer.get_remote_sender_id() == 1 and reason_key.begins_with("NET_"):
		Network.leave(reason_key)


## Fecha a conexão de quem foi recusado e não saiu a tempo.
func _drop_peer(peer_id: int) -> void:
	if peer_id in multiplayer.get_peers():
		multiplayer.multiplayer_peer.disconnect_peer(peer_id)


## Os dinos de quem sai continuam no mundo e voltam a obedecer se ele voltar
## com o mesmo nome.
func _on_peer_disconnected(peer_id: int) -> void:
	_chat.forget(peer_id)
	var player := _players.get_node_or_null(str(peer_id)) as Player
	if player:
		_chat.announce("CHAT_LEFT", player.player_name)
		player.rider.dismount()
		_player_saves[player.player_name] = player.get_save_data()
		player.queue_free()


## O mundo está pronto para quem joga (a tela de carregamento espera por isto).
func is_play_ready() -> bool:
	return Network.is_dedicated or not is_instance_valid(_player_hud) or _player_hud.has_player()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_world()


## Grava o mundo inteiro. Nos outros computadores não faz nada.
func save_world() -> void:
	if not multiplayer.is_server():
		return
	_autosave_left = AUTOSAVE_SECONDS
	for player: Player in _players.get_children():
		_player_saves[player.player_name] = player.get_save_data()
	var dinos: Array = []
	for dino: Dino in $Dinos.get_children():
		# Corpos entram no save: a sela, a carga e o relógio de apodrecer não podem se perder.
		if not dino.is_queued_for_deletion():
			dinos.append(dino.get_save_data())
	var pickups: Array = []
	for pickup: Pickup in $Pickups.get_children():
		if pickup.amount > 0 and not pickup.is_queued_for_deletion():
			var saved_pickup := {
				"item": String(pickup.item.id),
				"amount": pickup.amount,
				"position": SaveGame.from_vector(pickup.global_position),
				"yaw": pickup.rotation.y,
				"age": pickup.age,
			}
			if pickup.life_left > 0.0:
				saved_pickup["life"] = pickup.life_left
				saved_pickup["zone"] = String(pickup.zone_id)
			if not pickup.slot.is_empty():
				saved_pickup["slot"] = String(pickup.slot)
			pickups.append(saved_pickup)
	var structures: Array = []
	for structure: Node3D in $Structures.get_children():
		var entry := {
			"scene": structure.scene_file_path,
			"position": SaveGame.from_vector(structure.global_position),
			"yaw": structure.rotation.y,
		}
		if structure.has_method("get_save_data"):
			entry["state"] = structure.get_save_data()
		var durability := Durability.of(structure)
		if durability != null and durability.has_save_data():
			var state: Dictionary = (entry.get("state", {}) as Dictionary).duplicate()
			state["durability"] = durability.get_save_data()
			entry["state"] = state
		structures.append(entry)
	var eggs: Array = []
	for egg: FertileEgg in $Eggs.get_children():
		if not egg.is_queued_for_deletion():
			var entry := egg.get_save_data()
			entry["position"] = SaveGame.from_vector(egg.global_position)
			eggs.append(entry)
	var bushes := {}
	for bush: Bush in $Bushes.get_children() + $OrangeTrees.get_children():
		bushes[String(bush.name)] = bush.get_save_data()
	SaveGame.write({
		"saved_at": Time.get_datetime_string_from_system(),
		"scatter": _scatter_version,
		"players": _player_saves,
		"dinos": dinos,
		"map_species": _get_map_species(),
		"pickups": pickups,
		"pickup_returns": pickup_returns.get_save_data(),
		"structures": structures,
		"bushes": bushes,
		"resources": _collect_resources(),
		"eggs": eggs,
		"egg_heat_notices": _egg_heat_notices.keys(),
		"loot_bags": _deaths.get_save_data(),
		"respawns": _get_respawn_saves(),
		"herd_targets": population.herd_targets,
		"nests": nests.get_save_data(),
		"nest_cooldowns": nests.book.get_save_data(),
	})


## Recria o mundo salvo no lugar dos dinos e itens postos no editor.
func _load_world(saved: Dictionary) -> void:
	SpoilRules.set_legacy_clock(saved.get("spoil"))
	_lift_saved_positions(saved)
	_player_saves = saved["players"]
	for data: Dictionary in saved["dinos"]:
		var at := Transform3D(Basis(Vector3.UP, data["yaw"]), SaveGame.to_vector(data["position"]))
		var dino := _dino_spawner.spawn(_secrets.hide({
			"name": data["name"],
			"species": StringName(data["species"]),
			"level": 1,
			"transform": at,
			"save": data,
		})) as Dino
		population.join_saved(dino, data.get("herd"))
	_spawn_new_species(saved.get("map_species"))
	# Save de antes do bloco 174 não diz a vaga de cada item: vale o lugar.
	var is_legacy := not saved.has("pickup_returns")
	for data: Dictionary in saved["pickups"]:
		var at := Transform3D(Basis(Vector3.UP, data["yaw"]), SaveGame.to_vector(data["position"]))
		var loaded := _load_pickup(data, at)
		if loaded != null and (data.get("age") is float or data.get("age") is int):
			loaded.age = clampf(float(data["age"]), 0.0, 100000.0)
		if loaded == null:
			continue
		if is_legacy:
			pickup_returns.adopt_by_place(loaded)
		elif data.has("slot"):
			var slot := StringName(str(data["slot"]))
			# Vaga repetida (save adulterado) não pode passar do total do mapa.
			if not pickup_returns.adopt(loaded, slot) and pickup_returns.is_taken(slot):
				loaded.queue_free()
	pickup_returns.load_save_data(saved.get("pickup_returns"))
	_spawn_new_supplies(saved["structures"])
	pickup_returns.schedule_missing()
	for data: Dictionary in saved["structures"]:
		var entry := {
			"scene": data["scene"],
			"position": SaveGame.to_vector(data["position"]),
			"yaw": SaveGame.get_yaw(data),
		}
		if data.has("state"):
			entry["save"] = data["state"]
		_structure_spawner.spawn(entry)
	var notices: Variant = saved.get("egg_heat_notices")
	if notices is Array:
		for owner_name: Variant in notices:
			if owner_name is String:
				_egg_heat_notices[(owner_name as String).left(EggRules.MAX_OWNER_LENGTH)] = true
	# Saves antigos não têm ovos. O que vier malformado é ignorado.
	for data: Variant in saved.get("eggs", []):
		if not data is Dictionary or not _is_valid_position(data.get("position")):
			continue
		var entry: Dictionary = (data as Dictionary).duplicate()
		entry["position"] = SaveGame.to_vector(data["position"])
		# Ovo salvo sem a chave é da regra antiga (metros): ganha a carência e o dono é avisado.
		if not entry.has("grace"):
			entry["grace"] = EggRules.MIGRATION_GRACE
			var owner_name := str(entry.get("owner", "")).strip_edges().left(EggRules.MAX_OWNER_LENGTH)
			if not owner_name.is_empty():
				_egg_heat_notices[owner_name] = true
		_egg_spawner.spawn(_secrets.hide(entry))
	# Saves antigos não têm sacolinhas de pertences.
	_deaths.load_save_data(saved.get("loot_bags"))
	_load_resources(saved.get("resources"))
	_load_respawns(saved.get("respawns"))
	population.load_herd_targets(saved.get("herd_targets"))
	nests.load_save_data(saved.get("nests"), saved.get("nest_cooldowns"), $Dinos)
	for bush_name: String in saved["bushes"]:
		var bush := $Bushes.get_node_or_null(bush_name) as Bush
		if bush == null:
			bush = $OrangeTrees.get_node_or_null(bush_name) as Bush
		if bush:
			bush.load_save_data(saved["bushes"][bush_name])


## Um item do chão vindo do save. O ovo selvagem volta com o tempo que lhe resta e a zona.
func _load_pickup(data: Dictionary, at: Transform3D) -> Pickup:
	var spawn := {"item": StringName(data["item"]), "amount": int(data["amount"]), "transform": at}
	var life: Variant = data.get("life")
	if (life is float or life is int) and is_finite(float(life)) and float(life) > 0.0:
		spawn["life"] = minf(float(life), GroundEggLayer.EGG_LIFE_SECONDS)
		spawn["zone"] = StringName(str(data.get("zone", "")))
	return _pickup_spawner.spawn(spawn) as Pickup


## Save de antes dos morros: quem estava onde agora há relevo sobe para o chão. Construção não
## se move (o relevo novo começa além de onde os saves antigos construíram).
func _lift_saved_positions(saved: Dictionary) -> void:
	var players: Variant = saved.get("players")
	var lists: Array = [saved.get("dinos"), saved.get("pickups"), saved.get("eggs"), saved.get("loot_bags"),
			saved.get("nests")]
	if players is Dictionary:
		lists.append((players as Dictionary).values())
	for list: Variant in lists:
		if not list is Array:
			continue
		for data: Variant in list:
			if data is Dictionary and _is_valid_position(data.get("position")):
				var at := layout.lift_above_ground(SaveGame.to_vector(data["position"]))
				data["position"] = SaveGame.from_vector(at)


## As reposições pendentes, no formato do save.
func _get_respawn_saves() -> Array:
	var result: Array = []
	for entry in pending_respawns:
		result.append({
			"species": entry["species"],
			"position": SaveGame.from_vector(entry["position"] as Vector3),
			"left": entry["left"],
		})
	return result


## Devolve as reposições do save. Save antigo não tem a chave. Dado malformado é ignorado
## e o resto vale; só entra espécie que existe, com tempo finito e posição válida.
func _load_respawns(saved: Variant) -> void:
	pending_respawns.clear()
	if not saved is Array:
		return
	for data: Variant in saved:
		if not data is Dictionary or not _is_valid_position(data.get("position")):
			continue
		var species_id := StringName(str(data.get("species", "")))
		var left: Variant = data.get("left")
		if not Catalog.has_species(species_id) or not (left is float or left is int) or not is_finite(float(left)):
			continue
		if pending_respawns.size() >= MAX_RESPAWNS:
			break
		pending_respawns.append({
			"species": String(species_id),
			"position": SaveGame.to_vector(data["position"]),
			"left": clampf(float(left), 0.0, MAX_RESPAWN_SECONDS),
		})


## Os grupos de nós do mapa que guardam fontes com reserva (árvores, rochas e grama).
func _get_resource_containers() -> Array[Node]:
	var containers: Array[Node] = []
	for container_name in ["Trees", "Rocks", "Grass", "Flowers", "Ores"]:
		var container := get_node_or_null(container_name)
		if container != null:
			containers.append(container)
	return containers


## Reserva e relógio de cada árvore, rocha e tufo de grama, pelo nome do nó.
func _collect_resources() -> Dictionary:
	var resources := {}
	for container: Node in _get_resource_containers():
		for source: Node in container.get_children():
			if source is ResourceNode:
				resources[String(source.name)] = (source as ResourceNode).get_save_data()
	return resources


## Devolve às fontes o que o save guardou. Save antigo não tem a chave (ou não tem a
## grama): tudo de pé e cheio. Dado malformado é ignorado e o resto vale.
func _load_resources(saved: Variant) -> void:
	_hide_new_veins_under_bases(saved)
	if not saved is Dictionary:
		return
	for container: Node in _get_resource_containers():
		for source: Node in container.get_children():
			if source is ResourceNode and (saved as Dictionary).has(String(source.name)):
				(source as ResourceNode).load_save_data((saved as Dictionary)[String(source.name)])


## Save de antes dos veios: o que nasceria dentro de uma base fica escondido. As construções já
## entraram no mundo quando isto roda.
func _hide_new_veins_under_bases(saved: Variant) -> void:
	for vein: ResourceNode in $Ores.get_children() + $Grass.get_children():
		if not (saved is Dictionary and (saved as Dictionary).has(String(vein.name))):
			vein.hide_if_built_over()


## Save de antes dos galhos e pedras espalhados: o que ele não conhece (nem no chão nem à espera)
## já aparece, para quem estava preso não esperar a reposição. Junto de construção, fica à espera
## (as peças do save ainda não estão na cena, então vale a posição salva).
func _spawn_new_supplies(structures: Array) -> void:
	for data in _initial_pickups:
		var slot := StringName(data["name"])
		if not (String(slot).begins_with(SUPPLY_BRANCH_PREFIX) or String(slot).begins_with(SUPPLY_STONE_PREFIX)) \
				or pickup_returns.is_taken(slot) \
				or pickup_returns.get_pending().has(slot):
			continue
		var home := (data["transform"] as Transform3D).origin
		var built_over := structures.any(func(piece: Dictionary) -> bool:
			return SaveGame.to_vector(piece["position"]).distance_to(home) < SUPPLY_CLEARANCE)
		if not built_over:
			pickup_returns.adopt(_pickup_spawner.spawn(data) as Pickup, slot)


## Espécies que o mapa tem de fábrica, para o save saber quais este mundo já recebeu.
func _get_map_species() -> Array[String]:
	var result: Array[String] = []
	for data in _initial_dinos:
		var id := String(data["species"])
		if not result.has(id):
			result.append(id)
	return result


## Um mundo salvo antes de uma espécie existir recebe os selvagens dela. As que ele
## já conhecia não voltam, mesmo que não reste nenhum: podem ter sido caçadas.
func _spawn_new_species(known: Variant) -> void:
	var known_ids: Array = known if known is Array else LEGACY_MAP_SPECIES
	for data in _initial_dinos:
		if not known_ids.has(String(data["species"])):
			_dino_spawner.spawn(data)


## Devolve itens, barra rápida e vida de quem já jogou neste mundo.
func _restore_player(player: Player, saved: Dictionary) -> void:
	# Progressão antes de tudo: o máximo de vida e a carga dependem dos pontos, e a vida salva vem depois.
	player.progress.load_save_data(saved.get("progress"))
	# As pilhas por lugar; save antigo só tem os totais e as "velhas".
	player.inventory.load_save_data(saved["inventory"], saved.get("inventory_slots"), saved.get("inventory_aging"))
	# Saves antigos não têm barra rápida: ela começa vazia. Vem depois do inventário,
	# porque a ferramenta equipada só vale se o item ainda estiver nele.
	var hotbar_data: Variant = saved.get("hotbar", {})
	player.hotbar.load_save_data(hotbar_data if hotbar_data is Dictionary else {})
	# O equipamento também vem depois do inventário e da barra: só vale o que o jogador ainda tem.
	var equipment_data: Variant = saved.get("equipment", {})
	player.equipment.load_save_data(equipment_data if equipment_data is Dictionary else {})
	# Fome, sede e goles: depois do inventário (os goles dependem dos cantis). Save antigo: cheios.
	player.needs.load_save_data(saved.get("needs"))
	# Por último: o save antigo é julgado pelo inventário, o nível e o mundo já restaurados.
	player.first_steps.restore(saved)
	if multiplayer.is_server():
		player.health.set_health(saved["health"])


## Uma posição de save válida: três números finitos.
func _is_valid_position(value: Variant) -> bool:
	if not value is Array or (value as Array).size() != 3:
		return false
	for part: Variant in value:
		if not (part is float or part is int) or not is_finite(float(part)):
			return false
	return true
