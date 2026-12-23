extends SceneTree
## Confere o modelo do dodô: ossos, animações, tamanho, pés no chão e passada sem patinar.
##   godot --headless --path . -s tests/dodo_model_check.gd

var _failures := 0


func _initialize() -> void:
	var model := (load("res://assets/models/dinos/dodo.scn") as PackedScene).instantiate() as Node3D
	root.add_child(model)
	await process_frame
	var skeleton := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var mesh := model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var player := model.get_node("AnimationPlayer") as AnimationPlayer

	var bones: Array[String] = []
	for i in skeleton.get_bone_count():
		bones.append(skeleton.get_bone_name(i))
	print("ossos: ", bones)
	print("animacoes: ", player.get_animation_list())
	for bone: String in ["Hips", "Neck", "Head", "UpLeg.L", "LowLeg.L", "Foot.L", "UpLeg.R", "Foot.R"]:
		_check(bones.has(bone), "osso " + bone)
	for clip: String in ["Idle", "Walk", "Run", "Eat", "Attack", "Death"]:
		_check(player.has_animation(clip), "animação " + clip)

	var box := _pose(player, skeleton, mesh, "Idle", 0.0)
	print("caixa no Idle: ", box)
	_check(absf(box.size.z - 1.0) < 0.1, "comprimento ~1 m")
	_check(absf(box.size.y - 1.0) < 0.1, "altura ~1 m")
	for clip: String in ["Idle", "Walk", "Run", "Eat", "Death"]:
		var length := player.get_animation(clip).length
		var low := INF
		var high := -INF
		for i in 21:
			var floor_y := _pose(player, skeleton, mesh, clip, length * i / 20.0).position.y
			low = minf(low, floor_y)
			high = maxf(high, floor_y)
		print("%s: ponto mais baixo entre %.3f e %.3f m" % [clip, low, high])
		_check(low > -0.045, clip + " não afunda no chão")
		if clip == "Idle" or clip == "Walk":
			_check(high < 0.02, clip + " mantém um pé no chão")
	_check(_pose(player, skeleton, mesh, "Death", 1.0).end.y < 0.75, "morto fica deitado")
	_check(absf(_pose(player, skeleton, mesh, "Death", 1.0).position.y) < 0.04, "morto encosta no chão")

	# No apoio, o pé anda para trás na velocidade da ficha.
	for gait: Array in [["Walk", 0.8, 0.6], ["Run", 3.5, 0.3]]:
		var length := player.get_animation(gait[0]).length
		var from := _foot(player, skeleton, gait[0], 0.0)
		var to := _foot(player, skeleton, gait[0], length * gait[2] * 0.8)
		var speed: float = (from.z - to.z) / (length * gait[2] * 0.8)
		print("%s: pé de apoio a %.2f m/s (ficha %.2f), altura %.3f -> %.3f" % [gait[0], speed, gait[1], from.y, to.y])
		_check(absf(speed - gait[1]) < gait[1] * 0.08, gait[0] + " sem patinar")

	print("dodo_model_check: %s" % ("OK" if _failures == 0 else "%d falha(s)" % _failures))
	model.free()
	quit(0 if _failures == 0 else 1)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		printerr("FALHOU: ", what)


func _seek(player: AnimationPlayer, skeleton: Skeleton3D, clip: String, at: float) -> void:
	player.play(clip, 0.0)
	player.seek(at, true)
	skeleton.force_update_all_bone_transforms()


func _foot(player: AnimationPlayer, skeleton: Skeleton3D, clip: String, at: float) -> Vector3:
	_seek(player, skeleton, clip, at)
	return skeleton.get_bone_global_pose(skeleton.find_bone("Foot.L")).origin


## Caixa da malha já deformada pelos ossos (a AABB da malha é só a do descanso).
func _pose(player: AnimationPlayer, skeleton: Skeleton3D, mesh: MeshInstance3D, clip: String, at: float) -> AABB:
	_seek(player, skeleton, clip, at)
	var moves: Array[Transform3D] = []
	for bone in skeleton.get_bone_count():
		moves.append(skeleton.get_bone_global_pose(bone) * mesh.skin.get_bind_pose(bone))
	var box := AABB()
	var first := true
	for surface in mesh.mesh.get_surface_count():
		var arrays := mesh.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		for v in vertices.size():
			var point := Vector3.ZERO
			for j in 4:
				point += weights[v * 4 + j] * (moves[bones[v * 4 + j]] * vertices[v])
			if first:
				box = AABB(point, Vector3.ZERO)
				first = false
			else:
				box = box.expand(point)
	return box
