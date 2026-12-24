class_name ScreenPanel
extends PanelContainer
## Base das telas abertas pelo [E] em máquinas, bancadas e canteiro: título, a troca de dois lados
## (TransferView), aviso, o que fecha a tela e o ajuste à janela. Quem herda diz o que mostrar.

## Aviso para o HUD mostrar (chave de texts.csv).
signal notice(text_key: String)

const FIT_MARGIN: float = 8.0
## O que a barra rápida e a vida ocupam embaixo, em px.
const FIT_BOTTOM_RESERVE: float = 122.0
const PANEL_THEME: Theme = preload("res://assets/ui/rpg_theme.tres")

var _player: Player
var _view: TransferView
var _rows: VBoxContainer
var _title_label: Label
var _notice_label: Label


func _init() -> void:
	theme = PANEL_THEME
	theme_type_variation = &"PanelSolid"
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 6)
	add_child(_rows)
	var header := HBoxContainer.new()
	_rows.add_child(header)
	_title_label = Label.new()
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.add_theme_color_override("font_color", Color(0.95, 0.8, 0.4))
	_title_label.add_theme_font_size_override("font_size", 20)
	header.add_child(_title_label)
	var close_hint := Label.new()
	close_hint.text = "SAWMILL_CLOSE_HINT"
	close_hint.add_theme_color_override("font_color", Color(0.6, 0.62, 0.65))
	close_hint.add_theme_font_size_override("font_size", 13)
	header.add_child(close_hint)
	_rows.add_child(HSeparator.new())
	_view = TransferView.new()
	_view.custom_minimum_size.x = 620.0
	_view.move_requested.connect(_on_move_requested)
	_view.output_move_requested.connect(_on_output_move_requested)
	_rows.add_child(_view)
	_notice_label = Label.new()
	_notice_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.4))
	_notice_label.add_theme_font_size_override("font_size", 13)
	_notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rows.add_child(_notice_label)


## Liga a tela ao jogador local.
func bind_player(player: Player) -> void:
	_player = player
	_view.bind_inventory(player.inventory)
	player.inventory.changed.connect(_refresh)


func get_view() -> TransferView:
	return _view


func get_title_text() -> String:
	return _title_label.text


func get_notice_text() -> String:
	return _notice_label.text


## Cada pilha de um lado como "nome xN" (para os testes). `side`: "you", "input" ou "output".
func get_rows(side: String) -> PackedStringArray:
	var grid := _view.get_output_grid() if side == "output" else _view.get_grid(side == "input")
	var rows: PackedStringArray = []
	for slot in grid.get_slots():
		if slot.item != null:
			rows.append("%s x%d" % [tr(slot.item.name_key), slot.amount])
	return rows


func close() -> void:
	if not visible:
		return
	_release_target()
	hide()
	# Saiu da partida (o host fechou): o jogador já não está na árvore.
	if _player != null and _player.is_inside_tree():
		_player.set_menu_open(false)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if _view.handle_input(event):
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("toggle_inventory") or event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


## Fecha se o alvo sumiu ou o jogador morreu ou se afastou; senão anda as barras.
func _process(_delta: float) -> void:
	if not visible:
		return
	if _player == null or not _player.is_inside_tree() or _player.health.is_dead() or not _is_target_valid():
		close()
		return
	_update_live()
	_place()


## Há jogador e ele está livre para abrir uma tela?
func _can_open() -> bool:
	return _player != null and not visible and not _player.health.is_dead() and not _player.is_ui_busy()


func _show_screen(title: String) -> void:
	_title_label.text = title
	_notice_label.text = ""
	_view.clear_selection()
	show()
	_player.set_menu_open(true)
	_refresh()
	_update_live()
	_place()
	_view.focus_start()


## O que o jogador carrega e o alvo aceita, como pilhas na ordem do Catalog.
func _bag_stacks(accepts: Callable) -> Array:
	var stacks: Array = []
	for item in Catalog.get_items():
		var amount := _player.inventory.get_amount(item)
		if amount > 0 and accepts.call(item):
			stacks.append([item, amount])
	return stacks


## Centrada acima da barra rápida; encolhe se a janela for baixa ou estreita demais.
func _place() -> void:
	if not is_inside_tree():
		return
	var view := get_viewport_rect().size
	var wanted := get_combined_minimum_size()
	size = wanted
	if wanted.x <= 0.0 or wanted.y <= 0.0:
		return
	var factor := minf(1.0, minf((view.y - FIT_MARGIN - FIT_BOTTOM_RESERVE) / wanted.y, (view.x - 2.0 * FIT_MARGIN) / wanted.x))
	pivot_offset = wanted * 0.5
	scale = Vector2(factor, factor)
	var center_y := minf(view.y * 0.5, view.y - FIT_BOTTOM_RESERVE - wanted.y * factor * 0.5)
	position = Vector2(view.x * 0.5, center_y) - wanted * 0.5


func _on_notice(text_key: String) -> void:
	_notice_label.text = tr(text_key)
	notice.emit(text_key)


# O que cada tela diz.

func _is_target_valid() -> bool:
	return false


func _release_target() -> void:
	pass


func _refresh() -> void:
	pass


func _update_live() -> void:
	pass


func _on_move_requested(_item: ItemData, _amount: int, _from_target: bool) -> void:
	pass


func _on_output_move_requested(_item: ItemData, _amount: int) -> void:
	pass
