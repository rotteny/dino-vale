extends SceneTree
## Gera assets/models/dinos/ankylosaurus.scn a partir do stegosaurus.fbx (Quaternius, CC0).
## Mantém o esqueleto, a pele (Skin) e as animações (mesmos nomes); muda só a forma:
## tira as placas, alarga e abaixa o corpo, põe osteodermos, espinhos, chifres e a clava.
##
## Rodar na raiz do projeto:
##   godot --headless -s tools/dinos/build_ankylosaurus.gd
##
## Medidas em "u": vértice da malha x 30 (metros do Stego na escala 0.3 do jogo).
## Eixos da malha: x = lado, y = comprimento (cabeça no negativo), z = altura.

const SOURCE := "res://assets/models/dinos/stegosaurus.fbx"
const TARGET := "res://assets/models/dinos/ankylosaurus.scn"
const U := 30.0
## Proporção final do corpo inteiro (lado, comprimento, altura), aplicada no nó Armature.
const BODY_SCALE := Vector3(1.3, 0.82, 0.87)
## Quanto a cauda sobe (graus) em cada osso, para a clava não arrastar no chão.
const TAIL_RAISE := {"Tail2": 4.0, "Tail3": 11.0}

# Paleta: ocre/areia, bem diferente do marrom acinzentado do Stego.
const SKIN_COLOR := Color(0.66, 0.47, 0.20)
const BELLY_COLOR := Color(0.83, 0.70, 0.45)
const ARMOR_COLOR := Color(0.36, 0.17, 0.08)
const BONE_COLOR := Color(0.91, 0.85, 0.68)

var _skin: Skin
var _bind_names: Array[String] = []
## Triângulos do corpo já deformado: [a, b, c, pesos_a, pesos_b, pesos_c, ossos_a, ossos_b, ossos_c]
var _tris: Array = []
## Peças novas: nome do material -> {v, n, b, w, i}
var _extra: Dictionary = {}


func _init() -> void:
	var root := (load(SOURCE) as PackedScene).instantiate() as Node3D
	var armature := root.get_node("Armature") as Node3D
	var skeleton := armature.get_node("Skeleton3D") as Skeleton3D
	var instance := skeleton.get_child(0) as MeshInstance3D
	var source := instance.mesh
	_skin = instance.skin.duplicate() as Skin
	for i in _skin.get_bind_count():
		_bind_names.append(String(_skin.get_bind_name(i)))

	var mesh := ArrayMesh.new()
	var head_points: Array[Vector3] = []
	var surfaces := {"DarkBrown": ["AnkySkin", SKIN_COLOR], "LightBrown": ["AnkyBelly", BELLY_COLOR]}
	var template: StandardMaterial3D
	# As placas do Stego saem, e a base de cada uma é um buraco no couro: tampar.
	var caps: Array = _caps(source, 2)
	for s in source.get_surface_count():
		var material := source.surface_get_material(s) as StandardMaterial3D
		# "Brown" são as placas e os espinhos do Stego (peças soltas): ficam de fora.
		if not surfaces.has(material.resource_name):
			continue
		template = material
		var arrays := source.surface_get_arrays(s)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var per := bones.size() / vertices.size()
		if material.resource_name == "DarkBrown":
			for cap: Array in caps:
				var middle := Vector3.ZERO
				for corner: Dictionary in cap:
					middle += corner.vertex / (cap.size() as float)
				var first := vertices.size()
				for corner: Dictionary in cap + [{"vertex": middle, "bones": cap[0].bones, "weights": cap[0].weights}]:
					vertices.append(corner.vertex)
					bones.append_array(corner.bones)
					weights.append_array(corner.weights)
				for k in range(0, cap.size(), 2):
					indices.append_array([first + k, first + k + 1, first + cap.size()])
		for v in vertices.size():
			var groups := _groups(bones, weights, v, per)
			var point := _deform(vertices[v] * U, groups)
			if groups.head > 0.6:
				head_points.append(point)
			vertices[v] = point / U
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = weights
		arrays[Mesh.ARRAY_INDEX] = indices
		arrays[Mesh.ARRAY_NORMAL] = _normals(vertices, indices)
		arrays[Mesh.ARRAY_TANGENT] = null
		arrays[Mesh.ARRAY_TEX_UV] = null
		arrays[Mesh.ARRAY_TEX_UV2] = null
		var flags := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		var look: Array = surfaces[material.resource_name]
		mesh.surface_set_material(mesh.get_surface_count() - 1, _material(template, look[0], look[1]))
		for t in range(0, indices.size(), 3):
			var tri: Array = []
			for k in 3:
				tri.append(vertices[indices[t + k]] * U)
			for k in 3:
				tri.append(weights.slice(indices[t + k] * per, indices[t + k] * per + per))
			for k in 3:
				tri.append(bones.slice(indices[t + k] * per, indices[t + k] * per + per))
			_tris.append(tri)

	_add_osteoderms()
	_add_spikes()
	_add_horns(head_points)
	_add_club()

	for entry: Array in [["AnkyArmor", ARMOR_COLOR], ["AnkyBone", BONE_COLOR]]:
		var piece: Dictionary = _extra[entry[0]]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = piece.v
		arrays[Mesh.ARRAY_NORMAL] = piece.n
		arrays[Mesh.ARRAY_BONES] = piece.b
		arrays[Mesh.ARRAY_WEIGHTS] = piece.w
		arrays[Mesh.ARRAY_INDEX] = piece.i
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _material(template, entry[0], entry[1]))

	instance.name = "Ankylosaurus"
	instance.mesh = mesh
	instance.skin = _skin
	armature.transform.basis = armature.transform.basis * Basis.from_scale(BODY_SCALE)
	_copy_animations(root.get_node("AnimationPlayer") as AnimationPlayer, skeleton)

	root.name = "ankylosaurus"
	root.scene_file_path = ""
	for node in root.find_children("*", "", true, false):
		node.owner = root
	var scene := PackedScene.new()
	var error := scene.pack(root)
	if error == OK:
		error = ResourceSaver.save(scene, TARGET, ResourceSaver.FLAG_COMPRESS)
	var triangles := 0
	for s in mesh.get_surface_count():
		triangles += (mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	print("salvo %s erro=%d triangulos=%d caixa_u=%s" % [TARGET, error, triangles,
			AABB(mesh.get_aabb().position * U, mesh.get_aabb().size * U)])
	print("dependencias: ", ResourceLoader.get_dependencies(TARGET))
	root.free()
	quit(0 if error == OK else 1)


## Bordas abertas da superfície surface (bases das placas), em pares de cantos já na ordem
## da tampa virada para fora (o sentido contrário ao da face que usava a borda).
func _caps(source: Mesh, surface: int) -> Array:
	var arrays := source.surface_get_arrays(surface)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var per := bones.size() / vertices.size()
	var group := {}
	var edges := {}
	for t in range(0, indices.size(), 3):
		for k in 3:
			var a := indices[t + k]
			var b := indices[t + (k + 1) % 3]
			var from := vertices[a].snappedf(0.00002)
			var to := vertices[b].snappedf(0.00002)
			var root_from := _root(group, from)
			group[root_from] = _root(group, to)
			var key := [from, to] if from < to else [to, from]
			edges[key] = [] if edges.has(key) else [a, b]
	var loops := {}
	for edge: Array in edges.values():
		if edge.is_empty():
			continue
		var id := _root(group, vertices[edge[0]].snappedf(0.00002))
		if not loops.has(id):
			loops[id] = []
		for v: int in [edge[0], edge[1]]:
			loops[id].append({"vertex": vertices[v], "bones": bones.slice(v * per, v * per + per),
					"weights": weights.slice(v * per, v * per + per)})
	return loops.values()


func _root(group: Dictionary, key: Vector3) -> Vector3:
	while group.has(key) and group[key] != key:
		key = group[key]
	group[key] = key
	return key


## Soma dos pesos do vértice por região do corpo.
func _groups(bones: PackedInt32Array, weights: PackedFloat32Array, v: int, per: int) -> Dictionary:
	var g := {"head": 0.0, "neck": 0.0, "trunk": 0.0, "tail": 0.0, "leg": 0.0, "foot": 0.0, "side": 0.0}
	for j in per:
		var w := weights[v * per + j]
		if w <= 0.0:
			continue
		var bone := _bind_names[bones[v * per + j]]
		if bone.begins_with("Head"):
			g.head += w
		elif bone == "Neck":
			g.neck += w
		elif bone.begins_with("Tail"):
			g.tail += w
		elif bone.contains("Foot"):
			g.foot += w
		elif bone.contains("Leg"):
			g.leg += w
			g.side += w * (-1.0 if bone.ends_with(".R") else 1.0) * (1.0 if bone.begins_with("Back") else 0.0)
		else:
			g.trunk += w
	return g


func _deform(p: Vector3, g: Dictionary) -> Vector3:
	var q := p
	# Tronco largo, de costas achatadas e barriga baixa (as pernas parecem mais curtas).
	q.x *= 1.0 + 0.55 * g.trunk + 0.5 * g.neck + 0.12 * g.tail
	var upper: float = g.trunk + g.neck + g.tail
	if q.z > 1.5:
		q.z = lerpf(q.z, 1.5 + (q.z - 1.5) * 0.68, upper)
	q.z -= 0.32 * (g.trunk + 0.6 * g.neck) * smoothstep(0.25, 0.9, q.z)
	# Barriga funda.
	if q.z < 1.5:
		q.z -= (1.5 - q.z) * 0.22 * g.trunk
	# Pernas grossas: afasta o vértice do eixo da própria perna.
	var leg: float = g.leg + g.foot
	if leg > 0.0:
		var front := p.y < -0.2
		var center := Vector2(signf(p.x) * (0.3 if front else 0.55), -1.0 if front else 0.62)
		q.x += (p.x - center.x) * 0.45 * leg + signf(p.x) * 0.1 * leg
		q.y += (p.y - center.y) * 0.42 * leg * smoothstep(0.05, 0.6, p.z)
	# Cabeça larga, baixa e de focinho curto.
	if g.head > 0.0:
		q.x *= 1.0 + 1.0 * g.head
		q.z = lerpf(q.z, 1.2 + (q.z - 1.2) * 1.3, g.head)
		q.y = lerpf(q.y, -1.55 + (q.y + 1.55) * 1.08, g.head)
	# Pescoço curto.
	q.y += 0.22 * (g.head + 0.6 * g.neck)
	# Cauda mais grossa.
	if g.tail > 0.0 and p.y > 1.2:
		var axis := _tail_axis(p.y)
		var grow: float = 0.22 * g.tail
		q.x *= 1.0 + grow
		q.z += (p.z - axis) * grow
	return q


## Altura do eixo da cauda na posição y (ossos Tail1..Tail5_end, em u).
func _tail_axis(y: float) -> float:
	var path: Array[Vector2] = [Vector2(0.87, 1.92), Vector2(1.52, 1.78), Vector2(1.98, 1.42),
			Vector2(2.62, 0.78), Vector2(3.59, 0.33), Vector2(3.98, 0.22)]
	for i in path.size() - 1:
		if y <= path[i + 1].x:
			return lerpf(path[i].y, path[i + 1].y, clampf((y - path[i].x) / (path[i + 1].x - path[i].x), 0.0, 1.0))
	return path[-1].y


## Normais pela face (a frente, na Godot, é a de ordem horária), mantendo os vincos do modelo.
func _normals(vertices: PackedVector3Array, indices: PackedInt32Array) -> PackedVector3Array:
	var normals := PackedVector3Array()
	normals.resize(vertices.size())
	for t in range(0, indices.size(), 3):
		var a := vertices[indices[t]]
		var face := (vertices[indices[t + 2]] - a).cross(vertices[indices[t + 1]] - a)
		for k in 3:
			normals[indices[t + k]] += face
	for i in normals.size():
		normals[i] = normals[i].normalized()
	return normals


func _material(template: StandardMaterial3D, label: String, color: Color) -> StandardMaterial3D:
	var material := template.duplicate() as StandardMaterial3D
	material.resource_name = label
	material.albedo_color = color
	return material


## Primeiro ponto do corpo no raio: {point, normal, weights, bones}; vazio se não acertar.
func _cast(from: Vector3, direction: Vector3) -> Dictionary:
	var best := {}
	var nearest := INF
	for tri: Array in _tris:
		var hit: Variant = Geometry3D.ray_intersects_triangle(from, direction, tri[0], tri[1], tri[2])
		if hit == null or from.distance_to(hit) >= nearest:
			continue
		nearest = from.distance_to(hit)
		var closest := 0
		for k in [1, 2]:
			if (hit as Vector3).distance_to(tri[k]) < (hit as Vector3).distance_to(tri[closest]):
				closest = k
		var normal: Vector3 = (tri[2] - tri[0]).cross(tri[1] - tri[0]).normalized()
		if normal.dot(direction) > 0.0:
			normal = -normal
		best = {"point": hit, "normal": normal, "weights": tri[3 + closest], "bones": tri[6 + closest]}
	return best


func _leg_weight(hit: Dictionary) -> float:
	var total := 0.0
	for j in (hit.weights as PackedFloat32Array).size():
		var bone := _bind_names[hit.bones[j]]
		if bone.contains("Leg") or bone.contains("Foot"):
			total += hit.weights[j]
	return total


## Face solta (cor chapada), presa aos ossos de `rig`, virada para fora de `center`.
func _face(label: String, a: Vector3, b: Vector3, c: Vector3, center: Vector3, rig: Dictionary) -> void:
	if not _extra.has(label):
		_extra[label] = {"v": PackedVector3Array(), "n": PackedVector3Array(),
				"b": PackedInt32Array(), "w": PackedFloat32Array(), "i": PackedInt32Array()}
	var piece: Dictionary = _extra[label]
	var normal := (c - a).cross(b - a)
	if normal.dot((a + b + c) / 3.0 - center) < 0.0:
		var swap := b
		b = c
		c = swap
		normal = -normal
	for point in [a, b, c]:
		piece.i.append(piece.v.size())
		piece.v.append(point / U)
		piece.n.append(normal.normalized())
		piece.b.append_array(rig.bones)
		piece.w.append_array(rig.weights)


## Osteoderma: cúpula facetada com quilha, deitada na pele.
func _dome(rig: Dictionary, radius: float, height: float) -> void:
	var normal: Vector3 = rig.normal
	var along := (Vector3.BACK if absf(normal.z) < 0.01 else Vector3(0, 1, 0))
	along = (along - normal * along.dot(normal)).normalized()
	var across := normal.cross(along).normalized()
	var base: Vector3 = rig.point - normal * 0.015
	var ring: Array[Vector3] = []
	for k in 6:
		var angle := TAU * k / 6.0
		ring.append(base + along * cos(angle) * radius * 1.2 + across * sin(angle) * radius)
	var front := base + normal * height * 0.7 - along * radius * 0.35
	var back := base + normal * (height + 0.035) + along * radius * 0.5
	for k in 6:
		var a := ring[k]
		var b := ring[(k + 1) % 6]
		var near := back if (a + b).dot(along) > base.dot(along) * 2.0 else front
		_face("AnkyArmor", a, b, near, base, rig)
	_face("AnkyArmor", ring[0], front, back, base - across, rig)
	_face("AnkyArmor", ring[3], front, back, base + across, rig)
	_face("AnkyArmor", ring[0], ring[1], front, base, rig)


## Espinho: pirâmide de base quadrada.
func _spike(label: String, rig: Dictionary, base: Vector3, direction: Vector3, radius: float, length: float) -> void:
	var d := direction.normalized()
	var side := d.cross(Vector3(0, 0, 1) if absf(d.z) < 0.9 else Vector3(1, 0, 0)).normalized()
	var up := side.cross(d).normalized()
	var root := base - d * 0.06
	var ring: Array[Vector3] = [root + side * radius, root + up * radius * 0.75,
			root - side * radius, root - up * radius * 0.75]
	var tip := root + d * (length + 0.06)
	for k in 4:
		_face(label, ring[k], ring[(k + 1) % 4], tip, root + d * length * 0.3, rig)


func _add_osteoderms() -> void:
	# Fileiras ao longo do corpo; cada linha alterna o passo para não virar grade.
	var rows: Array[float] = [-0.92, -0.69, -0.46, -0.23, 0.0, 0.23, 0.46, 0.69, 0.92]
	for r in rows.size():
		var y := -1.1 + (0.16 if r % 2 == 1 else 0.0)
		while y < 2.3:
			var narrow := 1.0 - smoothstep(0.9, 2.3, y) * 0.65 - (1.0 - smoothstep(-1.1, -0.5, y)) * 0.5
			var hit := _cast(Vector3(rows[r] * narrow, y, 6.0), Vector3(0, 0, -1))
			if not hit.is_empty() and hit.normal.z > 0.3 and hit.point.z > 0.9 and _leg_weight(hit) < 0.8:
				# Fileiras alternadas de placas grandes e pequenas.
				var size := (0.17 if r % 2 == 0 else 0.13) * (0.55 + 0.45 * narrow)
				_dome(hit, size, size * 0.85)
			y += 0.32
	# Osteodermos menores até perto da clava.
	var tail := 2.45
	while tail < 3.5:
		var hit := _cast(Vector3(0.0, tail, 6.0), Vector3(0, 0, -1))
		if not hit.is_empty():
			_dome(hit, 0.09, 0.08)
		tail += 0.24


func _add_spikes() -> void:
	for side in [-1.0, 1.0]:
		var y := -0.95
		while y < 3.3:
			var top := _cast(Vector3(0.0, y, 6.0), Vector3(0, 0, -1))
			if not top.is_empty():
				# Na borda da carapaça, um pouco abaixo do dorso; nunca nas pernas.
				var drop := 0.55 if y < 1.6 else 0.14
				var hit := {}
				while drop >= 0.1:
					hit = _cast(Vector3(side * 6.0, y, top.point.z - drop), Vector3(-side, 0, 0))
					if not hit.is_empty() and _leg_weight(hit) < 0.3:
						break
					hit = {}
					drop -= 0.12
				if not hit.is_empty():
					var size := 1.0 - smoothstep(1.0, 3.3, y) * 0.55
					_spike("AnkyBone", hit, hit.point, Vector3(side, 0.45, 0.05), 0.14 * size, 0.32 * size)
			y += 0.36


func _add_horns(head: Array[Vector3]) -> void:
	var box := AABB(head[0], Vector3.ZERO)
	for point in head:
		box = box.expand(point)
	var y := box.position.y + box.size.y * 0.74
	for side in [-1.0, 1.0]:
		# [altura na cabeça, direção, grossura, comprimento]
		for horn: Array in [[0.78, Vector3(side * 0.65, 0.75, 0.4), 0.13, 0.4],
				[0.3, Vector3(side * 0.85, 0.55, -0.15), 0.11, 0.28]]:
			var z: float = box.position.z + box.size.z * float(horn[0])
			var hit := _cast(Vector3(side * 6.0, y, z), Vector3(-side, 0, 0))
			if not hit.is_empty():
				_spike("AnkyBone", hit, hit.point, horn[1], horn[2], horn[3])


## Clava: dois lobos de osso e um na ponta, presos só ao Tail5 (nunca dobra).
func _add_club() -> void:
	var rig := {"bones": PackedInt32Array(), "weights": PackedFloat32Array()}
	rig.bones.resize(8)
	rig.weights.resize(8)
	rig.bones[0] = _bind_names.find("Tail5")
	rig.weights[0] = 1.0
	_lobe(rig, Vector3(-0.19, 4.08, 0.3), Vector3(0.27, 0.36, 0.23))
	_lobe(rig, Vector3(0.19, 4.08, 0.3), Vector3(0.27, 0.36, 0.23))
	_lobe(rig, Vector3(0.0, 4.34, 0.29), Vector3(0.17, 0.2, 0.16))


func _lobe(rig: Dictionary, center: Vector3, radius: Vector3) -> void:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var points: Array[Vector3] = []
	for a in [-1.0, 1.0]:
		for b in [-t, t]:
			points.append_array([Vector3(a, b, 0), Vector3(0, a, b), Vector3(b, 0, a)])
	# Faces do icosaedro: os trios de vértices vizinhos (aresta 2).
	for i in 12:
		for j in range(i + 1, 12):
			for k in range(j + 1, 12):
				if not (is_equal_approx(points[i].distance_to(points[j]), 2.0)
						and is_equal_approx(points[j].distance_to(points[k]), 2.0)
						and is_equal_approx(points[i].distance_to(points[k]), 2.0)):
					continue
				var corner: Array[Vector3] = []
				for index in [i, j, k]:
					corner.append(center + points[index].normalized() * radius)
				_face("AnkyBone", corner[0], corner[1], corner[2], center, rig)


## Copia as animações (para não mexer nas do Stego) e levanta a cauda no descanso e nas chaves.
func _copy_animations(player: AnimationPlayer, skeleton: Skeleton3D) -> void:
	var library := AnimationLibrary.new()
	var source := player.get_animation_library(&"")
	for name in source.get_animation_list():
		library.add_animation(name, source.get_animation(name).duplicate(true))
	for bone_name: String in TAIL_RAISE:
		var bone := skeleton.find_bone(bone_name)
		var parent := skeleton.get_bone_global_rest(skeleton.get_bone_parent(bone)).basis.get_rotation_quaternion()
		var turn := Quaternion(Vector3.RIGHT, deg_to_rad(TAIL_RAISE[bone_name]))
		var local := parent.inverse() * turn * parent
		var rest := skeleton.get_bone_rest(bone)
		rest.basis = Basis(local) * rest.basis
		skeleton.set_bone_rest(bone, rest)
		skeleton.set_bone_pose_rotation(bone, rest.basis.get_rotation_quaternion())
		for name in library.get_animation_list():
			var animation := library.get_animation(name)
			for track in animation.get_track_count():
				if animation.track_get_type(track) != Animation.TYPE_ROTATION_3D \
						or String(animation.track_get_path(track).get_concatenated_subnames()) != bone_name:
					continue
				for key in animation.track_get_key_count(track):
					var value: Quaternion = animation.track_get_key_value(track, key)
					animation.track_set_key_value(track, key, (local * value).normalized())
	player.remove_animation_library(&"")
	player.add_animation_library(&"", library)
