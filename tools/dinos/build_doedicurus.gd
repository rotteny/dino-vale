extends SceneTree
## Gera assets/models/dinos/doedicurus.scn do zero: malha low-poly, esqueleto, pele e animações
## feitos por código, como o dodô. Não usa nenhum modelo, textura ou animação de terceiros.
##
## Rodar na raiz do projeto:
##   godot --headless -s tools/dinos/build_doedicurus.gd
##
## Medidas em metros, já no tamanho do jogo (model_scale = 1). Frente +Z, alto +Y, chão em 0.
## Os ossos descansam sem rotação. As pernas são filhas do Root, e não dos quadris: no golpe a
## carapaça e a cauda giram e os pés ficam plantados. Não há osso "Shoulders" de propósito: ele
## ligaria a coçada, montada para os esqueletos da Quaternius.
## Spec: docs/specs/doedicurus.md, seção 5.
##
## Animações (sem prefixo): Idle, Walk, Run, Eat, Attack (a cauda varre) e Death.

const TARGET := "res://assets/models/dinos/doedicurus.scn"

## Velocidades da ficha: as passadas são calculadas com elas.
const WALK_SPEED := 1.0
const RUN_SPEED := 3.8
## Carapaça: centro, raios (lado, alto, comprimento) e altura da borda de baixo.
const DOME_CENTER := Vector3(0.0, 0.72, -0.10)
const DOME_RADIUS := Vector3(1.0, 0.86, 1.18)
const RIM_Y := 0.54

const COLORS := {
	"DoediShell": Color(0.40, 0.29, 0.19),    # fundo entre as placas
	"DoediPlate": Color(0.62, 0.49, 0.32),
	"DoediRim": Color(0.72, 0.60, 0.42),
	"DoediSkin": Color(0.46, 0.35, 0.25),
	"DoediBelly": Color(0.60, 0.48, 0.34),
	"DoediShield": Color(0.66, 0.54, 0.37),
	"DoediRing": Color(0.56, 0.45, 0.31),
	"DoediSpike": Color(0.85, 0.79, 0.62),
	"DoediClaw": Color(0.18, 0.14, 0.11),
	"DoediEye": Color(0.04, 0.03, 0.03),
}
const TWO_SIDED: Array[String] = []

## Ossos na ordem do esqueleto: nome -> [pai, posição global no descanso].
const BONES := {
	"Root": ["", Vector3(0, 0, 0)],
	"Hips": ["Root", Vector3(0, 0.85, -0.45)],
	"Body": ["Hips", Vector3(0, 0.90, -0.10)],
	"Neck": ["Body", Vector3(0, 0.93, 0.82)],
	"Head": ["Neck", Vector3(0, 0.95, 1.14)],
	"Jaw": ["Head", Vector3(0, 0.82, 1.20)],
	"Tail": ["Hips", Vector3(0, 0.85, -1.05)],
	"Tail2": ["Tail", Vector3(0, 0.78, -1.50)],
	"TailClub": ["Tail2", Vector3(0, 0.70, -1.95)],
	"UpLeg.FL": ["Root", Vector3(0.58, 0.82, 0.55)],
	"LowLeg.FL": ["UpLeg.FL", Vector3(0.62, 0.43, 0.42)],
	"Foot.FL": ["LowLeg.FL", Vector3(0.63, 0.07, 0.57)],
	"UpLeg.FR": ["Root", Vector3(-0.58, 0.82, 0.55)],
	"LowLeg.FR": ["UpLeg.FR", Vector3(-0.62, 0.43, 0.42)],
	"Foot.FR": ["LowLeg.FR", Vector3(-0.63, 0.07, 0.57)],
	"UpLeg.BL": ["Root", Vector3(0.60, 0.84, -0.68)],
	"LowLeg.BL": ["UpLeg.BL", Vector3(0.65, 0.45, -0.53)],
	"Foot.BL": ["LowLeg.BL", Vector3(0.66, 0.07, -0.68)],
	"UpLeg.BR": ["Root", Vector3(-0.60, 0.84, -0.68)],
	"LowLeg.BR": ["UpLeg.BR", Vector3(-0.65, 0.45, -0.53)],
	"Foot.BR": ["LowLeg.BR", Vector3(-0.66, 0.07, -0.68)],
}
const LEGS: Array[String] = ["FL", "FR", "BL", "BR"]

var _names: Array[String] = []
## material -> {v, n, b, w}
var _surfaces: Dictionary = {}


func _init() -> void:
	for bone: String in BONES:
		_names.append(bone)
	_build_shell()
	_build_plates()
	_build_head()
	_build_tail()
	for tag: String in LEGS:
		_build_leg(tag)

	var root := Node3D.new()
	root.name = "doedicurus"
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
	instance.name = "Doedicurus"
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


## Ponto da carapaça: azimute (0 = frente) e elevação (0 = equador), em radianos.
func _dome_point(azimuth: float, elevation: float) -> Vector3:
	return DOME_CENTER + Vector3(sin(azimuth) * cos(elevation) * DOME_RADIUS.x,
			sin(elevation) * DOME_RADIUS.y, cos(azimuth) * cos(elevation) * DOME_RADIUS.z)


## Domo alto e liso, saia até a borda baixa (quase cobre as coxas) e fundo fechado.
func _build_shell() -> void:
	var w := _w("Body")
	var segments := 24
	var steps := 7
	var under := Vector3(0, DOME_CENTER.y - 0.05, DOME_CENTER.z)
	for k in segments:
		var a := TAU * k / segments
		var b := TAU * (k + 1) / segments
		for i in steps:
			var e := PI / 2.0 * i / steps
			var f := PI / 2.0 * (i + 1) / steps
			_tri("DoediShell", _dome_point(a, e), _dome_point(b, e), _dome_point(b, f), w, w, w, under)
			_tri("DoediShell", _dome_point(a, e), _dome_point(b, f), _dome_point(a, f), w, w, w, under)
		var top_a := _dome_point(a, 0.0)
		var top_b := _dome_point(b, 0.0)
		var low_a := _rim_point(a)
		var low_b := _rim_point(b)
		_tri("DoediRim", top_a, top_b, low_b, w, w, w, under)
		_tri("DoediRim", top_a, low_b, low_a, w, w, w, under)
		_tri("DoediBelly", low_a, low_b, under + Vector3(0, -0.06, 0), w, w, w, under + Vector3(0, 0.4, 0))
		# Gomos ósseos na borda.
		var middle := _rim_point((a + b) / 2.0)
		var out := (middle - Vector3(0, middle.y, DOME_CENTER.z)).normalized()
		var tip := middle + out * 0.07 + Vector3(0, 0.05, 0)
		var corners: Array[Vector3] = [low_a, low_a.lerp(top_a, 0.6), low_b.lerp(top_b, 0.6), low_b]
		for c in corners.size():
			_tri("DoediPlate", corners[c], corners[(c + 1) % corners.size()], tip, w, w, w, middle - out * 0.2)


func _rim_point(azimuth: float) -> Vector3:
	var point := _dome_point(azimuth, 0.0)
	point.x *= 0.96
	point.z = DOME_CENTER.z + (point.z - DOME_CENTER.z) * 0.96
	# Na frente a borda sobe um pouco, para a cabeça sair.
	point.y = RIM_Y + 0.14 * pow(maxf(cos(azimuth), 0.0), 4.0)
	return point


## Placas poligonais em relevo, em fileiras alternadas até o alto.
func _build_plates() -> void:
	for row in 7:
		var elevation := deg_to_rad(6.0 + 11.5 * row)
		var around := (DOME_RADIUS.x + DOME_RADIUS.z) / 2.0 * TAU * cos(elevation)
		var count := maxi(roundi(around / 0.29), 5)
		for k in count:
			_plate(_dome_point(TAU * (k + 0.5 * (row % 2)) / count, elevation), 0.138)
	_plate(_dome_point(0.0, PI / 2.0), 0.15)


func _plate(center: Vector3, radius: float) -> void:
	var w := _w("Body")
	var normal := ((center - DOME_CENTER) / (DOME_RADIUS * DOME_RADIUS)).normalized()
	var side := normal.cross(Vector3.BACK)
	side = side.normalized() if side.length() > 0.1 else Vector3.RIGHT
	var up := side.cross(normal).normalized()
	var apex := center + normal * 0.055
	var inside := center - normal * 0.4
	var points: Array[Vector3] = []
	var lips: Array[Vector3] = []
	for k in 6:
		var angle := TAU * k / 6.0
		var turn := side * cos(angle) + up * sin(angle)
		points.append(center + turn * radius - normal * 0.02)
		lips.append(center + turn * radius * 0.72 + normal * 0.04)
	for k in 6:
		var next := (k + 1) % 6
		_tri("DoediPlate", points[k], points[next], lips[next], w, w, w, inside)
		_tri("DoediPlate", points[k], lips[next], lips[k], w, w, w, inside)
		_tri("DoediPlate", lips[k], lips[next], apex, w, w, w, inside)


## Cabeça pequena e baixa, focinho curto e largo, escudo ósseo no alto e orelhas curtas.
func _build_head() -> void:
	_loft("DoediSkin", [
		_ring(Vector3(0, 0.86, 0.66), 0.34, 0.27, _w("Body", "Neck", 0.3)),
		_ring(Vector3(0, 0.90, 0.95), 0.27, 0.24, _w("Neck")),
		_ring(Vector3(0, 0.93, 1.14), 0.26, 0.23, _w("Neck", "Head", 0.5)),
		_ring(Vector3(0, 0.93, 1.32), 0.25, 0.20, _w("Head")),
		_ring(Vector3(0, 0.89, 1.48), 0.20, 0.15, _w("Head")),
		_ring(Vector3(0, 0.86, 1.59), 0.19, 0.11, _w("Head")),
		_ring(Vector3(0, 0.85, 1.64), 0.11, 0.06, _w("Head")),
	], 8, "DoediBelly")
	_loft("DoediShield", [
		_ring(Vector3(0, 1.09, 1.04), 0.12, 0.05, _w("Head")),
		_ring(Vector3(0, 1.13, 1.18), 0.21, 0.07, _w("Head")),
		_ring(Vector3(0, 1.11, 1.34), 0.18, 0.06, _w("Head")),
		_ring(Vector3(0, 1.02, 1.48), 0.07, 0.03, _w("Head")),
	], 8)
	_loft("DoediSkin", [
		_ring(Vector3(0, 0.76, 1.16), 0.17, 0.07, _w("Jaw")),
		_ring(Vector3(0, 0.74, 1.38), 0.15, 0.055, _w("Jaw")),
		_ring(Vector3(0, 0.76, 1.56), 0.11, 0.035, _w("Jaw")),
	], 7)
	for side: float in [1.0, -1.0]:
		_loft("DoediSkin", [
			_ring(Vector3(side * 0.19, 1.07, 1.08), 0.055, 0.045, _w("Head")),
			_ring(Vector3(side * 0.26, 1.17, 1.04), 0.045, 0.028, _w("Head")),
			_ring(Vector3(side * 0.29, 1.23, 1.02), 0.004, 0.004, _w("Head")),
		], 5)
		_loft("DoediEye", [
			_ring(Vector3(side * 0.215, 0.98, 1.36), 0.022, 0.022, _w("Head")),
			_ring(Vector3(side * 0.245, 0.98, 1.37), 0.032, 0.032, _w("Head")),
			_ring(Vector3(side * 0.262, 0.98, 1.375), 0.008, 0.008, _w("Head")),
		], 6)
		_loft("DoediClaw", [
			_ring(Vector3(side * 0.06, 0.875, 1.625), 0.028, 0.022, _w("Head")),
			_ring(Vector3(side * 0.062, 0.875, 1.66), 0.008, 0.006, _w("Head")),
		], 5)


## Cauda de anéis ósseos e a clava grossa e achatada com oito cravos.
func _build_tail() -> void:
	# [z, y, meia largura, meia altura, osso, segundo osso, parte do segundo]
	var path := [
		[-0.85, 0.86, 0.27, 0.23, "Hips", "Tail", 0.4],
		[-1.20, 0.84, 0.22, 0.20, "Tail", "", 0.0],
		[-1.50, 0.78, 0.185, 0.17, "Tail", "Tail2", 0.5],
		[-1.75, 0.74, 0.155, 0.14, "Tail2", "", 0.0],
		[-1.97, 0.70, 0.135, 0.12, "Tail2", "TailClub", 0.6],
	]
	var rings: Array = []
	for step: Array in path:
		rings.append(_ring(Vector3(0, step[1], step[0]), step[2], step[3], _w(step[4], step[5], step[6])))
	_loft("DoediSkin", rings, 9)
	for i in range(1, path.size()):
		var a: Array = path[i - 1]
		var b: Array = path[i]
		for t: float in [0.3, 0.8]:
			var z := lerpf(a[0], b[0], t)
			var y := lerpf(a[1], b[1], t)
			var rx := lerpf(a[2], b[2], t)
			var ry := lerpf(a[3], b[3], t)
			var w: Dictionary = _w(b[4], b[5], b[6]) if t > 0.5 else _w(a[4], a[5], a[6])
			_loft("DoediRing", [
				_ring(Vector3(0, y, z + 0.06), rx * 0.98, ry * 0.98, w),
				_ring(Vector3(0, y, z), rx * 1.18, ry * 1.18, w),
				_ring(Vector3(0, y, z - 0.06), rx * 0.98, ry * 0.98, w),
			], 9)
	var club := _w("TailClub")
	_loft("DoediRing", [
		_ring(Vector3(0, 0.70, -1.93), 0.13, 0.12, club),
		_ring(Vector3(0, 0.69, -2.04), 0.27, 0.17, club),
		_ring(Vector3(0, 0.68, -2.18), 0.31, 0.19, club),
		_ring(Vector3(0, 0.68, -2.29), 0.23, 0.15, club),
		_ring(Vector3(0, 0.68, -2.35), 0.07, 0.05, club),
	], 10)
	# [base, direção]
	for side: float in [1.0, -1.0]:
		for spike: Array in [
				[Vector3(0.27, 0.69, -2.08), Vector3(1.0, 0.1, 0.15)],
				[Vector3(0.28, 0.68, -2.22), Vector3(1.0, 0.0, -0.45)],
				[Vector3(0.13, 0.82, -2.11), Vector3(0.35, 1.0, 0.05)],
				[Vector3(0.12, 0.79, -2.26), Vector3(0.35, 0.85, -0.65)]]:
			var base: Vector3 = (spike[0] as Vector3) * Vector3(side, 1, 1)
			var direction: Vector3 = ((spike[1] as Vector3) * Vector3(side, 1, 1)).normalized()
			_loft("DoediSpike", [
				_ring(base - direction * 0.03, 0.065, 0.065, club),
				_ring(base + direction * 0.09, 0.038, 0.038, club),
				_ring(base + direction * 0.19, 0.003, 0.003, club),
			], 5)


## Perna curta e grossa, com três unhas largas.
func _build_leg(tag: String) -> void:
	var up := "UpLeg." + tag
	var low := "LowLeg." + tag
	var foot := "Foot." + tag
	var hip: Vector3 = BONES[up][1]
	var knee: Vector3 = BONES[low][1]
	var sole: Vector3 = BONES[foot][1]
	_loft("DoediSkin", [
		_ring(hip + Vector3(0, 0.03, 0), 0.22, 0.28, _w(up)),
		_ring(hip.lerp(knee, 0.6), 0.23, 0.25, _w(up)),
		_ring(knee, 0.19, 0.20, _w(up, low, 0.5)),
		_ring(knee.lerp(sole, 0.55), 0.16, 0.16, _w(low)),
		_ring(sole + Vector3(0, 0.02, 0), 0.19, 0.19, _w(low, foot, 0.5)),
		_ring(Vector3(sole.x, 0.015, sole.z), 0.20, 0.20, _w(foot)),
	], 9)
	for toe: float in [-0.55, 0.0, 0.55]:
		var direction := Vector3(sin(toe), 0, cos(toe))
		var base := Vector3(sole.x, 0.06, sole.z) + direction * 0.15
		_loft("DoediClaw", [
			_ring(base, 0.06, 0.055, _w(foot)),
			_ring(base + direction * 0.11 + Vector3(0, -0.038, 0), 0.028, 0.018, _w(foot)),
		], 5)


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
	library.add_animation(&"Idle", _bake(3.6, 36, true, _pose_idle))
	library.add_animation(&"Walk", _bake(1.0, 24, true, _pose_walk))
	library.add_animation(&"Run", _bake(0.55, 24, true, _pose_run))
	library.add_animation(&"Eat", _bake(2.0, 28, true, _pose_eat))
	library.add_animation(&"Attack", _bake(1.5, 45, false, _pose_attack))
	var death := _bake(1.4, 28, false, _pose_death)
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
		"Body": Vector3(0.008 * breath, 0, 0),
		"Neck": Vector3(0.04 * breath, 0.18 * look, 0),
		"Head": Vector3(-0.03 * breath, 0.2 * look, 0),
		"Jaw": Vector3(0.05 * maxf(sin(TAU * t * 3.0), 0.0), 0, 0),
		"Tail": Vector3(0.02 * breath, 0.10 * sin(TAU * t), 0),
		"Tail2": Vector3(0, 0.08 * sin(TAU * t - 0.6), 0),
		"TailClub": Vector3(0, 0.06 * sin(TAU * t - 1.2), 0),
	}
	for tag: String in LEGS:
		_plant(frame, tag, Vector3.ZERO)
	return frame


## Passo pesado, uma pata de cada vez (traseira e dianteira de um lado, depois do outro).
func _pose_walk(t: float) -> Dictionary:
	var frame := {
		"Hips_move": Vector3(0, 0.018 * cos(TAU * t * 2.0), 0),
		"Body": Vector3(0.012 * sin(TAU * t * 2.0), 0, 0.035 * sin(TAU * t)),
		"Neck": Vector3(0.05 * sin(TAU * t * 2.0), 0, 0),
		"Head": Vector3(-0.04 * sin(TAU * t * 2.0), 0, 0),
		"Tail": Vector3(0, 0.12 * sin(TAU * t), 0),
		"Tail2": Vector3(0, 0.10 * sin(TAU * t - 0.7), 0),
		"TailClub": Vector3(0, 0.08 * sin(TAU * t - 1.4), 0),
	}
	var phases := {"BL": 0.0, "FL": 0.25, "BR": 0.5, "FR": 0.75}
	for tag: String in LEGS:
		_step(frame, tag, fposmod(t + phases[tag], 1.0), WALK_SPEED * 1.0, 0.6, 0.12)
	return frame


## Trote curto, em diagonais, com a cabeça baixa.
func _pose_run(t: float) -> Dictionary:
	var bounce := cos(TAU * t * 2.0)
	var frame := {
		"Hips_move": Vector3(0, 0.045 * bounce, 0),
		"Body": Vector3(0.04 + 0.03 * sin(TAU * t * 2.0), 0, 0.05 * sin(TAU * t)),
		"Neck": Vector3(0.18 - 0.05 * bounce, 0, 0),
		"Head": Vector3(-0.08, 0, 0),
		"Jaw": Vector3(0.14, 0, 0),
		"Tail": Vector3(0.10 - 0.05 * bounce, 0.14 * sin(TAU * t), 0),
		"Tail2": Vector3(0.05, 0.12 * sin(TAU * t - 0.7), 0),
	}
	var phases := {"BL": 0.0, "FR": 0.02, "BR": 0.5, "FL": 0.52}
	for tag: String in LEGS:
		_step(frame, tag, fposmod(t + phases[tag], 1.0), RUN_SPEED * 0.55, 0.34, 0.2)
	return frame


## Pasta: cabeça no chão, mastigando.
func _pose_eat(t: float) -> Dictionary:
	var down := smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(0.8, 1.0, t))
	var chew := down * maxf(sin(TAU * t * 7.0), 0.0)
	var frame := {
		"Neck": Vector3(0.45 * down, 0, 0),
		"Head": Vector3(0.20 * down, 0.1 * down * sin(TAU * t * 2.0), 0),
		"Jaw": Vector3(0.25 * chew, 0, 0),
		"Tail": Vector3(0, 0.08 * sin(TAU * t), 0),
	}
	for tag: String in LEGS:
		_plant(frame, tag, Vector3.ZERO)
	return frame


## Os quadris giram e a cauda varre: arma para um lado, bate na metade do clipe e volta.
func _pose_attack(t: float) -> Dictionary:
	var wind := smoothstep(0.0, 0.32, t) * (1.0 - smoothstep(0.36, 0.56, t))
	var sweep := smoothstep(0.36, 0.56, t) * (1.0 - smoothstep(0.66, 1.0, t))
	var turn := wind - sweep
	var frame := {
		"Hips": Vector3(0, 0.30 * turn, 0),
		"Hips_move": Vector3(0.07 * turn, -0.04 * wind, 0),
		"Body": Vector3(0, 0.06 * turn, 0.05 * turn),
		"Neck": Vector3(0.12 * (wind + sweep), -0.30 * turn, 0),
		"Head": Vector3(0, -0.12 * turn, 0),
		"Jaw": Vector3(0.25 * sweep, 0, 0),
		"Tail": Vector3(-0.14 * (wind + sweep), 0.50 * turn, 0),
		"Tail2": Vector3(-0.08 * (wind + sweep), 0.45 * turn, 0),
		"TailClub": Vector3(0, 0.40 * turn, 0),
	}
	for tag: String in LEGS:
		_plant(frame, tag, Vector3.ZERO)
	return frame


## As pernas cedem e ele tomba de lado.
func _pose_death(t: float) -> Dictionary:
	var fall := smoothstep(0.15, 0.75, t)
	var limp := smoothstep(0.5, 1.0, t)
	var frame := {
		"Root": Vector3(0, 0, -1.15 * fall),
		"Root_move": Vector3(-0.5 * fall, 0, 0),
		"Neck": Vector3(0.35 * limp - 0.3 * sin(PI * clampf(t / 0.4, 0.0, 1.0)), 0, -0.2 * limp),
		"Head": Vector3(0.2 * limp, 0, -0.1 * limp),
		"Jaw": Vector3(0.3 * limp, 0, 0),
		"Tail": Vector3(0.2 * limp, 0.15 * limp, 0),
		"Tail2": Vector3(0.1 * limp, 0.15 * limp, 0),
	}
	for tag: String in LEGS:
		var front := 1.0 if tag.begins_with("F") else -1.0
		frame["UpLeg." + tag] = Vector3(-0.45 * front * fall, 0, 0)
		frame["LowLeg." + tag] = Vector3(0.35 * front * limp, 0, 0)
	return frame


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
	var move: Vector3 = frame.get("Root_move", Vector3.ZERO)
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
