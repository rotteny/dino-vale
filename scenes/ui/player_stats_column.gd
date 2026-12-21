class_name PlayerStatsColumn
extends VBoxContainer
## Coluna de atributos do jogador no inventário: título e uma linha "nome ... valor" por
## atributo. As linhas vêm de dados (`set_rows`), então atributo novo (nível, XP, pontos,
## fome, sede, peso) é só mais um item da lista que o dono da coluna monta; nada aqui os conhece.

const VALUE_COLOR: Color = Color(0.95, 0.95, 0.95)
const NAME_COLOR: Color = Color(0.6, 0.62, 0.65)
const FONT_SIZE: int = 14
const COLUMN_WIDTH: float = 170.0

var _title: Label
var _grid: GridContainer


func _init() -> void:
	custom_minimum_size.x = COLUMN_WIDTH
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 8)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 20)
	_title.text = "PLAYER_STATS_TITLE"
	add_child(_title)
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 6)
	add_child(_grid)


## Uma linha por item: {"name": chave de tradução, "value": texto já formatado}. Reaproveita os
## rótulos e só troca o texto que mudou; cresce ou encolhe conforme a lista.
func set_rows(rows: Array[Dictionary]) -> void:
	while _grid.get_child_count() > rows.size() * 2:
		var extra := _grid.get_child(_grid.get_child_count() - 1)
		_grid.remove_child(extra)
		extra.queue_free()
	while _grid.get_child_count() < rows.size() * 2:
		_grid.add_child(_make_label(NAME_COLOR))
		_grid.add_child(_make_label(VALUE_COLOR))
	for i in rows.size():
		(_grid.get_child(i * 2) as Label).text = tr(rows[i]["name"])
		(_grid.get_child(i * 2 + 1) as Label).text = str(rows[i]["value"])


## Texto de cada linha como "nome: valor" (para os testes).
func get_row_texts() -> PackedStringArray:
	var texts := PackedStringArray()
	for i in _grid.get_child_count() / 2:
		texts.append("%s: %s" % [(_grid.get_child(i * 2) as Label).text, (_grid.get_child(i * 2 + 1) as Label).text])
	return texts


## As linhas de hoje, só com o que o jogador tem de fato: Vida e Vigor (atual / máximo) e a
## proteção da roupa vestida. Pura: recebe os nós e devolve dados.
static func build_rows(health: Health, stamina: Stamina, equipment: Equipment) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if health != null:
		rows.append({"name": "ATTR_HEALTH", "value": "%d / %d" % [roundi(health.get_health()), roundi(health.max_health)]})
	if stamina != null:
		rows.append({"name": "ATTR_STAMINA", "value": "%d / %d" % [roundi(stamina.get_stamina()), roundi(stamina.max_stamina)]})
	if equipment != null:
		rows.append({"name": "PLAYER_STAT_ARMOR", "value": "%d%%" % roundi(equipment.get_armor_reduction() * 100.0)})
	return rows


func _make_label(color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	label.add_theme_color_override("font_color", color)
	return label
