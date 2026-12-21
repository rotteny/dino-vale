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
## Fonte marcada -> {meshes, hit}.
var _marks: Dictionary[Node3D, Dictionary] = {}
var _hit_material: ShaderMaterial
var _reach_material: ShaderMaterial


func _ready() -> void:
	_hit_material = _make_material(HIT_COLOR)
	_reach_material = _make_material(REACH_COLOR)


## Liga ao dino montado. Com null, apaga os contornos.
func bind_dino(dino: Dino) -> void:
	_clear_all()
	_dino = dino if dino != null and not dino.species.gather_rules.is_empty() else null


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
	var wanted: Dictionary[Node3D, bool] = {}
	var hits := 0
	for entry in StrikeGatherer.scan(_dino):
		var is_hit: bool = entry["in_arc"] and hits < StrikeGatherer.MAX_TARGETS
		if is_hit:
			hits += 1
		wanted[entry["node"] as Node3D] = is_hit
	for node in _marks.keys():
		if not is_instance_valid(node) or not wanted.has(node):
			_unmark(node)
	for node in wanted:
		_mark(node, wanted[node])


## Como a fonte está marcada: "hit", "reach" ou "" (para os testes).
func get_mark(node: Node3D) -> String:
	if not _marks.has(node):
		return ""
	return "hit" if _marks[node]["hit"] else "reach"


func _mark(node: Node3D, is_hit: bool) -> void:
	if not _marks.has(node):
		var meshes: Array[MeshInstance3D] = []
		_collect_meshes(node, meshes)
		_marks[node] = {"meshes": meshes, "hit": null}
	var mark: Dictionary = _marks[node]
	if mark["hit"] == is_hit:
		return
	mark["hit"] = is_hit
	for mesh: MeshInstance3D in mark["meshes"]:
		mesh.material_overlay = _hit_material if is_hit else _reach_material


func _unmark(node: Node3D) -> void:
	if is_instance_valid(node):
		for mesh: MeshInstance3D in _marks[node]["meshes"]:
			if is_instance_valid(mesh):
				mesh.material_overlay = null
	_marks.erase(node)


func _clear_all() -> void:
	for node in _marks.keys():
		_unmark(node)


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
