class_name Structure
extends StaticBody3D
## Peça da grade de construção (piso, parede, porta ou teto de palha).
##
## É só dado e lugar na grade: vida e `tier` (o material: 0 = palha) ficam prontos para a etapa B
## (dano e reparo), mas nada causa dano ainda. Quem hospeda decide tudo; os outros
## computadores recebem a vida e o dono pela sincronização.
##
## A posição e o giro vêm do spawn (o mundo põe antes de a peça entrar na árvore).
## Ao entrar, a peça descobre a própria célula ou borda e entra no grupo da grade.

## Qual peça é: "floor", "wall", "door" ou "roof".
@export var kind: StringName = &"floor"
## Id do kit que gerou a peça (volta ao inventário ao desmontar). Id, e não o item,
## porque o kit aponta para esta cena e a referência dupla não carregaria.
@export var kit_id: StringName = &""
@export var max_health: float = 40.0
## Material da construção (0 = palha; madeira, pedra e metal virão depois). Dado para a etapa B.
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
	_notify_pieces_changed.call_deferred()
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


## Verdadeiro para a peça que bloqueia o passo (parede e porta).
func is_barrier() -> bool:
	return kind == StringName("wall") or kind == StringName("door")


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
	if is_inside_tree():
		get_tree().call_group_flags(SceneTree.GROUP_CALL_DEFERRED, StructureRules.GROUP, "on_pieces_changed")


## Ganchos para peças que dependem das vizinhas (a rampa da porta).
func on_pieces_changed() -> void:
	pass


func _notify_pieces_changed() -> void:
	if is_inside_tree():
		get_tree().call_group(StructureRules.GROUP, "on_pieces_changed")


## Descobre a célula ou a borda a partir da posição e do giro. Público porque o mundo
## precisa do nome da peça (que vem da grade) antes de ela entrar na árvore.
func locate_on_grid() -> void:
	if is_barrier():
		var axis := StructureRules.yaw_steps(kind, rotation.y) % 2
		edge = StructureRules.edge_near(position, axis)
	else:
		cell = StructureRules.cell_of(position)


## Esconde ou mostra o desenho da peça neste computador (o teto some sobre quem está
## embaixo). A colisão e a grade não mudam.
func set_cutaway(is_cut: bool) -> void:
	var mesh := get_node_or_null("Mesh") as Node3D
	if mesh:
		mesh.visible = not is_cut
