class_name ThatchFloor
extends Structure
## Fundação de palha. Tem altura: o topo fica acima do chão e o corpo desce até
## enterrar no ponto mais baixo da célula, então cobre o terreno desnivelado.
##
## `depth` é quanto o corpo desce abaixo do topo. Vem do pedido validado pelo host,
## é replicado (só no nascimento) e salvo. Malha e colisão seguem ele.

const MIN_DEPTH: float = 0.3
const MAX_DEPTH: float = 4.0

var depth: float = MIN_DEPTH:
	set(value):
		depth = clampf(value, MIN_DEPTH, MAX_DEPTH) if is_finite(value) else MIN_DEPTH
		_apply_depth()


func _ready() -> void:
	_apply_depth()


func get_save_data() -> Dictionary:
	var data := super.get_save_data()
	data["depth"] = depth
	return data


func load_save_data(data: Dictionary) -> void:
	super.load_save_data(data)
	var saved: Variant = data.get("depth", MIN_DEPTH)
	if saved is float or saved is int:
		depth = float(saved)


## Casco da colisão: a célula exata (2 x 2 m), do topo até o fundo enterrado. Sem saia
## para fora: a rampa da porta encosta rente na borda e os vizinhos fecham sem fresta.
static func make_shape(body_depth: float) -> ConvexPolygonShape3D:
	var shape := ConvexPolygonShape3D.new()
	var top := StructureRules.FLOOR_HEIGHT
	var bottom := top - body_depth
	var points := PackedVector3Array()
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		points.append(Vector3(corner.x * 1.0, top, corner.y * 1.0))
		points.append(Vector3(corner.x * 1.0, bottom, corner.y * 1.0))
	shape.points = points
	return shape


func _apply_depth() -> void:
	if not is_node_ready():
		return
	var mesh := ThatchPieceMesh.new()
	mesh.depth = depth
	mesh.part = ThatchPieceMesh.Part.FLOOR
	($Mesh as MeshInstance3D).mesh = mesh
	($CollisionShape3D as CollisionShape3D).shape = make_shape(depth)
