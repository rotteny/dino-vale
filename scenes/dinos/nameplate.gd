class_name Nameplate
extends Node3D
## Placa sobre o dino: sexo, nome e nível, com sinais discretos (casal, cuidado, defensor, vigilante).
##
## Cada peça vira para a câmera sozinha, girando em torno do próprio centro.
## Por isso todas ficam no mesmo ponto e se afastam só pelo offset, em pixels.

## Distância do ícone do sexo até o nome, em pixels.
const ICON_GAP: float = 32.0
## Até esta distância a placa tem o tamanho normal; depois cresce para dar leitura.
const READABLE_DISTANCE: float = 7.0
const MAX_SCALE: float = 3.0
## Só quem está perto lê a placa: até esta distância, em metros, entre o jogador e a
## borda do corpo do dino (no centro, a de um dino comprido nunca apareceria inteira).
const SHOW_DISTANCE: float = 5.0
## Depois de aparecer, ela some só um pouco mais longe, para não piscar no limite.
const HIDE_MARGIN: float = 0.5
## Distância do coração do casal até o ícone do sexo, em pixels.
const PAIR_GAP: float = 36.0
const PAIR_COLOR: Color = Color(1.0, 0.3, 0.4)
## Distância do "+" de cuidado até o fim do nome, em pixels.
const CARE_GAP: float = 22.0
## Cor do nome: verde para dino domado (de qualquer jogador), branco para selvagem.
const TAMED_COLOR: Color = Color(0.45, 0.95, 0.4)
const WILD_COLOR: Color = Color.WHITE
## Escudo do modo defensor: pequeno, apagado, à direita do nome (nada aparece no passivo).
const SHIELD_GAP: float = 24.0
const SHIELD_COLOR: Color = Color(0.7, 0.8, 0.95, 0.75)
const SHIELD_TEXTURE: Texture2D = preload("res://assets/ui/defender_shield.svg")

## Aviso pequeno do modo vigilante, abaixo do nome (nada aparece desligado).
const WATCH_OFFSET: float = -34.0
const WATCH_FONT_SIZE: int = 20

var _is_near: bool = false

@onready var _dino: Dino = get_parent() as Dino
@onready var _title_label: Label3D = $TitleLabel
@onready var _sex_sprite: Sprite3D = $SexSprite
@onready var _pair_sprite: Sprite3D = $PairSprite
@onready var _care_label: Label3D = $CareLabel
## Criados em código (a cena da placa não muda).
var _shield_sprite: Sprite3D
var _watch_label: Label3D


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	_is_near = _get_player_distance() <= SHOW_DISTANCE + (HIDE_MARGIN if _is_near else 0.0)
	# Encolher a zero esconde sem mexer no visible, que é usado pela montaria.
	var size := clampf(global_position.distance_to(camera.global_position) / READABLE_DISTANCE, 1.0, MAX_SCALE)
	scale = Vector3.ONE * (size if _is_near else 0.001)


## Metros, no plano do chão, do jogador deste computador até a borda do corpo. Conta
## o jogador e não a câmera, senão o zoom mudaria o que dá para ler.
func _get_player_distance() -> float:
	var player := Player.get_local(get_tree())
	if player == null:
		return INF
	var offset := player.global_position - _dino.global_position
	return Vector2(offset.x, offset.z).length() - _dino.species.body_length * 0.5


## Com has_pair, mostra um coração pequeno ao lado do sexo (bônus de casal). Com is_tamed,
## o nome fica verde; com is_defender, um escudo discreto aparece depois do nome.
func show_identity(title: String, sex: DinoGenes.Sex, has_pair: bool = false, is_cared: bool = false, is_tamed: bool = false, is_defender: bool = false) -> void:
	_title_label.text = title
	_title_label.modulate = TAMED_COLOR if is_tamed else WILD_COLOR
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
	# Sinal discreto de filhote cuidado: um "+" verde à direita do nome.
	_care_label.visible = is_cared
	_care_label.position.x = (title_width * 0.5 + CARE_GAP) * _care_label.pixel_size
	_show_shield(is_defender, title_width)
	if is_defender and is_cared:
		_care_label.position.x += SHIELD_GAP * _care_label.pixel_size


## Texto pequeno "Modo vigilante" sob o nome, criado na primeira vez que é preciso.
func show_watch(shown: bool) -> void:
	if _watch_label == null:
		if not shown:
			return
		_watch_label = Label3D.new()
		_watch_label.text = "UI_DINO_WATCH_TAG"
		_watch_label.pixel_size = _title_label.pixel_size
		_watch_label.billboard = _title_label.billboard
		_watch_label.render_priority = _title_label.render_priority
		_watch_label.outline_render_priority = _title_label.outline_render_priority
		_watch_label.font_size = WATCH_FONT_SIZE
		_watch_label.outline_size = 8
		_watch_label.modulate = SHIELD_COLOR
		_watch_label.offset.y = WATCH_OFFSET
		add_child(_watch_label)
	_watch_label.visible = shown


## Escudo pequeno e apagado do modo defensor, criado na primeira vez que é preciso.
func _show_shield(shown: bool, title_width: float) -> void:
	if _shield_sprite == null:
		if not shown:
			return
		_shield_sprite = Sprite3D.new()
		_shield_sprite.texture = SHIELD_TEXTURE
		_shield_sprite.pixel_size = _pair_sprite.pixel_size
		_shield_sprite.billboard = _pair_sprite.billboard
		_shield_sprite.render_priority = _pair_sprite.render_priority
		_shield_sprite.modulate = SHIELD_COLOR
		add_child(_shield_sprite)
	_shield_sprite.visible = shown
	_shield_sprite.offset.x = title_width * 0.5 + SHIELD_GAP
