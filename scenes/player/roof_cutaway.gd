class_name RoofCutaway
extends Node
## Esconde (só neste computador) o teto de palha em que o jogador está por baixo.
##
## A câmera em terceira pessoa pode subir acima do abrigo, e o teto fechado taparia
## o jogador. Todos os tetos ligados ao da célula do jogador somem enquanto ele
## estiver ali; ao sair, voltam. É só visual: a colisão e a grade não mudam.

## Segundos entre uma conferência e a próxima.
const INTERVAL: float = 0.15

@export var player: Player

var _hidden: Array[Structure] = []
var _wait: float = 0.0


func _ready() -> void:
	if not player.is_multiplayer_authority() or not player.show_avatar:
		set_process(false)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = INTERVAL
		refresh()


## Esconde os tetos ligados ao que está sobre o jogador e mostra os que ele deixou.
func refresh() -> void:
	var index := StructureRules.build_index(get_tree())
	var wanted := _find_connected_roofs(index, StructureRules.cell_of(player.global_position))
	for piece in _hidden:
		if is_instance_valid(piece) and not wanted.has(piece):
			piece.set_cutaway(false)
	for piece in wanted:
		piece.set_cutaway(true)
	_hidden = wanted


## Os tetos ligados pelos lados ao da célula (vazio se não há teto sobre o jogador).
func _find_connected_roofs(index: StructureRules.Index, start: Vector2i) -> Array[Structure]:
	var found: Array[Structure] = []
	if not index.roofs.has(start):
		return found
	var visited: Dictionary[Vector2i, bool] = {start: true}
	var pending: Array[Vector2i] = [start]
	while not pending.is_empty():
		var cell: Vector2i = pending.pop_back()
		found.append(index.roofs[cell])
		for neighbor in StructureRules.cell_neighbors(cell):
			if index.roofs.has(neighbor) and not visited.has(neighbor):
				visited[neighbor] = true
				pending.append(neighbor)
	return found
