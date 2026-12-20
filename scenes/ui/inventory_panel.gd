class_name InventoryPanel
extends PanelContainer
## Lista do que o jogador carrega. Abre e fecha com a ação "toggle_inventory".

var _inventory: Inventory
var _recipe: RecipeData

@onready var _items_label: Label = %ItemsLabel
@onready var _weight_label: Label = %WeightLabel
@onready var _recipe_label: Label = %RecipeLabel


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_inventory"):
		visible = not visible


func bind_inventory(inventory: Inventory, recipe: RecipeData) -> void:
	_inventory = inventory
	_recipe = recipe
	_inventory.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	var items := _inventory.get_items()
	_items_label.text = tr("INVENTORY_EMPTY") if items.is_empty() else _list_items(items, "\n")
	_weight_label.text = tr("INVENTORY_WEIGHT").format(
		{"current": "%.1f" % _inventory.get_weight(), "max": "%.0f" % _inventory.max_weight}
	)
	_recipe_label.text = tr("INVENTORY_RECIPE").format(
		{"name": tr(_recipe.name_key), "cost": _list_items(_recipe.ingredients, ", ")}
	)


func _list_items(items: Dictionary[ItemData, int], separator: String) -> String:
	var lines: PackedStringArray = []
	for item in items:
		lines.append("%s x%d" % [tr(item.name_key), items[item]])
	return separator.join(lines)
