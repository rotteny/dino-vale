class_name WeightLabel
extends Label
## Aviso discreto de peso, só a partir de 80% da Carga (CarryRules): pesado (não corre nem pula)
## ou pesado demais (não anda). Montado não vale: quem anda é o dino.

var _player: Player


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_theme_color_override("font_outline_color", Color.BLACK)
	add_theme_constant_override("outline_size", 5)
	add_theme_font_size_override("font_size", 14)
	anchor_right = 1.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_top = -250.0
	offset_bottom = -226.0
	visible = false


func bind_player(player: Player) -> void:
	_player = player
	player.inventory.changed.connect(refresh)
	refresh()


## Chamado também de tempos em tempos pelo HUD: a Carga máxima muda ao subir de nível.
func refresh() -> void:
	if not is_instance_valid(_player):
		visible = false
		return
	var band := _player.inventory.get_load_band()
	visible = band != CarryRules.Band.NORMAL and not _player.rider.is_mounted()
	if not visible:
		return
	var is_stuck := band == CarryRules.Band.OVERLOADED
	text = tr("HUD_OVERLOADED" if is_stuck else "HUD_HEAVY")
	add_theme_color_override("font_color", Color(1, 0.45, 0.35) if is_stuck else Color(1, 0.8, 0.5))
