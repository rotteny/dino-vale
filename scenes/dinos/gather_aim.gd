class_name GatherAim
extends Node
## Ajuda de mira do dino montado que coleta no golpe: toda fonte que ele coleta e que
## está ao alcance ganha contorno. Verde: o golpe pega agora (está no arco, até 3 alvos).
## Amarelo: está ao alcance mas fora do arco (o Stego bate atrás e dos lados; basta
## encostar a árvore na lateral). Só desenho, no computador de quem monta; a regra
## de alcance é a mesma do host (StrikeGatherer.scan).

const OUTLINE_SHADER: Shader = preload("res://scenes/dinos/aim_outline.gdshader")
const HIT_COLOR: Color = Color(0.25, 1.0, 0.35)
const REACH_COLOR: Color = Color(1.0, 0.85, 0.2)
const REFRESH_SECONDS: float = 0.1

var _dino: Dino
var _left: float = 0.0
## Fonte marcada (pelo id da instância, porque a fonte pode ser liberada com a marca ainda
## aqui: a carcaça some no último golpe) -> {node, meshes, hit}.
var _marks: Dictionary[int, Dictionary] = {}
var _hit_material: ShaderMaterial
var _reach_material: ShaderMaterial


func _ready() -> void:
	_hit_material = _make_material(HIT_COLOR)
	_reach_material = _make_material(REACH_COLOR)


## Liga ao dino montado. Com null, apaga os contornos.
func bind_dino(dino: Dino) -> void:
	_clear_all()
	if is_instance_valid(_dino) and _dino.tree_exiting.is_connected(bind_dino):
		_dino.tree_exiting.disconnect(bind_dino)
	_dino = dino if dino != null and not dino.species.gather_rules.is_empty() else null
	if _dino != null:
		_dino.tree_exiting.connect(bind_dino.bind(null))


func _process(delta: float) -> void:
	_left -= delta
	if _left > 0.0:
		return
	_left = REFRESH_SECONDS
	refresh()


## Recalcula os contornos agora. Público para os testes.
func refresh() -> void:
	if _dino == null or not is_instance_valid(_dino):
		_clear_all()
		return
	var wanted: Dictionary[int, bool] = {}
	var sources: Dictionary[int, Node3D] = {}
	var hits := 0
	for entry in StrikeGatherer.scan(_dino):
		var is_hit: bool = entry["in_arc"] and hits < StrikeGatherer.MAX_TARGETS
		if is_hit:
			hits += 1
		var source := entry["node"] as Node3D
		wanted[source.get_instance_id()] = is_hit
		sources[source.get_instance_id()] = source
	for id in _marks.keys():
		if not wanted.has(id) or not is_instance_valid(_marks[id]["node"]):
			_unmark(id)
	for id in wanted:
		_mark(sources[id], wanted[id])


## Como a fonte está marcada: "hit", "reach" ou "" (para os testes).
func get_mark(node: Node3D) -> String:
	var id := node.get_instance_id()
	if not _marks.has(id):
		return ""
	return "hit" if _marks[id]["hit"] else "reach"


func _mark(node: Node3D, is_hit: bool) -> void:
	var id := node.get_instance_id()
	if not _marks.has(id):
		var meshes: Array[MeshInstance3D] = []
		_collect_meshes(node, meshes)
		_marks[id] = {"node": node, "meshes": meshes, "hit": null}
	var mark: Dictionary = _marks[id]
	if mark["hit"] == is_hit:
		return
	mark["hit"] = is_hit
	for mesh: MeshInstance3D in mark["meshes"]:
		mesh.material_overlay = _hit_material if is_hit else _reach_material


func _unmark(id: int) -> void:
	if is_instance_valid(_marks[id]["node"]):
		for mesh: MeshInstance3D in _marks[id]["meshes"]:
			if is_instance_valid(mesh):
				mesh.material_overlay = null
	_marks.erase(id)


func _clear_all() -> void:
	for id in _marks.keys():
		_unmark(id)


func _collect_meshes(node: Node, into: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		into.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_meshes(child, into)


func _make_material(color: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = OUTLINE_SHADER
	material.set_shader_parameter("outline_color", color)
	return material
