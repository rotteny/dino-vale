class_name DinoHorns
extends RefCounted
## Chifres provisórios: dois cones presos a um osso do modelo, só para a espécie que reaproveita
## a malha de outra se distinguir (Carnotauro sobre o modelo do Rex). A arte final traz os
## chifres na própria malha e a ficha deixa `horn_bone` vazio. Só visual: não há colisão.

const NODE_NAME: String = "Horns"
const SEGMENTS: int = 8
## Inclinação dos chifres: para trás e para os lados, em radianos.
const TILT_BACK: float = 0.2
const TILT_OUT: float = 0.65


## Prende os dois chifres da espécie ao osso do esqueleto. As medidas da ficha valem em metros,
## no espaço do dino adulto (X de lado, Y para cima, Z negativo para a frente), a partir da
## origem do osso na pose de repouso. O osso do modelo vem rolado e muito escalado: a conta
## abaixo põe o chifre no lugar certo e desfaz essa escala, para o chifre acompanhar a cabeça
## sem ficar torto. O dino cresce pela escala do `_visual`, que não entra aqui.
static func attach(model: Node3D, skeleton: Skeleton3D, species: DinoSpecies) -> void:
	var bone := skeleton.find_bone(species.horn_bone)
	if species.horn_bone == &"" or species.horn_length <= 0.0 or bone < 0:
		return
	var attachment := BoneAttachment3D.new()
	attachment.name = NODE_NAME
	attachment.bone_name = species.horn_bone
	skeleton.add_child(attachment)
	var to_dino := model.transform * (model.global_transform.affine_inverse() * skeleton.global_transform)
	var rest := to_dino * skeleton.get_bone_global_rest(bone)
	var material := StandardMaterial3D.new()
	material.albedo_color = species.horn_color
	for side in [1.0, -1.0]:
		var horn := MeshInstance3D.new()
		horn.mesh = _make_cone(species.horn_radius, species.horn_length, material)
		attachment.add_child(horn)
		# O cone aponta para cima, inclinado para trás e para fora; a malha é centrada,
		# então a base fica no ponto da ficha e a ponta sobe dali.
		var basis := Basis(Vector3.BACK, -TILT_OUT * side) * Basis(Vector3.RIGHT, TILT_BACK)
		var base := rest.origin + Vector3(species.horn_offset.x * side, species.horn_offset.y, species.horn_offset.z)
		var in_dino := Transform3D(basis, base + basis * Vector3.UP * (species.horn_length * 0.5))
		horn.transform = rest.affine_inverse() * in_dino


static func _make_cone(radius: float, length: float, material: Material) -> CylinderMesh:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = radius
	cone.height = length
	cone.radial_segments = SEGMENTS
	cone.rings = 1
	cone.material = material
	return cone
