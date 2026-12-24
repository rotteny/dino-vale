class_name WoodFence
extends Structure
## Cerca e coluna de madeira ou de pedra (o `kind` e o `tier` da cena escolhem). A cerca fica numa borda, no terreno ou
## sobre uma fundação; a coluna, num canto da grade sobre fundação.
##
## `depth` é quanto o corpo desce abaixo da cota (cobre o desnível do terreno, sem fresta). Vem do
## pedido validado pelo host, é replicado (só no nascimento) e salvo. Malha e colisão seguem ele.
## O portão (WoodGate) herda daqui.

const MIN_DEPTH: float = 0.0
const MAX_DEPTH: float = 3.0
const MAX_CACHED: int = 128

var depth: float = StructureRules.FENCE_BURY:
	set(value):
		depth = clampf(value, MIN_DEPTH, MAX_DEPTH) if is_finite(value) else StructureRules.FENCE_BURY
		_apply_depth()

## Malhas já montadas, por material, parte e profundidade (recursos que ninguém altera: as peças dividem).
static var _meshes: Dictionary[String, ArrayMesh] = {}

var _shown_depth: float = -1.0


func _ready() -> void:
	super._ready()
	_apply_depth()


func apply_depth(value: float) -> void:
	depth = value


func get_save_data() -> Dictionary:
	var data := super.get_save_data()
	data["depth"] = depth
	return data


func load_save_data(data: Dictionary) -> void:
	super.load_save_data(data)
	var saved: Variant = data.get("depth", depth)
	if saved is float or saved is int:
		depth = float(saved)


## A malha da parte pedida com o corpo na profundidade dada. A prévia do Builder não usa isto
## (ela copia as malhas da cena); só as peças instaladas.
static func make_mesh(part: WoodPieceMesh.Part, body_depth: float, material_tier: int) -> ArrayMesh:
	var key := "%d_%d_%.3f" % [material_tier, part, body_depth]
	if not _meshes.has(key):
		if _meshes.size() >= MAX_CACHED:
			_meshes.clear()
		var mesh := StonePieceMesh.create(material_tier)
		mesh.depth = body_depth
		mesh.part = part
		_meshes[key] = mesh
	return _meshes[key]


func _apply_depth() -> void:
	if not is_node_ready() or is_equal_approx(depth, _shown_depth):
		return
	_shown_depth = depth
	_refresh_body()


## Refaz malha e colisão para a profundidade atual.
func _refresh_body() -> void:
	var shape_node := $CollisionShape3D as CollisionShape3D
	var box := BoxShape3D.new()
	if kind == StructureRules.COLUMN:
		set_piece_mesh(make_mesh(WoodPieceMesh.Part.COLUMN, 0.0, tier))
		box.size = Vector3(StructureRules.COLUMN_SIZE, StructureRules.COLUMN_HEIGHT, StructureRules.COLUMN_SIZE)
		shape_node.position = Vector3(0.0, StructureRules.COLUMN_HEIGHT / 2.0, 0.0)
		if has_skirt():
			box.size.y += SKIRT
			shape_node.position.y -= SKIRT / 2.0
	else:
		var height := StructureRules.FENCE_HEIGHT
		set_piece_mesh(make_mesh(WoodPieceMesh.Part.FENCE, depth, tier))
		box.size = Vector3(StructureRules.CELL, height + depth, StructureRules.FENCE_THICKNESS)
		shape_node.position = Vector3(0.0, (height - depth) / 2.0, 0.0)
	shape_node.shape = box
