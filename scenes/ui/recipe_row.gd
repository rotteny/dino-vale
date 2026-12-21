class_name RecipeRow
extends PanelContainer
## Uma receita na lista "Criar": ícone do resultado, nome, ingredientes com
## tem/precisa (vermelho o que falta) e o botão "Criar".
##
## Sem material o botão fica desabilitado. A linha só avisa (sinal) que o
## jogador pediu; quem fabrica é o Crafter.

signal craft_pressed(recipe: RecipeData)

const COLOR_ENOUGH: Color = Color("d6d6d6")
const COLOR_MISSING: Color = Color("ff6b5e")

var recipe: RecipeData
var craft_button: Button

## Um rótulo "Galho 3/5" por ingrediente.
var _chips: Dictionary[ItemData, Label] = {}
var _name_label: Label
var _shortcut_label: Label


func _init() -> void:
	theme_type_variation = &"InnerPanel"
	mouse_filter = Control.MOUSE_FILTER_PASS


## Monta a linha para uma receita. Chamar uma vez, logo depois de criar.
func setup(new_recipe: RecipeData) -> void:
	recipe = new_recipe
	var result := recipe.result_item
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)

	var icon := ItemIconView.new()
	icon.custom_minimum_size = Vector2(48, 48)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.set_item(result)
	row.add_child(icon)

	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", 2)
	row.add_child(texts)

	_name_label = Label.new()
	var title := tr(result.name_key)
	if recipe.result_amount > 1:
		title += " x%d" % recipe.result_amount
	_name_label.text = title
	_name_label.add_theme_font_size_override("font_size", 17)
	texts.add_child(_name_label)

	var ingredients := HFlowContainer.new()
	ingredients.add_theme_constant_override("h_separation", 10)
	texts.add_child(ingredients)
	for item in recipe.ingredients:
		var chip := HBoxContainer.new()
		chip.add_theme_constant_override("separation", 3)
		var chip_icon := ItemIconView.new()
		chip_icon.custom_minimum_size = Vector2(22, 22)
		chip_icon.set_item(item)
		chip.add_child(chip_icon)
		var label := Label.new()
		label.add_theme_font_size_override("font_size", 14)
		chip.add_child(label)
		ingredients.add_child(chip)
		_chips[item] = label

	if result.is_kit():
		_shortcut_label = Label.new()
		_shortcut_label.add_theme_font_size_override("font_size", 13)
		_shortcut_label.add_theme_color_override("font_color", Color("9aa0a6"))
		var key := Builder.get_shortcut_key_name(result)
		_shortcut_label.text = tr("INV_INSTALL_SHORTCUT").format({"key": key})
		texts.add_child(_shortcut_label)

	craft_button = Button.new()
	craft_button.text = tr("INV_CRAFT_BUTTON")
	craft_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	craft_button.pressed.connect(func() -> void: craft_pressed.emit(recipe))
	row.add_child(craft_button)


## Atualiza "tem/precisa" de cada ingrediente e liga ou desliga o botão.
func refresh(inventory: Inventory) -> void:
	for item in _chips:
		var needed := recipe.ingredients[item]
		var owned := inventory.get_amount(item)
		var label := _chips[item]
		label.text = "%s %d/%d" % [tr(item.name_key), owned, needed]
		label.add_theme_color_override("font_color", COLOR_ENOUGH if owned >= needed else COLOR_MISSING)
	craft_button.disabled = not inventory.has_items(recipe.ingredients)


## O texto de um ingrediente ("Galho 3/5").
func get_chip_text(item: ItemData) -> String:
	return _chips[item].text if _chips.has(item) else ""


## O ingrediente está em vermelho (falta)?
func is_chip_missing(item: ItemData) -> bool:
	return _chips.has(item) and _chips[item].get_theme_color("font_color") == COLOR_MISSING


func get_shortcut_text() -> String:
	return _shortcut_label.text if _shortcut_label else ""
