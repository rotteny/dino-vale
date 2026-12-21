class_name ScaleModel
extends StaticBody3D
## Modelo de dinossauro só para comparar tamanho (referência visual de escala).
##
## Não é um Dino: sem IA, sem vida, sem grupo "dinos", fora do save.
## Instancia o FBX, mede o corpo na pose de idle e aplica escala uniforme até o
## comprimento real. O comprimento é medido no eixo Z do modelo; para ver o
## perfil, gire o nó inteiro no mundo.

## Modelo (FBX da Quaternius) a instanciar.
@export var model: PackedScene
## Comprimento real, focinho à ponta da cauda, em metros.
@export var target_length_m: float = 10.0
## Altura do quadril em metros: define a altura do bloco de colisão do corpo.
@export var body_height_m: float = 3.0
## Nome completo da animação de idle dentro do AnimationPlayer do FBX.
@export var idle_animation: StringName
## Chave de tradução da placa.
@export var label_key: String

## Medidas finais, em metros, depois da escala (preenchidas no _ready).
var measured_length_m: float = 0.0
var measured_width_m: float = 0.0
var measured_height_m: float = 0.0

@onready var _pivot: Node3D = %Pivot
@onready var _collision: CollisionShape3D = %Collision
@onready var _label: Label3D = %Label


func _ready() -> void:
	if model == null:
		push_error("ScaleModel sem modelo: %s" % name)
		return
	var instance := model.instantiate() as Node3D
	_pivot.add_child(instance)
	var bounds := _pose_idle_and_measure(instance)
	var scale_factor := target_length_m / maxf(bounds.size.z, 0.001)
	instance.scale = Vector3.ONE * scale_factor
	# Pés no chão e corpo centrado no nó, para a escala não deslocar o modelo.
	var center := bounds.get_center()
	instance.position = Vector3(-center.x, -bounds.position.y, -center.z) * scale_factor
	measured_length_m = bounds.size.z * scale_factor
	measured_width_m = bounds.size.x * scale_factor
	measured_height_m = bounds.size.y * scale_factor
	_setup_collision()
	_label.text = tr(label_key)
	_label.position = Vector3(0, measured_height_m + 1.2, 0)


## Toca o idle e devolve a caixa do corpo (com a pele aplicada) no espaço do
## modelo, ainda sem escala. O AABB do mesh sozinho não serve: ele é da pose de
## repouso do arquivo, que nos FBX da Quaternius nem sempre é a pose do idle.
func _pose_idle_and_measure(instance: Node3D) -> AABB:
	var animation_player := instance.get_node("AnimationPlayer") as AnimationPlayer
	animation_player.get_animation(idle_animation).loop_mode = Animation.LOOP_LINEAR
	animation_player.play(idle_animation)
	animation_player.advance(0.0)
	var mesh_instance := instance.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	return skinned_bounds(instance, mesh_instance)


## Caixa do mesh na pose atual do esqueleto, no espaço de `root`.
static func skinned_bounds(root: Node3D, mesh_instance: MeshInstance3D) -> AABB:
	var skeleton := mesh_instance.get_parent() as Skeleton3D
	var skin := mesh_instance.skin
	var arrays := mesh_instance.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var influences := bones.size() / vertices.size()
	var poses: Array[Transform3D] = []
	for bind in skin.get_bind_count():
		var bone := skin.get_bind_bone(bind)
		if bone < 0:
			bone = skeleton.find_bone(skin.get_bind_name(bind))
		poses.append(skeleton.get_bone_global_pose(bone) * skin.get_bind_pose(bind))
	var to_root := root.global_transform.affine_inverse() * skeleton.global_transform
	var low := Vector3(INF, INF, INF)
	var high := -low
	for i in vertices.size():
		var skinned := Vector3.ZERO
		for k in influences:
			var weight := weights[i * influences + k]
			if weight > 0.0:
				skinned += weight * (poses[bones[i * influences + k]] * vertices[i])
		var point := to_root * skinned
		low = low.min(point)
		high = high.max(point)
	return AABB(low, high - low)


## Bloco simples só para o jogador não atravessar o corpo (cabeça e cauda ficam livres).
func _setup_collision() -> void:
	var box := BoxShape3D.new()
	box.size = Vector3(measured_width_m * 0.8, body_height_m, measured_length_m * 0.5)
	_collision.shape = box
	_collision.position = Vector3(0, body_height_m * 0.5, 0)
