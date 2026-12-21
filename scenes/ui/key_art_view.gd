class_name KeyArtView
extends Control
## A arte-chave cobrindo a tela: corte por proporção, zoom lento, parallax do
## mouse, brilho do sol e vinheta. Só desenha; não decide nada do menu.

const ART: Texture2D = preload("res://assets/ui/menu/key_art.png")
const VIGNETTE_SHADER: Shader = preload("res://assets/ui/menu/vignette.gdshader")
## Zoom mínimo, para sobrar imagem nas bordas (parallax e proporções largas).
const BASE_ZOOM: float = 1.03
const ZOOM_MAX: float = 1.04
const ZOOM_SECONDS: float = 30.0
## Ponto de foco do corte, em fração da arte (guia, seção 4).
const FOCUS: Vector2 = Vector2(0.62, 0.35)
## Faixa horizontal do título (x 400 a 1290 de 1672), que nunca pode ser cortada.
const TITLE_X: Vector2 = Vector2(400.0 / 1672.0, 1290.0 / 1672.0)
const TITLE_MARGIN: float = 0.012
const SUN_POINT: Vector2 = Vector2(0.96, 0.17)
const SUN_COLOR: Color = Color("E8825A")
const PARALLAX_PIXELS: float = 12.0
## Centro do zoom: meio da tela mais 5% para a direita.
const ZOOM_PIVOT: Vector2 = Vector2(0.55, 0.5)
## Abaixo disso a tela é "estreita" (4:3): a mata da esquerda some.
const NARROW_ASPECT: float = 1.5

@export var parallax_enabled: bool = true
@export var zoom_animated: bool = true
## Escurece a arte (0 a 1), para a tela de carregamento.
@export_range(0.0, 1.0) var darken: float = 0.0:
	set(value):
		darken = value
		queue_redraw()

## Zoom da animação (1.0 a 1.04), em cima do zoom base.
var anim_zoom: float = 1.0:
	set(value):
		anim_zoom = value
		queue_redraw()

var _parallax: Vector2 = Vector2.ZERO
var _sun: TextureRect
var _vignette: ColorRect
var _sun_time: float = 0.0
var _zoom_tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_build_sun()
	_build_vignette()
	resized.connect(_on_resized)
	if zoom_animated:
		_start_zoom()
	_on_resized()


func _process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	_sun_time += delta
	if parallax_enabled:
		var center := size / 2.0
		var mouse := get_viewport().get_mouse_position() if is_inside_tree() else center
		var unit := ((mouse - center) / center).clampf(-1.0, 1.0)
		_parallax = _parallax.lerp(-unit * PARALLAX_PIXELS, clampf(4.0 * delta, 0.0, 1.0))
	_update_sun()
	queue_redraw()


## Retângulo (em pixels da tela) onde a arte é desenhada. Cobre a tela inteira.
static func compute_rect(view: Vector2, art: Vector2, zoom: float, offset: Vector2) -> Rect2:
	var cover := maxf(view.x / art.x, view.y / art.y)
	var full := art * cover * BASE_ZOOM
	var visible_fraction := Vector2(view.x / full.x, view.y / full.y)
	var left := clampf(FOCUS.x - visible_fraction.x / 2.0, 0.0, 1.0 - visible_fraction.x)
	# O título tem prioridade sobre os personagens quando a tela é estreita.
	left = clampf(minf(left, TITLE_X.x - TITLE_MARGIN), 0.0, 1.0 - visible_fraction.x)
	var top := clampf(FOCUS.y - visible_fraction.y / 2.0, 0.0, 1.0 - visible_fraction.y)
	var pos := -Vector2(left * full.x, top * full.y)
	var pivot := view * ZOOM_PIVOT
	pos = pivot + (pos - pivot) * zoom + offset
	var scaled := full * zoom
	pos.x = clampf(pos.x, view.x - scaled.x, 0.0)
	pos.y = clampf(pos.y, view.y - scaled.y, 0.0)
	return Rect2(pos, scaled)


static func is_narrow(view: Vector2) -> bool:
	return view.x / view.y < NARROW_ASPECT


func get_art_rect() -> Rect2:
	return compute_rect(size, ART.get_size(), anim_zoom, _parallax)


## Posição do sol na tela.
func get_sun_position() -> Vector2:
	var rect := get_art_rect()
	return rect.position + rect.size * SUN_POINT


## Escolhe o degradê de apoio: na esquerda (tela larga) ou embaixo (estreita).
func set_vignette_mode(narrow: bool) -> void:
	var material := _vignette.material as ShaderMaterial
	material.set_shader_parameter("left_strength", 0.0 if narrow else 0.55)
	material.set_shader_parameter("bottom_strength", 0.6 if narrow else 0.0)


func _draw() -> void:
	draw_texture_rect(ART, get_art_rect(), false)
	if darken > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.039, 0.071, 0.055, darken))


func _build_sun() -> void:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(SUN_COLOR, 1.0))
	gradient.set_color(1, Color(SUN_COLOR, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 256
	texture.height = 256
	_sun = TextureRect.new()
	_sun.texture = texture
	_sun.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sun.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_sun.material = material
	add_child(_sun)


func _build_vignette() -> void:
	_vignette = ColorRect.new()
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = VIGNETTE_SHADER
	_vignette.material = material
	add_child(_vignette)


func _update_sun() -> void:
	# Alfa pulsando de 0,10 a 0,25 em 4 s.
	var pulse := 0.175 + 0.075 * sin(_sun_time * TAU / 4.0)
	_sun.modulate.a = pulse / 0.25
	var diameter := size.y * 0.8
	_sun.size = Vector2(diameter, diameter)
	_sun.position = get_sun_position() - _sun.size / 2.0


func _start_zoom() -> void:
	_zoom_tween = create_tween().set_loops()
	_zoom_tween.tween_property(self, "anim_zoom", ZOOM_MAX, ZOOM_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_zoom_tween.tween_property(self, "anim_zoom", 1.0, ZOOM_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _on_resized() -> void:
	set_vignette_mode(is_narrow(size))
	_update_sun()
	queue_redraw()
