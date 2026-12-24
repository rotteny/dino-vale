class_name EggItemInfo
extends VBoxContainer
## Barrinhas do ovo guardado, no detalhe do item (bloco 191b). Só a faixa da espécie (guardado
## o ovo não tem temperatura, então não há ponteiro) e, por ovo, o choco parado e o tempo até
## estragar.

## Muitos ovos não podem estourar o painel: mostra os primeiros (são os que saem antes).
const MAX_ROWS: int = 5
## Tamanho das barras na tela, metade da imagem.
const BAR_SCALE: float = 0.5


## Item que não é ovo (ou nenhum) esconde tudo.
func show_item(item: ItemData, inventory: Inventory) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	visible = item != null and item.is_egg()
	if not visible:
		return
	var species := Catalog.get_species(item.egg_species)
	_add_bar(self, EggBars.temperature_bar(species.egg_heat_min, species.egg_heat_max))
	if inventory == null:
		return
	var rows := 0
	for egg in inventory.get_eggs():
		if rows >= MAX_ROWS or StringName(egg["species"]) != item.egg_species:
			continue
		rows += 1
		_add_row(egg)


func _add_row(egg: Dictionary) -> void:
	var incubation := float(egg["incubation"])
	var age := float(egg.get("age", 0.0))
	var integrity := float(egg["integrity"])
	var left := EggRules.spoil_left(age, integrity, EggRules.CARRIED_LOSS)
	var color := EggBars.spoil_color(
		EggRules.is_doomed(left, incubation, 1.0),
		EggRules.spoils_by_integrity(age, integrity, EggRules.CARRIED_LOSS)
	)
	var row := HBoxContainer.new()
	add_child(row)
	_add_bar(row, EggBars.fill_bar(incubation / EggRules.HATCH_SECONDS, EggBars.STORED_HATCH_COLOR))
	_add_bar(row, EggBars.fill_bar(left / EggRules.SPOIL_SECONDS, color))
	var time := Label.new()
	time.text = EggBars.format_time(left)
	time.add_theme_font_size_override("font_size", 12)
	row.add_child(time)


func _add_bar(to: Container, image: Image) -> void:
	var bar := TextureRect.new()
	bar.texture = ImageTexture.create_from_image(image)
	bar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bar.custom_minimum_size = Vector2(image.get_size()) * BAR_SCALE
	bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	to.add_child(bar)
