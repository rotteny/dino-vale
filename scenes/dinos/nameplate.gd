class_name Nameplate
extends Node3D
## Placa sobre o dino: sexo, nome e nível, com sinais discretos (casal, cuidado, defensor, vigilante).
## No selvagem, também a barra de torpor e a dica de doma de quem o mira.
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
## Barra de torpor (só selvagem com torpor): fina, abaixo do nome e visível de mais longe,
## porque o dino foge do porrete. Medidas em pixels da placa.
const TORPOR_SHOW_DISTANCE: float = 12.0
const TORPOR_SIZE := Vector2i(100, 7)
const TORPOR_OFFSET: float = -28.0
const TORPOR_COLOR: Color = Color(0.62, 0.45, 0.9)
const TORPOR_BACK_COLOR: Color = Color(0.0, 0.0, 0.0, 0.6)
## Dica de doma acima do nome, para quem mira um pequeno acordado com o porrete ou a comida dele.
const HINT_OFFSET: float = 34.0
const HINT_AIM_DOT: float = 0.85

var _is_near: bool = false
var _torpor_back: Sprite3D
var _torpor_fill: Sprite3D
var _hint_label: Label3D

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
	var torpor := get_torpor_shown()
	_update_torpor_bar(torpor)
	var reach := TORPOR_SHOW_DISTANCE if torpor > 0.0 else SHOW_DISTANCE
	_is_near = _get_player_distance() <= reach + (HIDE_MARGIN if _is_near else 0.0)
	_update_hint(_is_near and should_hint(Player.get_local(get_tree())))
	# Encolher a zero esconde sem mexer no visible, que é usado pela montaria.
	var size := clampf(global_position.distance_to(camera.global_position) / READABLE_DISTANCE, 1.0, MAX_SCALE)
	scale = Vector3.ONE * (size if _is_near else 0.001)


## Fração de torpor na barra: 0 (sem barra) no domado e no morto.
func get_torpor_shown() -> float:
	if _dino.taming.is_tamed() or _dino.health.is_dead():
		return 0.0
	return clampf(_dino.taming.get_torpor_fraction(), 0.0, 1.0)


func is_torpor_bar_visible() -> bool:
	return _torpor_fill != null and _torpor_fill.visible


## Selvagem pequeno (o porrete desmaia), acordado e sem torpor, à frente de um jogador com o
## porrete na mão ou a comida da doma na mochila.
func should_hint(player: Player) -> bool:
	if player == null or player.is_dead():
		return false
	var species := _dino.species
	var club := Catalog.find_item(&"club")
	if not species.tameable or species.passive_taming or species.body_mass > club.tool_torpor_full_mass \
			or _dino.taming.is_tamed() or _dino.taming.is_asleep() or _dino.health.is_dead() \
			or get_torpor_shown() > 0.0:
		return false
	if player.hotbar.get_equipped_tool() != club \
			and (species.taming_food == null or player.inventory.get_amount(species.taming_food) <= 0):
		return false
	var to := _dino.global_position - player.global_position
	var flat := Vector2(to.x, to.z).normalized()
	var facing := player.get_facing()
	return flat.dot(Vector2(facing.x, facing.z).normalized()) >= HINT_AIM_DOT


func is_hint_visible() -> bool:
	return _hint_label != null and _hint_label.visible


## A barra é criada na primeira vez que é preciso.
func _update_torpor_bar(fraction: float) -> void:
	if _torpor_fill == null:
		if fraction <= 0.0:
			return
		_torpor_back = _make_bar(TORPOR_BACK_COLOR, 3)
		_torpor_fill = _make_bar(TORPOR_COLOR, 4)
		_torpor_fill.region_enabled = true
	var shown := fraction > 0.0
	_torpor_back.visible = shown
	_torpor_fill.visible = shown
	# Vai acordar: a barra pisca.
	var lit := int(Time.get_ticks_msec() * TamingPanel.BLINK_HZ * 2.0 / 1000.0) % 2 == 0
	_torpor_fill.modulate.a = 0.3 if shown and _dino.taming.is_waking_soon() and not lit else 1.0
	if shown:
		var width := get_bar_width(fraction)
		_torpor_fill.region_rect = Rect2(0, 0, width, TORPOR_SIZE.y)
		# Enche da esquerda para a direita.
		_torpor_fill.offset.x = (width - TORPOR_SIZE.x) * 0.5


static func get_bar_width(fraction: float) -> float:
	return maxf(roundf(TORPOR_SIZE.x * fraction), 1.0)


func _make_bar(color: Color, priority: int) -> Sprite3D:
	var image := Image.create_empty(TORPOR_SIZE.x, TORPOR_SIZE.y, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	var bar := Sprite3D.new()
	bar.texture = ImageTexture.create_from_image(image)
	bar.pixel_size = _title_label.pixel_size
	bar.billboard = _title_label.billboard
	bar.render_priority = priority
	bar.modulate = color
	bar.offset.y = TORPOR_OFFSET
	add_child(bar)
	return bar


func _update_hint(shown: bool) -> void:
	if _hint_label == null:
		if not shown:
			return
		_hint_label = Label3D.new()
		_hint_label.text = "UI_DINO_CLUB_HINT"
		_hint_label.pixel_size = _title_label.pixel_size
		_hint_label.billboard = _title_label.billboard
		_hint_label.render_priority = _title_label.render_priority
		_hint_label.outline_render_priority = _title_label.outline_render_priority
		_hint_label.font_size = WATCH_FONT_SIZE
		_hint_label.outline_size = 8
		_hint_label.offset.y = HINT_OFFSET
		add_child(_hint_label)
	_hint_label.visible = shown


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
