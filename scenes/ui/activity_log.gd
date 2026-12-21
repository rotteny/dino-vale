class_name ActivityLog
extends VBoxContainer
## Log de atividades do personagem, no canto inferior esquerdo, acima da barra de vida.
##
## Mostra as últimas linhas (a mais nova embaixo). Cada linha some com fade depois de
## alguns segundos. Fundo transparente, texto pequeno com contorno e sem capturar o mouse.
## Quem alimenta o log é o HUD: `push` para um texto e `push_amount` para "+3 Madeira".
## Ganhos seguidos do mesmo item dentro de MERGE_WINDOW viram uma linha só.

## Quantas linhas aparecem ao mesmo tempo.
const MAX_LINES: int = 6
## Segundos até a linha começar a sumir, e duração do fade.
const LIFE_SECONDS: float = 6.0
const FADE_SECONDS: float = 0.8
## Linhas iguais que chegam dentro deste tempo se juntam.
const MERGE_WINDOW: float = 2.0
const FONT_SIZE: int = 12

## Cor de cada tipo. Tipo desconhecido usa a de "info".
const KIND_COLORS: Dictionary[StringName, Color] = {
	&"gain": Color(0.85, 0.97, 0.82),
	&"craft": Color(0.8, 0.9, 1.0),
	&"info": Color(0.92, 0.92, 0.92),
	&"warn": Color(1.0, 0.86, 0.4),
}


class Line extends RefCounted:
	var label: Label
	var age: float = 0.0
	## Chave de junção ("gain:1:Madeira"); vazia = junta só se o texto for igual.
	var key: String = ""
	var amount: int = 0


var _lines: Array[Line] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_END
	add_theme_constant_override("separation", -1)
	# Canto inferior esquerdo, logo acima da barra de vida; cresce para cima.
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = 24.0
	offset_right = 344.0
	offset_bottom = -72.0
	offset_top = -72.0
	grow_vertical = Control.GROW_DIRECTION_BEGIN


func _process(delta: float) -> void:
	tick(delta)


## Avança o relógio das linhas (público para os testes).
func tick(delta: float) -> void:
	for line in _lines.duplicate():
		line.age += delta
		if line.age >= LIFE_SECONDS + FADE_SECONDS:
			_remove(line)
		elif line.age > LIFE_SECONDS:
			line.label.modulate.a = 1.0 - (line.age - LIFE_SECONDS) / FADE_SECONDS


## Uma linha de texto. A mesma linha repetida logo em seguida só renova o tempo.
func push(text: String, kind: StringName = &"info") -> void:
	var newest := _get_newest()
	if newest and newest.key.is_empty() and newest.label.text == text and newest.age <= MERGE_WINDOW:
		_refresh(newest)
		return
	_add(text, kind, Line.new())


## Uma quantidade de um item ("+3 Madeira", "-1 Carne"). Mudanças seguidas do mesmo
## item e do mesmo sinal, dentro de MERGE_WINDOW, somam numa linha só.
func push_amount(item_name: String, delta: int, kind: StringName = &"gain") -> void:
	if delta == 0:
		return
	var key := "%s:%d:%s" % [kind, signi(delta), item_name]
	var newest := _get_newest()
	if newest and newest.key == key and newest.age <= MERGE_WINDOW:
		newest.amount += delta
		newest.label.text = _format_amount(newest.amount, item_name)
		_refresh(newest)
		return
	var line := Line.new()
	line.key = key
	line.amount = delta
	_add(_format_amount(delta, item_name), kind, line)


func get_line_count() -> int:
	return _lines.size()


## Os textos das linhas, da mais antiga para a mais nova.
func get_texts() -> PackedStringArray:
	var texts := PackedStringArray()
	for line in _lines:
		texts.append(line.label.text)
	return texts


func get_line_label(index: int) -> Label:
	return _lines[index].label


func _refresh(line: Line) -> void:
	line.age = 0.0
	line.label.modulate.a = 1.0


func _format_amount(amount: int, item_name: String) -> String:
	return ("+%d %s" if amount > 0 else "%d %s") % [amount, item_name]


func _get_newest() -> Line:
	return _lines.back() if not _lines.is_empty() else null


func _add(text: String, kind: StringName, line: Line) -> void:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	label.add_theme_color_override("font_color", KIND_COLORS.get(kind, KIND_COLORS[&"info"]))
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	label.add_theme_constant_override("outline_size", 3)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	line.label = label
	_lines.append(line)
	add_child(label)
	while _lines.size() > MAX_LINES:
		_remove(_lines[0])


func _remove(line: Line) -> void:
	_lines.erase(line)
	remove_child(line.label)
	line.label.queue_free()


## Apaga todas as linhas.
func clear() -> void:
	for line in _lines.duplicate():
		_remove(line)
