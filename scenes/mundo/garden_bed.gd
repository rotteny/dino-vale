class_name GardenBed
extends Interactable
## Canteiro: uma célula de 2 m de terra, sem colisão. Guarda a cultura, o progresso e a água;
## quem faz crescer é o GardenManager, e quem decide tudo é o host. [E] vazio planta a semente
## (tela local), maduro colhe e replanta; [C] liga e desliga o replantio.

const GARDEN_GROUP: StringName = &"garden_beds"
## Distância máxima, do jogador ao centro, para plantar e mexer no canteiro (m).
const REACH: float = 4.0
## Teto de unidades guardadas esperando lugar na mochila (limite para save adulterado).
const MAX_PENDING: int = 100

var cell: Vector2i = Vector2i.ZERO
## Cultura plantada ("" = vazio). Nos outros computadores chega pelo GardenManager.
var crop_id: StringName = &""
var stage: int = GardenMesh.EMPTY
## Segundos de crescimento já contados (só no host).
var progress: float = 0.0
var watered: bool = false
## Adubo (bloco H5): o campo já existe no save e na rede.
var fertilized: bool = false
var replant: bool = true
## Safra já sorteada que não coube na mochila: legumes e sementes que ainda estão no canteiro.
var pending_produce: int = 0
var pending_seeds: int = 0

var _batch: PieceBatch

@onready var _soil: MeshInstance3D = $Soil


func _ready() -> void:
	add_to_group(GARDEN_GROUP)
	cell = StructureRules.cell_of(global_position)
	_batch = PieceBatch.for_piece(self) if PieceBatch.enabled else null
	var manager := GardenManager.find(get_tree())
	if manager != null:
		manager.register(self)
	_refresh_mesh()


func _exit_tree() -> void:
	if _batch != null and is_instance_valid(_batch):
		_batch.remove(self)
	var manager := GardenManager.find(get_tree())
	if manager != null:
		manager.unregister(self)


func get_prompt() -> String:
	var crop := GardenConfig.get_default().get_crop(crop_id)
	var mode := tr("GARDEN_REPLANT_ON" if replant else "GARDEN_REPLANT_OFF")
	if crop == null:
		return "%s\n%s" % [tr("PROMPT_GARDEN_PLANT"), mode]
	var name_text := tr(crop.produce_item.name_key)
	if stage == GardenMesh.MATURE:
		return "%s\n%s" % [tr("PROMPT_GARDEN_HARVEST").format({"item": name_text}), mode]
	var stage_text := tr("GARDEN_STAGE_SPROUT" if stage == GardenMesh.SPROUT else "GARDEN_STAGE_PLANT")
	var water_text := tr("GARDEN_WET" if watered else "GARDEN_DRY")
	return "%s: %s (%s)\n%s" % [name_text, stage_text, water_text, mode]


## Vazio, o [E] abre a escolha da semente no computador de quem apertou.
func opens_local_ui(_player: Player) -> bool:
	return crop_id == &""


## No host: o [E] num canteiro plantado colhe os maduros em cruz (o mirado e os 4 encostados).
func interact(player: Player) -> void:
	var manager := GardenManager.find(get_tree())
	harvest(player)
	if manager == null:
		return
	for next: Vector2i in StructureRules.cell_neighbors(cell):
		var other := manager.get_bed(next)
		if other != null:
			other.harvest(player)


## Só no host. Cresce `seconds` segundos; devolve verdadeiro se o estágio mudou.
func grow(seconds: float, config: GardenConfig) -> bool:
	var crop := config.get_crop(crop_id)
	if crop == null or stage == GardenMesh.MATURE:
		return false
	var speed := config.garden_growth_mult * (1.0 if watered else config.dry_growth_factor)
	progress = minf(progress + seconds * speed, crop.grow_seconds)
	return _update_stage(crop)


## Só no host: molha a terra até a colheita. Falso se não há o que molhar.
func water() -> bool:
	if crop_id == &"" or stage == GardenMesh.MATURE or watered:
		return false
	watered = true
	_changed()
	return true


## Só no host: planta a semente tirada da mochila do jogador.
func plant(player: Player, seed_id: StringName) -> bool:
	var crop := GardenConfig.get_default().get_crop_for_seed(seed_id)
	if crop == null or crop_id != &"":
		return false
	var cost: Dictionary[ItemData, int] = {crop.seed_item: 1}
	if not player.inventory.spend(cost):
		return false
	_start(crop.id)
	return true


## Só no host: colhe a safra madura. O que não couber fica no canteiro, sem replantar. Com o
## replantio ligado, a semente garantida volta para a terra; a extra vai para a mochila.
func harvest(player: Player) -> bool:
	var crop := GardenConfig.get_default().get_crop(crop_id)
	if crop == null or stage != GardenMesh.MATURE:
		return false
	var manager := GardenManager.find(get_tree())
	if pending_produce == 0 and pending_seeds == 0:
		pending_produce = crop.yield_amount
		pending_seeds = 2 if manager != null and manager.rng.randf() < crop.extra_seed_chance else 1
	var taken := player.inventory.add_item(crop.produce_item, pending_produce)
	pending_produce -= taken
	player.progress.award_gather(crop.produce_item, taken, false)
	if pending_produce > 0:
		return taken > 0
	var kept := 1 if replant else 0
	var surplus := maxi(pending_seeds - kept, 0)
	var added := player.inventory.add_item(crop.seed_item, surplus)
	pending_seeds -= added
	if added < surplus:
		return true
	var again := replant and pending_seeds > 0
	pending_seeds = 0
	if again:
		_start(crop.id)
	else:
		_start(&"")
	return true


## Estado visível, para os outros computadores.
func get_net_state() -> Array:
	return [String(crop_id), stage, watered, fertilized, replant]


func apply_remote(state: Array) -> void:
	if state.size() != 5 or not state[0] is String or not state[1] is int:
		return
	var crop := GardenConfig.get_default().get_crop(StringName(state[0] as String))
	crop_id = crop.id if crop != null else &""
	stage = clampi(state[1], GardenMesh.EMPTY, GardenMesh.MATURE) if crop != null else GardenMesh.EMPTY
	watered = state[2] == true
	fertilized = state[3] == true
	replant = state[4] == true
	_refresh_mesh()
	prompt_changed.emit()


## Pedido de plantio do dono do jogador. O host confere quem pede, a distância e a semente.
@rpc("any_peer", "call_local", "reliable")
func request_plant(seed_id: String) -> void:
	var player := _get_requester()
	if player != null:
		plant(player, StringName(seed_id.left(40)))


@rpc("any_peer", "call_local", "reliable")
func request_toggle_replant() -> void:
	if _get_requester() != null:
		replant = not replant
		_changed()


func get_save_data() -> Dictionary:
	return {
		"crop": String(crop_id),
		"progress": progress,
		"watered": watered,
		"fertilized": fertilized,
		"replant": replant,
		"left": pending_produce,
		"seeds_left": pending_seeds,
	}


## Dado de save não é confiável. Chave ausente = vazio.
func load_save_data(data: Variant) -> void:
	if not data is Dictionary:
		return
	var saved: Dictionary = data
	var wanted: Variant = saved.get("crop", "")
	var crop := GardenConfig.get_default().get_crop(StringName(wanted as String)) if wanted is String else null
	crop_id = crop.id if crop != null else &""
	progress = clampf(_number(saved.get("progress")), 0.0, crop.grow_seconds) if crop != null else 0.0
	watered = crop != null and saved.get("watered") == true
	fertilized = saved.get("fertilized") == true
	replant = saved.get("replant", true) != false
	pending_produce = int(clampf(_number(saved.get("left")), 0.0, float(MAX_PENDING))) if crop != null else 0
	pending_seeds = int(clampf(_number(saved.get("seeds_left")), 0.0, float(MAX_PENDING))) if crop != null else 0
	stage = GardenMesh.EMPTY
	if crop != null:
		_update_stage(crop)
	_changed()


## Sai do mundo já (desmontado), para outro pedido não o encontrar.
func release() -> void:
	var parent := get_parent()
	if parent != null:
		parent.remove_child(self)
	queue_free()


func _number(value: Variant) -> float:
	if (value is float or value is int) and is_finite(float(value)):
		return float(value)
	return 0.0


func _start(new_crop: StringName) -> void:
	crop_id = new_crop
	progress = 0.0
	watered = false
	pending_produce = 0
	pending_seeds = 0
	stage = GardenMesh.EMPTY if new_crop == &"" else GardenMesh.SPROUT
	_changed()


func _update_stage(crop: CropData) -> bool:
	var new_stage := GardenMesh.SPROUT
	if progress >= crop.grow_seconds:
		new_stage = GardenMesh.MATURE
	elif progress >= crop.grow_seconds / 3.0:
		new_stage = GardenMesh.PLANT
	if new_stage == stage:
		return false
	stage = new_stage
	_refresh_mesh()
	prompt_changed.emit()
	return true


func _changed() -> void:
	_refresh_mesh()
	prompt_changed.emit()
	var manager := GardenManager.find(get_tree()) if is_inside_tree() else null
	if manager != null:
		manager.mark(self)


## O jogador de quem mandou o pedido, vivo e ao alcance. Null fora do host.
func _get_requester() -> Player:
	if not multiplayer.is_server():
		return null
	var sender := multiplayer.get_remote_sender_id()
	if sender == 0:
		sender = multiplayer.get_unique_id()
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		var player := node as Player
		if player != null and player.get_multiplayer_authority() == sender:
			if player.is_dead() or player.global_position.distance_to(global_position) > REACH:
				return null
			return player
	return null


func _refresh_mesh() -> void:
	if not is_node_ready():
		return
	var mesh := GardenMesh.get_bed(crop_id, stage, watered)
	if _batch == null or not is_instance_valid(_batch):
		_soil.mesh = mesh
		return
	_soil.visible = false
	if _batch.is_registered(self):
		_batch.change_mesh(self, mesh)
	else:
		_batch.add(self, mesh, global_transform, true)
