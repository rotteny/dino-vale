extends SceneTree
## Gera assets/models/dinos/therizino.scn a partir do velociraptor.fbx (Quaternius, CC0), pelo
## mesmo caminho do Theripati. Mantém o esqueleto, a pele (Skin) e as animações; muda a forma:
## pescoço longo e erguido, cabeça pequena com bico, barriga larga, cauda curta, penas no dorso
## e nos braços e três garras longas e curvas em cada mão. O golpe vira uma varrida dos braços e
## há uma animação nova, "Warn" (ergue o pescoço), do aviso do selvagem territorial.
## Spec: docs/specs/therizino.md, seção 8.
##
## Rodar na raiz do projeto:
##   godot --headless -s tools/dinos/build_therizino.gd
##
## Medidas em "u": vértice da malha x 30. Eixos da malha: x = lado, y = comprimento (cabeça
## no negativo), z = altura.

const SOURCE := "res://assets/models/dinos/velociraptor.fbx"
const TARGET := "res://assets/models/dinos/therizino.scn"
const U := 30.0

const SKIN_COLOR := Color(0.25, 0.22, 0.20)    # plumagem cinza-terra
const BELLY_COLOR := Color(0.70, 0.60, 0.43)   # areia
const CLAW_COLOR := Color(0.20, 0.17, 0.14)
const TALON_COLOR := Color(0.86, 0.80, 0.64)   # garras das mãos, cor de osso
const BEAK_COLOR := Color(0.74, 0.60, 0.34)
const EYE_COLOR := Color(0.05, 0.04, 0.03)
const FEATHER_DARK := Color(0.17, 0.13, 0.11)
const FEATHER_OCHRE := Color(0.52, 0.27, 0.13)  # ferrugem
const FEATHER_CREAM := Color(0.86, 0.77, 0.57)

## Quanto cada articulação se desloca, em u. Os braços valem para os dois lados (x para fora).
## A cauda é calculada em _new_joint.
const JOINT_MOVE := {"Neck": Vector3(0.0, 0.012, 0.055), "Head": Vector3(0.0, -0.012, 0.22)}
const ARM_MOVE := {
	"FrontUpLeg": Vector3(0.022, -0.005, 0.005), "FrontLowLeg": Vector3(0.042, -0.02, -0.02),
	"FrontFoot": Vector3(0.052, -0.045, -0.055),
}
## Escala dos vértices em volta da própria articulação.
const BONE_SCALE := {
	"Head": Vector3(0.85, 0.7, 0.85), "Neck": Vector3(0.95, 1.0, 1.0),
	"Body": Vector3(1.95, 1.08, 1.7), "Back": Vector3(1.75, 1.05, 1.45),
	"Hips": Vector3(1.75, 1.05, 1.5), "Torso": Vector3(1.9, 1.08, 1.65),
	"Shoulders": Vector3(1.3, 1.0, 1.15),
}
## A cauda encolhe para esta fração do comprimento e sobe um pouco.
const TAIL_SHORTEN := 0.55
const TAIL_LIFT := 0.08
## Comprimento de cada garra da mão, em u (cerca de 80 cm no jogo).
const TALON_LENGTH := 0.15
const CLIP_PREFIX := "Armature|Velociraptor_"

var _skin: Skin
var _bind_names: Array[String] = []
var _old_joint: Array[Vector3] = []
var _new_joint_at: Array[Vector3] = []
## Triângulos do corpo já deformado: [a, b, c, pesos, ossos]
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
		_old_joint.append(_skin.get_bind_pose(i).affine_inverse().origin * U)
		_new_joint_at.append(_new_joint(_bind_names[i], _old_joint[i]))

	var mesh := ArrayMesh.new()
	var looks := {"Brown": ["TheriFeathers", SKIN_COLOR], "LightBrown": ["TheriBelly", BELLY_COLOR],
			"Black": ["TheriClaw", CLAW_COLOR]}
	var template: StandardMaterial3D
	var head := _bind_names.find("Head")
	for s in source.get_surface_count():
		var material := source.surface_get_material(s) as StandardMaterial3D
		template = material
		var arrays := source.surface_get_arrays(s)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var per := bones.size() / vertices.size()
		var beak := PackedByteArray()
		beak.resize(vertices.size())
		for v in vertices.size():
			var point := vertices[v] * U
			var moved := Vector3.ZERO
			var total := 0.0
			var head_weight := 0.0
			for j in per:
				var w := weights[v * per + j]
				if w <= 0.0:
					continue
				var bone := bones[v * per + j]
				moved += w * (_new_joint_at[bone] + (point - _old_joint[bone]) * _scale_of(_bind_names[bone]))
				total += w
				if bone == head:
					head_weight += w
			if total > 0.0:
				point = moved / total
			# Bico: a ponta do focinho curto desce em gancho.
			var from_head := point.y - _new_joint_at[head].y
			if head_weight > 0.6 and from_head < -0.035:
				beak[v] = 1
				point.z -= (-0.035 - from_head) * 0.45
			vertices[v] = point / U

		var body := PackedInt32Array()
		var beak_indices := PackedInt32Array()
		for t in range(0, indices.size(), 3):
			var tri := PackedInt32Array([indices[t], indices[t + 1], indices[t + 2]])
			if beak[tri[0]] + beak[tri[1]] + beak[tri[2]] >= 2:
				beak_indices.append_array(tri)
			else:
				body.append_array(tri)
			_tris.append([vertices[tri[0]] * U, vertices[tri[1]] * U, vertices[tri[2]] * U,
					weights.slice(tri[0] * per, tri[0] * per + per), bones.slice(tri[0] * per, tri[0] * per + per)])
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = _normals(vertices, indices)
		arrays[Mesh.ARRAY_TANGENT] = null
		arrays[Mesh.ARRAY_TEX_UV] = null
		arrays[Mesh.ARRAY_TEX_UV2] = null
		var flags := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0
		var look: Array = looks[material.resource_name]
		for part: Array in [[body, look[0], look[1]], [beak_indices, "TheriBeak", BEAK_COLOR]]:
			if (part[0] as PackedInt32Array).is_empty():
				continue
			arrays[Mesh.ARRAY_INDEX] = part[0]
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
			mesh.surface_set_material(mesh.get_surface_count() - 1, _material(template, part[1], part[2]))

	_add_head_details()
	_add_arm_feathers()
	_add_talons()
	_add_tail_fan()
	_add_back_feathers()

	for entry: Array in [["TheriQuill", FEATHER_DARK], ["TheriOchre", FEATHER_OCHRE],
			["TheriCream", FEATHER_CREAM], ["TheriTalon", TALON_COLOR],
			["TheriBeakTip", BEAK_COLOR], ["TheriEye", EYE_COLOR]]:
		var piece: Dictionary = _extra[entry[0]]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = piece.v
		arrays[Mesh.ARRAY_NORMAL] = piece.n
		arrays[Mesh.ARRAY_BONES] = piece.b
		arrays[Mesh.ARRAY_WEIGHTS] = piece.w
		arrays[Mesh.ARRAY_INDEX] = piece.i
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		var material := _material(template, entry[0], entry[1])
		# Penas e garras são lâminas: aparecem dos dois lados.
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		mesh.surface_set_material(mesh.get_surface_count() - 1, material)

	for i in _skin.get_bind_count():
		var move := (_new_joint_at[i] - _old_joint[i]) / U
		_skin.set_bind_pose(i, _skin.get_bind_pose(i) * Transform3D(Basis.IDENTITY, -move))
	instance.name = "Therizino"
	instance.mesh = mesh
	_move_skeleton(root.get_node("AnimationPlayer") as AnimationPlayer, skeleton, instance.skin)
	instance.skin = _skin
	var player := root.get_node("AnimationPlayer") as AnimationPlayer
	_sweep_attack(player, skeleton)
	_add_warn(player, skeleton)

	root.name = "therizino"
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
	root.free()
	quit(0 if error == OK else 1)


func _new_joint(bone: String, old: Vector3) -> Vector3:
	if bone.begins_with("Tail"):
		var base := _skin.get_bind_pose(_bind_names.find("Tail1")).affine_inverse().origin.y * U
		var y := base + (old.y - base) * TAIL_SHORTEN
		return Vector3(old.x, y, old.z + (y - base) * TAIL_LIFT)
	var parts := bone.split(".")
	if ARM_MOVE.has(parts[0]):
		var move: Vector3 = ARM_MOVE[parts[0]]
		return old + Vector3(move.x if parts[1] == "L" else -move.x, move.y, move.z)
	return old + JOINT_MOVE.get(bone, Vector3.ZERO)


func _scale_of(bone: String) -> Vector3:
	if bone.begins_with("Tail"):
		return Vector3(1.3, TAIL_SHORTEN, 1.3)
	return BONE_SCALE.get(bone, Vector3.ONE)


## Leva o descanso dos ossos (e as chaves de posição) para as articulações novas. A escala
## entre o esqueleto e a malha é a mesma no modelo todo, medida no osso da cabeça.
func _move_skeleton(player: AnimationPlayer, skeleton: Skeleton3D, old_skin: Skin) -> void:
	var head := _bind_names.find("Head")
	var ratio := skeleton.get_bone_global_rest(skeleton.find_bone("Head")).origin.z \
			/ old_skin.get_bind_pose(head).affine_inverse().origin.z
	var moves: Array[Vector3] = []
	var globals: Array[Transform3D] = []
	for bone in skeleton.get_bone_count():
		var parent := skeleton.get_bone_parent(bone)
		var bind := _bind_names.find(skeleton.get_bone_name(bone))
		var move := Vector3.ZERO
		if bind >= 0:
			move = (_new_joint_at[bind] - _old_joint[bind]) / U * ratio
		elif parent >= 0:
			move = moves[parent]
		moves.append(move)
		var global := skeleton.get_bone_global_rest(bone)
		global.origin += move
		globals.append(global)

	var offsets := {}
	for bone in skeleton.get_bone_count():
		var parent := skeleton.get_bone_parent(bone)
		var origin := globals[bone].origin
		if parent >= 0:
			origin = globals[parent].affine_inverse() * origin
		var rest := skeleton.get_bone_rest(bone)
		offsets[skeleton.get_bone_name(bone)] = origin - rest.origin
		rest.origin = origin
		skeleton.set_bone_rest(bone, rest)
		skeleton.set_bone_pose_position(bone, origin)

	var library := AnimationLibrary.new()
	var source := player.get_animation_library(&"")
	for clip in source.get_animation_list():
		var animation := source.get_animation(clip).duplicate(true) as Animation
		for track in animation.get_track_count():
			if animation.track_get_type(track) != Animation.TYPE_POSITION_3D:
				continue
			var offset: Vector3 = offsets.get(String(animation.track_get_path(track).get_concatenated_subnames()), Vector3.ZERO)
			for key in animation.track_get_key_count(track):
				animation.track_set_key_value(track, key, (animation.track_get_key_value(track, key) as Vector3) + offset)
		library.add_animation(clip, animation)
	player.remove_animation_library(&"")
	player.add_animation_library(&"", library)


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


## Ponto mais alto do corpo em (x, y): {point, weights, bones}; vazio se não acertar.
func _top(x: float, y: float) -> Dictionary:
	var best := {}
	var from := Vector3(x, y, 6.0)
	for tri: Array in _tris:
		var hit: Variant = Geometry3D.ray_intersects_triangle(from, Vector3(0, 0, -1), tri[0], tri[1], tri[2])
		if hit == null or (not best.is_empty() and (hit as Vector3).z <= best.point.z):
			continue
		best = {"point": hit, "weights": tri[3], "bones": tri[4]}
	return best


## Peça presa inteira a um só osso.
func _rig(bone: String) -> Dictionary:
	var rig := {"bones": PackedInt32Array(), "weights": PackedFloat32Array()}
	rig.bones.resize(8)
	rig.weights.resize(8)
	rig.bones[0] = _bind_names.find(bone)
	rig.weights[0] = 1.0
	return rig


func _face(label: String, a: Vector3, b: Vector3, c: Vector3, rig: Dictionary) -> void:
	if not _extra.has(label):
		_extra[label] = {"v": PackedVector3Array(), "n": PackedVector3Array(),
				"b": PackedInt32Array(), "w": PackedFloat32Array(), "i": PackedInt32Array()}
	var piece: Dictionary = _extra[label]
	var normal := (c - a).cross(b - a).normalized()
	for point: Vector3 in [a, b, c]:
		piece.i.append(piece.v.size())
		piece.v.append(point / U)
		piece.n.append(normal)
		piece.b.append_array(rig.bones)
		piece.w.append_array(rig.weights)


## Pena: losango achatado, da base até a ponta.
func _feather(label: String, rig: Dictionary, base: Vector3, direction: Vector3, length: float, width: float) -> void:
	var d := direction.normalized()
	var side := d.cross(Vector3.RIGHT if absf(d.x) < 0.8 else Vector3.BACK).normalized() * width
	var middle := base + d * length * 0.55
	var tip := base + d * length
	_face(label, base, middle + side, tip, rig)
	_face(label, base, tip, middle - side, rig)


## Penas longas no braço e no antebraço; a mão fica livre para as garras.
func _add_arm_feathers() -> void:
	for side: String in ["L", "R"]:
		var out := 1.0 if side == "L" else -1.0
		var bones: Array[String] = ["FrontUpLeg", "FrontLowLeg", "FrontFoot"]
		for i in 2:
			var from := _new_joint_at[_bind_names.find("%s.%s" % [bones[i], side])]
			var to := _new_joint_at[_bind_names.find("%s.%s" % [bones[i + 1], side])]
			var rig := _rig("%s.%s" % [bones[i], side])
			for k in 4:
				var at := from.lerp(to, (k + 0.5) / 4.0) + Vector3(out * 0.012, 0, 0)
				var length := 0.1 + 0.02 * i + 0.006 * k
				_feather("TheriQuill", rig, at, Vector3(out * 0.22, 0.75, -0.55), length, 0.022)
				_feather("TheriOchre", rig, at + Vector3(out * 0.006, 0, 0.004), Vector3(out * 0.3, 0.75, -0.5), length * 0.55, 0.019)


## Três garras longas e curvas em cada mão: fita em três gomos que afina e desce.
func _add_talons() -> void:
	for side: String in ["L", "R"]:
		var out := 1.0 if side == "L" else -1.0
		var rig := _rig("FrontFoot.%s" % side)
		var hand := _new_joint_at[_bind_names.find("FrontFoot.%s" % side)]
		for k in 3:
			var at := hand + Vector3(out * (k - 1) * 0.026, -0.008, -0.006)
			var direction := Vector3(out * (0.12 + 0.2 * (k - 1)), -0.85, -0.35).normalized()
			var length := TALON_LENGTH * (1.0 if k == 1 else 0.88)
			var width := 0.013
			for step in 3:
				var next := at + direction * length / 3.0
				var next_width := width * 0.62 if step < 2 else 0.0
				var across := Vector3(width, 0, 0)
				var next_across := Vector3(next_width, 0, 0)
				var up := Vector3(0, 0, width)
				var next_up := Vector3(0, 0, next_width)
				for quad: Array in [[across, up, next_across, next_up], [up, -across, next_up, -next_across],
						[-across, -up, -next_across, -next_up], [-up, across, -next_up, next_across]]:
					_face("TheriTalon", at + quad[0], at + quad[1], next + quad[3], rig)
					if next_width > 0.0:
						_face("TheriTalon", at + quad[0], next + quad[3], next + quad[2], rig)
				at = next
				width = next_width
				direction = (direction + Vector3(0, 0.12, -0.42)).normalized()


## Leque na ponta da cauda, quase deitado, com a ponta das penas clara.
func _add_tail_fan() -> void:
	var rig := _rig("Tail5")
	var joint := _new_joint_at[_bind_names.find("Tail5")]
	var base := joint + Vector3(0, -0.005, 0.0)
	for k in 9:
		var angle := deg_to_rad(-64.0 + 16.0 * k)
		var direction := Vector3(sin(angle), cos(angle), 0.32 - 0.02 * absf(k - 4.0))
		var length := 0.17 - 0.008 * absf(k - 4.0)
		var lift := Vector3(0, 0, 0.002 * (k % 2))
		_feather("TheriOchre" if k % 2 == 0 else "TheriQuill", rig, base + lift, direction, length, 0.022)
		var d := direction.normalized()
		_feather("TheriCream", rig, base + lift + d * length * 0.72 + Vector3(0, 0, 0.004), d, length * 0.3, 0.014)


## Penas curtas no dorso, da nuca à base da cauda, presas ao mesmo osso da pele ali embaixo.
func _add_back_feathers() -> void:
	var y := -0.15
	var row := 0
	while y < 0.12:
		for x: float in [-0.028, 0.0, 0.028]:
			var hit := _top(x + (0.012 if row % 2 == 1 else 0.0), y)
			if not hit.is_empty():
				_feather("TheriQuill" if row % 3 != 0 else "TheriOchre", hit, hit.point - Vector3(0, 0, 0.003),
						Vector3(x * 2.0, 1.0, 0.1), 0.065, 0.01)
		y += 0.034
		row += 1


## Bico curvo e sem dentes (duas pirâmides, a de cima em gancho) e os olhos.
func _add_head_details() -> void:
	var head := _new_joint_at[_bind_names.find("Head")]
	var rig := _rig("Head")
	var front := head.y
	for tri: Array in _tris:
		for k in 3:
			var point: Vector3 = tri[k]
			if point.z > head.z - 0.05 and point.y < front:
				front = point.y
	var base := front + 0.022
	var top := _top(0.0, base)
	var z: float = top.point.z if not top.is_empty() else head.z
	var half := 0.022
	_pyramid([Vector3(-half, base, z - 0.02), Vector3(0, base, z + 0.004), Vector3(half, base, z - 0.02),
			Vector3(0, base, z - 0.032)], Vector3(0, front - 0.028, z - 0.052), rig)
	_pyramid([Vector3(-half * 0.8, base, z - 0.036), Vector3(0, base, z - 0.028), Vector3(half * 0.8, base, z - 0.036),
			Vector3(0, base, z - 0.055)], Vector3(0, front - 0.008, z - 0.052), rig)
	for side: float in [-1.0, 1.0]:
		var at := _side(side, head.y - 0.02, z - 0.022)
		if at.is_finite():
			var p := at + Vector3(side * 0.002, 0, 0)
			var r := 0.009
			_face("TheriEye", p + Vector3(0, -r, 0), p + Vector3(0, 0, r), p + Vector3(0, r, 0), rig)
			_face("TheriEye", p + Vector3(0, -r, 0), p + Vector3(0, r, 0), p + Vector3(0, 0, -r), rig)


func _pyramid(ring: Array, tip: Vector3, rig: Dictionary) -> void:
	for k in 4:
		_face("TheriBeakTip", ring[k], ring[(k + 1) % 4], tip, rig)


## Ponto mais de fora do corpo num dos lados, na altura z e posição y; INF se não acertar.
func _side(side: float, y: float, z: float) -> Vector3:
	var best := Vector3.INF
	for tri: Array in _tris:
		var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(side * 6.0, y, z), Vector3(-side, 0, 0), tri[0], tri[1], tri[2])
		if hit != null and (not best.is_finite() or (hit as Vector3).x * side > best.x * side):
			best = hit
	return best


## Gira um osso em volta de um eixo do esqueleto (x = de lado, z = altura), somado à chave.
func _turn(animation: Animation, skeleton: Skeleton3D, bone: String, axis: Vector3, curve: Callable) -> void:
	var index := skeleton.find_bone(bone)
	var local_axis := (skeleton.get_bone_global_rest(index).basis.inverse() * axis).normalized()
	for track in animation.get_track_count():
		if animation.track_get_type(track) != Animation.TYPE_ROTATION_3D \
				or String(animation.track_get_path(track).get_concatenated_subnames()) != bone:
			continue
		var keys: Array = []
		var steps := 20
		for step in steps + 1:
			var t := animation.length * step / steps
			var value := animation.rotation_track_interpolate(track, t)
			keys.append([t, value * Quaternion(local_axis, curve.call(float(step) / steps))])
		for key in range(animation.track_get_key_count(track) - 1, -1, -1):
			animation.track_remove_key(track, key)
		for key: Array in keys:
			animation.rotation_track_insert_key(track, key[0], key[1])


## O golpe: os braços abrem para trás e varrem para a frente, por volta de 40% da animação.
func _sweep_attack(player: AnimationPlayer, skeleton: Skeleton3D) -> void:
	var clip := player.get_animation(CLIP_PREFIX + "Attack")
	for side: String in ["L", "R"]:
		var out := 1.0 if side == "L" else -1.0
		var swing := func(f: float) -> float:
			return out * deg_to_rad(_curve(f, [[0.0, 0.0], [0.22, 75.0], [0.45, -55.0], [0.65, -40.0], [1.0, 0.0]]))
		_turn(clip, skeleton, "FrontUpLeg.%s" % side, Vector3(0, 0, 1), swing)
		var raise := func(f: float) -> float:
			return -deg_to_rad(_curve(f, [[0.0, 0.0], [0.22, 45.0], [0.45, 30.0], [1.0, 0.0]]))
		_turn(clip, skeleton, "FrontLowLeg.%s" % side, Vector3(1, 0, 0), raise)


## "Warn": o parado com o pescoço erguido, o bico para o alto e os braços abertos.
func _add_warn(player: AnimationPlayer, skeleton: Skeleton3D) -> void:
	var clip := player.get_animation(CLIP_PREFIX + "Idle").duplicate(true) as Animation
	clip.loop_mode = Animation.LOOP_LINEAR
	var rise := func(_f: float) -> float: return deg_to_rad(-24.0)
	_turn(clip, skeleton, "Neck", Vector3(1, 0, 0), rise)
	var nod := func(_f: float) -> float: return deg_to_rad(-14.0)
	_turn(clip, skeleton, "Head", Vector3(1, 0, 0), nod)
	for side: String in ["L", "R"]:
		var out := 1.0 if side == "L" else -1.0
		var open := func(_f: float) -> float: return out * deg_to_rad(55.0)
		_turn(clip, skeleton, "FrontUpLeg.%s" % side, Vector3(0, 0, 1), open)
	player.get_animation_library(&"").add_animation(CLIP_PREFIX + "Warn", clip)


## Interpola linearmente entre pontos [fração, valor].
func _curve(f: float, points: Array) -> float:
	for i in range(1, points.size()):
		if f <= points[i][0]:
			return lerpf(points[i - 1][1], points[i][1], inverse_lerp(points[i - 1][0], points[i][0], f))
	return points[-1][1]
