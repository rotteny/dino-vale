class_name StrikeWarning
extends MeshInstance3D
## Aviso no chão da zona do golpe de cauda: um leque vermelho em volta do dino,
## sem o cone da frente. Acende enquanto a cauda se arma e some no impacto, para
## dar tempo de sair de perto. Só visual: quem decide o dano é o Dino, no host.

const SEGMENTS: int = 24
## Um dedo acima do chão, para não brigar com ele na tela.
const GROUND_LIFT: float = 0.06
const COLOR: Color = Color(1.0, 0.2, 0.1)
const MAX_ALPHA: float = 0.45

var _material: StandardMaterial3D
var _tween: Tween


## Monta o leque: raio em metros e cosseno do meio ângulo do cone da frente (a
## frente do dino é o -Z). O leque cobre o resto, de um lado do cone ao outro.
func setup(radius: float, front_cos: float) -> void:
	var front_half := acos(front_cos)
	var vertices := PackedVector3Array([Vector3(0.0, GROUND_LIFT, 0.0)])
	for i in SEGMENTS + 1:
		var angle := lerpf(front_half, TAU - front_half, float(i) / SEGMENTS)
		vertices.append(Vector3(sin(angle) * radius, GROUND_LIFT, -cos(angle) * radius))
	var indices := PackedInt32Array()
	for i in SEGMENTS:
		# Sentido horário visto de cima, para a face de cima ficar para cima.
		indices.append_array([0, i + 2, i + 1])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	var fan := ArrayMesh.new()
	fan.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.albedo_color = Color(COLOR, 0.0)
	fan.surface_set_material(0, _material)
	mesh = fan
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


## Acende o aviso e o faz crescer até o impacto, daqui a "seconds".
func flash(seconds: float) -> void:
	if _tween != null:
		_tween.kill()
	_material.albedo_color.a = 0.0
	visible = true
	_tween = create_tween()
	_tween.tween_property(_material, "albedo_color:a", MAX_ALPHA, seconds)
	_tween.tween_callback(hide)
