class_name Nameplate
extends Node3D
## Placa sobre o dino: só sexo, nome e nível.
##
## Cada peça vira para a câmera sozinha, girando em torno do próprio centro.
## Por isso todas ficam no mesmo ponto e se afastam só pelo offset, em pixels.

## Distância do ícone do sexo até o nome, em pixels.
const ICON_GAP: float = 32.0
## Até esta distância a placa tem o tamanho normal; depois cresce para dar leitura.
const READABLE_DISTANCE: float = 7.0
const MAX_SCALE: float = 3.0
## Além disso ela some, para não poluir a tela.
const HIDE_DISTANCE: float = 40.0
## Distância do coração do casal até o ícone do sexo, em pixels.
const PAIR_GAP: float = 36.0
const PAIR_COLOR: Color = Color(1.0, 0.3, 0.4)

@onready var _title_label: Label3D = $TitleLabel
@onready var _sex_sprite: Sprite3D = $SexSprite
@onready var _pair_sprite: Sprite3D = $PairSprite


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var distance := global_position.distance_to(camera.global_position)
	# Encolher a zero esconde sem mexer no visible, que é usado pela montaria.
	var size := clampf(distance / READABLE_DISTANCE, 1.0, MAX_SCALE)
	scale = Vector3.ONE * (size if distance < HIDE_DISTANCE else 0.001)


## Com has_pair, mostra um coração pequeno ao lado do sexo (bônus de casal).
func show_identity(title: String, sex: DinoGenes.Sex, has_pair: bool = false) -> void:
	_title_label.text = title
	_sex_sprite.texture = SexIcon.get_texture(sex)
	_sex_sprite.modulate = SexIcon.get_color(sex)
	var font := ThemeDB.fallback_font
	var title_width := font.get_string_size(
		title, HORIZONTAL_ALIGNMENT_LEFT, -1, _title_label.font_size
	).x
	_sex_sprite.offset.x = -title_width * 0.5 - ICON_GAP
	_pair_sprite.visible = has_pair
	_pair_sprite.modulate = PAIR_COLOR
	_pair_sprite.offset.x = _sex_sprite.offset.x - PAIR_GAP
