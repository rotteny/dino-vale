class_name PieceBatch
extends Node
## Desenho em lote das peças de construção (piso, parede, teto, cerca e coluna).
##
## Cada peça segue sendo um nó com colisão, vida, save e rede; só o DESENHO sai dela: em vez de
## um MeshInstance3D por peça (uma ou duas chamadas de desenho cada, com 5.000 peças eram ~11.000),
## as peças que dividem a mesma malha e a mesma região de `REGION_SIZE` m entram num MultiMesh
## só (uma chamada por grupo). A região mantém o corte pela câmera: região fora de vista não desenha.
##
## O lote vive ao lado do contêiner das peças (filho do pai dele), nunca dentro: o save e o
## spawner percorrem os filhos do contêiner e esperam só peças.
## A peça avisa o lote com `add`, `change_mesh`, `set_hidden` e `remove`. O buffer de cada grupo
## é reenviado uma vez por quadro, só nos grupos que mudaram.

## Lado da região, em metros (o corte pela câmera é por região).
const REGION_SIZE: float = 16.0
## Longe disto o detalhe pequeno (cerca, coluna) some.
const DETAIL_RANGE: float = 160.0
const FLOATS_PER_INSTANCE: int = 12
const MIN_CAPACITY: int = 16
## Longe disto a peça é desenhada por uma caixa simples (LOD).
const LOD_DISTANCE: float = 70.0
const LOD_MARGIN: float = 8.0
const MAX_PROXIES: int = 256

## Desliga o lote (peça volta a ter MeshInstance3D própria). Serve para comparar e para teste.
static var enabled: bool = true

## Um lote por mundo (chave: id do pai do contêiner).
static var _by_world: Dictionary[int, PieceBatch] = {}
## Caixa de longe de cada malha.
static var _proxies: Dictionary[Mesh, ArrayMesh] = {}


## Um grupo: uma malha numa região. Os dados ficam numa lista e o MultiMesh só os recebe pronto.
class Group extends RefCounted:
	var mesh: Mesh
	var key: String = ""
	var detail: bool = false
	var far: bool = false
	var node: MultiMeshInstance3D
	var data: PackedFloat32Array = PackedFloat32Array()
	var owners: Array[int] = []
	var capacity: int = 0
	var dirty: bool = false


## Onde a peça está hoje.
class Entry extends RefCounted:
	var mesh: Mesh
	var transform: Transform3D
	var detail: bool = false
	var groups: Array[Group] = []
	var indices: PackedInt32Array = PackedInt32Array()
	var hidden: bool = false


var _groups: Dictionary[String, Group] = {}
var _entries: Dictionary[int, Entry] = {}
var _dirty: Array[Group] = []
var _flush_queued: bool = false


## O lote do mundo desta peça (cria na primeira vez). Null se a peça não está num contêiner.
static func for_piece(piece: Node3D) -> PieceBatch:
	var container := piece.get_parent()
	if container == null or container.get_parent() == null:
		return null
	var world := container.get_parent()
	var key := world.get_instance_id()
	var batch: PieceBatch = _by_world.get(key)
	if batch == null or not is_instance_valid(batch):
		batch = PieceBatch.new()
		batch.name = "PieceBatch"
		_by_world[key] = batch
		batch.tree_exiting.connect(_forget.bind(key, batch))
		world.add_child.call_deferred(batch)
	return batch


static func _forget(key: int, batch: PieceBatch) -> void:
	if _by_world.get(key) == batch:
		_by_world.erase(key)


## Quantas peças estão desenhadas pelo lote (as escondidas não contam).
func get_drawn_count() -> int:
	var total := 0
	for group: Group in _groups.values():
		if not group.far:
			total += group.owners.size()
	return total


## Quantos grupos (chamadas de desenho) existem.
func get_group_count() -> int:
	var total := 0
	for group: Group in _groups.values():
		if not group.owners.is_empty():
			total += 1
	return total


## Verdadeiro se a peça está no lote e visível.
func has_piece(piece: Node3D) -> bool:
	var entry: Entry = _entries.get(piece.get_instance_id())
	return entry != null and not entry.groups.is_empty()


func is_registered(piece: Node3D) -> bool:
	return _entries.has(piece.get_instance_id())


## Põe a peça no lote com a malha e a posição dadas (a posição é a do mundo).
func add(piece: Node3D, mesh: Mesh, world_transform: Transform3D, detail: bool) -> void:
	var id := piece.get_instance_id()
	if _entries.has(id):
		remove(piece)
	var entry := Entry.new()
	entry.mesh = mesh
	entry.transform = world_transform
	entry.detail = detail
	_entries[id] = entry
	_attach(id, entry)


## Troca a malha da peça (a profundidade do corpo mudou).
func change_mesh(piece: Node3D, mesh: Mesh) -> void:
	var id := piece.get_instance_id()
	var entry: Entry = _entries.get(id)
	if entry == null or entry.mesh == mesh:
		return
	_detach(id, entry)
	entry.mesh = mesh
	if not entry.hidden:
		_attach(id, entry)


## Esconde ou mostra o desenho da peça sem tirá-la do lote (o corte do teto).
func set_hidden(piece: Node3D, is_hidden: bool) -> void:
	var id := piece.get_instance_id()
	var entry: Entry = _entries.get(id)
	if entry == null or entry.hidden == is_hidden:
		return
	entry.hidden = is_hidden
	if is_hidden:
		_detach(id, entry)
	else:
		_attach(id, entry)


## Tira a peça do lote (desmonte, troca por outra, saída do mundo).
func remove(piece: Node3D) -> void:
	var id := piece.get_instance_id()
	var entry: Entry = _entries.get(id)
	if entry == null:
		return
	_detach(id, entry)
	_entries.erase(id)


func _region_key(entry: Entry, mesh: Mesh) -> String:
	var origin := entry.transform.origin
	var rx := floori(origin.x / REGION_SIZE)
	var rz := floori(origin.z / REGION_SIZE)
	return "%d_%d_%d" % [mesh.get_instance_id(), rx, rz]


func _attach(id: int, entry: Entry) -> void:
	if entry.mesh == null:
		return
	_attach_to(id, entry, entry.mesh, false)
	if not entry.detail:
		_attach_to(id, entry, proxy_for(entry.mesh), true)


func _attach_to(id: int, entry: Entry, mesh: Mesh, far: bool) -> void:
	var key := _region_key(entry, mesh)
	var group: Group = _groups.get(key)
	if group == null:
		group = Group.new()
		group.mesh = mesh
		group.key = key
		group.detail = entry.detail
		group.far = far
		_groups[key] = group
		group.node = _make_node(group)
	var slot := group.owners.size()
	group.owners.append(id)
	if (slot + 1) * FLOATS_PER_INSTANCE > group.data.size():
		group.data.resize(maxi(MIN_CAPACITY, group.data.size() / FLOATS_PER_INSTANCE * 2) * FLOATS_PER_INSTANCE)
	_write(group, slot, entry.transform)
	entry.groups.append(group)
	entry.indices.append(slot)
	_mark(group)


func _detach(_id: int, entry: Entry) -> void:
	for k in entry.groups.size():
		var group := entry.groups[k]
		var slot := entry.indices[k]
		var last := group.owners.size() - 1
		if slot != last:
			# O último ocupa o lugar de quem saiu (sem buraco no buffer).
			var moved_id: int = group.owners[last]
			var moved: Entry = _entries[moved_id]
			group.owners[slot] = moved_id
			moved.indices[moved.groups.find(group)] = slot
			_write(group, slot, moved.transform)
		group.owners.pop_back()
		_mark(group)
	entry.groups.clear()
	entry.indices.clear()


## Malha simples (uma caixa com a cor média) que desenha a peça de longe, quando os detalhes
## da palha ou da madeira já não aparecem. Uma por malha, guardada.
static func proxy_for(mesh: Mesh) -> ArrayMesh:
	var cached: ArrayMesh = _proxies.get(mesh)
	if cached != null:
		return cached
	if _proxies.size() >= MAX_PROXIES:
		_proxies.clear()
	var box := mesh.get_aabb()
	var dirs: Array[Vector3] = [Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD, Vector3.RIGHT, Vector3.LEFT]
	var sums: Array[Color] = []
	var weights: Array[float] = []
	for i in 6:
		sums.append(Color(0, 0, 0, 0))
		weights.append(0.0)
	var total_sum := Color(0, 0, 0, 0)
	var total_weight := 0.0
	if mesh.get_surface_count() > 0:
		var arrays := mesh.surface_get_arrays(0)
		var verts: Variant = arrays[Mesh.ARRAY_VERTEX]
		var colors: Variant = arrays[Mesh.ARRAY_COLOR]
		if verts is PackedVector3Array and colors is PackedColorArray and arrays[Mesh.ARRAY_INDEX] == null:
			var vs: PackedVector3Array = verts
			var cs: PackedColorArray = colors
			# Sem índice: cada 3 vértices são um triângulo. A cor de cada face da caixa é a média
			# (ponderada pela área) dos triângulos que olham para o lado dela.
			for t in range(0, vs.size() - 2, 3):
				var cross := (vs[t + 1] - vs[t]).cross(vs[t + 2] - vs[t])
				var area := cross.length() / 2.0
				if area <= 0.0:
					continue
				var normal := cross.normalized()
				var color := (cs[t] + cs[t + 1] + cs[t + 2]) / 3.0
				total_sum += color * area
				total_weight += area
				for d in 6:
					if normal.dot(dirs[d]) > 0.7:
						sums[d] += color * area
						weights[d] += area
	var average := Color(0.5, 0.5, 0.5)
	if total_weight > 0.0:
		average = total_sum / total_weight
	var face_colors: Array[Color] = []
	for d in 6:
		var c := average if weights[d] <= 0.0 else sums[d] / weights[d]
		c.a = 1.0
		face_colors.append(c)
	var proxy := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lo := box.position
	var hi := box.end
	var faces := [
		[Vector3.UP, Vector3(lo.x, hi.y, lo.z), Vector3(lo.x, hi.y, hi.z), Vector3(hi.x, hi.y, hi.z), Vector3(hi.x, hi.y, lo.z)],
		[Vector3.DOWN, Vector3(lo.x, lo.y, lo.z), Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, lo.y, hi.z), Vector3(lo.x, lo.y, hi.z)],
		[Vector3.BACK, Vector3(lo.x, lo.y, hi.z), Vector3(hi.x, lo.y, hi.z), Vector3(hi.x, hi.y, hi.z), Vector3(lo.x, hi.y, hi.z)],
		[Vector3.FORWARD, Vector3(lo.x, lo.y, lo.z), Vector3(lo.x, hi.y, lo.z), Vector3(hi.x, hi.y, lo.z), Vector3(hi.x, lo.y, lo.z)],
		[Vector3.RIGHT, Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, hi.y, lo.z), Vector3(hi.x, hi.y, hi.z), Vector3(hi.x, lo.y, hi.z)],
		[Vector3.LEFT, Vector3(lo.x, lo.y, lo.z), Vector3(lo.x, lo.y, hi.z), Vector3(lo.x, hi.y, hi.z), Vector3(lo.x, hi.y, lo.z)],
	]
	for d in 6:
		var face: Array = faces[d]
		var normal: Vector3 = face[0]
		for i in [1, 3, 2, 1, 4, 3]:
			st.set_color(face_colors[d])
			st.set_normal(normal)
			st.add_vertex(face[i])
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 1.0
	st.set_material(material)
	st.commit(proxy)
	_proxies[mesh] = proxy
	return proxy


func _write(group: Group, slot: int, xform: Transform3D) -> void:
	var base := slot * FLOATS_PER_INSTANCE
	var b := xform.basis
	var o := xform.origin
	var d := group.data
	d[base] = b.x.x
	d[base + 1] = b.y.x
	d[base + 2] = b.z.x
	d[base + 3] = o.x
	d[base + 4] = b.x.y
	d[base + 5] = b.y.y
	d[base + 6] = b.z.y
	d[base + 7] = o.y
	d[base + 8] = b.x.z
	d[base + 9] = b.y.z
	d[base + 10] = b.z.z
	d[base + 11] = o.z
func _make_node(group: Group) -> MultiMeshInstance3D:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = group.mesh
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	# As posições já são do mundo: o nó fica na origem, sem herdar nada do pai.
	node.top_level = true
	if group.detail:
		node.visibility_range_end = DETAIL_RANGE
		node.visibility_range_end_margin = 10.0
	elif group.far:
		node.visibility_range_begin = LOD_DISTANCE
		node.visibility_range_begin_margin = LOD_MARGIN
	else:
		node.visibility_range_end = LOD_DISTANCE
		node.visibility_range_end_margin = LOD_MARGIN
	add_child(node)
	return node


func _mark(group: Group) -> void:
	if not group.dirty:
		group.dirty = true
		_dirty.append(group)
	if not _flush_queued:
		_flush_queued = true
		_flush.call_deferred()


func _enter_tree() -> void:
	if not _dirty.is_empty() and not _flush_queued:
		_flush_queued = true
		_flush.call_deferred()


## Reenvia o buffer dos grupos que mudaram neste quadro.
func flush() -> void:
	_flush()


func _flush() -> void:
	_flush_queued = false
	if not is_inside_tree():
		return
	var pending := _dirty
	_dirty = []
	for group in pending:
		group.dirty = false
		var multi := group.node.multimesh
		var count := group.owners.size()
		if count == 0:
			# Grupo vazio some (a chave é recriada se a região voltar a ser usada).
			_groups.erase(group.key)
			group.node.queue_free()
			continue
		var capacity := maxi(MIN_CAPACITY, group.data.size() / FLOATS_PER_INSTANCE)
		if capacity != multi.instance_count:
			multi.instance_count = capacity
		multi.buffer = group.data
		multi.visible_instance_count = count
