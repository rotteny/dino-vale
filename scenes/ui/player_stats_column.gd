class_name PlayerStatsColumn
extends VBoxContainer
## Coluna de atributos do jogador no inventário: título e uma linha por atributo, com barra
## fina (XP) e botão "+" (pontos) quando a linha pede. As linhas vêm de dados (`set_rows`), então
## atributo novo (fome, sede) é só mais um item da lista que o dono da coluna monta.

## Pediu para gastar pontos num atributo (1 com clique, 5 com Shift).
signal spend_requested(attr: StringName, qty: int)

const VALUE_COLOR: Color = Color(0.95, 0.95, 0.95)
const NAME_COLOR: Color = Color(0.6, 0.62, 0.65)
## Cores da linha de Carga: amarela a partir de 80%, vermelha a partir de 100%.
const HEAVY_COLOR: Color = Color(1.0, 0.82, 0.25)
const OVERLOADED_COLOR: Color = Color(1.0, 0.35, 0.3)
const POINTS_COLOR: Color = Color(0.55, 0.9, 0.5)
const FONT_SIZE: int = 14
const NOTE_FONT_SIZE: int = 12
const COLUMN_WIDTH: float = 200.0
## Quantos pontos o Shift + clique gasta de uma vez.
const SHIFT_SPEND: int = 5

var _title: Label
var _list: VBoxContainer
## Uma entrada por linha mostrada: {"box", "name", "value", "action", "bar", "attr"}.
var _views: Array[Dictionary] = []


func _init() -> void:
	custom_minimum_size.x = COLUMN_WIDTH
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 8)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 20)
	_title.text = "PLAYER_STATS_TITLE"
	add_child(_title)
	_list = VBoxContainer.new()
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.add_theme_constant_override("separation", 6)
	add_child(_list)


## Uma linha por item: {"name": chave de tradução, "value": texto já formatado}, e opcionais:
## "color" (cor do valor), "bar" (fração 0 a 1 de uma barra fina), "plus" (atributo que o botão
## "+" aumenta), "plus_tip" (texto do botão), "capped" (mostra "Máx." no lugar do "+"). Reaproveita
## os nós e só troca o que mudou; cresce ou encolhe conforme a lista.
func set_rows(rows: Array[Dictionary]) -> void:
	while _views.size() > rows.size():
		var extra: Dictionary = _views.pop_back()
		_list.remove_child(extra["box"])
		(extra["box"] as Node).queue_free()
	while _views.size() < rows.size():
		_views.append(_make_view())
	for i in rows.size():
		_update_view(_views[i], rows[i])


## Texto de cada linha como "nome: valor" (para os testes).
func get_row_texts() -> PackedStringArray:
	var texts := PackedStringArray()
	for view in _views:
		texts.append("%s: %s" % [(view["name"] as Label).text, (view["value"] as Label).text])
	return texts


## O botão "+" de uma linha, pelo atributo (nulo se a linha não tem ou não está à mostra).
func get_plus_button(attr: StringName) -> Button:
	for view in _views:
		if view["attr"] == attr and (view["plus"] as Button).visible:
			return view["plus"] as Button
	return null


## A cor do valor de uma linha, pela posição (para os testes).
func get_value_color(index: int) -> Color:
	return (_views[index]["value"] as Label).get_theme_color("font_color")


## Barra fina da linha, se ela tem (para os testes).
func get_bar_value(index: int) -> float:
	var bar := _views[index]["bar"] as ProgressBar
	return bar.value if bar.visible else -1.0


## As linhas de hoje, só com o que o jogador tem de fato. Sem `progress`, só Vida, Vigor e a
## proteção da roupa; com ele, o nível, a barra de XP, os três atributos com "+", a Carga com cor
## e os pontos livres. Pura: recebe os nós e devolve dados.
static func build_rows(
	health: Health, stamina: Stamina, equipment: Equipment, progress: PlayerProgress = null, inventory: Inventory = null,
	needs: PlayerNeeds = null
) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if progress != null:
		rows.append_array(_build_level_rows(progress))
	if health != null:
		rows.append(_attribute_row("ATTR_HEALTH", "%d / %d" % [roundi(health.get_health()), roundi(health.max_health)], progress, ProgressionConfig.ATTR_HEALTH))
		# Não há regeneração nem cura no jogo: a coluna diz o que existe.
		if health.get_health() < health.max_health:
			rows.append({"name": "PLAYER_HEALTH_NOTE", "value": "", "note": true})
	if stamina != null:
		rows.append(_attribute_row("ATTR_STAMINA", "%d / %d" % [roundi(stamina.get_stamina()), roundi(stamina.max_stamina)], progress, ProgressionConfig.ATTR_STAMINA))
	if inventory != null:
		var carry := _attribute_row("ATTR_CARRY", "%.1f / %.0f kg" % [inventory.get_weight(), inventory.max_weight], progress, ProgressionConfig.ATTR_CARRY)
		carry["color"] = color_for_band(inventory.get_load_band())
		rows.append(carry)
	if needs != null:
		rows.append(_need_row("HUD_HUNGER", needs.hunger, needs.get_config().max_hunger, needs.get_config().warn_at))
		rows.append(_need_row("HUD_THIRST", needs.thirst, needs.get_config().max_thirst, needs.get_config().thirst_warn_at))
	if equipment != null:
		rows.append({"name": "PLAYER_STAT_ARMOR", "value": "%d%%" % roundi(equipment.get_armor_reduction() * 100.0)})
	if progress != null and progress.free_points > 0:
		rows.append({"name": "PLAYER_FREE_POINTS", "value": str(progress.free_points), "color": POINTS_COLOR})
	return rows


## Cor da linha de Carga: branca, amarela (pesado, 80%) ou vermelha (sobrecarregado, 100%).
static func color_for_band(band: CarryRules.Band) -> Color:
	match band:
		CarryRules.Band.HEAVY:
			return HEAVY_COLOR
		CarryRules.Band.OVERLOADED:
			return OVERLOADED_COLOR
	return VALUE_COLOR


## Linha de fome ou sede: amarela quando baixa, vermelha em 0, sem botão.
static func _need_row(name_key: String, value: float, maximum: float, warn_at: float) -> Dictionary:
	var row := {"name": name_key, "value": "%d / %d" % [roundi(value), roundi(maximum)]}
	if value <= 0.0:
		row["color"] = OVERLOADED_COLOR
	elif value <= warn_at:
		row["color"] = HEAVY_COLOR
	return row


static func _build_level_rows(progress: PlayerProgress) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var player_name := progress.player.player_name if progress.player != null else ""
	rows.append({"name": player_name if not player_name.is_empty() else "PLAYER_LEVEL", "value": "%s %d" % [_tr_static("PLAYER_LEVEL"), progress.level]})
	var needed := progress.get_xp_needed()
	if needed > 0:
		rows.append({"name": "PLAYER_XP", "value": "%d / %d" % [progress.xp, needed], "bar": float(progress.xp) / float(needed)})
	else:
		rows.append({"name": "PLAYER_XP", "value": _tr_static("PLAYER_LEVEL_MAX"), "bar": 1.0})
	return rows


static func _attribute_row(name_key: String, value: String, progress: PlayerProgress, attr: StringName) -> Dictionary:
	var row := {"name": name_key, "value": value}
	if progress == null:
		return row
	if progress.is_capped(attr):
		row["capped"] = true
	elif progress.free_points > 0:
		row["plus"] = attr
		row["plus_tip"] = _tr_static("PLAYER_PLUS_TIP").format(
			{"amount": str(snappedf(progress.get_config().attribute_step(attr), 0.1)).trim_suffix(".0"), "name": _tr_static(name_key)}
		)
	return row


static func _tr_static(key: String) -> String:
	return TranslationServer.translate(key)


func _make_view() -> Dictionary:
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 2)
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 8)
	var name_label := _make_label(NAME_COLOR)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var value_label := _make_label(VALUE_COLOR)
	var plus := Button.new()
	plus.text = "+"
	plus.focus_mode = Control.FOCUS_NONE
	plus.custom_minimum_size = Vector2(26, 0)
	var capped := _make_label(NAME_COLOR)
	capped.text = tr("PLAYER_CAPPED")
	line.add_child(name_label)
	line.add_child(value_label)
	line.add_child(plus)
	line.add_child(capped)
	box.add_child(line)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 6)
	bar.max_value = 1.0
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(bar)
	_list.add_child(box)
	var view := {"box": box, "name": name_label, "value": value_label, "plus": plus, "capped": capped, "bar": bar, "attr": &""}
	plus.pressed.connect(_on_plus_pressed.bind(view))
	return view


func _update_view(view: Dictionary, row: Dictionary) -> void:
	var name_label := view["name"] as Label
	name_label.text = tr(row["name"])
	# Nota: texto pequeno que quebra a linha, na largura da coluna.
	var is_note: bool = row.get("note", false)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if is_note else TextServer.AUTOWRAP_OFF
	name_label.add_theme_font_size_override("font_size", NOTE_FONT_SIZE if is_note else FONT_SIZE)
	(view["value"] as Label).visible = not is_note
	var value := view["value"] as Label
	value.text = str(row["value"])
	value.add_theme_color_override("font_color", row.get("color", VALUE_COLOR))
	var plus := view["plus"] as Button
	view["attr"] = row.get("plus", &"")
	plus.visible = row.has("plus")
	plus.tooltip_text = str(row.get("plus_tip", ""))
	(view["capped"] as Label).visible = row.get("capped", false)
	var bar := view["bar"] as ProgressBar
	bar.visible = row.has("bar")
	bar.value = float(row.get("bar", 0.0))


func _on_plus_pressed(view: Dictionary) -> void:
	if view["attr"] != &"":
		spend_requested.emit(view["attr"], SHIFT_SPEND if Input.is_key_pressed(KEY_SHIFT) else 1)


func _make_label(color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	label.add_theme_color_override("font_color", color)
	return label
