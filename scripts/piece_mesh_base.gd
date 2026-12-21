class_name PieceMeshBase
extends ArrayMesh
## Base das malhas das peças de construção montadas no código (palha e madeira):
## caixa, prisma e triângulo com cor em cada vértice, numa superfície só.
## Quem herda monta as peças com `_box` e `_prism` dentro do seu `_build`.

var _st: SurfaceTool


func _box(center: Vector3, size: Vector3, color: Color) -> void:
	var h := size / 2.0
	var faces := [
		[Vector3.RIGHT, Vector3.UP, Vector3.BACK],
		[Vector3.LEFT, Vector3.UP, Vector3.FORWARD],
		[Vector3.UP, Vector3.BACK, Vector3.RIGHT],
		[Vector3.DOWN, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3.BACK, Vector3.UP, Vector3.LEFT],
		[Vector3.FORWARD, Vector3.UP, Vector3.RIGHT],
	]
	for face: Array in faces:
		var n: Vector3 = face[0]
		var u: Vector3 = face[1]
		var v: Vector3 = face[2]
		var c := center + n * (h * n.abs()).length()
		var du := u * (h * u.abs()).length()
		var dv := v * (h * v.abs()).length()
		var a := c - du - dv
		var b := c + du - dv
		var d := c + du + dv
		var e := c - du + dv
		_tri(a, b, d, n, color)
		_tri(a, d, e, n, color)


## Prisma de `sides` lados em volta do eixo Y local, com tampas.
func _prism(at: Transform3D, radius: float, height: float, sides: int, color: Color) -> void:
	var bottom: Array[Vector3] = []
	var top: Array[Vector3] = []
	for i in sides:
		var angle := TAU * i / sides
		var ring := Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
		bottom.append(at * (ring + Vector3(0.0, -height / 2.0, 0.0)))
		top.append(at * (ring + Vector3(0.0, height / 2.0, 0.0)))
	var up := (at.basis * Vector3.UP).normalized()
	var center_bottom := at * Vector3(0.0, -height / 2.0, 0.0)
	var center_top := at * Vector3(0.0, height / 2.0, 0.0)
	for i in sides:
		var j := (i + 1) % sides
		var mid_angle := TAU * (i + 0.5) / sides
		var n := (at.basis * Vector3(cos(mid_angle), 0.0, sin(mid_angle))).normalized()
		_tri(bottom[i], bottom[j], top[j], n, color)
		_tri(bottom[i], top[j], top[i], n, color)
		_tri(center_top, top[i], top[j], up, color)
		_tri(center_bottom, bottom[i], bottom[j], -up, color)


## Um triângulo com a normal de fora dada. A ordem dos vértices é ajustada para a
## frente ficar para fora (a Godot usa o sentido horário).
func _tri(a: Vector3, b: Vector3, c: Vector3, normal: Vector3, color: Color) -> void:
	if (b - a).cross(c - a).dot(normal) > 0.0:
		var swap := b
		b = c
		c = swap
	for point in [a, b, c]:
		_st.set_normal(normal)
		_st.set_color(color)
		_st.add_vertex(point)
