class_name ActivityLog
extends VBoxContainer
## Log de atividades do personagem, no canto inferior esquerdo, acima da barra de vida.
##
## Mostra as últimas linhas (a mais nova embaixo). Cada linha some com fade depois de
## alguns segundos. Fundo translúcido, texto pequeno com contorno e sem capturar o mouse.
## Quem alimenta o log é o HUD: `push` para um texto e `push_amount` para "+3 Madeira".
## Ganhos seguidos do mesmo item dentro de MERGE_WINDOW viram uma linha só.
##
## Também é o chat: `push_chat` mostra "Nome: texto" com uma cor por jogador e, com
## `begin_typing`, a caixa fica opaca, mostra as últimas MAX_HISTORY linhas com rolagem e
## ganha a linha de digitação. Quem decide se pode abrir é o HUD; aqui só há tela e texto.

## A digitação abriu (true) ou fechou (false). O HUD trava e solta o jogador.
signal typing_changed(is_typing: bool)
## O jogador apertou Enter com texto. A caixa já fechou quando o sinal sai.
signal message_submitted(text: String)

## Quantas linhas aparecem ao mesmo tempo.
const MAX_LINES: int = 6
## Quantas linhas ficam guardadas para a rolagem enquanto se digita.
const MAX_HISTORY: int = 50
## Segundos até a linha começar a sumir, e duração do fade.
const LIFE_SECONDS: float = 6.0
const FADE_SECONDS: float = 0.8
## Linhas iguais que chegam dentro deste tempo se juntam.
const MERGE_WINDOW: float = 2.0
const FONT_SIZE: int = 12
const BOX_WIDTH: float = 320.0
## Altura da área de rolagem enquanto se digita.
const HISTORY_HEIGHT: float = 170.0
## Opacidade do fundo: parado (some junto com as linhas) e digitando.
const IDLE_BACKDROP_ALPHA: float = 0.32
const TYPING_BACKDROP_ALPHA: float = 0.92

## Cor de cada tipo. Tipo desconhecido usa a de "info".
const KIND_COLORS: Dictionary[StringName, Color] = {
	&"gain": Color(0.85, 0.97, 0.82),
	&"craft": Color(0.8, 0.9, 1.0),
	&"info": Color(0.92, 0.92, 0.92),
	&"warn": Color(1.0, 0.86, 0.4),
	&"system": Color(0.7, 0.78, 0.9),
}


class Line extends RefCounted:
	var label: Label
	var age: float = 0.0
	## Chave de junção ("gain:1:Madeira"); vazia = junta só se o texto for igual.
	var key: String = ""
	var amount: int = 0
	## Registro desta linha no histórico ("text", "color" e, com a digitação aberta, "view").
	var entry: Dictionary = {}


var _lines: Array[Line] = []
var _history: Array[Dictionary] = []
var _typing: bool = false
var _backdrop_alpha: float = 0.0
var _scroll: ScrollContainer
var _history_box: VBoxContainer
var _edit: LineEdit
var _follow_end: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_END
	add_theme_constant_override("separation", -1)
	# Canto inferior esquerdo, logo acima da barra de vida; cresce para cima.
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = 24.0
	offset_right = 24.0 + BOX_WIDTH
	offset_bottom = -84.0  # acima das barras de fome e sede
	offset_top = -84.0
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	_build_typing_parts()


## Área de rolagem do histórico e linha de digitação, escondidas até o T.
## As linhas flutuantes entram sempre entre as duas.
func _build_typing_parts() -> void:
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.custom_minimum_size = Vector2(BOX_WIDTH, HISTORY_HEIGHT)
	_scroll.visible = false
	_history_box = VBoxContainer.new()
	_history_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_history_box.add_theme_constant_override("separation", 1)
	_scroll.add_child(_history_box)
	add_child(_scroll)
	_scroll.get_v_scroll_bar().changed.connect(_on_scroll_range_changed)
	_edit = LineEdit.new()
	_edit.max_length = ChatRules.MAX_LENGTH
	_edit.placeholder_text = tr("CHAT_PLACEHOLDER")
	_edit.visible = false
	_edit.text_submitted.connect(_on_text_submitted)
	add_child(_edit)


func _process(delta: float) -> void:
	tick(delta)


## Avança o relógio das linhas (público para os testes). Digitando, as linhas
## flutuantes ficam escondidas e o tempo delas para.
func tick(delta: float) -> void:
	if _typing:
		return
	var brightest := 0.0
	for line in _lines.duplicate():
		line.age += delta
		if line.age >= LIFE_SECONDS + FADE_SECONDS:
			_remove(line)
		elif line.age > LIFE_SECONDS:
			line.label.modulate.a = 1.0 - (line.age - LIFE_SECONDS) / FADE_SECONDS
			brightest = maxf(brightest, line.label.modulate.a)
		else:
			brightest = 1.0
	_set_backdrop_alpha(IDLE_BACKDROP_ALPHA * brightest)


## Uma linha de texto. A mesma linha repetida logo em seguida só renova o tempo.
func push(text: String, kind: StringName = &"info") -> void:
	var newest := _get_newest()
	if newest and newest.key.is_empty() and newest.label.text == text and newest.age <= MERGE_WINDOW:
		_refresh(newest)
		return
	_add(text, _kind_color(kind), Line.new())


## Uma quantidade de um item ("+3 Madeira", "-1 Carne"). Mudanças seguidas do mesmo
## item e do mesmo sinal, dentro de MERGE_WINDOW, somam numa linha só.
## `prefix` abre a linha ("Stego: +3 Madeira") e entra na chave: dinos diferentes não se juntam.
func push_amount(item_name: String, delta: int, kind: StringName = &"gain", prefix: String = "") -> void:
	if delta == 0:
		return
	var key := "%s:%d:%s%s" % [kind, signi(delta), prefix, item_name]
	var newest := _get_newest()
	if newest and newest.key == key and newest.age <= MERGE_WINDOW:
		newest.amount += delta
		_set_text(newest, prefix + _format_amount(newest.amount, item_name))
		_refresh(newest)
		return
	var line := Line.new()
	line.key = key
	line.amount = delta
	_add(prefix + _format_amount(delta, item_name), _kind_color(kind), line)


## Mensagem de um jogador: "Nome: texto", na cor daquele jogador. Nunca se junta a outra.
func push_chat(author: String, text: String) -> void:
	_add("%s: %s" % [author, text], color_for_player(author), Line.new())


## Cor fixa de um jogador, a mesma em todos os computadores (sai do hash do nome).
static func color_for_player(player_name: String) -> Color:
	var hue := float(player_name.hash() % 360) / 360.0
	return Color.from_hsv(hue, 0.45, 1.0)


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


## Os textos do histórico (as últimas MAX_HISTORY linhas), da mais antiga para a mais nova.
func get_history_texts() -> PackedStringArray:
	var texts := PackedStringArray()
	for entry in _history:
		texts.append(entry["text"])
	return texts


func is_typing() -> bool:
	return _typing


## A linha de digitação (para os testes).
func get_edit() -> LineEdit:
	return _edit


## Opacidade atual do fundo (0 a 1), para os testes.
func get_backdrop_alpha() -> float:
	return _backdrop_alpha


## Abre a digitação: caixa opaca com o histórico e o foco na linha de texto.
func begin_typing() -> void:
	if _typing:
		return
	_typing = true
	for line in _lines:
		line.label.visible = false
	_rebuild_history_view()
	_scroll.visible = true
	_edit.text = ""
	_edit.visible = true
	_edit.grab_focus()
	_set_backdrop_alpha(TYPING_BACKDROP_ALPHA)
	typing_changed.emit(true)


## Fecha a digitação sem mandar nada.
func cancel_typing() -> void:
	if not _typing:
		return
	_typing = false
	_edit.release_focus()
	_edit.visible = false
	_edit.text = ""
	_scroll.visible = false
	for entry in _history:
		entry.erase("view")
	for child in _history_box.get_children():
		child.queue_free()
	for line in _lines:
		line.label.visible = true
	_set_backdrop_alpha(IDLE_BACKDROP_ALPHA)
	typing_changed.emit(false)


## Apaga todas as linhas.
func clear() -> void:
	for line in _lines.duplicate():
		_remove(line)
	_history.clear()
	if _typing:
		_rebuild_history_view()


## Esc e o "t" repetido da tecla segurada chegam aqui antes de qualquer outro nó: o Esc
## fecha só a digitação (a pausa não vê o toque) e o eco do T não entra no campo.
func _input(event: InputEvent) -> void:
	if not _typing:
		return
	if event.is_action_pressed(&"ui_cancel"):
		cancel_typing()
		get_viewport().set_input_as_handled()
	elif event.is_echo() and event.is_action(&"chat") and _edit.text.is_empty():
		get_viewport().set_input_as_handled()


func _draw() -> void:
	if _backdrop_alpha <= 0.0:
		return
	draw_rect(Rect2(Vector2(-6.0, -4.0), size + Vector2(12.0, 8.0)), Color(0.0, 0.0, 0.0, _backdrop_alpha))


func _on_text_submitted(text: String) -> void:
	var clean := text.strip_edges()
	cancel_typing()
	if not clean.is_empty():
		message_submitted.emit(clean)


func _set_backdrop_alpha(alpha: float) -> void:
	if is_equal_approx(alpha, _backdrop_alpha):
		return
	_backdrop_alpha = alpha
	queue_redraw()


func _kind_color(kind: StringName) -> Color:
	return KIND_COLORS.get(kind, KIND_COLORS[&"info"])


func _refresh(line: Line) -> void:
	line.age = 0.0
	line.label.modulate.a = 1.0


func _set_text(line: Line, text: String) -> void:
	line.label.text = text
	line.entry["text"] = text
	var view := line.entry.get("view") as Label
	if is_instance_valid(view):
		view.text = text


func _format_amount(amount: int, item_name: String) -> String:
	return ("+%d %s" if amount > 0 else "%d %s") % [amount, item_name]


func _get_newest() -> Line:
	return _lines.back() if not _lines.is_empty() else null


func _add(text: String, color: Color, line: Line) -> void:
	var label := _make_label(text, color)
	label.visible = not _typing
	line.label = label
	line.entry = {"text": text, "color": color}
	_lines.append(line)
	add_child(label)
	# Antes da linha de digitação, que é sempre a última.
	move_child(label, get_child_count() - 2)
	_history.append(line.entry)
	if _typing:
		_append_history_view(line.entry)
	while _history.size() > MAX_HISTORY:
		_drop_oldest_history()
	while _lines.size() > MAX_LINES:
		_remove(_lines[0])
	if not _typing and _backdrop_alpha < IDLE_BACKDROP_ALPHA:
		_set_backdrop_alpha(IDLE_BACKDROP_ALPHA)


func _make_label(text: String, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = BOX_WIDTH
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	label.add_theme_constant_override("outline_size", 3)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	return label


func _remove(line: Line) -> void:
	_lines.erase(line)
	remove_child(line.label)
	line.label.queue_free()


func _drop_oldest_history() -> void:
	var entry := _history.pop_front() as Dictionary
	var view := entry.get("view") as Label
	if is_instance_valid(view):
		view.queue_free()


func _rebuild_history_view() -> void:
	for child in _history_box.get_children():
		_history_box.remove_child(child)
		child.queue_free()
	for entry in _history:
		_append_history_view(entry)
	_follow_end = true


func _append_history_view(entry: Dictionary) -> void:
	var bar := _scroll.get_v_scroll_bar()
	# Quem rolou para cima para reler não é puxado de volta para o fim.
	if bar.value + bar.page >= bar.max_value - 4.0:
		_follow_end = true
	var label := _make_label(entry["text"], entry["color"])
	_history_box.add_child(label)
	entry["view"] = label


func _on_scroll_range_changed() -> void:
	if _follow_end:
		var bar := _scroll.get_v_scroll_bar()
		bar.value = bar.max_value
		_follow_end = false
