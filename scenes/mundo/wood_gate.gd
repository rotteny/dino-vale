class_name WoodGate
extends WoodFence
## Portão de madeira: ocupa 2 bordas alinhadas (4 m), com vão livre de 3,6 x 4,2 m (o Parasauro,
## de 3,7 m, passa; o Trike, de 2,2 m de largura, também). Qualquer jogador abre e fecha com [E]
## (como a porta). Quem hospeda decide; `open` é replicado e salvo. Dino não abre portão: para
## ele é cerca, a menos que alguém o deixe aberto. Aberto, as duas folhas ficam sem colisão.

## Caixa do vão: ninguém pode estar nela para o portão fechar (as folhas varrem a linha toda).
const GAP_SIZE: Vector3 = Vector3(3.4, 2.4, 0.9)
## Camadas "player" e "dino".
const BODY_MASK: int = 10
## Quanto cada folha gira ao abrir, em graus.
const OPEN_DEGREES: float = 95.0
const POST_X: float = 1.9
const POST_WIDTH: float = 0.2
const POST_THICKNESS: float = 0.24
const LEAF_LENGTH: float = 1.8

## Aberto ou fechado. Replicado pela rede; o setter liga ou desliga a colisão das folhas.
var open: bool = false:
	set(value):
		open = value
		_apply_open()


func _ready() -> void:
	super._ready()
	_apply_open()


func get_save_data() -> Dictionary:
	var data := super.get_save_data()
	data["open"] = open
	return data


func load_save_data(data: Dictionary) -> void:
	super.load_save_data(data)
	if data.get("open") is bool:
		open = data["open"]


func get_prompt() -> String:
	return tr("PROMPT_GATE_CLOSE" if open else "PROMPT_GATE_OPEN")


## Só quem hospeda chega aqui. Fechar com alguém no vão é recusado.
func toggle(player: Player) -> void:
	if open and has_body_in_gap():
		player.send_activity(&"warn", "LOG_STRUCT_GATE_BLOCKED")
		return
	open = not open


## Tem jogador ou dino na linha do portão?
func has_body_in_gap() -> bool:
	var shape := BoxShape3D.new()
	shape.size = GAP_SIZE
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, GAP_SIZE.y / 2.0 + 0.1, 0.0))
	query.collision_mask = BODY_MASK
	return not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _refresh_body() -> void:
	($Frame as MeshInstance3D).mesh = make_mesh(WoodPieceMesh.Part.GATE_FRAME, depth)
	var leaf := make_mesh(WoodPieceMesh.Part.GATE_LEAF, depth)
	($LeafLeft as MeshInstance3D).mesh = leaf
	($LeafRight as MeshInstance3D).mesh = leaf
	var post_height := StructureRules.GATE_CLEAR_HEIGHT + 0.2
	for side in [-1.0, 1.0]:
		var node := $PostLeft as CollisionShape3D if side < 0.0 else $PostRight as CollisionShape3D
		var post := BoxShape3D.new()
		post.size = Vector3(POST_WIDTH, post_height + depth, POST_THICKNESS)
		node.shape = post
		node.position = Vector3(side * POST_X, (post_height - depth) / 2.0, 0.0)
	var lintel := BoxShape3D.new()
	lintel.size = Vector3(StructureRules.GATE_CLEAR_WIDTH, 0.2, POST_THICKNESS)
	($Lintel as CollisionShape3D).shape = lintel
	($Lintel as CollisionShape3D).position = Vector3(0.0, StructureRules.GATE_CLEAR_HEIGHT + 0.1, 0.0)
	var height := StructureRules.GATE_LEAF_HEIGHT
	for side in [-1.0, 1.0]:
		var node := $LeafShapeLeft as CollisionShape3D if side < 0.0 else $LeafShapeRight as CollisionShape3D
		var box := BoxShape3D.new()
		box.size = Vector3(LEAF_LENGTH, height + depth, 0.12)
		node.shape = box
		node.position = Vector3(side * LEAF_LENGTH / 2.0, (height - depth) / 2.0, 0.0)


func _apply_open() -> void:
	if not is_node_ready():
		return
	# Mudar a física no meio de um passo da simulação dá erro: espera o fim dele.
	($LeafShapeLeft as CollisionShape3D).set_deferred("disabled", open)
	($LeafShapeRight as CollisionShape3D).set_deferred("disabled", open)
	($LeafLeft as Node3D).rotation_degrees.y = OPEN_DEGREES if open else 0.0
	($LeafRight as Node3D).rotation_degrees.y = 180.0 - OPEN_DEGREES if open else 180.0
