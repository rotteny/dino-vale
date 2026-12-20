class_name Nameplate
extends Node3D
## Placa sobre o dino: sexo, nome, nível, barra de vida e situação.
##
## Cada peça vira para a câmera sozinha, girando em torno do próprio centro.
## Por isso todas ficam no mesmo ponto e se afastam só pelo offset, em pixels.

## Largura da barra, em pixels. Igual à largura das texturas na cena.
const BAR_WIDTH: float = 180.0
const ICON_GAP: float = 32.0
## Até esta distância a placa tem o tamanho normal; depois cresce para dar leitura.
const READABLE_DISTANCE: float = 7.0
const MAX_SCALE: float = 3.0
## Além disso ela some, para não poluir a tela.
const HIDE_DISTANCE: float = 40.0
const WILD_COLOR: Color = Color(0.85, 0.25, 0.22)
const TAMED_COLOR: Color = Color(0.35, 0.75, 0.35)

@onready var _title_label: Label3D = $TitleLabel
@onready var _sex_sprite: Sprite3D = $SexSprite
@onready var _bar_fill: Sprite3D = $BarFill
@onready var _health_label: Label3D = $HealthLabel
@onready var _status_label: Label3D = $StatusLabel


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var distance := global_position.distance_to(camera.global_position)
	# Encolher a zero esconde sem mexer no visible, que é usado pela montaria.
	var size := clampf(distance / READABLE_DISTANCE, 1.0, MAX_SCALE)
	scale = Vector3.ONE * (size if distance < HIDE_DISTANCE else 0.001)


func show_identity(title: String, sex: DinoGenes.Sex, is_tamed: bool) -> void:
	_title_label.text = title
	_sex_sprite.texture = SexIcon.get_texture(sex)
	_sex_sprite.modulate = SexIcon.get_color(sex)
	var font := ThemeDB.fallback_font
	var title_width := font.get_string_size(
		title, HORIZONTAL_ALIGNMENT_LEFT, -1, _title_label.font_size
	).x
	_sex_sprite.offset.x = -title_width * 0.5 - ICON_GAP
	_bar_fill.modulate = TAMED_COLOR if is_tamed else WILD_COLOR


func show_health(current: float, maximum: float) -> void:
	var width := BAR_WIDTH * clampf(current / maximum, 0.0, 1.0)
	_bar_fill.visible = width >= 1.0
	_bar_fill.region_rect.size.x = width
	# A barra encolhe para a esquerda, em vez de encolher para o meio.
	_bar_fill.offset.x = (width - BAR_WIDTH) * 0.5
	_health_label.text = "%d/%d" % [
		ceili(snappedf(current, 0.01)), ceili(snappedf(maximum, 0.01))
	]


func show_status(text: String) -> void:
	_status_label.text = text
