class_name BenchPanel
extends ScreenPanel
## Tela das bancadas (rústica, carpinteiro, ferreiro): a mochila à esquerda e as receitas da
## bancada à direita. Cria direto da mochila, como o menu do Tab: a bancada não guarda nada, então
## não há o que mover (quem confere e cria é o Crafter, no host).

## O jogador quer instalar este kit: a tela fecha e o posicionamento começa.
signal install_requested(kit: ItemData)

const LIST_SIZE: Vector2 = Vector2(400, 340)

var _station_id: StringName = &""
var _list: VBoxContainer
var _recipe_rows: Array[RecipeRow] = []
var _first_steps: FirstStepsHint


func _init() -> void:
	super()
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = LIST_SIZE
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	_view.set_other_control(scroll)
	_view.custom_minimum_size.x = 690.0


func bind_player(player: Player) -> void:
	super(player)
	player.progress.changed.connect(_refresh)


## A receita do passo atual (primeiros passos) vai para o topo, marcada.
func bind_first_steps(hint: FirstStepsHint) -> void:
	_first_steps = hint


func get_station_id() -> StringName:
	return _station_id


func get_recipe_rows() -> Array[RecipeRow]:
	return _recipe_rows


func get_row(recipe: RecipeData) -> RecipeRow:
	for row in _recipe_rows:
		if row.recipe == recipe:
			return row
	return null


func open_for_station(station_id: StringName) -> void:
	if not _can_open():
		return
	var station := _find_station(station_id)
	if station == null:
		return
	_station_id = station_id
	_build_list()
	_show_screen(tr(station.name_key))


func _is_target_valid() -> bool:
	return _player.is_near_station(_station_id)


func _refresh() -> void:
	if not visible:
		return
	_view.set_content(_bag_stacks(func(_item: ItemData) -> bool: return true), [], "")
	var pinned: RecipeData = _first_steps.get_pinned_recipe() if _first_steps != null else null
	for row in _recipe_rows:
		row.refresh(_player.inventory, true, _player.progress.level)
		row.set_marked(row.recipe == pinned)
		if row.recipe == pinned:
			_list.move_child(row, 0)


func _build_list() -> void:
	for row in _recipe_rows:
		_list.remove_child(row)
		row.queue_free()
	_recipe_rows.clear()
	for recipe in Catalog.get_recipes():
		if recipe.requires_station != _station_id:
			continue
		var row := RecipeRow.new()
		_list.add_child(row)
		row.setup(recipe)
		row.craft_pressed.connect(_player.crafter.craft)
		row.install_pressed.connect(_on_install_pressed)
		_recipe_rows.append(row)


func _on_install_pressed(kit: ItemData) -> void:
	close()
	install_requested.emit(kit)


func _find_station(station_id: StringName) -> CraftingStation:
	for station: CraftingStation in get_tree().get_nodes_in_group(CraftingStation.GROUP):
		if station.station_id == station_id \
				and station.global_position.distance_to(_player.global_position) <= CraftingStation.REACH:
			return station
	return null
