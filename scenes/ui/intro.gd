class_name Intro
extends Control
## Introdução de 3 telas, cada uma um recorte da arte-chave com zoom/pan lento
## e três frases. Qualquer tecla ou clique pula a tela; Esc pula tudo.
##
## O Esc/clique/tecla é tratado em _input para vir antes dos botões do menu.

signal finished

const FADE_SECONDS: float = 0.6
const LINE_FADE_SECONDS: float = 0.5
const LINE_INTERVAL_SECONDS: float = 1.6
const SKIP_HINT_DELAY: float = 1.0
const OUTRO_SECONDS: float = 1.5
const END_FADE_SECONDS: float = 0.5
## Cada tela: recorte da arte (px), duração, zoom, deslocamento e ponto de zoom (px da arte).
const SCREENS: Array[Dictionary] = [
	{
		"region": Rect2(1290, 0, 382, 215), "seconds": 7.0,
		"zoom": Vector2(1.0, 1.08), "shift": Vector2.ZERO, "shift_to": Vector2.ZERO,
		"pivot": Vector2(1605, 160),
		"keys": ["INTRO_1_1", "INTRO_1_2", "INTRO_1_3"],
	},
	{
		"region": Rect2(300, 280, 1000, 520), "seconds": 8.0,
		"zoom": Vector2(1.1, 1.1), "shift": Vector2(0.04, 0.0), "shift_to": Vector2(-0.04, 0.0),
		"pivot": Vector2(800, 540),
		"keys": ["INTRO_2_1", "INTRO_2_2", "INTRO_2_3"],
	},
	{
		"region": Rect2(1050, 400, 622, 541), "seconds": 7.0,
		"zoom": Vector2(1.0, 1.08), "shift": Vector2.ZERO, "shift_to": Vector2.ZERO,
		"pivot": Vector2(1361, 670),
		"keys": ["INTRO_3_1", "INTRO_3_2", "INTRO_3_3"],
	},
]

var _index: int = 0
var _time: float = 0.0
var _total_time: float = 0.0
var _done: bool = false
var _art_rect: Rect2 = Rect2()
var _screen_alpha: float = 0.0
var _lines: Array[Label] = []

@onready var _band: ColorRect = %Band
@onready var _lines_box: VBoxContainer = %Lines
@onready var _skip_hint: Label = %SkipHint


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	for child in _lines_box.get_children():
		_lines.append(child as Label)
	_skip_hint.modulate.a = 0.0
	resized.connect(_layout)
	_layout()
	_show_screen(0)


func _process(delta: float) -> void:
	tick(delta)


## Avança o relógio da introdução (público para os testes).
func tick(delta: float) -> void:
	if _done:
		return
	_time += delta
	_total_time += delta
	var data := SCREENS[_index]
	if _time >= float(data["seconds"]):
		_advance()
		return
	_update_visuals()


func get_screen_index() -> int:
	return _index


func is_finished() -> bool:
	return _done


func skip_screen() -> void:
	if not _done:
		_advance()


func skip_all() -> void:
	_finish()


## Retângulo da arte para um recorte: ele cobre a tela, centrado, com zoom em torno de um ponto.
static func region_rect(view: Vector2, art: Vector2, region: Rect2, zoom: float, pivot_art: Vector2, shift: Vector2) -> Rect2:
	var cover := maxf(view.x / region.size.x, view.y / region.size.y)
	var full_size := art * cover
	var pos := view / 2.0 - (region.position + region.size / 2.0) * cover
	var pivot := pos + pivot_art * cover
	var rect_pos := pivot + (pos - pivot) * zoom + shift * view
	return Rect2(rect_pos, full_size * zoom)


func _input(event: InputEvent) -> void:
	if _done:
		return
	if event is InputEventKey:
		var key := event as InputEventKey
		if not key.pressed or key.echo:
			return
		if event.is_action("ui_cancel"):
			skip_all()
		else:
			skip_screen()
	elif event is InputEventMouseButton or event is InputEventJoypadButton:
		if not event.is_pressed():
			return
		skip_screen()
	else:
		return
	get_viewport().set_input_as_handled()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
	if _art_rect.size != Vector2.ZERO:
		draw_texture_rect(KeyArtView.ART, _art_rect, false, Color(1, 1, 1, _screen_alpha))


func _layout() -> void:
	_update_visuals()


func _show_screen(index: int) -> void:
	_index = index
	_time = 0.0
	var keys: Array = SCREENS[index]["keys"]
	for i in _lines.size():
		_lines[i].text = keys[i]
	_update_visuals()


func _advance() -> void:
	if _index + 1 >= SCREENS.size():
		_finish()
	else:
		_show_screen(_index + 1)


func _update_visuals() -> void:
	var data := SCREENS[_index]
	var seconds: float = data["seconds"]
	var t := clampf(_time / seconds, 0.0, 1.0)
	var is_last := _index == SCREENS.size() - 1
	_art_rect = _compute_rect(data, t, is_last)
	var fade_in := clampf(_time / FADE_SECONDS, 0.0, 1.0)
	# A última tela não escurece no fim: ela vira o menu.
	var fade_out := 1.0 if is_last else clampf((seconds - _time) / FADE_SECONDS, 0.0, 1.0)
	_screen_alpha = minf(fade_in, fade_out)
	for i in _lines.size():
		var line_alpha := clampf((_time - i * LINE_INTERVAL_SECONDS) / LINE_FADE_SECONDS, 0.0, 1.0)
		_lines[i].modulate.a = line_alpha
	_band.modulate.a = _screen_alpha
	_skip_hint.modulate.a = clampf((_total_time - SKIP_HINT_DELAY) / 0.5, 0.0, 1.0)
	queue_redraw()


func _compute_rect(data: Dictionary, t: float, is_last: bool) -> Rect2:
	var art := KeyArtView.ART.get_size()
	var zoom_range: Vector2 = data["zoom"]
	var shift_from: Vector2 = data["shift"]
	var shift_to: Vector2 = data["shift_to"]
	var seconds: float = data["seconds"]
	var outro_start := 1.0 - OUTRO_SECONDS / seconds if is_last else 1.0
	var main_t := minf(t, outro_start) / outro_start
	var zoom := lerpf(zoom_range.x, zoom_range.y, main_t)
	var rect := region_rect(size, art, data["region"], zoom, data["pivot"], shift_from.lerp(shift_to, main_t))
	if is_last and t > outro_start:
		# Últimos 1,5 s: volta ao enquadramento do menu, sem corte.
		var k := smoothstep(0.0, 1.0, (t - outro_start) / (1.0 - outro_start))
		var target := KeyArtView.compute_rect(size, art, 1.0, Vector2.ZERO)
		rect = Rect2(rect.position.lerp(target.position, k), rect.size.lerp(target.size, k))
	return rect


func _finish() -> void:
	if _done:
		return
	_done = true
	UiSettings.mark_intro_seen()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skip_hint.modulate.a = 0.0
	finished.emit()
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, END_FADE_SECONDS)
	tween.tween_callback(queue_free)
