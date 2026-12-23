extends SceneTree
## Gera assets/models/dinos/citipati.scn a partir do velociraptor.fbx (Quaternius, CC0).
## Mantém o esqueleto, a pele (Skin) e as animações (mesmos nomes, mesmo prefixo); muda a
## forma: pescoço comprido e erguido, cabeça curta com bico sem dentes e crista alta, cauda
## curta com leque de penas, penas nos braços e no dorso.
##
## Rodar na raiz do projeto:
##   godot --headless -s tools/dinos/build_citipati.gd
##
## Medidas em "u": vértice da malha x 30. Eixos da malha: x = lado, y = comprimento (cabeça
## no negativo), z = altura. Diferente do Ankylosaurus, aqui as articulações também mudam de
## lugar (pescoço e cauda), então a pele, o descanso dos ossos e as chaves de posição das
## animações são corrigidos juntos.

const SOURCE := "res://assets/models/dinos/velociraptor.fbx"
const TARGET := "res://assets/models/dinos/citipati.scn"
const U := 30.0

const SKIN_COLOR := Color(0.45, 0.28, 0.14)    # plumagem marrom
const BELLY_COLOR := Color(0.80, 0.63, 0.34)   # ocre claro
const CLAW_COLOR := Color(0.24, 0.20, 0.16)
const BEAK_COLOR := Color(0.83, 0.68, 0.30)
const EYE_COLOR := Color(0.05, 0.04, 0.03)
const CREST_COLOR := Color(0.72, 0.32, 0.13)
const FEATHER_DARK := Color(0.27, 0.16, 0.09)
const FEATHER_OCHRE := Color(0.76, 0.52, 0.19)
const FEATHER_CREAM := Color(0.90, 0.80, 0.56)

## Quanto cada articulação se desloca, em u. A cauda é calculada em _new_joint.
const JOINT_MOVE := {"Neck": Vector3(0.0, 0.004, 0.05), "Head": Vector3(0.0, 0.016, 0.135)}
## Escala dos vértices em volta da própria articulação.
const BONE_SCALE := {
	"Head": Vector3(1.25, 0.62, 1.2), "Neck": Vector3(0.95, 1.0, 1.1),
	"Body": Vector3(1.15, 1.0, 1.08), "Back": Vector3(1.15, 1.0, 1.08),
	"Hips": Vector3(1.15, 1.0, 1.08), "Torso": Vector3(1.15, 1.0, 1.1),
}
## A cauda encolhe para esta fração do comprimento e sobe um pouco.
const TAIL_SHORTEN := 0.4
const TAIL_LIFT := 0.12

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
	var looks := {"Brown": ["CitiFeathers", SKIN_COLOR], "LightBrown": ["CitiBelly", BELLY_COLOR],
			"Black": ["CitiClaw", CLAW_COLOR]}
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
		for part: Array in [[body, look[0], look[1]], [beak_indices, "CitiBeak", BEAK_COLOR]]:
			if (part[0] as PackedInt32Array).is_empty():
				continue
			arrays[Mesh.ARRAY_INDEX] = part[0]
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
			mesh.surface_set_material(mesh.get_surface_count() - 1, _material(template, part[1], part[2]))

	_add_crest()
	_add_head_details()
	_add_arm_feathers()
	_add_tail_fan()
	_add_back_feathers()

	for entry: Array in [["CitiCrest", CREST_COLOR], ["CitiQuill", FEATHER_DARK],
			["CitiOchre", FEATHER_OCHRE], ["CitiCream", FEATHER_CREAM],
			["CitiBeakTip", BEAK_COLOR], ["CitiEye", EYE_COLOR]]:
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
		# Penas e crista são lâminas: aparecem dos dois lados.
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		mesh.surface_set_material(mesh.get_surface_count() - 1, material)

	for i in _skin.get_bind_count():
		var move := (_new_joint_at[i] - _old_joint[i]) / U
		_skin.set_bind_pose(i, _skin.get_bind_pose(i) * Transform3D(Basis.IDENTITY, -move))
	instance.name = "Citipati"
	instance.mesh = mesh
	_move_skeleton(root.get_node("AnimationPlayer") as AnimationPlayer, skeleton, instance.skin)
	instance.skin = _skin

	root.name = "citipati"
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


## Crista alta e fina no alto da cabeça, do bico à nuca.
func _add_crest() -> void:
	var head := _new_joint_at[_bind_names.find("Head")]
	var rig := _rig("Head")
	var base: Array[Vector3] = []
	var crown: Array[Vector3] = []
	# [posição ao longo da cabeça, altura da crista acima do crânio]
	for step: Array in [[-0.055, 0.012], [-0.04, 0.055], [-0.018, 0.085], [0.006, 0.07], [0.022, 0.015]]:
		var y: float = head.y + step[0]
		var hit := _top(0.0, y)
		var z: float = hit.point.z if not hit.is_empty() else head.z + 0.03
		base.append(Vector3(0.0, y, z - 0.012))
		crown.append(Vector3(0.0, y, z + step[1]))
	for i in base.size() - 1:
		for side in [-0.007, 0.007]:
			var offset := Vector3(side, 0, 0)
			_face("CitiCrest", base[i] + offset, crown[i], crown[i + 1], rig)
			_face("CitiCrest", base[i] + offset, crown[i + 1], base[i + 1] + offset, rig)


## "Asas": penas longas e escuras no antebraço e na mão, com uma cobertura ocre por cima.
func _add_arm_feathers() -> void:
	for side: String in ["L", "R"]:
		var out := 1.0 if side == "L" else -1.0
		var chain: Array[Vector3] = []
		for bone: String in ["FrontUpLeg", "FrontLowLeg", "FrontFoot"]:
			chain.append(_new_joint_at[_bind_names.find("%s.%s" % [bone, side])])
		chain.append(chain[2] + Vector3(0, -0.025, -0.01))
		var bones: Array[String] = ["FrontUpLeg", "FrontLowLeg", "FrontFoot"]
		for i in 3:
			var rig := _rig("%s.%s" % [bones[i], side])
			for k in 3:
				var t := (k + 0.5) / 3.0
				var at := chain[i].lerp(chain[i + 1], t) + Vector3(out * 0.012, 0, 0)
				var length := 0.085 + 0.018 * i + 0.006 * k
				_feather("CitiQuill", rig, at, Vector3(out * 0.22, 0.8, -0.5), length, 0.019)
				_feather("CitiOchre", rig, at + Vector3(out * 0.006, 0, 0.004), Vector3(out * 0.3, 0.8, -0.45), length * 0.55, 0.017)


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
		_feather("CitiOchre" if k % 2 == 0 else "CitiQuill", rig, base + lift, direction, length, 0.022)
		var d := direction.normalized()
		_feather("CitiCream", rig, base + lift + d * length * 0.72 + Vector3(0, 0, 0.004), d, length * 0.3, 0.014)


## Penas curtas no dorso, da nuca à base da cauda, presas ao mesmo osso da pele ali embaixo.
func _add_back_feathers() -> void:
	var y := -0.15
	var row := 0
	while y < 0.12:
		for x: float in [-0.028, 0.0, 0.028]:
			var hit := _top(x + (0.012 if row % 2 == 1 else 0.0), y)
			if not hit.is_empty():
				_feather("CitiQuill" if row % 3 != 0 else "CitiOchre", hit, hit.point - Vector3(0, 0, 0.003),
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
			_face("CitiEye", p + Vector3(0, -r, 0), p + Vector3(0, 0, r), p + Vector3(0, r, 0), rig)
			_face("CitiEye", p + Vector3(0, -r, 0), p + Vector3(0, r, 0), p + Vector3(0, 0, -r), rig)


func _pyramid(ring: Array, tip: Vector3, rig: Dictionary) -> void:
	for k in 4:
		_face("CitiBeakTip", ring[k], ring[(k + 1) % 4], tip, rig)


## Ponto mais de fora do corpo num dos lados, na altura z e posição y; INF se não acertar.
func _side(side: float, y: float, z: float) -> Vector3:
	var best := Vector3.INF
	for tri: Array in _tris:
		var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(side * 6.0, y, z), Vector3(-side, 0, 0), tri[0], tri[1], tri[2])
		if hit != null and (not best.is_finite() or (hit as Vector3).x * side > best.x * side):
			best = hit
	return best
