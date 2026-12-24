class_name DinoHurtbox
extends Area3D
## A área que a flecha acerta num dino, além do corpo sólido. O corpo sólido é uma cápsula baixa
## (ou só as pernas, no gigante em pé) e deixa de fora o lombo, o pescoço e a cabeça que se veem.
## A área não bloqueia nem detecta nada: só a flecha e a mira do arco a procuram.
##
## A coluna vem dos ossos do modelo, então serve para qualquer espécie. Ela só é posta na pose
## atual (cabeça baixada, dino deitado) quando há uma flecha por perto (`follow_near`); parado,
## não custa nada. No servidor dedicado a animação não mexe os ossos: vale a pose de descanso.

const NODE_NAME: String = "Hurtbox"
## A coluna, do focinho ao quadril (nem todo modelo tem todos).
const SPINE: PackedStringArray = ["Head_end", "Head", "Neck", "Shoulders", "Torso", "Body", "Hips"]
## Grossura do pescoço e do tronco, em fração do raio do corpo.
const NECK_RADIUS: float = 0.4
const TORSO_RADIUS: float = 0.7

var _skeleton: Skeleton3D
## Os ossos da coluna e as formas entre um e o seguinte.
var _bones: PackedInt32Array = []
var _spine_shapes: Array[CollisionShape3D] = []
## As ancas, para trás do último osso (o quadril).
var _rump: CollisionShape3D
var _rump_length: float = 0.0


## Refaz a área no tamanho atual (o filhote cresce).
static func build(dino: Dino, skeleton: Skeleton3D, size: float) -> DinoHurtbox:
	var old := dino.get_node_or_null(NODE_NAME)
	if old != null:
		dino.remove_child(old)
		old.free()
	var area := DinoHurtbox.new()
	area.name = NODE_NAME
	area.collision_layer = Dino.HURTBOX_LAYER
	area.collision_mask = 0
	area.monitoring = false
	dino.add_child(area)
	area._add_spine(dino.species, skeleton, size)
	if dino.species.footprint_radius > 0.0:
		area._add_standing_giant(dino.species, size)
	return area


## Põe na pose atual os dinos perto do trecho: é o que a flecha (ou a mira) vai consultar.
static func follow_near(tree: SceneTree, from: Vector3, to: Vector3) -> void:
	for node: Node in tree.get_nodes_in_group(Dino.BEINGS_GROUP):
		var dino := node as Dino
		if dino == null:
			continue
		var area := dino.get_node_or_null(NODE_NAME) as DinoHurtbox
		if area == null:
			continue
		var near := Geometry3D.get_closest_point_to_segment(dino.global_position, from, to)
		if near.distance_to(dino.global_position) <= dino.species.body_length + dino.species.body_height:
			area.follow_pose()


func follow_pose() -> void:
	var points := _get_points(false)
	for i in _spine_shapes.size():
		_place(_spine_shapes[i], points[i], points[i + 1])
	if _rump != null:
		var hips := points[points.size() - 1]
		_place(_rump, hips, hips + Vector3(0.0, 0.0, _rump_length))


## Os ossos da coluna vistos de dentro do dino.
func _get_points(rest: bool) -> Array[Vector3]:
	var dino := get_parent() as Node3D
	var to_dino := dino.global_transform.affine_inverse() * _skeleton.global_transform
	var points: Array[Vector3] = []
	for bone in _bones:
		var pose := _skeleton.get_bone_global_rest(bone) if rest else _skeleton.get_bone_global_pose(bone)
		points.append(to_dino * pose.origin)
	return points


func _add_spine(species: DinoSpecies, skeleton: Skeleton3D, size: float) -> void:
	_skeleton = skeleton
	var names: PackedStringArray = []
	for bone_name: String in SPINE:
		var bone := skeleton.find_bone(bone_name)
		# "Body" fica acima das costas em uns modelos; só vale onde não há "Torso".
		if bone < 0 or (bone_name == "Body" and skeleton.find_bone("Torso") >= 0):
			continue
		_bones.append(bone)
		names.append(bone_name)
	var points := _get_points(true)
	var radius := species.body_radius * size
	for i in points.size() - 1:
		var thickness := radius * NECK_RADIUS
		if names[i + 1] in ["Torso", "Body", "Hips"]:
			thickness = _torso_thickness((points[i].y + points[i + 1].y) * 0.5, radius)
		_spine_shapes.append(_add_segment(points[i], points[i + 1], thickness))
	if not names.is_empty() and names[names.size() - 1] == "Hips":
		# +Z é a traseira do dino.
		var hips := points[points.size() - 1]
		_rump_length = radius
		_rump = _add_segment(hips, hips + Vector3(0.0, 0.0, _rump_length), _torso_thickness(hips.y, radius))


## O tronco desce até encontrar o corpo sólido (bípede alto, barriga longe do chão).
func _torso_thickness(height: float, radius: float) -> float:
	return clampf(height - radius * 2.0, radius * TORSO_RADIUS, radius)


## O gigante em pé só bloqueia nas pernas: o corpo deitado e o pescoço são daqui.
func _add_standing_giant(species: DinoSpecies, size: float) -> void:
	var radius := species.body_radius * size
	var length := species.body_length * size
	var trunk := _add_capsule(radius, length)
	trunk.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	trunk.position.y = radius
	if species.neck_tip != Vector3.ZERO:
		_add_segment(Vector3(0.0, radius * 1.5, -length * 0.3), species.neck_tip * size, radius * 0.45)


func _add_segment(from: Vector3, to: Vector3, radius: float) -> CollisionShape3D:
	var shape := _add_capsule(radius, from.distance_to(to) + radius * 2.0)
	_place(shape, from, to)
	return shape


func _place(shape: CollisionShape3D, from: Vector3, to: Vector3) -> void:
	var span := to - from
	var basis := Basis.IDENTITY
	if not span.is_zero_approx():
		basis = Basis(Quaternion(Vector3.UP, span.normalized()))
	shape.transform = Transform3D(basis, (from + to) * 0.5)


func _add_capsule(radius: float, height: float) -> CollisionShape3D:
	var capsule := CapsuleShape3D.new()
	capsule.radius = radius
	capsule.height = height
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	add_child(shape)
	return shape
