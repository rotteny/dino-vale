class_name VolcanoSmoke
extends CPUParticles3D
## Fumaça leve saindo da cratera: poucos quadrados de borda macia, sempre virados para a câmera.
## Só desenho; partículas na CPU para custar pouco no renderizador Mobile.

const PUFFS: int = 24


func _init() -> void:
	name = "VolcanoSmoke"
	amount = PUFFS
	lifetime = 16.0
	preprocess = 16.0
	emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	emission_sphere_radius = 6.0
	direction = Vector3(0.3, 1.0, 0.1)
	spread = 8.0
	gravity = Vector3(0.25, 0.0, 0.1)
	initial_velocity_min = 2.0
	initial_velocity_max = 3.0
	scale_amount_min = 8.0
	scale_amount_max = 11.0
	var growth := Curve.new()
	growth.max_value = 3.0
	growth.add_point(Vector2(0.0, 0.6))
	growth.add_point(Vector2(1.0, 2.6))
	scale_amount_curve = growth
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	fade.colors = PackedColorArray([Color(0.25, 0.23, 0.22, 0.0), Color(0.34, 0.32, 0.31, 0.6), Color(0.6, 0.59, 0.58, 0.0)])
	color_ramp = fade
	var soft := Gradient.new()
	soft.offsets = PackedFloat32Array([0.0, 1.0])
	soft.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = soft
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = texture
	var quad := QuadMesh.new()
	quad.material = material
	mesh = quad
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
