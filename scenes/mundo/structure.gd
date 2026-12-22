class_name Structure
extends StaticBody3D
## Peça da grade de construção (piso, parede, porta ou teto, de palha ou de madeira).
##
## Dado e lugar na grade. Vida e `tier` (o material: 0 = palha, 1 = madeira, 2 = pedra): só dino
## selvagem fere (StructureDamage); o jogador repara com o material da peça (Dismantler).
## Quem hospeda decide tudo; os outros
## computadores recebem a vida e o dono pela sincronização.
##
## A posição e o giro vêm do spawn (o mundo põe antes de a peça entrar na árvore).
## Ao entrar, a peça descobre a própria célula ou borda e entra no grupo da grade.

## Parte da vida que a peça ferida devolve em ingredientes ao sair do lugar.
const REFUND_RATIO: float = 0.4
## Depois do último dano, quanto tempo a peça fica sem poder ser reparada, em segundos.
const REPAIR_COMBAT_SECONDS: float = 10.0
## O material que repara cada `tier`: palha, madeira (tábua) e pedra.
const REPAIR_MATERIALS: Array[StringName] = [&"thatch", &"plank", &"stone"]

## Qual peça é: "floor", "wall", "door", "roof", "fence", "gate", "gate_giant", "column",
## "stairs" ou "stairs_wide".
@export var kind: StringName = &"floor"
## Id do kit que gerou a peça (volta ao inventário ao desmontar). Id, e não o item,
## porque o kit aponta para esta cena e a referência dupla não carregaria.
@export var kit_id: StringName = &""
@export var max_health: float = 40.0
## Material da construção (0 = palha, 1 = madeira, 2 = pedra; metal virá depois). É dado da cena.
## Só se sobe de material (veja StructureRules.check); o dano de dino também o lê.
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
## Andar (0 = térreo). Vem do pedido validado pelo host ou do save, antes de a peça entrar na árvore.
var level: int = 0
## Quadro de física do último dano de dino (-1 = nunca). Só em quem hospeda; não vai no save.
var _damaged_frame: int = -1


## Peças que se desenham em lote (PieceBatch). Porta e portão ficam de fora: têm folha que gira.
const BATCHED_KINDS: Array[StringName] = [&"floor", &"wall", &"roof", &"fence", &"column", &"stairs", &"stairs_wide"]
## Detalhes pequenos: somem longe (o lote põe distância de desenho).
const DETAIL_KINDS: Array[StringName] = [&"fence", &"column", &"stairs", &"stairs_wide"]
## Peças cuja malha o script da própria peça escolhe (pela profundidade): entram no lote ao escolher.
const SELF_MESH_KINDS: Array[StringName] = [&"floor", &"fence", &"column", &"stairs", &"stairs_wide"]

## O lote que desenha esta peça (null = ela tem MeshInstance3D própria).
var _batch: PieceBatch
## A malha que a peça mostra quando está no lote.
var _visual_mesh: Mesh
var _visual_adopted: bool = false
var _cut: bool = false


## A parede e a coluna de um andar de cima descem estes metros (a espessura do teto), para não
## sobrar fresta quando empilhadas sem teto no meio.
const SKIRT: float = StructureRules.STOREY - StructureRules.WALL_HEIGHT

## Malhas com a saia, por malha original (as peças dividem).
static var _skirted: Dictionary[Mesh, ArrayMesh] = {}
## Paredes cortadas pela verga de um portão, por [malha original, onde começa].
static var _cut_walls: Dictionary[Array, ArrayMesh] = {}

## Só parede de andar de cima: onde o corpo começa (negativo = a saia; acima de zero = cortada
## pela verga do portão), a malha e a caixa originais.
var _wall_bottom: float = -SKIRT
var _wall_source: Mesh
var _wall_box: BoxShape3D


func _ready() -> void:
	var is_upper_wall := level > 0 and kind == StructureRules.WALL
	if is_upper_wall:
		_wall_bottom = StructureRules.wall_bottom(get_tree(), edge, base_y)
		_wall_box = ($CollisionShape3D as CollisionShape3D).shape as BoxShape3D
	_adopt_visual()
	if is_upper_wall:
		_apply_wall_box()
		# Um portão posto, tirado ou carregado depois muda o corte.
		add_to_group(StructureRules.LISTENER_GROUP)


## Onde o corpo desta peça começa, contado da base (só a parede de andar de cima muda).
func get_wall_bottom() -> float:
	return _wall_bottom if level > 0 and kind == StructureRules.WALL else 0.0


func _apply_wall_box() -> void:
	var shape_node := $CollisionShape3D as CollisionShape3D
	var box := _wall_box.duplicate() as BoxShape3D
	box.size.y = StructureRules.WALL_HEIGHT - _wall_bottom
	shape_node.shape = box
	shape_node.position.y = (StructureRules.WALL_HEIGHT + _wall_bottom) / 2.0


## A malha de uma parede de andar de cima que começa em `bottom`: com a saia, ou achatada no
## pedaço que sobra acima da verga.
static func make_wall_mesh(mesh: Mesh, bottom: float) -> ArrayMesh:
	if bottom <= 0.0:
		return _with_skirt(mesh)
	var key: Array = [mesh, snappedf(bottom, 0.01)]
	var cached: ArrayMesh = _cut_walls.get(key)
	if cached != null:
		return cached
	var st := SurfaceTool.new()
	var squash := (StructureRules.WALL_HEIGHT - bottom) / StructureRules.WALL_HEIGHT
	st.append_from(mesh, 0, Transform3D(Basis.from_scale(Vector3(1.0, squash, 1.0)), Vector3(0.0, bottom, 0.0)))
	st.set_material(mesh.surface_get_material(0))
	cached = st.commit()
	_cut_walls[key] = cached
	return cached


func has_skirt() -> bool:
	return level > 0 and (kind == StructureRules.WALL or kind == StructureRules.COLUMN)


## A malha com a saia embaixo: ela mesma, achatada até a altura da saia, abaixo do pé.
static func _with_skirt(mesh: Mesh) -> ArrayMesh:
	var cached: ArrayMesh = _skirted.get(mesh)
	if cached != null:
		return cached
	var st := SurfaceTool.new()
	st.append_from(mesh, 0, Transform3D.IDENTITY)
	var squash := SKIRT / StructureRules.WALL_HEIGHT
	st.append_from(mesh, 0, Transform3D(Basis.from_scale(Vector3(1.0, squash, 1.0)), Vector3(0.0, -SKIRT, 0.0)))
	st.set_material(mesh.surface_get_material(0))
	cached = st.commit()
	_skirted[mesh] = cached
	return cached


## Se a peça é de um tipo que vai em lote, entrega a malha da cena ao lote e apaga o MeshInstance3D.
func _adopt_visual() -> void:
	if _visual_adopted:
		return
	_visual_adopted = true
	var node := get_node_or_null("Mesh") as MeshInstance3D
	if node != null and node.mesh != null and has_skirt() and not kind in SELF_MESH_KINDS:
		_wall_source = node.mesh
		node.mesh = make_wall_mesh(node.mesh, _wall_bottom)
	if node == null or node.mesh == null or not PieceBatch.enabled or not kind in BATCHED_KINDS:
		return
	_batch = PieceBatch.for_piece(self)
	if _batch == null:
		return
	_visual_mesh = node.mesh
	remove_child(node)
	node.free()
	if not kind in SELF_MESH_KINDS:
		_batch.add(self, _visual_mesh, global_transform, kind in DETAIL_KINDS)


## Troca a malha da peça (a profundidade mudou). Vale com lote ou sem.
func set_piece_mesh(mesh: Mesh) -> void:
	if has_skirt():
		mesh = _with_skirt(mesh)
	_show_mesh(mesh)


func _show_mesh(mesh: Mesh) -> void:
	if _batch != null:
		_visual_mesh = mesh
		if _batch.is_registered(self):
			_batch.change_mesh(self, mesh)
		else:
			_batch.add(self, mesh, global_transform, kind in DETAIL_KINDS)
		return
	var node := get_node_or_null("Mesh") as MeshInstance3D
	if node:
		node.mesh = mesh


func _enter_tree() -> void:
	# Voltou à árvore (saiu e entrou de novo): o lote tirou o desenho na saída.
	if _batch != null and is_instance_valid(_batch) and _visual_mesh != null and not _batch.is_registered(self):
		_batch.add(self, _visual_mesh, global_transform, kind in DETAIL_KINDS)
		_batch.set_hidden(self, _cut)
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


## Grava o andar (dado de save ou de rede: só inteiro finito, entre 0 e o limite de sanidade).
func apply_level(value: Variant) -> void:
	if (value is int or value is float) and is_finite(float(value)):
		level = int(clampf(float(value), 0.0, float(StructureRules.MAX_LEVEL)))


## Dá para andar e construir em cima? A fundação e o teto de madeira (piso do andar de cima).
func is_walkable() -> bool:
	return is_foundation() or (kind == StringName("roof") and tier >= StructureRules.TIER_WOOD)


## Escondida pelo corte do teto neste computador?
func is_cut() -> bool:
	return _cut


## Fundação é o piso (hoje só o de palha; pisos futuros também devem responder verdadeiro).
## Só ela sustenta bancadas e camas e só ela impede o arbusto de renascer.
func is_foundation() -> bool:
	return kind == StringName("floor")


## Verdadeiro para a peça que bloqueia o passo (parede, porta, cerca, portão e coluna).
func is_barrier() -> bool:
	return kind in [&"wall", &"door", &"fence", &"gate", &"gate_giant", &"column"]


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


func mark_damaged() -> void:
	_damaged_frame = Engine.get_physics_frames()


## Só em quem hospeda: apanhou há pouco e ainda não aceita reparo?
func is_under_attack() -> bool:
	return _damaged_frame >= 0 and Engine.get_physics_frames() - _damaged_frame \
			< int(REPAIR_COMBAT_SECONDS * Engine.physics_ticks_per_second)


func is_damaged() -> bool:
	return health < max_health - 0.001


## O que custa consertar: o material principal da peça na receita (por unidade) x a fração da
## vida perdida, arredondado para cima, no mínimo 1. Vazio se a peça está inteira ou não se repara.
func get_repair_cost() -> Dictionary[ItemData, int]:
	var cost: Dictionary[ItemData, int] = {}
	var kit := get_kit()
	if not is_damaged() or kit == null or tier < 0 or tier >= REPAIR_MATERIALS.size():
		return cost
	var recipe := Catalog.find_recipe_for(kit)
	var material := Catalog.find_item(REPAIR_MATERIALS[tier])
	if recipe == null or material == null or not recipe.ingredients.has(material):
		return cost
	var full := float(recipe.ingredients[material]) / maxi(recipe.result_amount, 1)
	var lost := clampf(1.0 - health / max_health, 0.0, 1.0)
	# A folga evita que o erro da conta em ponto flutuante cobre uma unidade a mais.
	cost[material] = maxi(ceili(full * lost - 0.0001), 1)
	return cost


## A fundação e as peças que descem até o terreno recebem aqui a profundidade do corpo (vem do
## pedido validado pelo host ou do save). As outras ignoram.
func apply_depth(_value: float) -> void:
	pass


## O que a peça nova herda quando esta é melhorada no lugar (no formato do save):
## o dono. Quem tem estado próprio (a porta aberta, a profundidade do piso) soma ao dicionário.
func get_inherited_state() -> Dictionary:
	var data := {"built_by": built_by}
	if level > 0:
		data["level"] = level
	return data


## Tira a peça do mundo AGORA (e não no fim do quadro) e a libera. O nome da peça é
## único por lugar da grade: se ela só ficasse "na fila para sair", uma peça nova no
## mesmo lugar, no mesmo quadro, nasceria com o nome trocado e as telas divergiriam.
func release() -> void:
	var parent := get_parent()
	if parent != null:
		parent.remove_child(self)
	queue_free()


func get_save_data() -> Dictionary:
	var data := {"health": health, "built_by": built_by}
	# Só os andares de cima gravam o nível: o save de antes dos andares segue igual.
	if level > 0:
		data["level"] = level
	return data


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
	if _batch != null and is_instance_valid(_batch):
		_batch.remove(self)
	StructureRules.index_remove(self)
	if is_inside_tree():
		_queue_notify(global_position)


## Ganchos para peças que dependem das vizinhas (a rampa da porta). `changed` traz onde as
## peças entraram ou saíram desde o último aviso; vazio quer dizer "confira tudo".
func on_pieces_changed(_changed: PackedVector3Array = PackedVector3Array()) -> void:
	if level <= 0 or kind != StructureRules.WALL or _wall_box == null:
		return
	var bottom := StructureRules.wall_bottom(get_tree(), edge, base_y)
	if is_equal_approx(bottom, _wall_bottom):
		return
	_wall_bottom = bottom
	_apply_wall_box()
	if _wall_source != null:
		_show_mesh(make_wall_mesh(_wall_source, bottom))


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
		StructureRules.STAIRS, StructureRules.STAIRS_WIDE:
			# A origem fica no centro da célula do pé.
			cell = StructureRules.cell_of(position)
		StructureRules.COLUMN:
			# O canto da grade que a coluna ocupa (guardado em `cell`).
			cell = StructureRules.corner_near(position)
		StructureRules.GATE, StructureRules.GATE_GIANT:
			# O portão fica no meio das bordas (2 ou 3); `edge` é a de menor coordenada.
			edge = StructureRules.gate_edge_from_center(position, axis, kind)
		StructureRules.WALL, StructureRules.DOOR, StructureRules.FENCE:
			edge = StructureRules.edge_near(position, axis)
		_:
			cell = StructureRules.cell_of(position)


## Esconde ou mostra o desenho da peça neste computador (o teto some sobre quem está
## embaixo). A colisão e a grade não mudam.
func set_cutaway(is_cut: bool) -> void:
	_cut = is_cut
	if _batch != null and is_instance_valid(_batch):
		_batch.set_hidden(self, is_cut)
		return
	var mesh := get_node_or_null("Mesh") as Node3D
	if mesh and kind == StructureRules.ROOF:
		mesh.visible = not is_cut
	else:
		visible = not is_cut
