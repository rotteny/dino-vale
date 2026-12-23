extends SceneTree
## Mede o dorso de cada espécie montável no modelo animado e grava
## data/selas/dorsos/<especie>.tres (SaddleBack).
##
## Rodar na raiz do projeto:
##   godot --headless --fixed-fps 60 -s tools/selas/build_saddle_backs.gd
## Rode de novo se mudar o modelo, a escala, a saddle_offset ou os ossos da sela.

const SPECIES: Dictionary = {
	# comprimento coberto (frente, trás); o Trike é mais curto na frente por causa do colar
	"triceratops": {"z": Vector2(-0.58, 0.82)},
	# as placas (material "Brown") saem pela manta; o assento fica acima do couro
	"stegosaurus": {"z": Vector2(-0.42, 0.42), "materials": ["DarkBrown", "LightBrown"], "seat_floor": 0.07},
	"parasaurolophus": {"z": Vector2(-0.6, 0.65)},
	"carnotaurus": {"z": Vector2(-0.6, 0.6)},
	# corpo pequeno: a manta para antes do pescoço
	"deinonychus": {"z": Vector2(-0.3, 0.34)},
	# os espinhos e a clava (material "AnkyBone") ficam de fora da manta
	"ankylosaurus": {"z": Vector2(-0.45, 0.45), "materials": ["AnkySkin", "AnkyBelly", "AnkyArmor"]},
}
const ANIMATIONS: Array[String] = ["Idle", "Walk", "Run"]
const FRAMES: int = 6
const STATION_STEP: float = 0.1
const SPACING: float = 0.08
const SAMPLES: int = 20
## Quanto do caminho entre o dorso parado e o mais alto das animações a manta cobre.
const ANIMATION_COVER: float = 0.85
## Limite dessa folga, para a borda da manta não virar um degrau onde a perna mexe.
const MAX_PADDING: float = 0.14
## Raio de onde saem os raios do corte, abaixo do alto do dorso.
const CENTER_DEPTH: float = 0.45
const ANGLE_STEP: float = 4.0
const MAX_ANGLE: float = 140.0


func _initialize() -> void:
	_build.call_deferred()


func _build() -> void:
	DirAccess.make_dir_recursive_absolute("res://data/selas/dorsos")
	# Na primeira vez, as selas apontam para um dorso que ainda não existe.
	for species_name: String in SPECIES:
		var path := "res://data/selas/dorsos/%s.tres" % species_name
		if not FileAccess.file_exists(path):
			ResourceSaver.save(SaddleBack.new(), path)
	var holder := Node3D.new()
	root.add_child(holder)
	for species_name: String in SPECIES:
		await _build_species(holder, species_name, SPECIES[species_name])
	quit()


func _build_species(holder: Node3D, species_name: String, config: Dictionary) -> void:
	var dino: Node3D = load("res://scenes/dinos/dino.tscn").instantiate()
	dino.species = load("res://data/especies/%s.tres" % species_name)
	holder.add_child(dino)
	await process_frame
	dino.process_mode = Node.PROCESS_MODE_DISABLED
	dino.saddle_level = 1
	var saddle: Node3D = dino.get_node("Saddle")
	var skeleton: Skeleton3D = dino.find_children("*", "Skeleton3D", true, false)[0]
	var player: AnimationPlayer = dino.find_children("*", "AnimationPlayer", true, false)[0]
	var poses: Array[PackedVector3Array] = []
	for animation: String in ANIMATIONS:
		var full: String = dino.species.animation_prefix + animation
		var length := player.get_animation(full).length
		for frame in FRAMES:
			player.play(full)
			player.seek(length * frame / FRAMES, true)
			player.pause()
			skeleton.force_update_all_bone_transforms()
			dino._update_saddle_pose()
			poses.append(_skin(skeleton, saddle, config.get("materials", [])))
	var back := SaddleBack.new()
	back.spacing = SPACING
	back.samples = SAMPLES
	back.seat_floor = config.get("seat_floor", -10.0)
	var z_range: Vector2 = config["z"]
	var count := int(ceil((z_range.y - z_range.x) / STATION_STEP)) + 1
	for station in count:
		var z := lerpf(z_range.x, z_range.y, station / float(count - 1))
		back.stations.append(z)
		# O primeiro quadro (parado) é o que fica por dentro da manta.
		var idle: Array[PackedVector3Array] = [poses[0]]
		var frame := _frame_of(poses, z)
		var inner := _section(idle, z, frame)
		var high := _section(poses, z, frame)
		var outer := PackedVector2Array()
		for i in inner.size():
			outer.append(inner[i] + ((high[i] - inner[i]) * ANIMATION_COVER).limit_length(MAX_PADDING))
		back.outer.append_array(outer)
		back.inner.append_array(inner)
	ResourceSaver.save(back, "res://data/selas/dorsos/%s.tres" % species_name)
	print(species_name, ": ", count, " cortes")
	dino.free()


## Triângulos do corpo na pose atual, em coordenadas da sela.
func _skin(skeleton: Skeleton3D, saddle: Node3D, materials: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	var to_saddle := saddle.global_transform.affine_inverse() * skeleton.global_transform
	for node in skeleton.find_children("*", "MeshInstance3D", true, false):
		var instance := node as MeshInstance3D
		var skin := instance.skin
		if skin == null:
			continue
		var bones_pose: Array[Transform3D] = []
		for i in skin.get_bind_count():
			var bone := skin.get_bind_bone(i)
			if bone < 0:
				bone = skeleton.find_bone(skin.get_bind_name(i))
			bones_pose.append(skeleton.get_bone_global_pose(bone) * skin.get_bind_pose(i))
		for surface in instance.mesh.get_surface_count():
			var material := instance.mesh.surface_get_material(surface)
			if not materials.is_empty() and not materials.has(material.resource_name):
				continue
			var arrays := instance.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			if arrays[Mesh.ARRAY_WEIGHTS] == null or arrays[Mesh.ARRAY_INDEX] == null:
				continue
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var per_vertex := weights.size() / vertices.size()
			var posed := PackedVector3Array()
			posed.resize(vertices.size())
			for v in vertices.size():
				var point := Vector3.ZERO
				for k in per_vertex:
					var weight := weights[v * per_vertex + k]
					if weight > 0.0:
						point += (bones_pose[bones[v * per_vertex + k]] * vertices[v]) * weight
				posed[v] = to_saddle * point
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			for index in indices:
				out.append(posed[index])
	return out


## Maior distância do centro até o corpo numa direção do plano do corte (-1 = nada).
func _reach(poses: Array[PackedVector3Array], center: Vector3, direction: Vector3) -> float:
	var far := center + direction * 2.5
	var best := -1.0
	for triangles in poses:
		for i in range(0, triangles.size(), 3):
			var hit: Variant = Geometry3D.segment_intersects_triangle(
					far, center, triangles[i], triangles[i + 1], triangles[i + 2])
			if hit != null:
				best = maxf(best, center.distance_to(hit))
	return best


## Centro do corte: o meio do corpo (que não é x = 0 em todo modelo) abaixo do alto do dorso.
func _frame_of(poses: Array[PackedVector3Array], z: float) -> Vector2:
	var idle: Array[PackedVector3Array] = [poses[0]]
	var top := -10.0
	for x: float in [-0.2, -0.1, 0.0, 0.1, 0.2]:
		var reach := _reach(idle, Vector3(x, -CENTER_DEPTH - 0.6, z), Vector3.UP)
		if reach >= 0.0:
			top = maxf(top, -CENTER_DEPTH - 0.6 + reach)
	var y := top - CENTER_DEPTH
	var right := _reach(idle, Vector3(0.0, y + 0.15, z), Vector3.RIGHT)
	var left := _reach(idle, Vector3(0.0, y + 0.15, z), Vector3.LEFT)
	return Vector2((right - left) * 0.5, y)


## Corte do corpo em `z`: contorno convexo (pano não entra em vão) que, passada a
## parte mais larga, cai reto; reamostrado por comprimento a partir do alto.
func _section(poses: Array[PackedVector3Array], z: float, center: Vector2) -> PackedVector2Array:
	var cloud := PackedVector2Array()
	var steps := int(MAX_ANGLE / ANGLE_STEP)
	for i in range(-steps, steps + 1):
		var angle := deg_to_rad(i * ANGLE_STEP)
		var direction := Vector2(sin(angle), cos(angle))
		var reach := _reach(poses, Vector3(center.x, center.y, z), Vector3(direction.x, direction.y, 0.0))
		if reach < 0.0:
			continue
		var point := center + direction * reach
		cloud.append(point)
		cloud.append(Vector2(point.x, center.y - 2.0))
	var hull := Geometry2D.convex_hull(cloud)
	hull.remove_at(hull.size() - 1)
	# Do canto de baixo à esquerda, por cima, até o de baixo à direita.
	var left := 0
	var right := 0
	for i in hull.size():
		if hull[i].x < hull[left].x or (hull[i].x == hull[left].x and hull[i].y < hull[left].y):
			left = i
		if hull[i].x > hull[right].x or (hull[i].x == hull[right].x and hull[i].y < hull[right].y):
			right = i
	var path := _walk(hull, left, right, 1)
	var other := _walk(hull, left, right, -1)
	if _highest(other) > _highest(path):
		path = other
	# Comprimento até o alto do dorso, na linha do centro.
	var lengths := PackedFloat32Array([0.0])
	var middle := 0.0
	for i in range(1, path.size()):
		var a := path[i - 1]
		var b := path[i]
		lengths.append(lengths[i - 1] + a.distance_to(b))
		if a.x <= center.x and b.x >= center.x and b.x > a.x:
			middle = lengths[i - 1] + a.distance_to(b) * (center.x - a.x) / (b.x - a.x)
	var result := PackedVector2Array()
	for i in range(-SAMPLES, SAMPLES + 1):
		var target := clampf(middle + i * SPACING, 0.0, lengths[lengths.size() - 1])
		var next := 1
		while next < path.size() - 1 and lengths[next] < target:
			next += 1
		var span := maxf(lengths[next] - lengths[next - 1], 0.0001)
		result.append(path[next - 1].lerp(path[next], clampf((target - lengths[next - 1]) / span, 0.0, 1.0)))
	return result


func _walk(hull: PackedVector2Array, from: int, to: int, step: int) -> PackedVector2Array:
	var path := PackedVector2Array([hull[from]])
	var i := from
	while i != to:
		i = posmod(i + step, hull.size())
		path.append(hull[i])
	return path


func _highest(path: PackedVector2Array) -> float:
	var best := -INF
	for point in path:
		best = maxf(best, point.y)
	return best
