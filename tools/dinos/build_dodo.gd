extends SceneTree
## Gera assets/models/dinos/dodo.scn do zero: malha low-poly, esqueleto, pele e animações
## feitos por código. Não usa nenhum modelo, textura ou animação de terceiros.
##
## Rodar na raiz do projeto:
##   godot --headless -s tools/dinos/build_dodo.gd
##
## Medidas em metros, já no tamanho do jogo (model_scale = 1). Eixos da Godot: a frente do
## bicho é +Z, o alto é +Y e a origem fica no chão. Os ossos descansam sem rotação, então
## girar um osso em X é sempre "inclinar para a frente (+) ou para trás (-)".
##
## Animações (sem prefixo): Idle, Walk, Run, Eat, Attack (a mesma bicada, mais curta, só para
## o jogo nunca pedir uma animação que não existe) e Death.

const TARGET := "res://assets/models/dinos/dodo.scn"

## Velocidades da ficha (docs/specs/dodo.md): as passadas são calculadas com elas.
const WALK_SPEED := 0.8
const RUN_SPEED := 3.5

const COLORS := {
	"DodoPlumage": Color(0.34, 0.41, 0.48),  # cinza-azulado
	"DodoBelly": Color(0.55, 0.59, 0.62),
	"DodoWing": Color(0.24, 0.30, 0.37),
	"DodoPlume": Color(0.87, 0.84, 0.74),    # cauda e pontas das asas
	"DodoFace": Color(0.66, 0.63, 0.58),     # pele nua da cara
	"DodoBeak": Color(0.62, 0.66, 0.33),     # amarelo esverdeado
	"DodoBeakTip": Color(0.30, 0.24, 0.14),
	"DodoLeg": Color(0.86, 0.66, 0.16),
	"DodoClaw": Color(0.20, 0.16, 0.12),
	"DodoEyeRing": Color(0.90, 0.72, 0.22),
	"DodoEye": Color(0.04, 0.03, 0.03),
}
## Peças que são lâminas: aparecem dos dois lados.
const TWO_SIDED: Array[String] = ["DodoPlume", "DodoWing", "DodoEye", "DodoEyeRing"]

## Ossos na ordem do esqueleto: nome -> [pai, posição global no descanso].
const BONES := {
	"Root": ["", Vector3(0, 0, 0)],
	"Hips": ["Root", Vector3(0, 0.36, -0.02)],
	"Body": ["Hips", Vector3(0, 0.40, -0.02)],
	"Neck": ["Body", Vector3(0, 0.62, 0.15)],
	"Head": ["Neck", Vector3(0, 0.80, 0.23)],
	"Jaw": ["Head", Vector3(0, 0.79, 0.31)],
	"Tail": ["Body", Vector3(0, 0.55, -0.31)],
	"Wing.L": ["Body", Vector3(0.21, 0.60, 0.08)],
	"Wing.R": ["Body", Vector3(-0.21, 0.60, 0.08)],
	"UpLeg.L": ["Hips", Vector3(0.11, 0.33, -0.02)],
	"LowLeg.L": ["UpLeg.L", Vector3(0.115, 0.17, -0.08)],
	"Foot.L": ["LowLeg.L", Vector3(0.12, 0.035, -0.02)],
	"UpLeg.R": ["Hips", Vector3(-0.11, 0.33, -0.02)],
	"LowLeg.R": ["UpLeg.R", Vector3(-0.115, 0.17, -0.08)],
	"Foot.R": ["LowLeg.R", Vector3(-0.12, 0.035, -0.02)],
}

var _names: Array[String] = []
## material -> {v, n, b, w}
var _surfaces: Dictionary = {}


func _init() -> void:
	for bone: String in BONES:
		_names.append(bone)
	_build_body()
	_build_neck_and_head()
	_build_wings()
	_build_tail()
	for side: float in [1.0, -1.0]:
		_build_leg(side)

	var root := Node3D.new()
	root.name = "dodo"
	var skeleton := Skeleton3D.new()
	skeleton.name = "Skeleton3D"
	root.add_child(skeleton)
	var skin := Skin.new()
	for bone: String in _names:
		var index := skeleton.add_bone(bone)
		var parent: String = BONES[bone][0]
		var origin: Vector3 = BONES[bone][1]
		if not parent.is_empty():
			skeleton.set_bone_parent(index, _names.find(parent))
			origin -= BONES[parent][1] as Vector3
		skeleton.set_bone_rest(index, Transform3D(Basis.IDENTITY, origin))
		skeleton.set_bone_pose_position(index, origin)
		skin.add_named_bind(bone, Transform3D(Basis.IDENTITY, -(BONES[bone][1] as Vector3)))

	var instance := MeshInstance3D.new()
	instance.name = "Dodo"
	instance.mesh = _make_mesh()
	instance.skin = skin
	skeleton.add_child(instance)
	instance.skeleton = NodePath("..")

	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	root.add_child(player)
	player.add_animation_library(&"", _make_animations())

	for node in root.find_children("*", "", true, false):
		node.owner = root
	var scene := PackedScene.new()
	var error := scene.pack(root)
	if error == OK:
		error = ResourceSaver.save(scene, TARGET, ResourceSaver.FLAG_COMPRESS)
	var triangles := 0
	for surface: Dictionary in _surfaces.values():
		triangles += (surface.v as PackedVector3Array).size() / 3
	print("salvo %s erro=%d triangulos=%d caixa=%s" % [TARGET, error, triangles, instance.mesh.get_aabb()])
	root.free()
	quit(0 if error == OK else 1)


# --- Geometria ---

## Peso em um osso, ou dividido entre dois (`t` é a parte do segundo).
func _w(a: String, b: String = "", t: float = 0.0) -> Dictionary:
	if b.is_empty():
		return {a: 1.0}
	return {a: 1.0 - t, b: t}


## Triângulo com normal de face, virado para longe de `inside`.
func _tri(label: String, a: Vector3, b: Vector3, c: Vector3, wa: Dictionary, wb: Dictionary,
		wc: Dictionary, inside: Vector3) -> void:
	var normal := (c - a).cross(b - a)
	if normal.length_squared() < 1e-12:
		return
	var points := [a, b, c]
	var weights := [wa, wb, wc]
	# Na Godot a frente é a de ordem horária, e a normal acima é a dela.
	if normal.dot((a + b + c) / 3.0 - inside) < 0.0:
		normal = -normal
		points = [a, c, b]
		weights = [wa, wc, wb]
	if not _surfaces.has(label):
		_surfaces[label] = {"v": PackedVector3Array(), "n": PackedVector3Array(),
				"b": PackedInt32Array(), "w": PackedFloat32Array()}
	var surface: Dictionary = _surfaces[label]
	for k in 3:
		surface.v.append(points[k])
		surface.n.append(normal.normalized())
		var names: Array = (weights[k] as Dictionary).keys()
		for slot in 4:
			surface.b.append(_names.find(names[slot]) if slot < names.size() else 0)
			surface.w.append(weights[k][names[slot]] if slot < names.size() else 0.0)


## Anel de um tubo: centro, meia largura, meia altura e pesos.
func _ring(center: Vector3, rx: float, ry: float, weights: Dictionary) -> Dictionary:
	return {"c": center, "rx": rx, "ry": ry, "w": weights}


## Tubo facetado pelos anéis, com as pontas fechadas. `belly` pinta as faces viradas para baixo.
func _loft(label: String, rings: Array, sides: int, belly: String = "") -> void:
	var loops: Array = []
	for i in rings.size():
		var ring: Dictionary = rings[i]
		var ahead: Vector3 = rings[mini(i + 1, rings.size() - 1)].c - rings[maxi(i - 1, 0)].c
		ahead = ahead.normalized()
		var side := Vector3.RIGHT
		if absf(ahead.dot(side)) > 0.9:
			side = Vector3.BACK
		side = (side - ahead * side.dot(ahead)).normalized()
		var up := ahead.cross(side).normalized()
		var loop := PackedVector3Array()
		for k in sides:
			var angle := TAU * (k + 0.5) / sides
			loop.append(ring.c + side * cos(angle) * ring.rx + up * sin(angle) * ring.ry)
		loops.append(loop)
	for i in rings.size() - 1:
		var a: Dictionary = rings[i]
		var b: Dictionary = rings[i + 1]
		var inside: Vector3 = (a.c + b.c) / 2.0
		for k in sides:
			var next := (k + 1) % sides
			var p: Vector3 = loops[i][k]
			var q: Vector3 = loops[i][next]
			var r: Vector3 = loops[i + 1][next]
			var s: Vector3 = loops[i + 1][k]
			var paint := label
			if not belly.is_empty() and ((p + q + r + s) / 4.0 - inside).normalized().y < -0.45:
				paint = belly
			_tri(paint, p, q, r, a.w, a.w, b.w, inside)
			_tri(paint, p, r, s, a.w, b.w, b.w, inside)
	for end: Array in [[0, 1], [rings.size() - 1, rings.size() - 2]]:
		var ring: Dictionary = rings[end[0]]
		for k in sides:
			_tri(label, loops[end[0]][k], loops[end[0]][(k + 1) % sides], ring.c,
					ring.w, ring.w, ring.w, rings[end[1]].c)


## Pena: losango achatado, da base até a ponta.
func _feather(label: String, weights: Dictionary, base: Vector3, direction: Vector3, length: float,
		width: float, flat_side: Vector3) -> void:
	var d := direction.normalized()
	var side := d.cross(flat_side).normalized() * width
	var middle := base + d * length * 0.5
	var tip := base + d * length
	var inside := middle - flat_side
	_tri(label, base, middle + side, tip, weights, weights, weights, inside)
	_tri(label, base, tip, middle - side, weights, weights, weights, inside)


## Corpo rechonchudo, baixo atrás e cheio no peito.
func _build_body() -> void:
	_loft("DodoPlumage", [
		_ring(Vector3(0, 0.55, -0.35), 0.05, 0.05, _w("Body", "Tail", 0.6)),
		_ring(Vector3(0, 0.52, -0.29), 0.15, 0.14, _w("Body", "Tail", 0.2)),
		_ring(Vector3(0, 0.48, -0.19), 0.23, 0.21, _w("Body")),
		_ring(Vector3(0, 0.46, -0.06), 0.265, 0.245, _w("Body")),
		_ring(Vector3(0, 0.47, 0.07), 0.255, 0.245, _w("Body")),
		_ring(Vector3(0, 0.51, 0.17), 0.21, 0.215, _w("Body")),
		_ring(Vector3(0, 0.57, 0.23), 0.13, 0.14, _w("Body", "Neck", 0.4)),
	], 10, "DodoBelly")


## Pescoço curto e grosso, cabeça redonda e o bico grande com a ponta em gancho.
func _build_neck_and_head() -> void:
	_loft("DodoPlumage", [
		_ring(Vector3(0, 0.54, 0.12), 0.14, 0.13, _w("Body", "Neck", 0.3)),
		_ring(Vector3(0, 0.66, 0.18), 0.095, 0.095, _w("Neck")),
		_ring(Vector3(0, 0.77, 0.21), 0.08, 0.085, _w("Neck", "Head", 0.5)),
		_ring(Vector3(0, 0.85, 0.23), 0.09, 0.09, _w("Head")),
	], 8, "DodoBelly")
	_loft("DodoPlumage", [
		_ring(Vector3(0, 0.865, 0.15), 0.05, 0.05, _w("Head")),
		_ring(Vector3(0, 0.87, 0.20), 0.10, 0.105, _w("Head")),
		_ring(Vector3(0, 0.87, 0.27), 0.105, 0.105, _w("Head")),
		_ring(Vector3(0, 0.86, 0.31), 0.09, 0.09, _w("Head")),
	], 8)
	# Cara nua, em volta da raiz do bico.
	_loft("DodoFace", [
		_ring(Vector3(0, 0.855, 0.295), 0.093, 0.092, _w("Head")),
		_ring(Vector3(0, 0.845, 0.34), 0.074, 0.078, _w("Head")),
		_ring(Vector3(0, 0.84, 0.37), 0.055, 0.062, _w("Head")),
	], 8)
	# Bico de cima: afina no meio, incha na ponta e desce em gancho.
	_loft("DodoBeak", [
		_ring(Vector3(0, 0.845, 0.35), 0.056, 0.058, _w("Head")),
		_ring(Vector3(0, 0.842, 0.42), 0.038, 0.040, _w("Head")),
		_ring(Vector3(0, 0.838, 0.47), 0.046, 0.046, _w("Head")),
	], 8)
	_loft("DodoBeakTip", [
		_ring(Vector3(0, 0.838, 0.47), 0.046, 0.046, _w("Head")),
		_ring(Vector3(0, 0.825, 0.515), 0.038, 0.040, _w("Head")),
		_ring(Vector3(0, 0.790, 0.535), 0.020, 0.024, _w("Head")),
		_ring(Vector3(0, 0.752, 0.522), 0.003, 0.004, _w("Head")),
	], 8)
	# Mandíbula.
	_loft("DodoBeak", [
		_ring(Vector3(0, 0.79, 0.31), 0.052, 0.028, _w("Jaw")),
		_ring(Vector3(0, 0.788, 0.40), 0.030, 0.019, _w("Jaw")),
		_ring(Vector3(0, 0.790, 0.47), 0.026, 0.015, _w("Jaw")),
		_ring(Vector3(0, 0.797, 0.497), 0.008, 0.005, _w("Jaw")),
	], 6)
	# Olhos e um topete curto.
	for side: float in [1.0, -1.0]:
		var center := Vector3(side * 0.108, 0.885, 0.275)
		for disk: Array in [["DodoEyeRing", 0.028, 0.0], ["DodoEye", 0.017, 0.004]]:
			var at := center + Vector3(side * disk[2], 0, 0)
			for k in 8:
				var a := TAU * k / 8.0
				var b := TAU * (k + 1) / 8.0
				_tri(disk[0], at, at + Vector3(0, sin(a), cos(a)) * disk[1], at + Vector3(0, sin(b), cos(b)) * disk[1],
						_w("Head"), _w("Head"), _w("Head"), at - Vector3(side, 0, 0))
	for k in 3:
		_feather("DodoWing", _w("Head"), Vector3((k - 1) * 0.025, 0.96, 0.235), Vector3((k - 1) * 0.3, 0.55, -0.8),
				0.085, 0.018, Vector3.RIGHT)


## Asas pequenas demais para voar, coladas no flanco, com três penas claras na ponta.
func _build_wings() -> void:
	for side: float in [1.0, -1.0]:
		var bone := "Wing.L" if side > 0.0 else "Wing.R"
		_loft("DodoWing", [
			_ring(Vector3(side * 0.20, 0.57, 0.13), 0.02, 0.03, _w("Body", bone, 0.5)),
			_ring(Vector3(side * 0.262, 0.55, 0.05), 0.038, 0.085, _w(bone)),
			_ring(Vector3(side * 0.265, 0.52, -0.06), 0.030, 0.072, _w(bone)),
			_ring(Vector3(side * 0.235, 0.50, -0.15), 0.008, 0.02, _w(bone)),
		], 6)
		for k in 3:
			_feather("DodoPlume", _w(bone), Vector3(side * (0.292 - 0.006 * k), 0.535 - 0.022 * k, -0.05),
					Vector3(side * 0.02, -0.1 - 0.14 * k, -1.0), 0.17 - 0.02 * k, 0.024, Vector3(side, 0, 0))


## Tufo curto de penas claras, subindo e enrolando para a frente.
func _build_tail() -> void:
	for plume: Array in [[0.0, 1.0, 0.0], [0.055, 0.86, 0.35], [-0.055, 0.86, -0.35], [0.028, 0.7, 0.8], [-0.028, 0.7, -0.8]]:
		var x: float = plume[0]
		var size: float = plume[1]
		var fan: float = plume[2]
		var start := Vector3(x, 0.55, -0.31)
		var rings: Array = []
		# [para trás, para cima, meia largura, meia altura]
		for step: Array in [[0.0, 0.0, 0.035, 0.035], [0.075, 0.045, 0.058, 0.048], [0.125, 0.12, 0.060, 0.048],
				[0.115, 0.19, 0.047, 0.036], [0.07, 0.21, 0.028, 0.022], [0.045, 0.175, 0.004, 0.004]]:
			var at := start + Vector3(fan * step[0] * 0.55, step[1] * size, -step[0] * size)
			rings.append(_ring(at, step[2], step[3], _w("Tail")))
		_loft("DodoPlume", rings, 5)


func _build_leg(side: float) -> void:
	var tag := "L" if side > 0.0 else "R"
	var up := "UpLeg." + tag
	var low := "LowLeg." + tag
	var foot := "Foot." + tag
	var hip: Vector3 = BONES[up][1]
	var ankle: Vector3 = BONES[low][1]
	var sole: Vector3 = BONES[foot][1]
	# Coxa emplumada, quase toda escondida no corpo.
	_loft("DodoPlumage", [
		_ring(hip + Vector3(0, 0.04, 0), 0.085, 0.095, _w("Hips", up, 0.5)),
		_ring(hip.lerp(ankle, 0.35), 0.072, 0.078, _w(up)),
		_ring(hip.lerp(ankle, 0.72), 0.042, 0.045, _w(up)),
	], 7, "DodoBelly")
	_loft("DodoLeg", [
		_ring(hip.lerp(ankle, 0.62), 0.038, 0.038, _w(up)),
		_ring(ankle, 0.040, 0.040, _w(up, low, 0.5)),
		_ring(ankle.lerp(sole, 0.5), 0.032, 0.032, _w(low)),
		_ring(sole + Vector3(0, 0.005, 0), 0.038, 0.038, _w(low, foot, 0.5)),
	], 7)
	# Três dedos para a frente e um para trás, com garra. A sola fica em y = 0.
	for toe: Array in [[0.0, 0.135], [0.55, 0.115], [-0.55, 0.115], [PI, 0.065]]:
		var direction := Vector3(sin(toe[0]) * side, 0, cos(toe[0]))
		var tip: Vector3 = Vector3(sole.x, 0.014, sole.z) + direction * toe[1]
		_loft("DodoLeg", [
			_ring(Vector3(sole.x, 0.030, sole.z), 0.030, 0.026, _w(foot)),
			_ring(Vector3(sole.x, 0.020, sole.z) + direction * toe[1] * 0.55, 0.023, 0.020, _w(foot)),
			_ring(tip, 0.016, 0.014, _w(foot)),
		], 6)
		_loft("DodoClaw", [
			_ring(tip, 0.013, 0.012, _w(foot)),
			_ring(tip + direction * 0.035 + Vector3(0, -0.011, 0), 0.002, 0.002, _w(foot)),
		], 4)


func _make_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for label: String in COLORS:
		if not _surfaces.has(label):
			continue
		var piece: Dictionary = _surfaces[label]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = piece.v
		arrays[Mesh.ARRAY_NORMAL] = piece.n
		arrays[Mesh.ARRAY_BONES] = piece.b
		arrays[Mesh.ARRAY_WEIGHTS] = piece.w
		var indices := PackedInt32Array(range((piece.v as PackedVector3Array).size()))
		arrays[Mesh.ARRAY_INDEX] = indices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var material := StandardMaterial3D.new()
		material.resource_name = label
		material.albedo_color = COLORS[label]
		material.roughness = 0.9
		if TWO_SIDED.has(label):
			material.cull_mode = BaseMaterial3D.CULL_DISABLED
		mesh.surface_set_material(mesh.get_surface_count() - 1, material)
		mesh.surface_set_name(mesh.get_surface_count() - 1, label)
	return mesh


# --- Animações ---

func _make_animations() -> AnimationLibrary:
	var library := AnimationLibrary.new()
	library.add_animation(&"Idle", _bake(3.0, 36, true, _pose_idle))
	library.add_animation(&"Walk", _bake(0.55, 24, true, _pose_walk))
	library.add_animation(&"Run", _bake(0.36, 20, true, _pose_run))
	library.add_animation(&"Eat", _bake(1.4, 28, true, _pose_eat))
	library.add_animation(&"Attack", _bake(0.6, 18, false, _pose_eat))
	var death := _bake(1.0, 24, false, _pose_death)
	_ground(death)
	library.add_animation(&"Death", death)
	return library


## Sobe ou desce o Root em cada quadro para o ponto mais baixo do corpo encostar no chão.
## Sem isto a queda de lado atravessa o piso no meio do caminho.
func _ground(animation: Animation) -> void:
	var root_track := animation.find_track(^"Skeleton3D:Root", Animation.TYPE_POSITION_3D)
	for key in animation.track_get_key_count(root_track):
		var time := animation.track_get_key_time(root_track, key)
		var globals: Array[Transform3D] = []
		var moves: Array[Transform3D] = []
		for bone: String in _names:
			var turn := animation.rotation_track_interpolate(
					animation.find_track(NodePath("Skeleton3D:" + bone), Animation.TYPE_ROTATION_3D), time)
			var parent: String = BONES[bone][0]
			var origin: Vector3 = BONES[bone][1]
			if not parent.is_empty():
				origin -= BONES[parent][1] as Vector3
			var track := animation.find_track(NodePath("Skeleton3D:" + bone), Animation.TYPE_POSITION_3D)
			if track >= 0:
				origin = animation.position_track_interpolate(track, time)
			var pose := Transform3D(Basis(turn), origin)
			if not parent.is_empty():
				pose = globals[_names.find(parent)] * pose
			globals.append(pose)
			moves.append(pose * Transform3D(Basis.IDENTITY, -(BONES[bone][1] as Vector3)))
		var low := INF
		for surface: Dictionary in _surfaces.values():
			for v in (surface.v as PackedVector3Array).size():
				var point := Vector3.ZERO
				for j in 4:
					point += surface.w[v * 4 + j] * (moves[surface.b[v * 4 + j]] * (surface.v[v] as Vector3))
				low = minf(low, point.y)
		var at: Vector3 = animation.track_get_key_value(root_track, key)
		animation.track_set_key_value(root_track, key, at - Vector3(0, low, 0))


## Amostra `pose` de 0 a 1 e grava a rotação de todos os ossos (e a posição de Root e Hips).
func _bake(seconds: float, steps: int, loops: bool, pose: Callable) -> Animation:
	var animation := Animation.new()
	animation.length = seconds
	animation.loop_mode = Animation.LOOP_LINEAR if loops else Animation.LOOP_NONE
	var rotations := {}
	var positions := {}
	for bone: String in _names:
		var track := animation.add_track(Animation.TYPE_ROTATION_3D)
		animation.track_set_path(track, "Skeleton3D:" + bone)
		rotations[bone] = track
	for bone: String in ["Root", "Hips"]:
		var track := animation.add_track(Animation.TYPE_POSITION_3D)
		animation.track_set_path(track, "Skeleton3D:" + bone)
		positions[bone] = track
	for i in steps + 1:
		var t := float(i) / steps
		var frame: Dictionary = pose.call(t)
		for bone: String in rotations:
			var euler: Vector3 = frame.get(bone, Vector3.ZERO)
			animation.rotation_track_insert_key(rotations[bone], t * seconds, Quaternion.from_euler(euler))
		for bone: String in positions:
			var parent: String = BONES[bone][0]
			var rest: Vector3 = BONES[bone][1]
			if not parent.is_empty():
				rest -= BONES[parent][1] as Vector3
			animation.position_track_insert_key(positions[bone], t * seconds, rest + frame.get(bone + "_move", Vector3.ZERO))
	return animation


func _pose_idle(t: float) -> Dictionary:
	var breath := sin(TAU * t * 2.0)
	var look := sin(TAU * t)
	var frame := {
		"Hips_move": Vector3(0, -0.004 + 0.004 * breath, 0),
		"Body": Vector3(0.015 * breath, 0, 0),
		"Neck": Vector3(0.03 * breath, 0.15 * look, 0),
		"Head": Vector3(-0.02 * breath, 0.3 * look, 0.08 * sin(TAU * t * 3.0)),
		"Tail": Vector3(0.05 * breath, 0.12 * sin(TAU * t * 4.0), 0),
		"Wing.L": Vector3(0, 0, 0.06 * maxf(breath, 0.0)),
		"Wing.R": Vector3(0, 0, -0.06 * maxf(breath, 0.0)),
	}
	_plant(frame, "L", Vector3.ZERO)
	_plant(frame, "R", Vector3.ZERO)
	return frame


func _pose_walk(t: float) -> Dictionary:
	var frame := {
		"Hips_move": Vector3(0, -0.022 + 0.008 * cos(TAU * t * 2.0), 0),
		"Body": Vector3(0.05, 0.05 * sin(TAU * t), 0.07 * sin(TAU * t)),
		# A cabeça vai e volta, como a de um pombo.
		"Neck": Vector3(0.10 * sin(TAU * t * 2.0), 0, -0.04 * sin(TAU * t)),
		"Head": Vector3(-0.10 * sin(TAU * t * 2.0) - 0.03, 0, -0.03 * sin(TAU * t)),
		"Tail": Vector3(0, 0.18 * sin(TAU * t), 0),
		"Wing.L": Vector3(0, 0, 0.05 + 0.04 * sin(TAU * t * 2.0)),
		"Wing.R": Vector3(0, 0, -0.05 - 0.04 * sin(TAU * t * 2.0)),
	}
	_step(frame, "L", t, WALK_SPEED * 0.55, 0.6, 0.07)
	_step(frame, "R", fposmod(t + 0.5, 1.0), WALK_SPEED * 0.55, 0.6, 0.07)
	return frame


func _pose_run(t: float) -> Dictionary:
	var flap := sin(TAU * t * 2.0)
	var frame := {
		"Hips_move": Vector3(0, -0.04 + 0.014 * cos(TAU * t * 2.0 + PI * 0.6), 0),
		"Body": Vector3(0.20 + 0.04 * flap, 0.08 * sin(TAU * t), 0.10 * sin(TAU * t)),
		"Neck": Vector3(0.22 - 0.05 * flap, 0, 0),
		"Head": Vector3(-0.36, 0, 0),
		"Jaw": Vector3(0.22, 0, 0),
		"Tail": Vector3(-0.15 + 0.1 * flap, 0.2 * sin(TAU * t), 0),
		"Wing.L": Vector3(0, 0, 0.75 + 0.45 * flap),
		"Wing.R": Vector3(0, 0, -0.75 - 0.45 * flap),
	}
	_step(frame, "L", t, RUN_SPEED * 0.36, 0.3, 0.11)
	_step(frame, "R", fposmod(t + 0.5, 1.0), RUN_SPEED * 0.36, 0.3, 0.11)
	return frame


## Abaixa, bica duas vezes o chão e levanta.
func _pose_eat(t: float) -> Dictionary:
	var down := smoothstep(0.0, 0.22, t) * (1.0 - smoothstep(0.78, 1.0, t))
	var peck := down * maxf(sin(TAU * (t - 0.22) * 3.6), 0.0)
	var frame := {
		"Hips_move": Vector3(0, -0.05 * down, 0),
		"Body": Vector3(0.62 * down + 0.08 * peck, 0, 0),
		"Neck": Vector3(0.85 * down + 0.2 * peck, 0, 0),
		"Head": Vector3(-0.15 * down + 0.15 * peck, 0, 0),
		"Jaw": Vector3(0.3 * peck, 0, 0),
		"Tail": Vector3(-0.25 * down, 0.1 * sin(TAU * t * 3.0), 0),
	}
	_plant(frame, "L", Vector3.ZERO)
	_plant(frame, "R", Vector3.ZERO)
	return frame


## Cambaleia e cai de lado; o corpo termina deitado no chão.
func _pose_death(t: float) -> Dictionary:
	var fall := smoothstep(0.1, 0.65, t)
	var limp := smoothstep(0.45, 1.0, t)
	return {
		"Root": Vector3(0, 0, -PI / 2.0 * fall),
		"Root_move": Vector3(-0.44 * fall, 0.272 * fall, 0),
		"Body": Vector3(-0.12 * sin(PI * clampf(t / 0.4, 0.0, 1.0)), 0, 0),
		"Neck": Vector3(0.35 * limp - 0.3 * sin(PI * clampf(t / 0.4, 0.0, 1.0)), 0, -0.22 * limp),
		"Head": Vector3(0.25 * limp, 0, -0.1 * limp),
		"Jaw": Vector3(0.35 * limp, 0, 0),
		"Tail": Vector3(0.2 * limp, 0, 0),
		"Wing.L": Vector3(0, 0, 0.7 * sin(PI * clampf(t / 0.8, 0.0, 1.0))),
		"Wing.R": Vector3(0, 0, -0.2 * limp),
		"UpLeg.L": Vector3(-0.55 * fall, 0, 0.18 * limp),
		"LowLeg.L": Vector3(0.25 * fall, 0, 0),
		"Foot.L": Vector3(0.5 * limp, 0, 0),
		"UpLeg.R": Vector3(-0.15 * fall, 0, 0),
		"LowLeg.R": Vector3(-0.1 * fall, 0, 0),
		"Foot.R": Vector3(0.4 * limp, 0, 0),
	}


## Passada de uma perna. No apoio (fração `duty` do ciclo) o pé anda para trás na velocidade
## do bicho, `travel` metros por ciclo, para não patinar; no resto, volta pelo alto.
func _step(frame: Dictionary, tag: String, phase: float, travel: float, duty: float, lift: float) -> void:
	var half := travel * duty / 2.0
	if phase < duty:
		_plant(frame, tag, Vector3(0, 0, half - travel * phase))
		return
	var s := (phase - duty) / (1.0 - duty)
	_plant(frame, tag, Vector3(0, lift * sin(PI * s), -half + 2.0 * half * smoothstep(0.0, 1.0, s)), 0.6 * sin(PI * s))


## Leva o pé até o descanso mais `offset`, dobrando a perna (dois ossos, calcanhar para trás).
func _plant(frame: Dictionary, tag: String, offset: Vector3, toe_drop: float = 0.0) -> void:
	var hip: Vector3 = BONES["UpLeg." + tag][1]
	var ankle: Vector3 = BONES["LowLeg." + tag][1]
	var sole: Vector3 = BONES["Foot." + tag][1]
	var thigh := Vector2(ankle.z - hip.z, ankle.y - hip.y)
	var shin := Vector2(sole.z - ankle.z, sole.y - ankle.y)
	var move: Vector3 = frame.get("Hips_move", Vector3.ZERO)
	var reach := Vector2(sole.z + offset.z - hip.z - move.z, sole.y + offset.y - hip.y - move.y)
	var a := thigh.length()
	var b := shin.length()
	var d := clampf(reach.length(), absf(a - b) + 0.001, a + b - 0.001)
	# Ângulo medido a partir de "para baixo", positivo para a frente.
	var bend := acos(clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0))
	var first := atan2(reach.x, -reach.y) - bend
	var knee := Vector2(sin(first), -cos(first)) * a
	var rest_of := reach.normalized() * d - knee
	var second := atan2(rest_of.x, -rest_of.y)
	var turn_up := -(first - atan2(thigh.x, -thigh.y))
	var turn_low := -(second - atan2(shin.x, -shin.y)) - turn_up
	frame["UpLeg." + tag] = Vector3(turn_up, 0, 0)
	frame["LowLeg." + tag] = Vector3(turn_low, 0, 0)
	frame["Foot." + tag] = Vector3(-turn_up - turn_low + toe_drop, 0, 0)
