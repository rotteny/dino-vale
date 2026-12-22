class_name StonePieceMesh
extends PieceMeshBase
## Malha da fundação de pedra, montada no código: lajes em cima de um corpo de blocos com
## juntas escuras. Mesma célula (2 x 2 m) e mesmo topo (0,1 m) das fundações de palha e de
## madeira, então a colisão e o encaixe são os mesmos. Só o piso existe em pedra (por ora).

const SLABS: Array[Color] = [
	Color(0.27, 0.26, 0.24), Color(0.22, 0.21, 0.20), Color(0.31, 0.30, 0.27),
]
const BLOCK: Color = Color(0.16, 0.16, 0.15)
const GAP: Color = Color(0.07, 0.07, 0.07)
const SIDE: float = 2.0
## Lajes por lado.
const SLAB_COUNT: int = 3
const COURSE: float = 0.3

## Quanto o corpo desce abaixo do topo (a base enterrada).
@export var depth: float = 0.5:
	set(value):
		depth = value
		_build()


func _build() -> void:
	clear_surfaces()
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := maxf(depth - 0.06, 0.2)
	var bottom := 0.04 - body
	_box(Vector3(0.0, 0.04 - body / 2.0, 0.0), Vector3(SIDE - 0.04, body, SIDE - 0.04), GAP)
	# Fiadas de blocos em volta, de cima para baixo, com uma junta entre elas.
	var top := 0.03
	var row := 0
	while top > bottom + 0.05:
		var height := minf(COURSE, top - bottom)
		var shift := 0.02 * (row % 2)
		_box(Vector3(0.0, top - height / 2.0, 0.0), Vector3(SIDE + 0.03 + shift, maxf(height - 0.03, 0.02), SIDE + 0.03 + shift), BLOCK)
		top -= COURSE
		row += 1
	var step := SIDE / SLAB_COUNT
	for i in SLAB_COUNT:
		for j in SLAB_COUNT:
			var x := -SIDE / 2.0 + step * (i + 0.5)
			var z := -SIDE / 2.0 + step * (j + 0.5)
			_box(Vector3(x, 0.07, z), Vector3(step - 0.02, 0.06, step - 0.02), SLABS[(i + 2 * j) % 3])
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.95
	_st.set_material(material)
	_st.commit(self)
	_st = null
