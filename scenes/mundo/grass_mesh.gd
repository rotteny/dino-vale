class_name GrassMesh
extends ArrayMesh
## Malha de um tufo de grama alta, montada no código: quinze folhas finas e dobradas, abertas
## em leque, mais escuras na base e verde-claro na ponta. Uma só malha e um só material
## servem a todos os tufos do mapa (a cena os compartilha), então 32 tufos custam pouco.

const BLADES: int = 15
const BASE_COLOR: Color = Color(0.13, 0.3, 0.09)
const TIP_COLOR: Color = Color(0.5, 0.68, 0.2)


func _init() -> void:
	_build()


func _build() -> void:
	clear_surfaces()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261221
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var normals := PackedVector3Array()
	for i in BLADES:
		var angle := TAU * float(i) / float(BLADES) + rng.randf_range(-0.2, 0.2)
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var side := Vector3(-out.z, 0.0, out.x)
		var height := rng.randf_range(0.6, 1.1)
		var half_width := rng.randf_range(0.07, 0.1)
		var start := out * rng.randf_range(0.03, 0.22)
		# A folha abre para fora e a ponta se curva um pouco mais.
		var mid := start + out * (0.1 * height) + Vector3.UP * (0.55 * height)
		var tip := start + out * (0.4 * height) + Vector3.UP * height
		var normal := (out + Vector3.UP * 1.5).normalized()
		# Dois quadrados empilhados (base e meio) e um triângulo na ponta.
		var a := start - side * half_width
		var b := start + side * half_width
		var c := mid - side * half_width * 0.65
		var d := mid + side * half_width * 0.65
		_add_triangle(vertices, colors, normals, [a, b, c], [BASE_COLOR, BASE_COLOR, BASE_COLOR.lerp(TIP_COLOR, 0.45)], normal)
		_add_triangle(vertices, colors, normals, [b, d, c], [BASE_COLOR, BASE_COLOR.lerp(TIP_COLOR, 0.45), BASE_COLOR.lerp(TIP_COLOR, 0.45)], normal)
		_add_triangle(vertices, colors, normals, [c, d, tip], [BASE_COLOR.lerp(TIP_COLOR, 0.45), BASE_COLOR.lerp(TIP_COLOR, 0.45), TIP_COLOR], normal)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_NORMAL] = normals
	add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	# A folha é fina: precisa aparecer dos dois lados.
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 1.0
	surface_set_material(0, material)


func _add_triangle(vertices: PackedVector3Array, colors: PackedColorArray, normals: PackedVector3Array, points: Array[Vector3], tints: Array[Color], normal: Vector3) -> void:
	for i in 3:
		vertices.append(points[i])
		colors.append(tints[i])
		normals.append(normal)
