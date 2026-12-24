class_name DinoCard
extends Control
## Cartão do dino no canto superior direito: espécie e nível, Vida, Vigor, Comida e Carga,
## e uma linha de ícones de estado (modo defensor/passivo, casal, filhote, cuidado).
##
## Aparece com o dino montado ou com a mira num dino do jogador (o HUD decide quem e liga
## `bind_dino`). Só mostra; os valores vêm dos nós do dino, lidos a cada `REFRESH_SECONDS`.

## O golpe não coletou porque a carga está cheia (o host espaça o aviso).
signal cargo_full(dino_title: String)

const CARD_SIZE: Vector2 = Vector2(290.0, 170.0)
const TOP_MARGIN: float = 14.0
const RIGHT_MARGIN: float = 6.0
const REFRESH_SECONDS: float = 0.2
## Posições dentro do cartão, na referência 1600x900.
const ICON_POS: Vector2 = Vector2(35.0, 15.0)
const NAME_RECT: Rect2 = Rect2(63.0, 13.0, 150.0, 24.0)
const LEVEL_RIGHT: float = 255.0
const BARS_ORIGIN: Vector2 = Vector2(36.0, 43.0)
const BAR_PITCH: float = 19.0
const BAR_WIDTH: float = 219.0
const EFFECTS_POS: Vector2 = Vector2(36.0, 123.0)
const PASSIVE_COLOR: Color = Color(0.72, 0.7, 0.62, 0.7)

var _dino: Dino
var _mounted: bool = false
## Há uma tela cheia por cima: o cartão não aparece.
var _covered: bool = false
var _clock: float = 0.0
## Peso que o host mandou do dino montado (cliente), e se já chegou.
var _net_weight: float = 0.0
var _has_net_weight: bool = false
var _net_slots: int = 0
var _name_label: Label
var _level_label: Label
var _hint_label: Label
var _life_bar: HudBar
var _stamina_bar: HudBar
var _food_bar: HudBar
var _carry_bar: HudBar
var _effects: HudEffectsRow


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var block := Vector2(HudStyle.px(CARD_SIZE.x), HudStyle.px(CARD_SIZE.y))
	anchor_left = 1.0
	anchor_right = 1.0
	offset_right = -HudStyle.px(RIGHT_MARGIN)
	offset_left = offset_right - block.x
	offset_top = HudStyle.px(TOP_MARGIN)
	offset_bottom = offset_top + block.y
	var shade := TextureRect.new()
	shade.texture = HudStyle.SHADE_CARD
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var icon := HudStyle.make_icon(HudStyle.px(19.0))
	icon.texture = HudStyle.get_icon("dino")
	icon.modulate = HudStyle.CARD_ICON_COLOR
	_place(icon, ICON_POS)
	_name_label = HudStyle.make_label(14)
	_place(_name_label, NAME_RECT.position)
	_name_label.size = Vector2(HudStyle.px(NAME_RECT.size.x), HudStyle.px(NAME_RECT.size.y))
	_name_label.clip_text = true
	_level_label = HudStyle.make_label(12, HORIZONTAL_ALIGNMENT_RIGHT)
	_place(_level_label, Vector2(LEVEL_RIGHT - 70.0, NAME_RECT.position.y))
	_level_label.size = Vector2(HudStyle.px(70.0), HudStyle.px(NAME_RECT.size.y))
	_life_bar = _make_bar(0, "vida", HudStyle.LIFE_COLOR)
	_stamina_bar = _make_bar(1, "stamina", HudStyle.STAMINA_COLOR)
	_food_bar = _make_bar(2, "comida", HudStyle.FOOD_COLOR)
	_carry_bar = _make_bar(3, "peso", HudStyle.NEUTRAL_COLOR)
	_effects = HudEffectsRow.new()
	_effects.columns = 7
	_place(_effects, EFFECTS_POS)
	# A dica de desmontar fica discreta, logo abaixo do cartão.
	_hint_label = HudStyle.make_label(11, HORIZONTAL_ALIGNMENT_RIGHT)
	_hint_label.modulate.a = 0.7
	_place(_hint_label, Vector2(LEVEL_RIGHT - 220.0, CARD_SIZE.y - 4.0))
	_hint_label.size = Vector2(HudStyle.px(220.0), HudStyle.px(16.0))
	visible = false


func _process(delta: float) -> void:
	tick(delta)


## Relê os valores do dino de tempos em tempos (público para os testes).
func tick(delta: float) -> void:
	if not visible:
		return
	_clock += delta
	if _clock >= REFRESH_SECONDS:
		_clock = 0.0
		refresh()


## Mostra um dino. Com null, esconde o cartão. `mounted` liga a dica de desmontar.
func bind_dino(dino: Dino, mounted: bool = false) -> void:
	if dino != _dino:
		_disconnect_dino()
		_dino = dino
		_has_net_weight = false
		if is_instance_valid(_dino):
			# No cliente o despawn tira o dino da árvore antes de liberar: solta na saída.
			_dino.tree_exiting.connect(bind_dino.bind(null))
		if is_instance_valid(_dino) and _dino.bag != null:
			_dino.bag.cargo_status.connect(_on_cargo_status)
			_dino.bag.cargo_full.connect(_on_cargo_full)
	_mounted = mounted and is_instance_valid(dino)
	_hint_label.visible = _mounted
	_hint_label.text = "%s · %s" % [
		tr("HUD_DISMOUNT_HINT").format({"key": get_action_key_name("mount")}),
		tr("HUD_DINO_HINT").format({"key": get_action_key_name("whistle_follow_one")}),
	]
	refresh()


func set_covered(covered: bool) -> void:
	if covered != _covered:
		_covered = covered
		refresh()


func get_dino() -> Dino:
	return _dino if is_instance_valid(_dino) else null


## Atualiza título, barras e ícones a partir do dino de agora.
func refresh() -> void:
	var dino := get_dino()
	visible = dino != null and not dino.health.is_dead() and not _covered
	if not visible:
		return
	_name_label.text = tr(dino.species.name_key).to_upper()
	_level_label.text = tr("HUD_DINO_LEVEL").format({"level": dino.genes.get_level()})
	_life_bar.set_amount(dino.health.get_health(), dino.health.max_health)
	_stamina_bar.set_amount(dino.stamina.get_stamina(), dino.stamina.max_stamina)
	_refresh_food(dino)
	_refresh_carry(dino)
	_refresh_states(dino)


## A barra é sempre em relação à barriga do adulto, então a de quem cresce não passa do teto
## da idade; o número mostra "comida/teto".
func _refresh_food(dino: Dino) -> void:
	var capacity := dino.get_food_capacity()
	var amount := minf(dino.food, capacity)
	var text := str(roundi(amount / dino.species.max_food * 100.0))
	if not dino.is_adult():
		text += "/%d" % roundi(capacity / dino.species.max_food * 100.0)
	_food_bar.set_amount(amount, dino.species.max_food, text)


func get_life_bar() -> HudBar:
	return _life_bar


func get_stamina_bar() -> HudBar:
	return _stamina_bar


func get_food_bar() -> HudBar:
	return _food_bar


func get_carry_bar() -> HudBar:
	return _carry_bar


func get_effects() -> HudEffectsRow:
	return _effects


func get_title_text() -> String:
	return _name_label.text


func get_level_text() -> String:
	return _level_label.text


## Texto da dica de desmontar. Vazio se a dica está escondida.
func get_hint_text() -> String:
	return _hint_label.text if _hint_label.visible else ""


func _refresh_carry(dino: Dino) -> void:
	# Na saída da árvore os filhos saem antes do dino: a bolsa já pode estar fora.
	var capacity := dino.bag.get_capacity() if dino.bag != null and dino.bag.is_inside_tree() else 0.0
	# Quem não hospeda só sabe o peso do dino montado (o host manda).
	var known := dino.bag != null and capacity > 0.0 and (multiplayer.is_server() or _has_net_weight)
	_carry_bar.visible = known
	if not known:
		return
	var weight := dino.bag.get_weight() if multiplayer.is_server() else _net_weight
	var used := dino.bag.get_used_slots() if multiplayer.is_server() else _net_slots
	_carry_bar.set_amount(weight, capacity, "%d · %d/%d" % [roundi(weight), used, dino.bag.get_total_slots()])
	_carry_bar.set_color(HudStyle.carry_color(weight, capacity))


func _refresh_states(dino: Dino) -> void:
	var defender := dino.behavior == Defender.Mode.DEFENDER
	_effects.set_effect(&"escudo", 1, HudStyle.GOOD_COLOR if defender else PASSIVE_COLOR)
	_effects.set_effect(&"casal", 1 if dino.has_mate else 0, HudStyle.GOOD_COLOR)
	_effects.set_effect(&"vinculo", 1 if dino.is_cared else 0, HudStyle.GOOD_COLOR)
	_effects.set_effect(&"dino", 0 if dino.is_adult() else 1, HudStyle.GOOD_COLOR)


func _on_cargo_status(weight: float, _capacity: float, used_slots: int) -> void:
	_net_weight = weight
	_net_slots = used_slots
	_has_net_weight = true
	refresh()


func _on_cargo_full() -> void:
	if is_instance_valid(_dino):
		cargo_full.emit(_dino.get_title())


func _disconnect_dino() -> void:
	if not is_instance_valid(_dino):
		return
	if _dino.tree_exiting.is_connected(bind_dino):
		_dino.tree_exiting.disconnect(bind_dino)
	if _dino.bag == null:
		return
	if _dino.bag.cargo_status.is_connected(_on_cargo_status):
		_dino.bag.cargo_status.disconnect(_on_cargo_status)
	if _dino.bag.cargo_full.is_connected(_on_cargo_full):
		_dino.bag.cargo_full.disconnect(_on_cargo_full)


func _make_bar(row: int, icon_name: String, color: Color) -> HudBar:
	var bar := HudBar.new()
	_place(bar, BARS_ORIGIN + Vector2(0.0, row * BAR_PITCH))
	bar.size = Vector2(HudStyle.px(BAR_WIDTH), HudStyle.px(16.0))
	bar.setup(icon_name, color)
	return bar


func _place(control: Control, pos: Vector2) -> void:
	control.position = Vector2(HudStyle.px(pos.x), HudStyle.px(pos.y))
	add_child(control)


## Nome da tecla (ou botão) ligada a uma ação, lida do InputMap: se o jogador trocar a
## tecla, a dica acompanha. Prefere teclado; sem teclado, devolve o nome da ação.
static func get_action_key_name(action: StringName) -> String:
	if not InputMap.has_action(action):
		return String(action)
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			var key := event as InputEventKey
			var code := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
			return OS.get_keycode_string(code)
	return String(action)
