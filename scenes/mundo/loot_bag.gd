class_name LootBag
extends Interactable
## Sacolinha no chão com os pertences de quem morreu: mochila, barra rápida e o que
## estava vestido. Qualquer jogador pode pegar. Não some com o tempo; só some vazia.
##
## O conteúdo é do host: nunca vai pela rede (os outros computadores só sabem de quem é e
## onde está). A comida aqui dentro estraga no mesmo ritmo da mochila (grupo `spoilers`).
## Quem hospeda vigia o lugar dela: se o chão sumir, ou ela ficar dentro de
## algo sólido ou fora do mapa, ela é posta de novo num lugar alcançável.

const GROUP: StringName = &"loot_bags"
const MAX_NAME_LENGTH: int = 20
## Segundos entre uma conferência do chão e outra (só no host).
const CHECK_SECONDS: float = 1.5
## Diferença de altura que o host corrige, em metros.
const SNAP_TOLERANCE: float = 0.05
const BEAM_HEIGHT: float = 8.0

## Id do item, quando é uma pilha largada de propósito (vazio nos pertences de quem morreu).
## Vem no pedido de criação, como o nome.
var dropped_item: StringName = &""
## Kit da construção quebrada de onde o conteúdo saiu (vazio no resto). Vem no pedido de criação.
var debris_id: StringName = &""
## De quem eram os pertences. Vem no pedido de criação, igual em todos os computadores.
var owner_name: String = "":
	set(value):
		owner_name = value.strip_edges().strip_escapes().left(MAX_NAME_LENGTH)
		prompt_changed.emit()
## Para onde ela vai se o lugar ficar impossível (só no host; o mundo define).
var fallback_position: Vector3 = Vector3(0.0, 0.1, 0.0)

var _pack: Dictionary = LootRules.empty_pack()
var _check_left: float = CHECK_SECONDS


func _ready() -> void:
	add_to_group(GROUP)
	add_to_group(SpoilClock.GROUP)
	_build_visual()
	set_physics_process(multiplayer.is_server())


func _physics_process(delta: float) -> void:
	tick_eggs(delta)
	_check_left -= delta
	if _check_left <= 0.0:
		_check_left = CHECK_SECONDS
		keep_reachable()


## Só quem hospeda: os ovos da sacolinha envelhecem como no inventário.
func tick_eggs(delta: float) -> void:
	if not multiplayer.is_server() or (_pack.get("eggs", []) as Array).is_empty():
		return
	var eggs: Array[Dictionary] = []
	eggs.assign(_pack["eggs"])
	var spoiled := EggRules.tick_carried(eggs, delta)
	_pack["eggs"] = eggs
	if spoiled.is_empty():
		return
	var items: Dictionary = _pack["items"]
	for species in spoiled:
		var id := String(Catalog.find_egg_item(species).id)
		items[id] = int(items.get(id, 0)) - 1
		if items[id] <= 0:
			items.erase(id)
	if LootRules.is_empty(_pack):
		queue_free()


## Chamado pelo SpoilClock na virada de época: a comida velha da sacolinha estraga.
func on_epoch_turned(item: ItemData) -> void:
	if not multiplayer.is_server() or not item.is_perishable() or is_queued_for_deletion():
		return
	var old: Dictionary = _pack.get("old", {})
	SpoilRules.turn(_pack["items"], old, String(item.id), String(item.spoils_into.id))
	_pack["old"] = old


func get_prompt() -> String:
	if debris_id != &"":
		return tr("PROMPT_LOOT_DEBRIS").format({"name": tr(Catalog.get_item(debris_id).name_key)})
	if dropped_item != &"":
		return tr("PROMPT_PICK_DROPPED").format({"item": tr(Catalog.get_item(dropped_item).name_key)})
	return tr("PROMPT_LOOT_BAG").format({"name": owner_name})


## Solto no chão: não se pega através de parede.
func is_gathering() -> bool:
	return true


## Só quem hospeda chega aqui (o Interactor confere distância e que o jogador está vivo).
func interact(player: Player) -> void:
	if not multiplayer.is_server() or is_queued_for_deletion() or LootRules.is_empty(_pack):
		return
	LootRules.give_to(_pack, player, player.player_name == owner_name)
	if LootRules.is_empty(_pack):
		if dropped_item == &"" and debris_id == &"":
			player.send_activity(&"gain", "LOG_LOOT_ALL", owner_name)
		queue_free()
	elif debris_id == &"":
		player.send_activity(&"warn", "LOG_LOOT_PARTIAL", owner_name)


## Só no host: guarda o conteúdo. Pacote vazio faz a sacolinha sumir.
func set_pack(pack: Dictionary) -> void:
	_pack = LootRules.sanitize(pack)
	if LootRules.is_empty(_pack):
		queue_free()


func get_pack() -> Dictionary:
	return _pack.duplicate(true)


func get_save_data() -> Dictionary:
	return {
		"owner": owner_name,
		"position": SaveGame.from_vector(global_position),
		"pack": _pack,
		"item": String(dropped_item),
		"debris": String(debris_id),
	}


## Só no host: põe a sacolinha no chão alcançável mais perto. Chamada a cada CHECK_SECONDS e
## sempre que algo pode ter mudado embaixo dela.
func keep_reachable() -> void:
	if not is_inside_tree() or not global_position.is_finite():
		global_position = fallback_position
		return
	var space := get_world_3d().direct_space_state
	var floor_hit := GroundProbe.find_floor(space, global_position, 0.3)
	if floor_hit.is_empty() or GroundProbe.is_inside_solid(space, global_position + Vector3.UP * 0.3):
		global_position = GroundProbe.find_bag_spot(space, global_position, fallback_position)
		return
	var ground_y: float = floor_hit.position.y
	if absf(global_position.y - ground_y) > SNAP_TOLERANCE:
		global_position.y = ground_y


## O saco (uma bola achatada com um nó em cima) e um facho de luz alto, para achar de longe.
func _build_visual() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color(0.55, 0.4, 0.22)
	cloth.roughness = 1.0
	var body := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.3
	sphere.height = 0.5
	body.mesh = sphere
	body.material_override = cloth
	body.position = Vector3(0.0, 0.25, 0.0)
	add_child(body)
	var knot := MeshInstance3D.new()
	var knot_mesh := SphereMesh.new()
	knot_mesh.radius = 0.1
	knot_mesh.height = 0.2
	knot.mesh = knot_mesh
	knot.material_override = cloth
	knot.position = Vector3(0.0, 0.56, 0.0)
	add_child(knot)
	# Item largado é um embrulho pequeno, sem o facho de luz.
	if dropped_item != &"":
		for part: MeshInstance3D in [body, knot]:
			part.scale = Vector3.ONE * 0.6
			part.position *= 0.6
		return
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.albedo_color = Color(1.0, 0.85, 0.4, 0.28)
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	var beam := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = 0.14
	tube.bottom_radius = 0.14
	tube.height = BEAM_HEIGHT
	beam.mesh = tube
	beam.material_override = glow
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position = Vector3(0.0, BEAM_HEIGHT / 2.0, 0.0)
	add_child(beam)
