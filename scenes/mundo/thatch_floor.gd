class_name ThatchFloor
extends Structure
## Fundação de palha, de madeira ou de pedra (o `tier` da cena escolhe a malha). Tem altura: o topo fica acima do chão e o corpo desce até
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

## Malhas e cascos já montados, por material e profundidade. Montar a malha custa cerca de 1,2 ms:
## ao carregar uma base com 1.800 pisos isso era o grosso dos 7 s de carregamento. São recursos
## que ninguém altera depois de prontos, então as peças podem dividi-los.
const MAX_CACHED: int = 128
static var _meshes: Dictionary[String, ArrayMesh] = {}
static var _shapes: Dictionary[String, ConvexPolygonShape3D] = {}

## O que a peça mostra agora (para não refazer o que já está igual).
var _shown_key: String = ""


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
	var saved: Variant = data.get("depth", MIN_DEPTH)
	if saved is float or saved is int:
		depth = float(saved)


func get_inherited_state() -> Dictionary:
	var data := super.get_inherited_state()
	data["depth"] = depth
	return data


## A malha da fundação do material pedido (palha ou madeira), com o corpo na profundidade dada.
## Estática: a prévia de instalação do Builder usa a mesma função.
static func make_mesh(material_tier: int, body_depth: float) -> ArrayMesh:
	var key := _get_key(material_tier, body_depth)
	if not _meshes.has(key):
		if _meshes.size() >= MAX_CACHED:
			_meshes.clear()
		_meshes[key] = _build_mesh(material_tier, body_depth)
	return _meshes[key]


static func _get_key(material_tier: int, body_depth: float) -> String:
	return "%d_%.5f" % [material_tier, body_depth]


static func _build_mesh(material_tier: int, body_depth: float) -> ArrayMesh:
	if material_tier >= StructureRules.TIER_STONE:
		var stone := StonePieceMesh.new()
		stone.depth = body_depth
		return stone
	if material_tier >= StructureRules.TIER_WOOD:
		var wood := WoodPieceMesh.new()
		wood.depth = body_depth
		wood.part = WoodPieceMesh.Part.FLOOR
		return wood
	var thatch := ThatchPieceMesh.new()
	thatch.depth = body_depth
	thatch.part = ThatchPieceMesh.Part.FLOOR
	return thatch


## Casco da colisão: a célula exata (2 x 2 m), do topo até o fundo enterrado. Sem saia
## para fora: a rampa da porta encosta rente na borda e os vizinhos fecham sem fresta.
static func make_shape(body_depth: float) -> ConvexPolygonShape3D:
	var key := "%.5f" % body_depth
	if not _shapes.has(key):
		if _shapes.size() >= MAX_CACHED:
			_shapes.clear()
		_shapes[key] = _build_shape(body_depth)
	return _shapes[key]


static func _build_shape(body_depth: float) -> ConvexPolygonShape3D:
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
	var key := _get_key(tier, depth)
	if key == _shown_key:
		return
	_shown_key = key
	set_piece_mesh(make_mesh(tier, depth))
	($CollisionShape3D as CollisionShape3D).shape = make_shape(depth)
