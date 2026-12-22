class_name RoofCutaway
extends Node
## Esconde (só neste computador) o teto em que o jogador está por baixo e tudo o que há acima
## dele (andar de cima inteiro).
##
## A câmera em terceira pessoa pode subir acima do abrigo, e o teto fechado taparia
## o jogador. O corte é por andar: o teto mais baixo acima da cabeça, todos os tetos ligados a
## ele no mesmo andar e as peças dos andares de cima nas mesmas células. Quem está em pé sobre
## um teto não o perde. É só visual: a colisão e a grade não mudam.

## Segundos entre uma conferência e a próxima.
const INTERVAL: float = 0.15
## Quanto acima dos pés a face de baixo de um teto precisa estar para ele estar "sobre a cabeça".
const HEAD: float = 1.0

@export var player: Player

var _hidden: Array[Structure] = []
var _wait: float = 0.0
## A última conta (célula, andar cortado e versão da grade): sem mudança, nada a refazer.
var _last: Vector4i = Vector4i(2147483647, 0, 0, 0)


func _ready() -> void:
	if not player.is_multiplayer_authority() or not player.show_avatar:
		set_process(false)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = INTERVAL
		refresh()


## Esconde o que está acima do jogador e mostra o que ele deixou.
func refresh() -> void:
	var index := StructureRules.build_index(get_tree())
	var cell := StructureRules.cell_of(player.global_position)
	var level := _find_cut_level(index, cell, player.global_position.y)
	var state := Vector4i(cell.x, cell.y, level, StructureRules.revision)
	if state == _last:
		return
	_last = state
	var wanted: Dictionary[Structure, bool] = {}
	if level >= 0:
		_collect_above(index, cell, level, wanted)
	for piece in _hidden:
		if is_instance_valid(piece) and not wanted.has(piece):
			piece.set_cutaway(false)
	for piece: Structure in wanted:
		piece.set_cutaway(true)
	_hidden.assign(wanted.keys())


## O andar do teto mais baixo sobre a cabeça nesta célula (-1 = nenhum).
func _find_cut_level(index: StructureRules.Index, cell: Vector2i, feet_y: float) -> int:
	for level in index.top_level + 1:
		var roof: Structure = index.roofs.get(StructureRules.cell_key(cell, level))
		if roof != null and roof.base_y + StructureRules.WALL_HEIGHT > feet_y + HEAD:
			return level
	return -1


## Junta os tetos ligados pelos lados (no andar `level`) e o que há acima das mesmas células.
func _collect_above(
	index: StructureRules.Index, start: Vector2i, level: int, found: Dictionary[Structure, bool]
) -> void:
	var visited: Dictionary[Vector2i, bool] = {start: true}
	var pending: Array[Vector2i] = [start]
	while not pending.is_empty():
		var cell: Vector2i = pending.pop_back()
		found[index.roofs[StructureRules.cell_key(cell, level)]] = true
		for above in range(level + 1, index.top_level + 1):
			var key := StructureRules.cell_key(cell, above)
			_add(found, index.roofs.get(key))
			_add(found, index.stair_cells.get(key))
			for edge in StructureRules.cell_edges(cell):
				_add(found, index.edges.get(StructureRules.edge_key(edge, above)))
				_add(found, index.fences.get(StructureRules.edge_key(edge, above)))
			for corner in StructureRules.cell_corners(cell):
				_add(found, index.columns.get(StructureRules.cell_key(corner, above)))
		for neighbor in StructureRules.cell_neighbors(cell):
			if index.roofs.has(StructureRules.cell_key(neighbor, level)) and not visited.has(neighbor):
				visited[neighbor] = true
				pending.append(neighbor)


func _add(found: Dictionary[Structure, bool], piece: Structure) -> void:
	if piece != null:
		found[piece] = true
