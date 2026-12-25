class_name FirstStepsHint
extends VBoxContainer
## O objetivo atual dos primeiros passos: duas linhas pequenas no canto superior direito (o
## texto e o que falta). Só mostra; quem decide o que foi feito é FirstSteps, no host.

const GROUP: StringName = &"first_steps_hint"
const FONT_SIZE: int = 14
const MARGIN: float = 16.0
const GAP: float = 8.0
const DONE_SECONDS: float = 2.0
const NEXT_SECONDS: float = 3.0
const REFRESH_SECONDS: float = 0.25
## Até esta distância (m), o contador da doma usa o número do dino mais perto.
const TAMING_LOOK_RADIUS: float = 12.0
const TEXT_COLOR: Color = Color("e2dece")
const COUNTER_COLOR: Color = Color("c6bbab")
const DONE_COLOR: Color = Color("9fd67a")
## Nomes curtos dos botões do controle, pelo índice.
const PAD_NAMES: Dictionary[int, String] = {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_BACK: "Back", JOY_BUTTON_START: "Start",
	JOY_BUTTON_LEFT_STICK: "LS", JOY_BUTTON_RIGHT_STICK: "RS",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_DPAD_UP: "D-pad ↑", JOY_BUTTON_DPAD_DOWN: "D-pad ↓",
	JOY_BUTTON_DPAD_LEFT: "D-pad ←", JOY_BUTTON_DPAD_RIGHT: "D-pad →",
}

var _player: Player
## Painéis do canto direito: a linha desce para baixo deles.
var _above: Array[Control] = []
var _text: Label
var _counter: Label
var _enabled: bool = true
var _pad: bool = false
## O passo na tela.
var _shown: FirstStep
## O passo na tela foi cumprido e está saindo.
var _finishing: bool = false
var _done_left: float = 0.0
var _wait_left: float = 0.0
var _refresh_left: float = 0.0


func _ready() -> void:
	add_to_group(GROUP)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 0)
	anchor_left = 1.0
	anchor_right = 1.0
	offset_left = -MARGIN
	offset_right = -MARGIN
	offset_top = MARGIN
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_text = _make_label(TEXT_COLOR)
	_counter = _make_label(COUNTER_COLOR)
	_enabled = UiSettings.is_first_steps_enabled()
	visible = false


func _make_label(color: Color) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 4)
	add_child(label)
	return label


func bind_player(player: Player, above: Array[Control]) -> void:
	_player = player
	_above = above


func set_enabled(on: bool) -> void:
	_enabled = on
	_refresh_left = 0.0
	tick(0.0)
	if _player != null:
		_player.first_steps.changed.emit()


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		_pad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		_pad = false


func _process(delta: float) -> void:
	tick(delta)


## Público para os testes não esperarem quadros.
func tick(delta: float) -> void:
	if _player == null or not _player.first_steps.is_synced():
		visible = false
		return
	var steps := _player.first_steps
	_done_left = maxf(_done_left - delta, 0.0)
	_wait_left = maxf(_wait_left - delta, 0.0)
	_refresh_left -= delta
	if _shown != null and steps.is_done(_shown.id):
		# Cumprido: fica verde um instante, some e a próxima entra depois.
		if not _finishing:
			_finishing = true
			_done_left = DONE_SECONDS
			_wait_left = DONE_SECONDS + NEXT_SECONDS
			_text.add_theme_color_override("font_color", DONE_COLOR)
			_counter.visible = false
		elif _done_left <= 0.0:
			_shown = null
			_finishing = false
	# Passo novo na tela: depois da espera, ou já, se o pendente mudou (voltou atrás).
	var stale := _shown != null and not steps.is_done(_shown.id) and _shown != steps.get_current()
	if (_shown == null and _wait_left <= 0.0) or stale:
		_shown = steps.get_current()
		_finishing = false
		_text.add_theme_color_override("font_color", TEXT_COLOR)
		_done_left = 0.0
		_wait_left = 0.0
		_refresh_left = 0.0
	var gone := _finishing and _done_left <= 0.0
	visible = _enabled and _shown != null and not gone and not _player.is_menu_open() and not _player.is_dead()
	if not visible:
		return
	if _refresh_left <= 0.0:
		_refresh_left = REFRESH_SECONDS
		_refresh_text()
	_place()


## A receita do passo atual, para o topo da lista de criação (null = nenhuma).
func get_pinned_recipe() -> RecipeData:
	if not _enabled or _player == null or not _player.first_steps.is_synced():
		return null
	var step := _player.first_steps.get_current()
	return _get_target_recipe(step) if step != null else null


func get_text() -> String:
	return _text.text if visible else ""


func get_counter_text() -> String:
	return _counter.text if visible and _counter.visible else ""


func is_showing_done() -> bool:
	return visible and _done_left > 0.0


func _refresh_text() -> void:
	var link := _get_target_link(_shown)
	var key := _shown.chain_text_keys[link] if link >= 0 and link < _shown.chain_text_keys.size() else _shown.text_key
	if link < 0 and not _shown.asleep_text_key.is_empty() and _has_sleeping_target(_shown):
		key = _shown.asleep_text_key
	_text.text = tr(key).format({
		"e": _get_key_name(&"interact"),
		"bolsa": _get_key_name(&"toggle_inventory"),
		"montar": _get_key_name(&"mount"),
	})
	if _done_left > 0.0:
		return
	var parts := PackedStringArray()
	var needed := _get_needed(_shown)
	var recipe := _get_target_recipe(_shown)
	var station: StringName = recipe.requires_station if recipe != null else &""
	for item: ItemData in needed:
		# Sem número certo (o dodô de cada nível pede um tanto): só o que há na mochila.
		if needed[item] <= 0:
			parts.append("%s %d" % [tr(item.name_key), _player.inventory.get_amount(item)])
			continue
		# Receita de bancada ou de máquina: ela só usa o que está nela, então é isso que conta.
		# O que ainda está na mochila sai à parte, para o jogador saber que falta pôr.
		var carried := _player.inventory.get_amount(item)
		var is_stored := station != &"" or (recipe != null and recipe.is_mix())
		var owned := carried
		if is_stored:
			owned = _get_bench_amount(item, station)
			if recipe.is_mix():
				owned += _get_machine_amount(item)
		var part := "%s %d/%d" % [tr(item.name_key), mini(owned, needed[item]), needed[item]]
		if is_stored and carried > 0 and owned < needed[item]:
			part += " " + tr("FIRST_STEP_IN_BAG").format({"amount": carried})
		parts.append(part)
	_counter.text = " · ".join(parts)
	_counter.visible = not parts.is_empty()


## Desce para baixo do cartão do dino e do painel de doma, quando estão na tela.
func _place() -> void:
	var top := MARGIN
	for control: Control in _above:
		if control.visible:
			top = maxf(top, control.get_rect().end.y + GAP)
	offset_top = top
	offset_bottom = top


## O que o contador mostra: {item: precisa}.
func _get_needed(step: FirstStep) -> Dictionary:
	var recipe := _get_target_recipe(step)
	if recipe != null:
		return recipe.ingredients
	if step.tame == FirstStep.Tame.ANY:
		return _get_taming_needed(step)
	if not step.items.is_empty():
		return step.items
	if step.tame == FirstStep.Tame.MOUNT:
		var species := _get_suggested()
		if species != null and species.taming_food != null:
			return {species.taming_food: species.taming_food_amount}
	return {}


## O elo que falta da cadeia do passo, ou a sela nos passos de montar. Null se nada a fabricar.
func _get_target_recipe(step: FirstStep) -> RecipeData:
	if step.mount:
		return _get_saddle_recipe()
	var link := _get_target_link(step)
	return step.chain[link] if link >= 0 else null


## O índice do elo que falta na cadeia do passo, ou -1.
func _get_target_link(step: FirstStep) -> int:
	if step.chain.is_empty():
		return -1
	var target := 0
	if _has(step.chain[0]):
		# Ter um elo mais adiante dispensa os anteriores (o pilão já serviu).
		target = 1
		for index in range(1, step.chain.size()):
			if _has(step.chain[index]):
				target = index + 1
	return target if target < step.chain.size() else -1


## Doma livre: cada item pede o que falta ao dino dessa comida que está mais perto (depende do
## nível dele). Sem nenhum por perto, 0 (o contador não promete número).
func _get_taming_needed(step: FirstStep) -> Dictionary:
	var result := {}
	for item: ItemData in step.items:
		var nearest := TAMING_LOOK_RADIUS
		result[item] = 0
		for being: Node in get_tree().get_nodes_in_group(Dino.BEINGS_GROUP):
			var dino := being as Dino
			if dino == null or dino.health.is_dead() or dino.taming.is_tamed() or dino.species.taming_food != item:
				continue
			var distance := dino.global_position.distance_to(_player.global_position)
			if distance < nearest:
				nearest = distance
				result[item] = dino.taming.get_food_remaining()
	return result


## Há um selvagem desmaiado por perto que come um dos itens do passo?
func _has_sleeping_target(step: FirstStep) -> bool:
	for being: Node in get_tree().get_nodes_in_group(Dino.BEINGS_GROUP):
		var dino := being as Dino
		if dino != null and not dino.health.is_dead() and dino.taming.is_asleep() and not dino.taming.is_tamed() \
				and step.items.has(dino.species.taming_food) \
				and dino.global_position.distance_to(_player.global_position) <= TAMING_LOOK_RADIUS:
			return true
	return false


## Quanto do item há guardado nas bancadas desta estação (0 sem estação).
func _get_bench_amount(item: ItemData, station_id: StringName) -> int:
	var total := 0
	if station_id == &"":
		return total
	for bench: CraftingStation in get_tree().get_nodes_in_group(CraftingStation.GROUP):
		if bench.station_id == station_id:
			total += bench.storage.get_amount(item)
	return total


## Quanto do item há nas entradas das máquinas de receita (as misturas usam só o que está nelas).
func _get_machine_amount(item: ItemData) -> int:
	var total := 0
	for machine in _get_recipe_machines():
		total += int(machine.input.get(String(item.id), 0))
	return total


func _get_recipe_machines() -> Array[RecipeMachine]:
	var result: Array[RecipeMachine] = []
	for piece: Node in get_tree().get_nodes_in_group(Bush.STRUCTURES_GROUP):
		if piece is RecipeMachine:
			result.append(piece)
	return result


## Já tem o resultado na mochila, numa bancada ou pronto numa máquina, ou (kit) a peça já está no mundo?
func _has(recipe: RecipeData) -> bool:
	var item := recipe.result_item
	if _player.inventory.get_amount(item) > 0 or _get_bench_amount(item, recipe.requires_station) > 0:
		return true
	# Mistura moída: esperando no pilão ou já guardada numa bancada para o próximo elo.
	if recipe.is_mix():
		for bench: CraftingStation in get_tree().get_nodes_in_group(CraftingStation.GROUP):
			if bench.storage.get_amount(item) > 0:
				return true
		for machine in _get_recipe_machines():
			if machine.batch == String(item.id) and machine.batch_amount > 0:
				return true
	if not item.is_kit() or item.placed_scene == null:
		return false
	for piece: Node in get_tree().get_nodes_in_group(Bush.STRUCTURES_GROUP):
		if piece.scene_file_path == item.placed_scene.resource_path:
			return true
	return false


## A sela da montaria que o jogador já domou e ainda está sem sela (a sugerida primeiro).
func _get_saddle_recipe() -> RecipeData:
	var suggested := _player.first_steps.get_config().suggested_mount
	var species: DinoSpecies = null
	for being: Node in get_tree().get_nodes_in_group(Dino.BEINGS_GROUP):
		var dino := being as Dino
		if dino == null or dino.species.saddle == null or not dino.taming.is_owned_by(_player):
			continue
		if dino.saddle_level > 0:
			return null
		if species == null or dino.species.id == suggested:
			species = dino.species
	if species == null:
		species = _get_suggested()
	if species == null or species.saddle == null:
		return null
	var saddle := species.saddle.get_item(1)
	var recipe := Catalog.find_recipe_for(saddle)
	if _player.inventory.get_amount(saddle) > 0 or (recipe != null and _get_bench_amount(saddle, recipe.requires_station) > 0):
		return null
	return recipe


func _get_suggested() -> DinoSpecies:
	var id := _player.first_steps.get_config().suggested_mount
	return Catalog.get_species(id) if Catalog.has_species(id) else null


## A tecla (ou o botão, se o último toque foi no controle) ligada à ação no InputMap.
func _get_key_name(action: StringName) -> String:
	for event: InputEvent in InputMap.action_get_events(action):
		if _pad and event is InputEventJoypadButton:
			var button := (event as InputEventJoypadButton).button_index
			return PAD_NAMES.get(button, str(button))
		if not _pad and event is InputEventKey:
			var key := event as InputEventKey
			var code := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
			return OS.get_keycode_string(code)
	return String(action)
