class_name Structure
extends StaticBody3D
## Peça da grade de construção (piso, parede, porta ou teto, de palha ou de madeira).
##
## É só dado e lugar na grade: vida e `tier` (o material: 0 = palha, 1 = madeira) ficam prontos para a etapa B
## (dano e reparo), mas nada causa dano ainda. Quem hospeda decide tudo; os outros
## computadores recebem a vida e o dono pela sincronização.
##
## A posição e o giro vêm do spawn (o mundo põe antes de a peça entrar na árvore).
## Ao entrar, a peça descobre a própria célula ou borda e entra no grupo da grade.

## Parte da vida que a peça ferida devolve em ingredientes ao sair do lugar.
const REFUND_RATIO: float = 0.4

## Qual peça é: "floor", "wall", "door", "roof", "fence", "gate" ou "column".
@export var kind: StringName = &"floor"
## Id do kit que gerou a peça (volta ao inventário ao desmontar). Id, e não o item,
## porque o kit aponta para esta cena e a referência dupla não carregaria.
@export var kit_id: StringName = &""
@export var max_health: float = 40.0
## Material da construção (0 = palha, 1 = madeira; pedra e metal virão depois). É dado da cena.
## Só se sobe de material (veja StructureRules.check) e a etapa B lerá o valor para o dano.
@export var tier: int = 0

## Vida atual. Replicada pela rede.
var health: float = 0.0
## Nome de quem instalou. Replicado pela rede e guardado no save.
var built_by: String = ""
## Célula (piso e teto) e borda (parede e porta) na grade.
var cell: Vector2i = Vector2i.ZERO
var edge: Vector3i = Vector3i.ZERO
## Cota: a altura do chão onde a peça se apoia.
var base_y: float = 0.0


func _enter_tree() -> void:
	base_y = position.y
	locate_on_grid()
	add_to_group(StructureRules.GROUP)
	StructureRules.index_add(self)
	_queue_notify(global_position)
	# Com vida zerada de fábrica, quem hospeda enche. Quem recebe já tem o valor do spawn.
	if health <= 0.0:
		health = max_health


## O kit que esta peça devolve ao ser desmontada (null se o id sumiu do Catalog).
func get_kit() -> ItemData:
	return Catalog.find_item(kit_id)


## Fundação é o piso (hoje só o de palha; pisos futuros também devem responder verdadeiro).
## Só ela sustenta bancadas e camas e só ela impede o arbusto de renascer.
func is_foundation() -> bool:
	return kind == StringName("floor")


## Verdadeiro para a peça que bloqueia o passo (parede, porta, cerca, portão e coluna).
func is_barrier() -> bool:
	return kind in [&"wall", &"door", &"fence", &"gate", &"column"]


## Quanto da peça volta ao jogador quando ela sai do lugar (desmonte ou melhoria):
## vida cheia devolve o kit inteiro; peça ferida devolve 40% dos ingredientes, por peça,
## arredondado (senão desmontar e reinstalar seria reparo grátis).
func get_refund() -> Dictionary[ItemData, int]:
	var refund: Dictionary[ItemData, int] = {}
	var kit := get_kit()
	if kit == null:
		return refund
	if health >= max_health - 0.001:
		refund[kit] = 1
		return refund
	var recipe := Catalog.find_recipe_for(kit)
	if recipe == null:
		return refund
	for ingredient in recipe.ingredients:
		var amount := roundi(recipe.ingredients[ingredient] * REFUND_RATIO / maxi(recipe.result_amount, 1))
		if amount > 0:
			refund[ingredient] = amount
	return refund


## A fundação e as peças que descem até o terreno recebem aqui a profundidade do corpo (vem do
## pedido validado pelo host ou do save). As outras ignoram.
func apply_depth(_value: float) -> void:
	pass


## O que a peça nova herda quando esta é melhorada no lugar (no formato do save):
## o dono. Quem tem estado próprio (a porta aberta, a profundidade do piso) soma ao dicionário.
func get_inherited_state() -> Dictionary:
	return {"built_by": built_by}


## Tira a peça do mundo AGORA (e não no fim do quadro) e a libera. O nome da peça é
## único por lugar da grade: se ela só ficasse "na fila para sair", uma peça nova no
## mesmo lugar, no mesmo quadro, nasceria com o nome trocado e as telas divergiriam.
func release() -> void:
	var parent := get_parent()
	if parent != null:
		parent.remove_child(self)
	queue_free()


func get_save_data() -> Dictionary:
	return {"health": health, "built_by": built_by}


## Dado de save não é confiável: aceita só o que tem o tipo e a faixa certos.
## Não dispara evento nenhum (a vida é só um valor).
func load_save_data(data: Dictionary) -> void:
	var saved_health: Variant = data.get("health", max_health)
	if (saved_health is float or saved_health is int) and is_finite(float(saved_health)):
		health = clampf(float(saved_health), 0.0, max_health)
	var saved_name: Variant = data.get("built_by", "")
	if saved_name is String:
		built_by = (saved_name as String).strip_edges().left(40)


func _exit_tree() -> void:
	StructureRules.index_remove(self)
	if is_inside_tree():
		_queue_notify(global_position)


## Ganchos para peças que dependem das vizinhas (a rampa da porta). `changed` traz onde as
## peças entraram ou saíram desde o último aviso; vazio quer dizer "confira tudo".
func on_pieces_changed(_changed: PackedVector3Array = PackedVector3Array()) -> void:
	pass


## Peças que mudaram neste quadro. O aviso às vizinhas sai uma vez só, no fim do quadro:
## antes cada peça avisava todas as outras (N x N chamadas ao carregar uma base, e, ao sair
## do mundo, milhões de chamadas na fila, que estourava a memória dela e fechava o jogo).
static var _changed_points: PackedVector3Array = PackedVector3Array()
static var _notify_pending: bool = false


func _queue_notify(at: Vector3) -> void:
	_changed_points.append(at)
	if _notify_pending:
		return
	_notify_pending = true
	_flush_notify.call_deferred(get_tree())


static func _flush_notify(tree: SceneTree) -> void:
	_notify_pending = false
	var points := _changed_points
	_changed_points = PackedVector3Array()
	if is_instance_valid(tree):
		tree.call_group(StructureRules.LISTENER_GROUP, "on_pieces_changed", points)


## Descobre a célula ou a borda a partir da posição e do giro. Público porque o mundo
## precisa do nome da peça (que vem da grade) antes de ela entrar na árvore.
func locate_on_grid() -> void:
	var axis := StructureRules.yaw_steps(kind, rotation.y) % 2
	match kind:
		StructureRules.COLUMN:
			# O canto da grade que a coluna ocupa (guardado em `cell`).
			cell = StructureRules.corner_near(position)
		StructureRules.GATE:
			# O portão fica no canto entre as duas bordas; `edge` é a de menor coordenada.
			edge = StructureRules.gate_edge_from_center(position, axis)
		StructureRules.WALL, StructureRules.DOOR, StructureRules.FENCE:
			edge = StructureRules.edge_near(position, axis)
		_:
			cell = StructureRules.cell_of(position)


## Esconde ou mostra o desenho da peça neste computador (o teto some sobre quem está
## embaixo). A colisão e a grade não mudam.
func set_cutaway(is_cut: bool) -> void:
	var mesh := get_node_or_null("Mesh") as Node3D
	if mesh:
		mesh.visible = not is_cut
