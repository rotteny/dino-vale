class_name ActivityLog
extends VBoxContainer
## Registro de atividades e chat, no canto inferior esquerdo.
##
## Parado (tela limpa): as últimas linhas, discretas, cada uma some com fade depois de alguns
## segundos. Com `begin_typing` (T ou Enter, decidido pelo HUD): o painel de couro com as abas
## Todos / Chat / Eventos, o histórico com rolagem e hora, e a linha de digitação.
##
## Quem alimenta é o HUD: `push` para um texto, `push_amount` para "+3 Madeira" (ganhos seguidos
## do mesmo item dentro de MERGE_WINDOW viram uma linha) e `push_chat` para "Nome: texto".
## Chat vai na aba Chat; tudo o mais é evento (aba Eventos). Esta classe só mostra: o texto
## digitado sai por `message_submitted` e só volta pelo host (ChatRelay), nunca é ecoado aqui.

## A digitação abriu (true) ou fechou (false). O HUD trava e solta o jogador.
signal typing_changed(is_typing: bool)
## O jogador apertou Enter com texto. A caixa já fechou quando o sinal sai.
signal message_submitted(text: String)

enum Tab { ALL, CHAT, EVENTS }

## Quantas linhas aparecem ao mesmo tempo, parado.
const MAX_LINES: int = 6
## Quantos registros ficam guardados para a rolagem.
const MAX_HISTORY: int = 160
## Segundos até a linha começar a sumir, e duração do fade.
const LIFE_SECONDS: float = 6.0
const FADE_SECONDS: float = 0.8
## Linhas iguais que chegam dentro deste tempo se juntam.
const MERGE_WINDOW: float = 2.0
## Medidas da referência 1600x900 (o painel de couro é uma imagem de 432x216).
const PANEL_SIZE: Vector2 = Vector2(432.0, 216.0)
const FLOAT_FONT_SIZE: int = 14
## Largura das linhas flutuantes (parado): mais estreita que o painel, para não tocar o bloco central.
const FLOAT_WIDTH: float = 392.0
const HISTORY_FONT_SIZE: int = 14
const HISTORY_RECT: Rect2 = Rect2(20.0, 39.0, 392.0, 134.0)
const EDIT_RECT: Rect2 = Rect2(23.0, 182.0, 318.0, 28.0)
## Opacidade do fundo das linhas flutuantes (some junto com elas).
const IDLE_BACKDROP_ALPHA: float = 0.32
const PALE_COLOR: Color = Color("e2dece")
const GOLD_COLOR: Color = Color("f3d8a5")
const MUTED_COLOR: Color = Color("c6bbab")
const BACKGROUND: Texture2D = preload("res://assets/ui/hud/chat_couro.png")

## Cor de cada tipo. Tipo desconhecido usa a de "info".
const KIND_COLORS: Dictionary[StringName, Color] = {
	&"gain": Color("d6e6c4"),
	&"craft": Color("c4dcf0"),
	&"info": Color("e2dece"),
	&"warn": Color("f0d27a"),
	&"system": Color("b4c2dc"),
}
## Abas: filtro, chave de tradução, posição x e largura (referência) e largura do sublinhado.
const TABS: Array[Dictionary] = [
	{"tab": Tab.ALL, "key": "CHAT_TAB_ALL", "x": 22.0, "width": 58.0, "line": 47.0},
	{"tab": Tab.CHAT, "key": "CHAT_TAB_CHAT", "x": 96.0, "width": 48.0, "line": 33.0},
	{"tab": Tab.EVENTS, "key": "CHAT_TAB_EVENTS", "x": 155.0, "width": 74.0, "line": 57.0},
]


class Line extends RefCounted:
	var label: Label
	var age: float = 0.0
	## Chave de junção ("gain:1:Madeira"); vazia = junta só se o texto for igual.
	var key: String = ""
	var amount: int = 0
	## Registro desta linha no histórico ("text", "color", "chat", "time" e, digitando, "view").
	var entry: Dictionary = {}


var _lines: Array[Line] = []
var _history: Array[Dictionary] = []
var _typing: bool = false
var _tab: Tab = Tab.ALL
var _backdrop_alpha: float = 0.0
var _panel: Control
var _scroll: ScrollContainer
var _history_box: VBoxContainer
var _edit: LineEdit
var _tab_buttons: Dictionary[int, Button] = {}
var _tab_line: ColorRect
var _follow_end: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_END
	add_theme_constant_override("separation", -1)
	# Canto inferior esquerdo; cresce para cima.
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = HudStyle.px(18.0)
	offset_right = HudStyle.px(18.0) + get_box_width()
	offset_bottom = -HudStyle.px(18.0)
	offset_top = -HudStyle.px(18.0)
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	_build_panel()


## Largura das linhas flutuantes, parado.
static func get_box_width() -> float:
	return HudStyle.px(FLOAT_WIDTH)


## O painel de couro: fundo, abas, histórico com rolagem e a linha de digitação.
## Escondido até a digitação abrir; as linhas flutuantes ficam entre o início e ele.
func _build_panel() -> void:
	_panel = Control.new()
	_panel.custom_minimum_size = _scaled(PANEL_SIZE)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.visible = false
	add_child(_panel)
	var background := TextureRect.new()
	background.texture = BACKGROUND
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_SCALE
	background.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(background)
	_build_tabs()
	_build_history()
	_build_edit()
	_select_tab(Tab.ALL)


func _build_tabs() -> void:
	var empty := StyleBoxEmpty.new()
	for data in TABS:
		var button := Button.new()
		button.text = tr(data["key"])
		button.position = Vector2(HudStyle.px(data["x"]), HudStyle.px(7.0))
		button.size = Vector2(HudStyle.px(data["width"]), HudStyle.px(22.0))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for style in ["normal", "hover", "pressed", "focus"]:
			button.add_theme_stylebox_override(style, empty)
		button.add_theme_font_size_override("font_size", HudStyle.font_size(13))
		button.add_theme_color_override("font_hover_color", GOLD_COLOR)
		button.add_theme_color_override("font_pressed_color", GOLD_COLOR)
		button.pressed.connect(_select_tab.bind(data["tab"]))
		_tab_buttons[data["tab"]] = button
		_panel.add_child(button)
	_tab_line = ColorRect.new()
	_tab_line.color = Color("d9c394")
	_tab_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_tab_line)


func _build_history() -> void:
	_scroll = ScrollContainer.new()
	_scroll.position = _history_origin()
	_scroll.size = _scaled(HISTORY_RECT.size)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(_scroll)
	_history_box = VBoxContainer.new()
	_history_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_history_box.add_theme_constant_override("separation", 2)
	_scroll.add_child(_history_box)
	var bar := _scroll.get_v_scroll_bar()
	bar.custom_minimum_size.x = 6.0
	bar.add_theme_stylebox_override("scroll", StyleBoxEmpty.new())
	var knob := StyleBoxFlat.new()
	knob.bg_color = Color("ac967b70")
	for style in ["grabber", "grabber_highlight", "grabber_pressed"]:
		bar.add_theme_stylebox_override(style, knob)
	bar.changed.connect(_on_scroll_range_changed)


func _build_edit() -> void:
	_edit = LineEdit.new()
	_edit.position = _scaled(EDIT_RECT.position)
	_edit.size = _scaled(EDIT_RECT.size)
	_edit.max_length = ChatRules.MAX_LENGTH
	_edit.placeholder_text = tr("CHAT_PLACEHOLDER")
	_edit.add_theme_font_size_override("font_size", HudStyle.font_size(13))
	_edit.add_theme_color_override("font_color", PALE_COLOR)
	_edit.add_theme_color_override("font_placeholder_color", Color("d2c8b7"))
	_edit.add_theme_color_override("caret_color", GOLD_COLOR)
	_edit.add_theme_color_override("selection_color", Color("74654b"))
	var plain := StyleBoxEmpty.new()
	plain.content_margin_left = 3.0
	plain.content_margin_right = 3.0
	_edit.add_theme_stylebox_override("normal", plain)
	_edit.add_theme_stylebox_override("focus", plain)
	_edit.text_submitted.connect(_on_text_submitted)
	_panel.add_child(_edit)
	var hint := HudStyle.make_label(12, HORIZONTAL_ALIGNMENT_RIGHT)
	hint.text = tr("CHAT_ENTER_HINT")
	hint.modulate = Color(1.0, 0.92, 0.75, 0.8)
	hint.position = _scaled(Vector2(EDIT_RECT.end.x + 4.0, EDIT_RECT.position.y))
	hint.size = _scaled(Vector2(70.0, EDIT_RECT.size.y))
	_panel.add_child(hint)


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


## Uma linha de texto (evento). A mesma linha repetida logo em seguida só renova o tempo.
func push(text: String, kind: StringName = &"info") -> void:
	var newest := _get_newest()
	if newest and newest.key.is_empty() and newest.label.text == text and newest.age <= MERGE_WINDOW:
		_refresh(newest)
		return
	_add(text, _kind_color(kind), Line.new(), false)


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
	_add(prefix + _format_amount(delta, item_name), _kind_color(kind), line, false)


## Mensagem de um jogador: "Nome: texto", na cor daquele jogador. Nunca se junta a outra.
## Só chega aqui depois que o host aceitou e devolveu (ChatRelay.message_received).
func push_chat(author: String, text: String) -> void:
	_add("%s: %s" % [author, text], color_for_player(author), Line.new(), true)


## Cor fixa de um jogador, a mesma em todos os computadores (sai do hash do nome).
static func color_for_player(player_name: String) -> Color:
	var hue := float(player_name.hash() % 360) / 360.0
	return Color.from_hsv(hue, 0.45, 1.0)


func get_line_count() -> int:
	return _lines.size()


## Os textos das linhas flutuantes, da mais antiga para a mais nova.
func get_texts() -> PackedStringArray:
	var texts := PackedStringArray()
	for line in _lines:
		texts.append(line.label.text)
	return texts


func get_line_label(index: int) -> Label:
	return _lines[index].label


## Os textos do histórico inteiro (até MAX_HISTORY), da mais antiga para a mais nova.
func get_history_texts() -> PackedStringArray:
	var texts := PackedStringArray()
	for entry in _history:
		texts.append(entry["text"])
	return texts


## Os textos que a aba atual mostra no histórico.
func get_visible_history_texts() -> PackedStringArray:
	var texts := PackedStringArray()
	for entry in _history:
		if _matches_tab(entry):
			texts.append(entry["text"])
	return texts


func is_typing() -> bool:
	return _typing


## A linha de digitação (para os testes).
func get_edit() -> LineEdit:
	return _edit


func get_panel() -> Control:
	return _panel


func get_scroll() -> ScrollContainer:
	return _scroll


func get_tab() -> Tab:
	return _tab


func get_tab_button(tab: Tab) -> Button:
	return _tab_buttons[tab]


## Opacidade atual do fundo das linhas flutuantes (0 a 1), para os testes.
func get_backdrop_alpha() -> float:
	return _backdrop_alpha


## Troca a aba do painel (Todos, Chat ou Eventos).
func select_tab(tab: Tab) -> void:
	_select_tab(tab)


## Abre a digitação: painel de couro com o histórico e o foco na linha de texto.
func begin_typing() -> void:
	if _typing:
		return
	_typing = true
	for line in _lines:
		line.label.visible = false
	_rebuild_history_view()
	_panel.visible = true
	_edit.text = ""
	_edit.grab_focus()
	_set_backdrop_alpha(0.0)
	typing_changed.emit(true)


## Fecha a digitação sem mandar nada.
func cancel_typing() -> void:
	if not _typing:
		return
	_typing = false
	_edit.release_focus()
	_edit.text = ""
	_panel.visible = false
	for entry in _history:
		entry.erase("view")
	for child in _history_box.get_children():
		_history_box.remove_child(child)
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


## Esc e o eco da tecla segurada chegam aqui antes de qualquer outro nó: o Esc fecha só a
## digitação (a pausa não vê o toque) e o eco do T não entra no campo.
func _input(event: InputEvent) -> void:
	if not _typing:
		return
	if event.is_action_pressed(&"ui_cancel"):
		cancel_typing()
		get_viewport().set_input_as_handled()
	elif event.is_echo() and event.is_action(&"chat") and _edit.text.is_empty():
		get_viewport().set_input_as_handled()


func _draw() -> void:
	if _backdrop_alpha <= 0.0 or _typing:
		return
	draw_rect(Rect2(Vector2(-6.0, -4.0), size + Vector2(12.0, 8.0)), Color(0.0, 0.0, 0.0, _backdrop_alpha))


func _on_text_submitted(text: String) -> void:
	var clean := text.strip_edges()
	cancel_typing()
	if not clean.is_empty():
		message_submitted.emit(clean)


func _select_tab(tab: Tab) -> void:
	_tab = tab
	for data in TABS:
		var button := _tab_buttons[data["tab"]]
		button.add_theme_color_override("font_color", GOLD_COLOR if data["tab"] == tab else Color("d1c9b8"))
		if data["tab"] == tab:
			_tab_line.position = Vector2(HudStyle.px(data["x"]), HudStyle.px(30.0))
			_tab_line.size = Vector2(HudStyle.px(data["line"]), maxf(HudStyle.px(1.5), 1.0))
	for entry in _history:
		var view := entry.get("view") as Label
		if is_instance_valid(view):
			view.visible = _matches_tab(entry)
	_follow_end = true


func _matches_tab(entry: Dictionary) -> bool:
	match _tab:
		Tab.CHAT:
			return entry["chat"]
		Tab.EVENTS:
			return not entry["chat"]
	return true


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
		view.text = _history_text(line.entry)


func _format_amount(amount: int, item_name: String) -> String:
	return ("+%d %s" if amount > 0 else "%d %s") % [amount, item_name]


func _get_newest() -> Line:
	return _lines.back() if not _lines.is_empty() else null


func _add(text: String, color: Color, line: Line, is_chat: bool) -> void:
	var label := _make_label(text, color, get_box_width(), FLOAT_FONT_SIZE, true)
	label.visible = not _typing
	line.label = label
	line.entry = {"text": text, "color": color, "chat": is_chat, "time": Time.get_time_string_from_system().left(5)}
	_lines.append(line)
	add_child(label)
	# Antes do painel de couro, que é sempre o último.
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


## Linha do histórico: "12:41  texto".
func _history_text(entry: Dictionary) -> String:
	return "%s  %s" % [entry["time"], entry["text"]]


func _make_label(text: String, color: Color, width: float, font_size_ref: int, outlined: bool) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = width
	label.add_theme_font_size_override("font_size", HudStyle.font_size(font_size_ref))
	label.add_theme_color_override("font_color", color)
	if outlined:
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
	var width := _scroll.size.x - 10.0
	var label := _make_label(_history_text(entry), entry["color"], width, HISTORY_FONT_SIZE, false)
	label.visible = _matches_tab(entry)
	_history_box.add_child(label)
	entry["view"] = label


func _on_scroll_range_changed() -> void:
	if _follow_end:
		var bar := _scroll.get_v_scroll_bar()
		bar.value = bar.max_value
		_follow_end = false


static func _scaled(value: Vector2) -> Vector2:
	return Vector2(HudStyle.px(value.x), HudStyle.px(value.y))


static func _history_origin() -> Vector2:
	return _scaled(HISTORY_RECT.position)
