class_name HeatGrid
extends RefCounted
## Índice das fontes de calor acesas, por célula do chão. Cada fonte é anotada em todas as células
## que o alcance dela toca, então a consulta lê uma célula só, sem varrer o resto do mapa e sem
## teto de quantidade. Não sabe de nós: quem cuida das fontes é o HeatSource.

## Lado da célula, em metros.
const CELL_SIZE: float = 8.0


class Entry extends RefCounted:
	var position: Vector3
	var intensity: float
	var reach: float
	## Células em que está anotada (x, z), com as duas pontas incluídas.
	var from: Vector2i
	var to: Vector2i


var _entries: Dictionary[int, Entry] = {}
## Célula -> {Entry: true}. Dicionário para tirar uma fonte sem procurar na lista.
var _cells: Dictionary[Vector2i, Dictionary] = {}


## Anota ou atualiza a fonte `key`. Sem calor ou sem alcance, ela sai do índice.
func put(key: int, at: Vector3, intensity: float, reach: float) -> void:
	if not (at.is_finite() and is_finite(intensity) and is_finite(reach)) or intensity == 0.0 or reach <= 0.0:
		remove(key)
		return
	var from := cell_of(at - Vector3(reach, 0.0, reach))
	var to := cell_of(at + Vector3(reach, 0.0, reach))
	var entry: Entry = _entries.get(key)
	if entry == null:
		entry = Entry.new()
		_entries[key] = entry
		_add_to_cells(entry, from, to)
	elif entry.from != from or entry.to != to:
		# Tocha andando: só mexe nas células quando o retângulo muda.
		_remove_from_cells(entry)
		_add_to_cells(entry, from, to)
	entry.position = at
	entry.intensity = intensity
	entry.reach = reach


func remove(key: int) -> void:
	var entry: Entry = _entries.get(key)
	if entry == null:
		return
	_remove_from_cells(entry)
	_entries.erase(key)


## Fontes que podem chegar ao ponto. Vêm também algumas de fora do alcance: meça a distância.
## Devolve o próprio conjunto da célula (percorra, não altere): consulta sem copiar lista.
func get_near(point: Vector3) -> Dictionary:
	return _cells.get(cell_of(point), {})


func size() -> int:
	return _entries.size()


static func cell_of(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / CELL_SIZE), floori(at.z / CELL_SIZE))


func _add_to_cells(entry: Entry, from: Vector2i, to: Vector2i) -> void:
	entry.from = from
	entry.to = to
	for x in range(from.x, to.x + 1):
		for z in range(from.y, to.y + 1):
			_cells.get_or_add(Vector2i(x, z), {})[entry] = true


func _remove_from_cells(entry: Entry) -> void:
	for x in range(entry.from.x, entry.to.x + 1):
		for z in range(entry.from.y, entry.to.y + 1):
			var at := Vector2i(x, z)
			var cell: Dictionary = _cells.get(at, {})
			cell.erase(entry)
			if cell.is_empty():
				_cells.erase(at)
