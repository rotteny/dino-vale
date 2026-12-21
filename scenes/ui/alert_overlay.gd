class_name AlertOverlay
extends Control
## Alarme do vigia na tela do jogador: texto vermelho no alto (4 s) e seta na borda
## apontando o lado (6 s). O aviso leve não passa por aqui, só a nota suave.
## Não captura o mouse. O texto fica acima do centro (a mira) e a seta evita a faixa
## de baixo (interação, aviso, barras, hotbar, log e chat) e o painel de doma.

## Quanto tempo o texto fica (o último trecho é o fade) e quanto a seta.
const TEXT_SECONDS: float = 4.0
const TEXT_FADE_SECONDS: float = 0.6
const ARROW_SECONDS: float = 6.0
const ARROW_FADE_SECONDS: float = 1.0
## Altura do texto, como fração da tela de cima para baixo.
const TEXT_TOP_FRACTION: float = 0.22
const TEXT_SIZE: int = 30
const TEXT_COLOR: Color = Color(1.0, 0.16, 0.12)
## Margem da seta até a borda, e as faixas que ela não ocupa.
const ARROW_MARGIN: float = 56.0
const BOTTOM_KEEP_OUT: float = 250.0
## À esquerda fica o log e o chat, que crescem mais para cima.
const LOG_KEEP_OUT: float = 290.0
const LOG_WIDTH: float = 360.0
const TOP_RIGHT_KEEP_OUT: Vector2 = Vector2(340.0, 260.0)
const ARROW_COLOR: Color = Color(1.0, 0.2, 0.14)

var _label: Label
var _arrow: Control
var _note: AudioStreamPlayer
var _text_left: float = 0.0
var _arrow_left: float = 0.0
var _bearing: int = 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.anchor_right = 1.0
	_label.anchor_top = TEXT_TOP_FRACTION
	_label.anchor_bottom = TEXT_TOP_FRACTION
	_label.offset_bottom = 48.0
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", TEXT_SIZE)
	_label.add_theme_color_override("font_color", TEXT_COLOR)
	_label.add_theme_color_override("font_outline_color", Color(0.05, 0.0, 0.0, 0.95))
	_label.add_theme_constant_override("outline_size", 8)
	_label.modulate.a = 0.0
	add_child(_label)
	_arrow = Control.new()
	_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrow.draw.connect(_draw_arrow)
	_arrow.visible = false
	add_child(_arrow)
	_note = AudioStreamPlayer.new()
	_note.stream = AlertSounds.get_note()
	_note.volume_db = -8.0
	_note.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	add_child(_note)
	set_process(false)


## Alarme: texto vermelho e seta para o ângulo `bearing` (AlertRules.get_bearing).
func show_alarm(text: String, bearing: int) -> void:
	_label.text = text
	_label.modulate.a = 1.0
	_text_left = TEXT_SECONDS
	_bearing = bearing
	_arrow_left = ARROW_SECONDS
	_arrow.visible = true
	_update_arrow()
	set_process(true)


## Aviso leve: só uma nota suave, sem direção.
func play_note() -> void:
	_note.play()


func is_showing() -> bool:
	return _text_left > 0.0 or _arrow_left > 0.0


func _process(delta: float) -> void:
	_text_left = maxf(_text_left - delta, 0.0)
	_arrow_left = maxf(_arrow_left - delta, 0.0)
	_label.modulate.a = clampf(_text_left / TEXT_FADE_SECONDS, 0.0, 1.0)
	_arrow.visible = _arrow_left > 0.0
	_arrow.modulate.a = clampf(_arrow_left / ARROW_FADE_SECONDS, 0.0, 1.0)
	if _arrow.visible:
		_update_arrow()
	if not is_showing():
		set_process(false)


## Onde a seta fica e para onde aponta, dado o ângulo relativo ao olhar (radianos,
## positivo = para a esquerda). Puro, para o teste conferir as faixas proibidas.
static func get_arrow_placement(relative: float, area: Vector2) -> Dictionary:
	var direction := Vector2(-sin(relative), -cos(relative))
	var center := area * 0.5
	var half := center - Vector2(ARROW_MARGIN, ARROW_MARGIN)
	var t := INF
	if absf(direction.x) > 0.0001:
		t = minf(t, half.x / absf(direction.x))
	if absf(direction.y) > 0.0001:
		t = minf(t, half.y / absf(direction.y))
	var at := center + direction * t
	at.y = minf(at.y, area.y - (LOG_KEEP_OUT if at.x < LOG_WIDTH else BOTTOM_KEEP_OUT))
	if at.y < TOP_RIGHT_KEEP_OUT.y:
		at.x = minf(at.x, area.x - TOP_RIGHT_KEEP_OUT.x)
	return {"position": at, "rotation": atan2(direction.x, -direction.y)}


func _update_arrow() -> void:
	var camera := get_viewport().get_camera_3d()
	var yaw := AlertRules.get_yaw(-camera.global_basis.z) if camera != null else 0.0
	var placement := get_arrow_placement(deg_to_rad(float(_bearing)) - yaw, size)
	_arrow.position = placement["position"]
	_arrow.rotation = placement["rotation"]


func _draw_arrow() -> void:
	var points := PackedVector2Array([Vector2(0, -26), Vector2(20, 20), Vector2(0, 8), Vector2(-20, 20)])
	var outline := PackedVector2Array(points)
	outline.append(points[0])
	_arrow.draw_colored_polygon(points, ARROW_COLOR)
	_arrow.draw_polyline(outline, Color(0.05, 0.0, 0.0, 0.95), 3.0)
