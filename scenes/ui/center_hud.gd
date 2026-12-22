class_name CenterHud
extends Control
## Bloco central do HUD Couro, embaixo da tela: linha de estados (fome, sede e o que vier),
## Vida e Vigor, a barra rápida de 9 espaços e a linha de nível e experiência.
##
## Só mostra o que os nós do jogador informam; o HUD (PlayerHud) liga tudo em `bind_player`.

## Tamanho do bloco e posição de cada parte, na referência 1600x900 (ver HudStyle).
const BLOCK_SIZE: Vector2 = Vector2(640.0, 150.0)
const BOTTOM_MARGIN: float = 10.0
const EFFECTS_POS: Vector2 = Vector2(61.0, 12.0)
const LIFE_POS: Vector2 = Vector2(61.0, 33.0)
const STAMINA_POS: Vector2 = Vector2(332.0, 33.0)
const BAR_SIZE: Vector2 = Vector2(247.0, 16.0)
const HOTBAR_POS: Vector2 = Vector2(61.0, 57.0)
const HOTBAR_SIZE: Vector2 = Vector2(518.0, 51.0)
const XP_POS: Vector2 = Vector2(61.0, 117.0)

var hotbar_bar: HotbarBar
var xp_bar: XpBar

var _life_bar: HudBar
var _stamina_bar: HudBar
var _effects: HudEffectsRow
var _needs: PlayerNeeds


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var block := Vector2(HudStyle.px(BLOCK_SIZE.x), HudStyle.px(BLOCK_SIZE.y))
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = -block.x / 2.0
	offset_right = block.x / 2.0
	offset_bottom = -HudStyle.px(BOTTOM_MARGIN)
	offset_top = offset_bottom - block.y
	var shade := TextureRect.new()
	shade.texture = HudStyle.SHADE_CENTER
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	_effects = HudEffectsRow.new()
	_effects.wrap_direction = -1
	_place(_effects, EFFECTS_POS)
	_life_bar = _make_bar("vida", HudStyle.LIFE_COLOR, LIFE_POS)
	_stamina_bar = _make_bar("stamina", HudStyle.STAMINA_COLOR, STAMINA_POS)
	hotbar_bar = HotbarBar.new()
	_place(hotbar_bar, HOTBAR_POS)
	hotbar_bar.size = Vector2(HudStyle.px(HOTBAR_SIZE.x), HudStyle.px(HOTBAR_SIZE.y))
	xp_bar = XpBar.new()
	_place(xp_bar, XP_POS)


## Liga o bloco ao jogador local.
func bind_player(player: Player) -> void:
	player.health.changed.connect(_on_health_changed)
	_on_health_changed(player.health.get_health(), player.health.max_health)
	player.stamina.stamina_changed.connect(_on_stamina_changed)
	_on_stamina_changed(player.stamina.get_stamina(), player.stamina.max_stamina)
	_needs = player.needs
	player.needs.changed.connect(refresh_needs)
	refresh_needs()
	xp_bar.bind_progress(player.progress)
	hotbar_bar.bind_hotbar(player.hotbar)


## Fome e sede na linha de estados: amarelas abaixo de 25% e vermelhas em 0.
func refresh_needs() -> void:
	if _needs == null:
		return
	var hunger := _needs.get_hunger_fraction()
	var thirst := _needs.get_thirst_fraction()
	_effects.set_effect(&"fome", roundi(hunger * 100.0), HudStyle.need_color(HudStyle.FOOD_COLOR, hunger), true, true)
	_effects.set_effect(&"sede", roundi(thirst * 100.0), HudStyle.need_color(HudStyle.THIRST_COLOR, thirst), true, true)


## Linha de estados (fome, sede e, depois, outros efeitos do jogador).
func get_effects() -> HudEffectsRow:
	return _effects


func get_life_bar() -> HudBar:
	return _life_bar


func get_stamina_bar() -> HudBar:
	return _stamina_bar


func _on_health_changed(current: float, maximum: float) -> void:
	_life_bar.set_amount(current, maximum)


func _on_stamina_changed(current: float, maximum: float) -> void:
	_stamina_bar.set_amount(current, maximum)


func _make_bar(icon_name: String, color: Color, pos: Vector2) -> HudBar:
	var bar := HudBar.new()
	_place(bar, pos)
	bar.size = Vector2(HudStyle.px(BAR_SIZE.x), HudStyle.px(BAR_SIZE.y))
	bar.setup(icon_name, color)
	return bar


func _place(control: Control, pos: Vector2) -> void:
	control.position = Vector2(HudStyle.px(pos.x), HudStyle.px(pos.y))
	add_child(control)
