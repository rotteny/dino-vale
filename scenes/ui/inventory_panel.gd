class_name InventoryPanel
extends PanelContainer
## Menu do Tab: o que o jogador carrega, o que ele pode construir e o que pode criar.
##
## Cada receita é um botão com o nome, o atalho e o custo ("Galho 3/5"), com o
## que falta em vermelho. Sem material o botão fica desabilitado. O painel só
## avisa (sinais) o que o jogador escolheu; quem constrói é o Builder, e quem
## cria itens é o Crafter. Funciona com mouse, teclado e controle (foco de UI).

## O jogador clicou numa construção: o HUD fecha o painel e inicia o posicionamento.
signal build_requested(recipe: RecipeData)
## O jogador clicou numa receita de item (dardos): a criação é imediata.
signal craft_requested(recipe: RecipeData)

## Cores do custo: o que já tem e o que falta.
const COLOR_ENOUGH: String = "#d6d6d6"
const COLOR_MISSING: String = "#ff6b5e"
const COLOR_DISABLED_NAME: String = "#8a8a8a"

var _inventory: Inventory
## Receitas mostradas, cada uma com a ação que a fabrica.
var _recipes: Dictionary[StringName, RecipeData] = {}
## Um item por receita: {"recipe", "action", "button", "label"}.
var _entries: Array[Dictionary] = []

@onready var _items_label: Label = %ItemsLabel
@onready var _weight_label: Label = %WeightLabel
@onready var _build_list: VBoxContainer = %BuildList
@onready var _craft_list: VBoxContainer = %CraftList


## Tab abre e fecha; Esc fecha. Usa _input (e não _unhandled_input) porque, com um
## botão em foco, a interface consumiria o Tab para trocar de foco.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_inventory"):
		set_open(not visible)
	elif visible and event.is_action_pressed("ui_cancel"):
		set_open(false)
	else:
		return
	get_viewport().set_input_as_handled()


func set_open(open: bool) -> void:
	visible = open
	if open:
		_refresh()
		_focus_first_enabled()


func bind_inventory(inventory: Inventory, recipes: Dictionary[StringName, RecipeData]) -> void:
	_inventory = inventory
	_recipes = recipes
	_build_entries()
	_inventory.changed.connect(_refresh)
	_refresh()


## Os botões das receitas, na ordem em que aparecem.
func get_entries() -> Array[Dictionary]:
	return _entries


func get_button(recipe: RecipeData) -> Button:
	for entry in _entries:
		if entry["recipe"] == recipe:
			return entry["button"]
	return null


## O texto (com BBCode) mostrado dentro do botão da receita.
func get_entry_text(recipe: RecipeData) -> String:
	for entry in _entries:
		if entry["recipe"] == recipe:
			return (entry["label"] as RichTextLabel).text
	return ""


func _build_entries() -> void:
	for entry in _entries:
		(entry["button"] as Button).queue_free()
	_entries.clear()
	for action in _recipes:
		var recipe := _recipes[action]
		# Receita com cena vira construção; com item, vira criação.
		var is_building := recipe.result_scene != null
		var button := Button.new()
		button.custom_minimum_size = Vector2(0, 56)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var label := RichTextLabel.new()
		label.bbcode_enabled = true
		label.scroll_active = false
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# O texto vive dentro do botão, assim cada parte do custo pode ter sua cor.
		label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		label.offset_left = 10.0
		label.offset_top = 4.0
		label.offset_right = -10.0
		label.offset_bottom = -4.0
		button.add_child(label)
		button.pressed.connect(_on_entry_pressed.bind(recipe, is_building))
		(_build_list if is_building else _craft_list).add_child(button)
		_entries.append({"recipe": recipe, "action": action, "button": button, "label": label})


func _refresh() -> void:
	if _inventory == null:
		return
	var items := _inventory.get_items()
	_items_label.text = tr("INVENTORY_EMPTY") if items.is_empty() else _list_items(items, "\n")
	_weight_label.text = tr("INVENTORY_WEIGHT").format(
		{"current": "%.1f" % _inventory.get_weight(), "max": "%.0f" % _inventory.max_weight}
	)
	for entry in _entries:
		var recipe: RecipeData = entry["recipe"]
		var enough := _inventory.has_items(recipe.ingredients)
		(entry["button"] as Button).disabled = not enough
		(entry["label"] as RichTextLabel).text = _make_entry_text(entry["action"], recipe, enough)


## Duas linhas: "[F] Fogueira" e o custo, com cada ingrediente tem/precisa.
func _make_entry_text(action: StringName, recipe: RecipeData, enough: bool) -> String:
	var parts: PackedStringArray = []
	for item in recipe.ingredients:
		var needed := recipe.ingredients[item]
		var owned := _inventory.get_amount(item)
		var color := COLOR_ENOUGH if owned >= needed else COLOR_MISSING
		parts.append("[color=%s]%s %d/%d[/color]" % [color, tr(item.name_key), owned, needed])
	var name_color := COLOR_ENOUGH if enough else COLOR_DISABLED_NAME
	return "[color=%s][b][lb]%s] %s[/b][/color]\n%s" % [
		name_color, _get_key_name(action), tr(recipe.name_key), ", ".join(parts)
	]


func _on_entry_pressed(recipe: RecipeData, is_building: bool) -> void:
	if is_building:
		build_requested.emit(recipe)
	else:
		craft_requested.emit(recipe)


## Dá o foco ao primeiro botão habilitado, para o controle e o teclado já navegarem.
func _focus_first_enabled() -> void:
	for entry in _entries:
		var button: Button = entry["button"]
		if not button.disabled:
			button.grab_focus()
			return


func _list_items(items: Dictionary[ItemData, int], separator: String) -> String:
	var lines: PackedStringArray = []
	for item in items:
		lines.append("%s x%d" % [tr(item.name_key), items[item]])
	return separator.join(lines)


## Nome da tecla ligada à ação, lido do Input Map.
func _get_key_name(action: StringName) -> String:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			return OS.get_keycode_string((event as InputEventKey).physical_keycode)
	return "?"
