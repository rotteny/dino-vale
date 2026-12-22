class_name GardenBed
extends Interactable
## Canteiro: uma célula de 2 m de terra, sem colisão. Guarda a cultura, o progresso e a água;
## quem faz crescer é o GardenManager, e quem decide tudo é o host. [E] vazio planta a semente
## (tela local), seco e crescendo rega com o cantil (cruz), maduro colhe e replanta; [C] liga e
## desliga o replantio, [V] aduba (e liga a adubação automática). A laranja vira uma árvore fixa (pomar): a colheita a deixa no lugar.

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
## Adubado nesta safra: rende mais (GardenConfig.fertilizer_yield_mult).
var fertilized: bool = false
## Ligada, cada plantio (e safra do pomar) gasta 1 adubo da mochila de quem plantou ou colheu.
var auto_fertilize: bool = false
var replant: bool = true
## Pomar: a árvore já se formou (já deu a 1ª safra).
var formed: bool = false
## Safra já sorteada que não coube na mochila: legumes e sementes que ainda estão no canteiro.
var pending_produce: int = 0
var pending_seeds: int = 0

var _batch: PieceBatch
## Tronco fino da laranjeira (só existe no pomar).
var _trunk: StaticBody3D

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
	var fertilizer := _get_fertilizer_line()
	if crop == null:
		return ("%s\n%s\n%s" % [tr("PROMPT_GARDEN_PLANT"), mode, fertilizer]).strip_edges()
	var name_text := tr(crop.produce_item.name_key)
	if crop.is_orchard():
		# A árvore não replanta: sem a linha do replantio.
		mode = ""
	if stage == GardenMesh.MATURE:
		return ("%s\n%s\n%s" % [tr("PROMPT_GARDEN_HARVEST").format({"item": name_text}), mode, fertilizer]).strip_edges()
	var stage_text := tr("GARDEN_STAGE_SPROUT" if stage == GardenMesh.SPROUT else "GARDEN_STAGE_PLANT")
	var water_text := tr("GARDEN_WET" if watered else "GARDEN_DRY")
	if formed:
		stage_text = tr("GARDEN_STAGE_FRUITING")
	if fertilized:
		water_text += ", " + tr("GARDEN_FERTILIZED")
	var lines := "%s: %s (%s)" % [name_text, stage_text, water_text]
	if not watered:
		lines += "\n" + tr("PROMPT_GARDEN_WATER")
	return ("%s\n%s\n%s" % [lines, mode, fertilizer]).strip_edges()


## A linha do [V] só aparece quando serve para algo (tela limpa): há adubo na mochila deste
## computador ou a adubação automática está ligada.
func _get_fertilizer_line() -> String:
	var local := Player.get_local(get_tree()) if is_inside_tree() else null
	var has_some := local != null and local.inventory.get_amount(_fertilizer_item()) > 0
	if has_some and crop_id != &"" and stage != GardenMesh.MATURE and not fertilized:
		return tr("PROMPT_GARDEN_FERTILIZE")
	if auto_fertilize:
		return tr("GARDEN_FERTILIZE_ON")
	return tr("GARDEN_FERTILIZE_OFF") if has_some else ""


## Vazio, o [E] abre a escolha da semente no computador de quem apertou.
func opens_local_ui(_player: Player) -> bool:
	return crop_id == &""


## No host: o [E] num canteiro seco e crescendo rega em cruz (1 gole do cantil); senão colhe os
## maduros em cruz (o mirado e os 4 encostados).
func interact(player: Player) -> void:
	var manager := GardenManager.find(get_tree())
	if _water_with_canteen(player, manager):
		return
	harvest(player)
	if manager == null:
		return
	for next: Vector2i in StructureRules.cell_neighbors(cell):
		var other := manager.get_bed(next)
		if other != null:
			other.harvest(player)


## Verdadeiro se regou. O gole só sai se houver o que molhar no canteiro mirado.
func _water_with_canteen(player: Player, manager: GardenManager) -> bool:
	if manager == null or crop_id == &"" or stage == GardenMesh.MATURE or watered:
		return false
	if not player.needs.spend_sip():
		return false
	manager.water_cross(self)
	return true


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
	if auto_fertilize:
		fertilize(player)
	return true


## Só no host: gasta 1 adubo da mochila no que está crescendo. Um por safra.
func fertilize(player: Player) -> bool:
	if crop_id == &"" or stage == GardenMesh.MATURE or fertilized:
		return false
	var cost: Dictionary[ItemData, int] = {_fertilizer_item(): 1}
	if not player.inventory.spend(cost):
		return false
	fertilized = true
	_changed()
	return true


## Unidades da safra, com o bônus do adubo.
func get_yield(crop: CropData) -> int:
	if not fertilized:
		return crop.yield_amount
	return ceili(crop.yield_amount * GardenConfig.get_default().fertilizer_yield_mult - 0.001)


## Só no host: colhe a safra madura. O que não couber fica no canteiro, sem replantar. Com o
## replantio ligado, a semente garantida volta para a terra; a extra vai para a mochila.
func harvest(player: Player) -> bool:
	var crop := GardenConfig.get_default().get_crop(crop_id)
	if crop == null or stage != GardenMesh.MATURE:
		return false
	var manager := GardenManager.find(get_tree())
	if pending_produce == 0 and pending_seeds == 0:
		pending_produce = get_yield(crop)
		var extra := manager != null and manager.rng.randf() < crop.extra_seed_chance
		# O pomar não devolve semente garantida: só a chance.
		pending_seeds = (1 if extra else 0) if crop.is_orchard() else (2 if extra else 1)
	var taken := player.inventory.add_item(crop.produce_item, pending_produce)
	pending_produce -= taken
	player.progress.award_gather(crop.produce_item, taken, false)
	if pending_produce > 0:
		return taken > 0
	var kept := 1 if replant and not crop.is_orchard() else 0
	var surplus := maxi(pending_seeds - kept, 0)
	var added := player.inventory.add_item(crop.seed_item, surplus)
	pending_seeds -= added
	if added < surplus:
		return true
	if crop.is_orchard():
		_next_crop_of_orchard(crop)
		if auto_fertilize:
			fertilize(player)
		return true
	var again := replant and pending_seeds > 0
	pending_seeds = 0
	if again:
		_start(crop.id)
		if auto_fertilize:
			fertilize(player)
	else:
		_start(&"")
	return true


## Estado visível, para os outros computadores.
func get_net_state() -> Array:
	return [String(crop_id), stage, watered, fertilized, replant, formed, auto_fertilize]


func apply_remote(state: Array) -> void:
	if state.size() != 7 or not state[0] is String or not state[1] is int:
		return
	var crop := GardenConfig.get_default().get_crop(StringName(state[0] as String))
	crop_id = crop.id if crop != null else &""
	stage = clampi(state[1], GardenMesh.EMPTY, GardenMesh.MATURE) if crop != null else GardenMesh.EMPTY
	watered = state[2] == true
	fertilized = state[3] == true
	replant = state[4] == true
	formed = crop != null and crop.is_orchard() and state[5] == true
	auto_fertilize = state[6] == true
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


## Pedido do [V]: aduba agora se der (e liga a automática); senão liga ou desliga a automática.
@rpc("any_peer", "call_local", "reliable")
func request_fertilize() -> void:
	var player := _get_requester()
	if player == null:
		return
	# Ligada antes do gasto: o estado enviado já sai completo.
	var was := auto_fertilize
	auto_fertilize = true
	if not fertilize(player):
		auto_fertilize = not was
		_changed()


func get_save_data() -> Dictionary:
	return {
		"crop": String(crop_id),
		"progress": progress,
		"watered": watered,
		"fertilized": fertilized,
		"replant": replant,
		"auto_fertilize": auto_fertilize,
		"formed": formed,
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
	fertilized = crop != null and saved.get("fertilized") == true
	auto_fertilize = saved.get("auto_fertilize") == true
	replant = saved.get("replant", true) != false
	formed = crop != null and crop.is_orchard() and saved.get("formed") == true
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


func _fertilizer_item() -> ItemData:
	return Catalog.get_item(&"fertilizer")


func _number(value: Variant) -> float:
	if (value is float or value is int) and is_finite(float(value)):
		return float(value)
	return 0.0


func _start(new_crop: StringName) -> void:
	crop_id = new_crop
	progress = 0.0
	watered = false
	fertilized = false
	formed = false
	pending_produce = 0
	pending_seeds = 0
	stage = GardenMesh.EMPTY if new_crop == &"" else GardenMesh.SPROUT
	_changed()


## Pomar colhido: a árvore fica e a próxima safra vem em `cycle_seconds`, seca de novo.
func _next_crop_of_orchard(crop: CropData) -> void:
	progress = maxf(crop.grow_seconds - crop.cycle_seconds, 0.0)
	watered = false
	fertilized = false
	pending_produce = 0
	pending_seeds = 0
	formed = true
	_update_stage(crop)
	_changed()


func _update_stage(crop: CropData) -> bool:
	var new_stage := GardenMesh.SPROUT
	if progress >= crop.grow_seconds:
		new_stage = GardenMesh.MATURE
		formed = crop.is_orchard()
	elif progress >= crop.grow_seconds / 3.0 or formed:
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


## O tronco fino da árvore do pomar, do estágio de planta em diante (o resto do canteiro segue
## sem colisão). Existe em todos os computadores, porque o estágio chega pela rede.
func _refresh_trunk() -> void:
	var crop := GardenConfig.get_default().get_crop(crop_id)
	var wanted := crop != null and crop.is_orchard() and stage >= GardenMesh.PLANT
	if wanted == (_trunk != null):
		return
	if not wanted:
		_trunk.queue_free()
		_trunk = null
		return
	var shape := CylinderShape3D.new()
	shape.radius = 0.15
	shape.height = 1.6
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = 0.8
	_trunk = StaticBody3D.new()
	_trunk.name = "Trunk"
	_trunk.add_child(collision)
	add_child(_trunk)


func _refresh_mesh() -> void:
	if not is_node_ready():
		return
	_refresh_trunk()
	var mesh := GardenMesh.get_bed(crop_id, stage, watered, formed)
	if _batch == null or not is_instance_valid(_batch):
		_soil.mesh = mesh
		return
	_soil.visible = false
	if _batch.is_registered(self):
		_batch.change_mesh(self, mesh)
	else:
		_batch.add(self, mesh, global_transform, true)
