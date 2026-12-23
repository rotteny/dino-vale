class_name SaddleClearance
extends RefCounted
## Abre lugar para a sela: esconde as placas do dorso que ficariam atravessando o assento
## (Stego). Só desenho, em cada computador. A placa sai inteira (pedaço solto do material
## `DinoSpecies.saddle_hides_material`); o resto da malha e os materiais não mudam.

## Quanto a placa precisa entrar no trecho da sela para sair, em metros.
const MARGIN: float = 0.02
const ORIGINAL_META: StringName = &"full_mesh"
## Os bits do formato da superfície que dizem o tipo dos quatro canais extras.
const CUSTOM_FORMAT_BITS: int = 0xFFF << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT

## Uma malha recortada por malha original: todos os dinos selados da espécie dividem.
static var _cache: Dictionary = {}


## Liga (selado) ou desliga o recorte nas malhas do esqueleto. `saddle_rest` é a sela na pose
## de descanso, no espaço do esqueleto; `saddle_box`, as medidas dela no espaço da própria sela.
static func apply(
		skeleton: Skeleton3D, material: StringName, saddled: bool,
		saddle_rest: Transform3D, saddle_box: AABB) -> void:
	for node in skeleton.find_children("*", "MeshInstance3D", true, false):
		var instance := node as MeshInstance3D
		if instance.skin == null:
			continue
		if not saddled:
			if instance.has_meta(ORIGINAL_META):
				instance.mesh = instance.get_meta(ORIGINAL_META)
				instance.remove_meta(ORIGINAL_META)
		elif not instance.has_meta(ORIGINAL_META):
			var full := instance.mesh as ArrayMesh
			if full == null:
				continue
			if not _cache.has(full):
				_cache[full] = _carve(full, instance.skin, skeleton, material, saddle_rest.affine_inverse(), saddle_box)
			instance.set_meta(ORIGINAL_META, full)
			instance.mesh = _cache[full]


static func _carve(
		full: ArrayMesh, skin: Skin, skeleton: Skeleton3D, material: StringName,
		to_saddle: Transform3D, saddle_box: AABB) -> ArrayMesh:
	var poses: Array[Transform3D] = []
	for bind in skin.get_bind_count():
		var bone := skin.get_bind_bone(bind)
		if bone < 0:
			bone = skeleton.find_bone(skin.get_bind_name(bind))
		poses.append(to_saddle * skeleton.get_bone_global_rest(bone) * skin.get_bind_pose(bind))
	var carved := ArrayMesh.new()
	for surface in full.get_surface_count():
		var arrays := full.surface_get_arrays(surface)
		var surface_material := full.surface_get_material(surface)
		if surface_material != null and surface_material.resource_name == material:
			arrays[Mesh.ARRAY_INDEX] = _keep_outside(arrays, poses, saddle_box)
		# Sem o formato dos canais extras e dos 8 ossos, a Godot lê os vetores errado.
		var flags := full.surface_get_format(surface) & (Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS | CUSTOM_FORMAT_BITS)
		carved.add_surface_from_arrays(full.surface_get_primitive_type(surface), arrays, [], {}, flags)
		carved.surface_set_material(surface, surface_material)
		carved.surface_set_name(surface, full.surface_get_name(surface))
	return carved


## Índices dos triângulos das placas que não entram no trecho da sela. Placa é um grupo de
## triângulos ligados por vértices no mesmo lugar.
static func _keep_outside(arrays: Array, poses: Array[Transform3D], saddle_box: AABB) -> PackedInt32Array:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per_vertex := weights.size() / vertices.size()
	var parents := PackedInt32Array()
	parents.resize(vertices.size())
	var places := {}
	for index in vertices.size():
		parents[index] = index
		var place := vertices[index].snapped(Vector3.ONE * 0.0001)
		if places.has(place):
			parents[_root(parents, index)] = _root(parents, places[place])
		else:
			places[place] = index
	for corner in range(0, indices.size(), 3):
		for other in [1, 2]:
			parents[_root(parents, indices[corner + other])] = _root(parents, indices[corner])
	# Trecho de cada placa no comprimento da sela (mínimo, máximo).
	var spans := {}
	for index in vertices.size():
		var point := Vector3.ZERO
		for k in per_vertex:
			var weight := weights[index * per_vertex + k]
			if weight > 0.0:
				point += (poses[bones[index * per_vertex + k]] * vertices[index]) * weight
		var plate := _root(parents, index)
		var span: Vector2 = spans.get(plate, Vector2(point.z, point.z))
		spans[plate] = Vector2(minf(span.x, point.z), maxf(span.y, point.z))
	var kept := PackedInt32Array()
	for corner in range(0, indices.size(), 3):
		var span: Vector2 = spans[_root(parents, indices[corner])]
		if span.x >= saddle_box.end.z - MARGIN or span.y <= saddle_box.position.z + MARGIN:
			kept.append_array(indices.slice(corner, corner + 3))
	return kept


static func _root(parents: PackedInt32Array, index: int) -> int:
	while parents[index] != index:
		index = parents[index]
	return index
