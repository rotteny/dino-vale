class_name InventoryPanel
extends PanelContainer
## Lista do que o jogador carrega. Abre e fecha com a ação "toggle_inventory".

var _inventory: Inventory
## Receitas mostradas, cada uma com a ação que a fabrica.
var _recipes: Dictionary[StringName, RecipeData] = {}

@onready var _items_label: Label = %ItemsLabel
@onready var _weight_label: Label = %WeightLabel
@onready var _recipe_label: Label = %RecipeLabel


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_inventory"):
		visible = not visible


func bind_inventory(inventory: Inventory, recipes: Dictionary[StringName, RecipeData]) -> void:
	_inventory = inventory
	_recipes = recipes
	_inventory.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	var items := _inventory.get_items()
	_items_label.text = tr("INVENTORY_EMPTY") if items.is_empty() else _list_items(items, "\n")
	_weight_label.text = tr("INVENTORY_WEIGHT").format(
		{"current": "%.1f" % _inventory.get_weight(), "max": "%.0f" % _inventory.max_weight}
	)
	var lines: PackedStringArray = []
	for action in _recipes:
		var recipe := _recipes[action]
		lines.append(tr("INVENTORY_RECIPE").format({
			"key": _get_key_name(action),
			"name": tr(recipe.name_key),
			"cost": _list_items(recipe.ingredients, ", "),
		}))
	_recipe_label.text = "\n".join(lines)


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
