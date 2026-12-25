class_name BenchPanel
extends ScreenPanel
## Tela das bancadas (rústica, carpinteiro, ferreiro): a mochila à esquerda, o inventário da
## bancada no meio (a mesma troca dos baús, StorageBox) e as receitas à direita. Fabricar aqui usa
## primeiro o que está na bancada (quem confere e cria é o Crafter, no host).

## O jogador quer instalar este kit: a tela fecha e o posicionamento começa.
signal install_requested(kit: ItemData)

const LIST_SIZE: Vector2 = Vector2(390, 340)
const VIEW_WIDTH: float = 580.0
## Quadros de espera pelo kit que vem da bancada antes de instalar (rede).
const INSTALL_WAIT_FRAMES: int = 120

var _station: CraftingStation
var _station_id: StringName = &""
var _list: VBoxContainer
var _recipe_rows: Array[RecipeRow] = []
var _first_steps: FirstStepsHint


func _init() -> void:
	super()
	add_to_group(BenchStorage.BENCH_PANEL_GROUP)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = LIST_SIZE
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 10)
	var at := _view.get_index()
	_rows.remove_child(_view)
	columns.add_child(_view)
	columns.add_child(VSeparator.new())
	columns.add_child(scroll)
	_rows.add_child(columns)
	_rows.move_child(columns, at)
	_view.custom_minimum_size.x = VIEW_WIDTH
	_view.arrangeable = true
	_view.arrange_requested.connect(_on_arrange_requested)
	_view.organize_other_requested.connect(_on_organize_requested)
	var hint := Label.new()
	hint.text = "BENCH_HINT"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 12)
	hint.modulate.a = 0.6
	_view.get_extra().add_child(hint)


func bind_player(player: Player) -> void:
	super(player)
	player.progress.changed.connect(_refresh)


## A receita do passo atual (primeiros passos) vai para o topo, marcada.
func bind_first_steps(hint: FirstStepsHint) -> void:
	_first_steps = hint


func get_station_id() -> StringName:
	return _station_id


## A bancada aberta, ou null.
func get_station() -> CraftingStation:
	return _station if visible else null


func get_recipe_rows() -> Array[RecipeRow]:
	return _recipe_rows


func get_row(recipe: RecipeData) -> RecipeRow:
	for row in _recipe_rows:
		if row.recipe == recipe:
			return row
	return null


## Chamado pelo grupo quando o host abre a bancada para este computador.
func open_for_bench(station: CraftingStation) -> void:
	if station == null or station == get_station():
		return
	if not _can_open():
		# O host já marcou este computador com a bancada aberta: desfaz.
		if _player != null and not visible:
			station.storage.request_close.rpc_id(1)
		return
	_station = station
	_station_id = station.station_id
	station.storage.changed.connect(_refresh)
	station.storage.notice.connect(_on_notice)
	_build_list()
	_show_screen(tr(station.name_key))


func _is_target_valid() -> bool:
	return is_instance_valid(_station) and _station.is_inside_tree() and not _station.is_queued_for_deletion() \
			and _station.global_position.distance_to(_player.global_position) <= CraftingStation.REACH


func _release_target() -> void:
	if is_instance_valid(_station):
		_station.storage.changed.disconnect(_refresh)
		_station.storage.notice.disconnect(_on_notice)
		if _station.is_inside_tree() and _player != null and _player.is_inside_tree():
			_station.storage.request_close.rpc_id(1)
	_station = null


func _refresh() -> void:
	if not visible or not is_instance_valid(_station):
		return
	var storage := _station.storage
	_view.set_content(_bag_stacks(storage.can_store), storage.get_stacks(), storage.get_inside_title(),
			storage.get_slot_count())
	var pinned: RecipeData = _first_steps.get_pinned_recipe() if _first_steps != null else null
	for row in _recipe_rows:
		row.refresh(_player.inventory, true, _player.progress.level, storage)
		row.set_marked(row.recipe == pinned)
		if row.recipe == pinned:
			_list.move_child(row, 0)


func _on_move_requested(item: ItemData, amount: int, from_bench: bool, slot: int) -> void:
	if is_instance_valid(_station):
		_station.storage.request_move.rpc_id(1, String(item.id), amount, not from_bench, slot)


func _on_arrange_requested(from: int, to: int, amount: int) -> void:
	if is_instance_valid(_station):
		_station.storage.request_arrange.rpc_id(1, from, to, amount)


func _on_organize_requested(mode: ItemSort.Mode) -> void:
	if is_instance_valid(_station):
		_station.storage.request_organize.rpc_id(1, mode, TranslationServer.get_locale())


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
		row.craft_pressed.connect(_on_craft_pressed)
		row.install_pressed.connect(_on_install_pressed)
		_recipe_rows.append(row)


func _on_craft_pressed(recipe: RecipeData) -> void:
	if is_instance_valid(_station):
		_player.crafter.craft(recipe, _station)


## O kit recém-feito fica na bancada: para instalar, ele passa primeiro para a mochila. Vão as
## cópias que cabem sem ficar pesado (para a instalação em sequência), e pelo menos uma se a
## mochila não tiver nenhuma.
func _on_install_pressed(kit: ItemData) -> void:
	var carried := _player.inventory.get_amount(kit)
	var stored := _station.storage.get_amount(kit) if is_instance_valid(_station) else 0
	var wanted := mini(stored, maxi(_copies_without_burden(kit), 1 if carried < 1 else 0))
	if wanted > 0:
		_station.storage.request_move.rpc_id(1, String(kit.id), wanted, false, -1)
	if carried < 1:
		if wanted < 1:
			return
		for i in INSTALL_WAIT_FRAMES:
			if _player.inventory.get_amount(kit) > 0:
				break
			await get_tree().process_frame
			if not visible:
				return
		if _player.inventory.get_amount(kit) < 1:
			return
	close()
	install_requested.emit(kit)


## Quantas unidades a mais a mochila leva sem chegar à faixa de pesado.
func _copies_without_burden(item: ItemData) -> int:
	if item.weight <= 0.0:
		return StorageBox.MAX_REQUEST_AMOUNT
	var limit := _player.inventory.max_weight * ProgressionConfig.get_default().heavy_ratio
	return maxi(0, floori((limit - _player.inventory.get_weight() - 0.001) / item.weight))
