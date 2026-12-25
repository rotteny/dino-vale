class_name RecipeRow
extends PanelContainer
## Uma receita na lista "Criar": ícone do resultado, nome, ingredientes com
## tem/precisa (vermelho o que falta), o botão "Criar" e, na bancada, "Instalar" se há kit.
##
## Sem material o botão fica desabilitado. A linha só avisa (sinal) que o
## jogador pediu; quem fabrica é o Crafter.

signal craft_pressed(recipe: RecipeData)
## O jogador quer instalar um kit já criado desta receita.
signal install_pressed(kit: ItemData)

const COLOR_ENOUGH: Color = Color("d6d6d6")
const COLOR_MISSING: Color = Color("ff6b5e")
## Cor do aviso de onde o kit se instala.
const COLOR_PLACE: Color = Color("c8b992")
## Marca antes do nome da receita do passo atual.
const MARK: String = "» "
## Tom que acinzenta a linha da receita cuja estação está longe.
const COLOR_FAR: Color = Color(0.55, 0.55, 0.58, 1.0)

var recipe: RecipeData
var craft_button: Button
var install_button: Button
## Falso no menu do Tab: lá o "Instalar" é só o do detalhe do item.
var offers_install: bool = true
var _has_kit: bool = false

## Um rótulo "Madeira 3/5" por ingrediente.
var _chips: Dictionary[ItemData, Label] = {}
var _name_label: Label
var _marked: bool = false
var _station_label: Label
var _level_label: Label
## Onde o kit pode ser instalado (piso, fundação de pedra); vazio se vale em qualquer chão.
var _place_label: Label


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

	_station_label = Label.new()
	_station_label.text = tr(Crafter.get_station_key(recipe.requires_station)) if recipe.requires_station != &"" else ""
	_station_label.add_theme_font_size_override("font_size", 14)
	_station_label.visible = false
	texts.add_child(_station_label)

	_level_label = Label.new()
	_level_label.text = tr("RECIPE_NEEDS_LEVEL").format({"level": recipe.required_level})
	_level_label.add_theme_font_size_override("font_size", 14)
	_level_label.add_theme_color_override("font_color", COLOR_MISSING)
	_level_label.visible = false
	texts.add_child(_level_label)

	_place_label = Label.new()
	var place_key := get_place_key(result)
	_place_label.text = tr(place_key) if place_key != "" else ""
	_place_label.visible = place_key != ""
	_place_label.add_theme_font_size_override("font_size", 14)
	_place_label.add_theme_color_override("font_color", COLOR_PLACE)
	texts.add_child(_place_label)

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

	var buttons := VBoxContainer.new()
	buttons.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	buttons.add_theme_constant_override("separation", 4)
	row.add_child(buttons)
	craft_button = Button.new()
	craft_button.text = tr("INV_CRAFT_BUTTON")
	craft_button.pressed.connect(func() -> void: craft_pressed.emit(recipe))
	buttons.add_child(craft_button)
	# Só construções têm "Instalar", e só aparece quando há kit.
	install_button = Button.new()
	install_button.text = tr("INV_MENU_INSTALL")
	install_button.visible = false
	install_button.pressed.connect(func() -> void: install_pressed.emit(recipe.result_item))
	buttons.add_child(install_button)


## Atualiza "tem/precisa" de cada ingrediente e liga ou desliga o botão.
## Receita de estação fora do alcance (station_in_reach falso) fica cinza, com o
## aviso "Precisa de ...", e o botão Criar desabilitado. Receita acima do nível do jogador
## mostra "Nível N" e também não cria. `bench`: o inventário da bancada aberta, que conta junto
## com a mochila.
func refresh(inventory: Inventory, station_in_reach: bool = true, player_level: int = 1,
		bench: BenchStorage = null) -> void:
	var has_all := true
	for item in _chips:
		var needed := recipe.ingredients[item]
		var owned := inventory.get_amount(item) + (bench.get_amount(item) if bench != null else 0)
		has_all = has_all and owned >= needed
		var label := _chips[item]
		label.text = "%s %d/%d" % [tr(item.name_key), owned, needed]
		label.add_theme_color_override("font_color", COLOR_ENOUGH if owned >= needed else COLOR_MISSING)
	var station_missing := recipe.requires_station != &"" and not station_in_reach
	_station_label.visible = station_missing
	modulate = COLOR_FAR if station_missing else Color.WHITE
	var locked := not recipe.is_unlocked(player_level)
	_level_label.visible = locked
	craft_button.disabled = locked or station_missing or not has_all
	var kits := 0
	if recipe.result_item.is_kit():
		kits = inventory.get_amount(recipe.result_item) + (bench.get_amount(recipe.result_item) if bench != null else 0)
	_has_kit = kits > 0
	install_button.visible = _has_kit and offers_install


## A marca da receita do passo atual (primeiros passos).
func set_marked(on: bool) -> void:
	if on == _marked:
		return
	_marked = on
	_name_label.text = MARK + _name_label.text if on else _name_label.text.trim_prefix(MARK)


func is_marked() -> bool:
	return _marked


## A chave do requisito de instalação do kit, ou "" se ele vai em qualquer chão.
static func get_place_key(item: ItemData) -> String:
	if item.min_foundation_tier > 0:
		return "RECIPE_PLACE_STONE"
	if item.requires_foundation:
		return "RECIPE_PLACE_FOUNDATION"
	if item.grid_piece in [StructureRules.WALL, StructureRules.DOOR, StructureRules.COLUMN]:
		return "RECIPE_PLACE_BY_FLOOR"
	return ""


func get_place_text() -> String:
	return _place_label.text if _place_label.visible else ""


## Ordem na lista (menor primeiro): 0 = dá para agir agora (criar ou instalar), 1 = falta
## material ou estação, 2 = bloqueada por nível. Vale o estado do último refresh.
func get_rank() -> int:
	if not craft_button.disabled or _has_kit:
		return 0
	return 2 if _level_label.visible else 1


## O texto de um ingrediente ("Madeira 3/5").
func get_chip_text(item: ItemData) -> String:
	return _chips[item].text if _chips.has(item) else ""


## O ingrediente está em vermelho (falta)?
func is_chip_missing(item: ItemData) -> bool:
	return _chips.has(item) and _chips[item].get_theme_color("font_color") == COLOR_MISSING



## O aviso "Precisa de bancada rústica" está aparecendo?
func is_station_warning_shown() -> bool:
	return _station_label.visible


## O aviso "Nível N" está aparecendo?
func is_level_warning_shown() -> bool:
	return _level_label.visible


func get_level_text() -> String:
	return _level_label.text


## O texto do aviso de estação.
func get_station_text() -> String:
	return _station_label.text
