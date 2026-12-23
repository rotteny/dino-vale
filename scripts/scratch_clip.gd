class_name ScratchClip
extends RefCounted
## Monta por código a animação de se coçar de um esqueleto (os modelos não têm uma). Parte do
## Idle e gira só alguns ossos: Body e pernas ficam como no Idle, menos a pata que coça.
##
## Dois jeitos, pela ficha da espécie (scratches_with_foot):
## - com a pata: a pata de trás direita vai ao flanco (quadrúpede) ou à cabeça, que desce para
##   encontrá-la (bípede pequeno);
## - esfregando: pescoço e cabeça viram para o flanco direito e esfregam (grandes e pescoçudos).
##
## No espaço do esqueleto dos modelos, +Z é para cima, -Y é a frente e -X é o lado direito. Os
## pés (BackFoot) são filhos da raiz e não da canela: quando a pata sai do chão, o pé é levado
## junto por aqui.

const LENGTH: float = 2.0
const FPS: float = 30.0
## Eixos do espaço do esqueleto.
const UP := Vector3(0.0, 0.0, 1.0)
const FORWARD := Vector3(0.0, -1.0, 0.0)
## Começo parado, enquanto o AnimationPlayer mistura o Idle com a coçada: a pata só sai depois
## (a mistura de posições afastaria o pé da canela).
const START_SECONDS: float = 0.25
## Tempo de ir até a pose e de voltar.
const EASE_SECONDS: float = 0.45
const UPPER_LEG := "BackUpLeg.R"
const LOWER_LEG := "BackLowLeg.R"
const FOOT := "BackFoot.R"


static func build(idle: Animation, skeleton: Skeleton3D, with_foot: bool) -> Animation:
	var clip := Animation.new()
	clip.length = LENGTH
	var tracks := {}
	for track in idle.get_track_count():
		var path := idle.track_get_path(track)
		var bone := skeleton.find_bone(path.get_concatenated_subnames())
		if bone >= 0:
			tracks[Vector2i(bone, idle.track_get_type(track))] = track
	var skeleton_path := String(idle.track_get_path(0).get_concatenated_names())
	var moved := ["Shoulders", "Neck", "Head"]
	if with_foot:
		moved += [UPPER_LEG, LOWER_LEG, FOOT]
	var added := {}
	for bone_name: String in moved:
		var bone := skeleton.find_bone(bone_name)
		if bone < 0:
			continue
		added[Vector2i(bone, Animation.TYPE_ROTATION_3D)] = true
		if bone_name == FOOT:
			added[Vector2i(bone, Animation.TYPE_POSITION_3D)] = true
	for key: Vector2i in tracks:
		added[key] = true
	var written := {}
	for key: Vector2i in added:
		var index := clip.add_track(key.y)
		clip.track_set_path(index, NodePath("%s:%s" % [skeleton_path, skeleton.get_bone_name(key.x)]))
		written[key] = index

	var frames := roundi(LENGTH * FPS)
	for frame in frames + 1:
		var time := LENGTH * frame / frames
		var pose := _sample(idle, skeleton, tracks, fmod(time, idle.length))
		_scratch(skeleton, pose, time, with_foot)
		for key: Vector2i in written:
			var local: Transform3D = pose[key.x]
			match key.y:
				Animation.TYPE_POSITION_3D:
					clip.position_track_insert_key(written[key], time, local.origin)
				Animation.TYPE_ROTATION_3D:
					clip.rotation_track_insert_key(written[key], time, local.basis.get_rotation_quaternion())
				Animation.TYPE_SCALE_3D:
					clip.scale_track_insert_key(written[key], time, local.basis.get_scale())
	return clip


## Pose local de cada osso no Idle em `time` (sem faixa, a de descanso).
static func _sample(idle: Animation, skeleton: Skeleton3D, tracks: Dictionary, time: float) -> Array[Transform3D]:
	var pose: Array[Transform3D] = []
	for bone in skeleton.get_bone_count():
		var rest := skeleton.get_bone_rest(bone)
		var origin := rest.origin
		var rotation := rest.basis.get_rotation_quaternion()
		var scale := rest.basis.get_scale()
		var key := Vector2i(bone, Animation.TYPE_POSITION_3D)
		if tracks.has(key):
			origin = idle.position_track_interpolate(tracks[key], time)
		key.y = Animation.TYPE_ROTATION_3D
		if tracks.has(key):
			rotation = idle.rotation_track_interpolate(tracks[key], time)
		key.y = Animation.TYPE_SCALE_3D
		if tracks.has(key):
			scale = idle.scale_track_interpolate(tracks[key], time)
		pose.append(Transform3D(Basis(rotation).scaled_local(scale), origin))
	return pose


static func get_global(skeleton: Skeleton3D, pose: Array[Transform3D], bone: int) -> Transform3D:
	var result := pose[bone]
	var parent := skeleton.get_bone_parent(bone)
	while parent >= 0:
		result = pose[parent] * result
		parent = skeleton.get_bone_parent(parent)
	return result


## Gira o osso em torno da própria origem, por uma rotação no espaço do esqueleto.
static func _turn(skeleton: Skeleton3D, pose: Array[Transform3D], bone: int, turn: Quaternion) -> void:
	if bone < 0:
		return
	var parent := skeleton.get_bone_parent(bone)
	var parent_basis := get_global(skeleton, pose, parent).basis if parent >= 0 else Basis.IDENTITY
	var global_basis := Basis(turn) * (parent_basis * pose[bone].basis)
	pose[bone].basis = parent_basis.inverse() * global_basis


## Vira para a direita (`yaw`) e abaixa (`pitch`), em graus.
static func _bend(skeleton: Skeleton3D, pose: Array[Transform3D], bone_name: String, yaw: float, pitch: float) -> void:
	var turn := Quaternion(UP, -deg_to_rad(yaw)) * Quaternion(Vector3.RIGHT, deg_to_rad(pitch))
	_turn(skeleton, pose, skeleton.find_bone(bone_name), turn)


static func _scratch(skeleton: Skeleton3D, pose: Array[Transform3D], time: float, with_foot: bool) -> void:
	var weight := smoothstep(START_SECONDS, START_SECONDS + EASE_SECONDS, time) * (1.0 - smoothstep(LENGTH - EASE_SECONDS, LENGTH, time))
	var is_quadruped := skeleton.get_bone_parent(skeleton.find_bone("FrontFoot.R")) == 0
	if not with_foot:
		var rub := sin(time * TAU * 2.0)
		_bend(skeleton, pose, "Shoulders", 12.0 * weight, 0.0)
		_bend(skeleton, pose, "Neck", (60.0 + 6.0 * rub) * weight, 8.0 * weight)
		_bend(skeleton, pose, "Head", (65.0 + 12.0 * rub) * weight, (18.0 + 10.0 * rub) * weight)
		return
	if is_quadruped:
		# A cabeça só olha para o lado que coça.
		_bend(skeleton, pose, "Neck", 25.0 * weight, 0.0)
		_bend(skeleton, pose, "Head", 20.0 * weight, 8.0 * weight)
	else:
		_bend(skeleton, pose, "Neck", 45.0 * weight, 35.0 * weight)
		_bend(skeleton, pose, "Head", 45.0 * weight, 20.0 * weight)
	_reach_with_foot(skeleton, pose, time, weight, is_quadruped)


## Cinemática inversa de dois ossos: leva o tornozelo até o ponto que coça e o esfrega.
static func _reach_with_foot(
		skeleton: Skeleton3D, pose: Array[Transform3D], time: float, weight: float, is_quadruped: bool) -> void:
	var upper := skeleton.find_bone(UPPER_LEG)
	var lower := skeleton.find_bone(LOWER_LEG)
	var foot := skeleton.find_bone(FOOT)
	if upper < 0 or lower < 0 or foot < 0 or weight <= 0.0:
		return
	var hip := get_global(skeleton, pose, upper).origin
	var lower_start := get_global(skeleton, pose, lower)
	var foot_start := get_global(skeleton, pose, foot)
	var knee := lower_start.origin
	var ankle := foot_start.origin
	var thigh := hip.distance_to(knee)
	var shin := knee.distance_to(ankle)
	var reach := thigh + shin
	var spot := get_scratch_spot(skeleton, pose, is_quadruped)
	var rake := (UP + FORWARD * 0.6).normalized() * sin(time * TAU * 5.0) * reach * 0.07
	var target := ankle.lerp(spot + rake, weight)
	# Sobe por fora do corpo, sem atravessar a barriga.
	target.x += signf(hip.x) * sin(weight * PI) * reach * 0.15
	var line := target - hip
	var distance := clampf(line.length(), absf(thigh - shin) + reach * 0.02, reach * 0.98)
	if weight < 0.05:
		distance = line.length()
	var direction := line.normalized()
	# O joelho dobra para o mesmo lado de sempre.
	var pole := (knee - hip) - direction * (knee - hip).dot(direction)
	pole = pole.normalized()
	var along := clampf((thigh * thigh + distance * distance - shin * shin) / (2.0 * thigh * distance), -1.0, 1.0)
	var new_knee := hip + (direction * along + pole * sqrt(1.0 - along * along)) * thigh
	_turn(skeleton, pose, upper, Quaternion((knee - hip).normalized(), (new_knee - hip).normalized()))
	var lower_now := get_global(skeleton, pose, lower)
	var ankle_now := lower_now * (lower_start.affine_inverse() * ankle)
	var goal := hip + direction * distance
	_turn(skeleton, pose, lower, Quaternion((ankle_now - lower_now.origin).normalized(), (goal - lower_now.origin).normalized()))
	# O pé é filho da raiz: vai junto com a canela.
	var moved := get_global(skeleton, pose, lower) * (lower_start.affine_inverse() * foot_start)
	var parent := skeleton.get_bone_parent(foot)
	pose[foot] = get_global(skeleton, pose, parent).affine_inverse() * moved


## Onde a pata quer chegar, no espaço do esqueleto: o flanco (quadrúpede) ou ao lado da cabeça.
static func get_scratch_spot(skeleton: Skeleton3D, pose: Array[Transform3D], is_quadruped: bool) -> Vector3:
	var hip := get_global(skeleton, pose, skeleton.find_bone(UPPER_LEG)).origin
	if not is_quadruped:
		var head := get_global(skeleton, pose, skeleton.find_bone("Head")).origin
		return head + Vector3(signf(hip.x) * absf(hip.x) * 0.5, 0.0, 0.0)
	var shoulders := get_global(skeleton, pose, skeleton.find_bone("Shoulders")).origin
	return Vector3(hip.x * 1.2, lerpf(hip.y, shoulders.y, 0.6), hip.z * 0.75)
