extends SceneTree
## Regras do desenho em lote das peças (PieceBatch).
## godot --headless --fixed-fps 60 --path <worktree> -s tests/piece_batch_test.gd
## (use DINO_VALE_SAVE e APPDATA isolados: o mundo carrega o save.)

class ErrorCounter extends Logger:
	var count: int = 0
	func _log_error(_f: String, _fn: String, _l: int, _c: String, rationale: String, _e: bool, _t: int, _s: Array) -> void:
		count += 1
		print("  ERRO CAPTURADO: ", rationale)

var _checks: int = 0
var _fails: int = 0
var _errors := ErrorCounter.new()
var world: Node
var batch: PieceBatch


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
		print("FALHA: ", what)
	else:
		print("ok: ", what)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _initialize() -> void:
	OS.add_logger(_errors)
	await process_frame
	_run.call_deferred()


func _spawn(kit_id: String, at: Vector3, yaw_deg: float = 0.0, depth: float = 0.5) -> Structure:
	var kit := load("res://data/itens/%s.tres" % kit_id) as ItemData
	var before := get_nodes_in_group(StructureRules.GROUP).size()
	world._structure_spawner.spawn({"scene": kit.placed_scene.resource_path, "position": at, "yaw": deg_to_rad(yaw_deg), "built_by": "T", "depth": depth})
	var found: Structure
	for p: Structure in world.get_node("Structures").get_children():
		if p.get_parent() != null and p.global_position.is_equal_approx(at) and not p.is_queued_for_deletion() and (found == null or p.get_index() > found.get_index()):
			found = p
	_check(get_nodes_in_group(StructureRules.GROUP).size() == before + 1, "peca %s nasceu" % kit_id)
	return found


func _data_ok(piece: Structure) -> bool:
	var entry: PieceBatch.Entry = batch._entries.get(piece.get_instance_id())
	if entry == null or entry.groups.is_empty():
		return false
	for k in entry.groups.size():
		var g := entry.groups[k]
		var base := entry.indices[k] * PieceBatch.FLOATS_PER_INSTANCE
		var t := piece.global_transform
		if g.owners[entry.indices[k]] != piece.get_instance_id():
			return false
		if not is_equal_approx(g.data[base + 3], t.origin.x) or not is_equal_approx(g.data[base + 7], t.origin.y) or not is_equal_approx(g.data[base + 11], t.origin.z):
			return false
		if not is_equal_approx(g.data[base], t.basis.x.x) or not is_equal_approx(g.data[base + 2], t.basis.z.x):
			return false
	return true


func _run() -> void:
	world = load("res://scenes/mundo/test_world.tscn").instantiate()
	root.add_child(world)
	await _frames(3)
	for d in world.get_node("Dinos").get_children():
		d.queue_free()
	var big := StaticBody3D.new()
	var bs := CollisionShape3D.new()
	var bb := BoxShape3D.new()
	bb.size = Vector3(800, 1, 800)
	bs.shape = bb
	big.add_child(bs)
	world.add_child(big)
	big.global_position = Vector3(0, -0.5, 0)
	await _frames(2)
	for p in get_nodes_in_group(StructureRules.GROUP):
		(p as Structure).release()
	await _frames(2)

	var origin := Vector3(400.0, 0.0, 400.0)
	var step := StructureRules.CELL
	# 1. Pecas em lote: sem MeshInstance3D propria, no lote.
	var wall := _spawn("kit_wood_wall", origin + Vector3(1.0, 0, 0.0))
	await _frames(2)
	batch = PieceBatch.for_piece(wall)
	_check(is_instance_valid(batch) and batch.get_parent() == world, "o lote fica no mundo, ao lado do contêiner (nunca dentro)")
	_check(wall.get_node_or_null("Mesh") == null, "parede em lote nao tem MeshInstance3D propria")
	_check(batch.has_piece(wall), "parede esta no lote")
	_check(_data_ok(wall), "posicao da parede no buffer bate com a do nó")
	var floors: Array[Structure] = []
	for i in 6:
		floors.append(_spawn("kit_wood_floor", StructureRules.cell_center(Vector2i(int(origin.x / step) + i, int(origin.z / step)))))
	var fence := _spawn("kit_wood_fence", origin + Vector3(1.0, 0.0, 6.0))
	var column := _spawn("kit_wood_column", origin + Vector3(0.0, 0.0, 10.0))
	var roof := _spawn("kit_wood_roof", StructureRules.cell_center(Vector2i(int(origin.x / step), int(origin.z / step) + 5)))
	var thatch_wall := _spawn("kit_thatch_wall", origin + Vector3(1.0, 0, 14.0))
	await _frames(3)
	for p in [fence, column, roof, thatch_wall]:
		_check(batch.has_piece(p) and p.get_node_or_null("Mesh") == null, "%s em lote" % p.name)
	for f in floors:
		_check(_data_ok(f), "piso %s com dado certo" % f.name)
	_check(batch.get_drawn_count() == 11, "11 pecas desenhadas pelo lote (%d)" % batch.get_drawn_count())
	# Seis pisos de mesma malha na mesma regiao = 1 grupo de perto + 1 de longe (nao 6 desenhos).
	var floor_groups := 0
	for g: PieceBatch.Group in batch._groups.values():
		if g.mesh == (floors[0]._visual_mesh) and not g.far:
			floor_groups += 1
			_check(g.owners.size() == 6, "6 pisos no mesmo grupo (%d)" % g.owners.size())
	_check(floor_groups >= 1, "ha grupo de piso")

	# 2. Remocao do meio: o ultimo ocupa o lugar e todos seguem corretos.
	var floor1_id := floors[1].get_instance_id()
	floors[1].release()
	await _frames(2)
	_check(not batch._entries.has(floor1_id), "piso desmontado saiu do lote")
	_check(batch.get_drawn_count() == 10, "10 desenhadas depois do desmonte (%d)" % batch.get_drawn_count())
	for i in [0, 2, 3, 4, 5]:
		_check(_data_ok(floors[i]), "piso %d segue com dado certo apos troca de lugar" % i)
	# O multimesh recebeu a contagem certa.
	var near: PieceBatch.Group
	for g: PieceBatch.Group in batch._groups.values():
		if g.mesh == floors[0]._visual_mesh and not g.far:
			near = g
	_check(near != null and near.node.multimesh.visible_instance_count == 5, "multimesh mostra 5 instancias")

	# 3. Substituir: desmonta e nasce outra no mesmo lugar.
	var spot := wall.global_position
	var wall_id := wall.get_instance_id()
	wall.release()
	await _frames(1)
	var wall2 := _spawn("kit_thatch_wall", spot)
	await _frames(2)
	_check(batch.has_piece(wall2) and not batch._entries.has(wall_id), "peca trocada: nova no lote, antiga fora")

	# 4. Corte do teto: some do lote, volta, e e idempotente.
	var drawn := batch.get_drawn_count()
	roof.set_cutaway(true)
	roof.set_cutaway(true)
	await _frames(2)
	_check(not batch.has_piece(roof) and batch.get_drawn_count() == drawn - 1, "teto cortado sai do desenho (uma vez)")
	_check(batch.is_registered(roof), "teto cortado continua registrado")
	roof.set_cutaway(false)
	await _frames(2)
	_check(batch.has_piece(roof) and batch.get_drawn_count() == drawn and _data_ok(roof), "teto volta ao desenho com dado certo")
	roof.set_cutaway(true)
	var roof_id := roof.get_instance_id()
	roof.release()
	await _frames(2)
	_check(not batch._entries.has(roof_id), "teto cortado e desmontado sai de vez")

	# 5. Profundidade: a malha da cerca muda de grupo.
	var fence_mesh := fence._visual_mesh
	(fence as WoodFence).apply_depth(1.2)
	await _frames(2)
	_check(fence._visual_mesh != fence_mesh and batch.has_piece(fence) and _data_ok(fence), "cerca com outra profundidade troca de malha e segue no lote")

	# 6. Save e load: o estado salvo recria o visual igual.
	var saved := {"health": 50.0, "built_by": "X", "depth": 0.9}
	var fence_scene := fence.scene_file_path
	var fence_at := fence.global_position + Vector3(0, 0, 4.0)
	world._structure_spawner.spawn({"scene": fence_scene, "position": fence_at, "yaw": 0.0, "built_by": "X", "depth": 0.9})
	await _frames(2)
	var reloaded: Structure
	for p: Structure in world.get_node("Structures").get_children():
		if p.global_position.is_equal_approx(fence_at):
			reloaded = p
	_check(reloaded != null and batch.has_piece(reloaded) and is_equal_approx((reloaded as WoodFence).depth, 0.9), "peca nascida com estado salvo esta no lote com a profundidade")
	reloaded.load_save_data(saved)
	_check(reloaded.health == 50.0 and reloaded.built_by == "X", "estado da peca preservado")

	# 7. Porta e portao: nao entram no lote e abrem com o visual certo.
	var door := _spawn("kit_wood_door", origin + Vector3(1.0, 0, 20.0))
	var gate := _spawn("kit_wood_gate", origin + Vector3(40.0, 0, 40.0))
	await _frames(2)
	_check(door != null and not batch.is_registered(door) and door.get_node_or_null("Frame") != null, "porta tem MeshInstance3D propria")
	_check(gate != null and not batch.is_registered(gate) and gate.get_node_or_null("Frame") != null, "portao tem malha propria")
	if door != null:
		var leaf := door.get_node("Leaf") as Node3D
		var closed_y := leaf.rotation_degrees.y
		door.set("open", true)
		await _frames(1)
		_check(not is_equal_approx(leaf.rotation_degrees.y, closed_y), "porta abre: a folha gira")
		door.set("open", false)
		await _frames(1)
		_check(is_equal_approx(leaf.rotation_degrees.y, closed_y), "porta fecha: a folha volta")
	if gate != null:
		var gleaf := gate.get_node("LeafLeft") as Node3D
		var gclosed := gleaf.rotation_degrees.y
		gate.set("open", true)
		await _frames(1)
		_check(not is_equal_approx(gleaf.rotation_degrees.y, gclosed), "portao abre: a folha gira")

	# 8. Quem sai do mundo sai do lote e a regiao vazia some.
	for p in get_nodes_in_group(StructureRules.GROUP):
		(p as Structure).release()
	await _frames(3)
	_check(batch.get_drawn_count() == 0 and batch.get_group_count() == 0, "mundo vazio: nenhum grupo restou (%d)" % batch.get_group_count())

	# 9. Lote desligado: peca ganha MeshInstance3D propria (comparacao).
	PieceBatch.enabled = false
	var plain := _spawn("kit_wood_wall", origin + Vector3(1.0, 0, 30.0))
	await _frames(2)
	_check(plain.get_node_or_null("Mesh") != null and not batch.is_registered(plain), "com o lote desligado a peca volta a ter MeshInstance3D")
	PieceBatch.enabled = true

	_check(_errors.count == 0, "nenhum erro de runtime (%d)" % _errors.count)
	print("RESULT: %d checks, %d falhas" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)
