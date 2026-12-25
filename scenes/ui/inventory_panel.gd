class_name InventoryPanel
extends PanelContainer
## Menu do Tab, no estilo RPG: grade de slots, detalhe do item e lista de receitas.
##
## - Esquerda: a mochila (grade de slots) e a barra de Carga.
## - Meio: detalhe do item selecionado, com o botão "Instalar {nome}" (em destaque) quando é um kit.
## - Direita: "Criar", com abas Construções, Ferramentas e Itens. Receita de estação
##   (bancada rústica) fica cinza longe da estação. Criar uma construção só
##   gera o kit; instalar é uma ação separada: botão do detalhe, "Instalar (N)" na receita,
##   duplo clique, Y do controle ou clique direito no kit (menu "Instalar").
##
## O painel só avisa (sinais) o que o jogador escolheu; quem instala é o Builder
## e quem cria é o Crafter. Funciona com mouse, teclado e controle (foco de UI).

## O jogador quer instalar este kit: o HUD fecha o painel e inicia o posicionamento.
signal install_requested(kit: ItemData)
## O jogador quer criar esta receita (a criação é imediata).
signal craft_requested(recipe: RecipeData)
## O jogador quer pôr o item na barra rápida (index -1 = no primeiro slot livre).
signal hotbar_assign_requested(index: int, item: ItemData)
## O jogador quer esvaziar este slot da barra rápida (pelo controle).
signal hotbar_clear_requested(index: int)
## O jogador quer equipar (ou tirar, se já está equipado) este item.
signal equip_requested(item: ItemData)
## O jogador quer comer ou beber este item (fruta, carne, cantil).
signal use_requested(item: ItemData)
## O jogador quer largar unidades no chão (a pilha escolhida, ou 1); `slot` é o lugar dela.
signal drop_requested(item: ItemData, amount: int, slot: int)
## O jogador quer arrastar (mover, juntar, trocar ou dividir) uma pilha para outro lugar.
signal arrange_requested(from: int, to: int, amount: int)
## O jogador quer tirar o que está neste slot de equipamento.
signal unequip_requested(slot: EquipmentRules.Slot)

## Quantos slots a grade mostra sempre (6 colunas x 5 linhas): os lugares da mochila.
const SLOT_COUNT: int = Inventory.SLOTS
## Janelas baixas (o padrão do projeto é 1152x648): o painel encolhe para caber entre o topo
## da tela e a barra rápida. Margem de cima e o que a barra rápida e a vida ocupam embaixo, em px.
const FIT_TOP_MARGIN: float = 6.0
const FIT_BOTTOM_RESERVE: float = 126.0
const FIT_SIDE_MARGIN: float = 8.0
## Quanto o centro do painel fica acima do meio da tela quando há folga.
const FIT_CENTER_LIFT: float = 28.0
## Ids das entradas do menu de clique direito.
const POPUP_INSTALL: int = 0
const POPUP_CANCEL: int = 1
const POPUP_TO_BAR: int = 2
const POPUP_EQUIP: int = 3
const POPUP_USE: int = 4
const POPUP_DROP: int = 5
const POPUP_DROP_ONE: int = 6
const POPUP_SPLIT: int = 7

## Abas da lista "Criar".
enum Tab { BUILDINGS, TOOLS, ITEMS }
## A cada quantos segundos as receitas reavaliam a bancada enquanto o painel está aberto.
const STATION_CHECK_SECONDS: float = 0.3

var _inventory: Inventory
var _slots: Array[InventorySlot] = []
var _rows: Array[RecipeRow] = []
var _can_craft_filter: CheckBox
## Pilha (lugar e quantidade) de onde saiu o último "Comer"/"Beber"; -1 sem pedido pendente.
var _use_from: int = -1
var _use_amount: int = 0
## De onde vem a receita que sobe para o topo (primeiros passos); pode devolver null.
var _pinned_source: Callable = func() -> RecipeData: return null
## O quadrado escolhido (`stack_index`), quando o item ocupa vários.
var _selected_index: int = -1
var _popup_index: int = -1
## O item selecionado na grade (null = nenhum).
var _selected: ItemData
## A aba aberta da lista "Criar".
var _tab: Tab = Tab.BUILDINGS
var _slot_group := ButtonGroup.new()
var _detail_icon: ItemIconView
## Item que acabou de ser criado: continua selecionado mesmo antes de o inventário
## (que chega pela rede) mostrar a quantidade.
var _pending_select: ItemData
var _popup: PopupMenu
## O item do menu de clique direito aberto agora.
var _popup_item: ItemData
## O slot sob o mouse (para a tecla 1 a 9 atribuir).
var _hovered_slot: InventorySlot
var _hotbar: Hotbar
## Dica discreta dos botões do controle para montar a barra (só com controle).
var _pad_hint: Label
## Já chegou algum botão de controle (vale como controle ligado).
var _pad_seen: bool = false
var _equipment: Equipment
var _strip: EquipmentStrip
var _organize_bar: OrganizeBar
var _drop_button: Button
var _drop_one_button: Button
var _player_stats: PlayerStatsColumn
var _stats_health: Health
var _stats_stamina: Stamina
var _stats_progress: PlayerProgress
var _stats_inventory: Inventory
var _stats_needs: PlayerNeeds
## Diz se há uma estação deste id ao alcance do jogador. Sem ligação, nunca há.
var _station_check: Callable = func(_id: StringName) -> bool: return false
var _station_timer: float = 0.0
## Nível do jogador, para as receitas travadas.
var _level_source: Callable = func() -> int: return 1

## Barrinhas do ovo no detalhe (bloco 191b).
var _egg_info := EggItemInfo.new()

@onready var _slot_grid: GridContainer = %SlotGrid
@onready var _carry_bar: ProgressBar = %CarryBar
@onready var _carry_label: Label = %CarryLabel
@onready var _detail_empty: Label = %DetailEmpty
@onready var _detail_content: VBoxContainer = %DetailContent
@onready var _detail_icon_holder: Control = %DetailIconHolder
@onready var _detail_name: Label = %DetailName
@onready var _detail_kind: Label = %DetailKind
@onready var _detail_amount: Label = %DetailAmount
@onready var _detail_weight: Label = %DetailWeight
@onready var _detail_effect: Label = %DetailEffect
@onready var _install_button: Button = %InstallButton
@onready var _recipe_list: VBoxContainer = %RecipeList
@onready var _buildings_tab: Button = %BuildingsTab
@onready var _tools_tab: Button = %ToolsTab
@onready var _items_tab: Button = %ItemsTab


func _ready() -> void:
	_detail_icon = ItemIconView.new()
	_detail_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_detail_icon_holder.add_child(_detail_icon)
	_resize_slots(SLOT_COUNT)
	var tabs := ButtonGroup.new()
	_buildings_tab.button_group = tabs
	_tools_tab.button_group = tabs
	_items_tab.button_group = tabs
	_buildings_tab.pressed.connect(_set_tab.bind(Tab.BUILDINGS))
	_tools_tab.pressed.connect(_set_tab.bind(Tab.TOOLS))
	_items_tab.pressed.connect(_set_tab.bind(Tab.ITEMS))
	_install_button.pressed.connect(_on_install_pressed)
	resized.connect(_fit_to_viewport)
	_detail_effect.add_sibling(_egg_info)
	visibility_changed.connect(_fit_to_viewport)
	get_viewport().size_changed.connect(_fit_to_viewport)
	_strip = EquipmentStrip.new()
	_strip.slot_pressed.connect(unequip_requested.emit)
	_slot_grid.get_parent().add_child(_strip)
	_slot_grid.get_parent().move_child(_strip, _slot_grid.get_index())
	# Na linha do título da mochila, para o painel não crescer.
	var bag_title := _slot_grid.get_parent().get_node("BagTitle") as Label
	var bag_head := HBoxContainer.new()
	bag_title.add_sibling(bag_head)
	bag_title.reparent(bag_head)
	bag_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_organize_bar = OrganizeBar.new()
	_organize_bar.organize_requested.connect(func(mode: ItemSort.Mode) -> void:
		if _inventory != null:
			_inventory.request_organize(mode))
	bag_head.add_child(_organize_bar)
	# Coluna de atributos do jogador, à direita das receitas.
	var stats_separator := VSeparator.new()
	_player_stats = PlayerStatsColumn.new()
	$Rows/Columns.add_child(stats_separator)
	$Rows/Columns.add_child(_player_stats)
	_style_install_button()
	_build_craft_filter()
	_build_drop_buttons()
	_build_pad_hint()
	_popup = PopupMenu.new()
	_popup.id_pressed.connect(_on_popup_id)
	add_child(_popup)
	_set_tab(Tab.BUILDINGS)
	_update_detail()


## Tab abre e fecha; Esc fecha. Usa _input (e não _unhandled_input) porque, com um
## botão em foco, a interface consumiria o Tab para trocar de foco.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_inventory"):
		set_open(not visible)
	elif visible and event.is_action_pressed("ui_cancel"):
		set_open(false)
	elif not (visible and (_assign_to_hotbar_key(event) or _assign_to_hotbar_pad(event))):
		return
	get_viewport().set_input_as_handled()


func set_open(open: bool) -> void:
	visible = open
	_hovered_slot = null
	_use_from = -1
	if open:
		_station_timer = STATION_CHECK_SECONDS
		var pinned: RecipeData = _pinned_source.call()
		if pinned != null:
			_set_tab(_get_recipe_tab(pinned))
		_refresh()
		_refresh_pad_hint()
		_focus_start()
		if pinned != null:
			_scroll_to(get_row(pinned))


## Liga o painel ao inventário do jogador e cria as linhas de receita.
func bind_inventory(inventory: Inventory) -> void:
	_inventory = inventory
	for row in _rows:
		row.queue_free()
	_rows.clear()
	for recipe in Catalog.get_recipes():
		var row := RecipeRow.new()
		_recipe_list.add_child(row)
		row.setup(recipe)
		row.craft_pressed.connect(craft_requested.emit)
		row.install_pressed.connect(install_requested.emit)
		_rows.append(row)
	if not _inventory.changed.is_connected(_refresh):
		_inventory.changed.connect(_refresh)
	_set_tab(_tab)
	_refresh()


func get_organize_bar() -> OrganizeBar:
	return _organize_bar


func get_slots() -> Array[InventorySlot]:
	return _slots


func get_rows() -> Array[RecipeRow]:
	return _rows


func get_row(recipe: RecipeData) -> RecipeRow:
	for row in _rows:
		if row.recipe == recipe:
			return row
	return null


## O slot que guarda este item, ou null.
func get_slot_for(item: ItemData) -> InventorySlot:
	for slot in _slots:
		if slot.item == item:
			return slot
	return null


## Seleciona o item (null limpa a seleção) e atualiza o detalhe. `index` escolhe o quadrado, quando
## o item ocupa vários.
func select_item(item: ItemData, index: int = -1) -> void:
	_use_from = -1
	_selected = item
	_selected_index = index
	_refresh_selection()
	_update_detail()


func get_selected() -> ItemData:
	return _selected


func get_install_button() -> Button:
	return _install_button


## O texto do detalhe, para os testes: nome, tipo, quantidade, peso e efeito.
func get_detail_texts() -> Dictionary[String, String]:
	return {
		"name": _detail_name.text,
		"kind": _detail_kind.text,
		"amount": _detail_amount.text,
		"weight": _detail_weight.text,
		"effect": _detail_effect.text,
	}


func get_carry_label_text() -> String:
	return _carry_label.text


func is_detail_empty_shown() -> bool:
	return _detail_empty.visible


func is_showing_buildings() -> bool:
	return _tab == Tab.BUILDINGS


func get_tab() -> Tab:
	return _tab


## Abre uma aba da lista "Criar" (mostra só as receitas dela).
func _set_tab(tab: Tab) -> void:
	_tab = tab
	_buildings_tab.set_pressed_no_signal(tab == Tab.BUILDINGS)
	_tools_tab.set_pressed_no_signal(tab == Tab.TOOLS)
	_items_tab.set_pressed_no_signal(tab == Tab.ITEMS)
	_mark_and_filter_rows()


## Ferramenta, sela, roupa e escudo ficam na aba Ferramentas.
func _is_equipment(recipe: RecipeData) -> bool:
	return recipe.is_tool() or (recipe.result_item != null and (recipe.result_item.is_saddle() or recipe.result_item.is_wearable()))


## A aba onde a receita aparece.
func _get_recipe_tab(recipe: RecipeData) -> Tab:
	if recipe.is_building():
		return Tab.BUILDINGS
	return Tab.TOOLS if _is_equipment(recipe) else Tab.ITEMS


func _refresh() -> void:
	if _inventory == null:
		return
	var stacks := _inventory.get_grid_stacks()
	_resize_slots(maxi(stacks.size(), SLOT_COUNT))
	for i in _slots.size():
		var entry: Variant = stacks[i] if i < stacks.size() else null
		_slots[i].stack_index = entry[2] if entry is Array else i
		if entry is Array:
			_slots[i].set_content(entry[0], entry[1])
		else:
			_slots[i].set_content(null, 0)
	_carry_bar.max_value = _inventory.max_weight
	_carry_bar.value = _inventory.get_weight()
	_carry_label.text = tr("INVENTORY_WEIGHT").format(
		{"current": "%.1f" % _inventory.get_weight(), "max": "%.0f" % _inventory.max_weight}
	)
	_refresh_rows()
	_refresh_hotbar_tags()
	_refresh_equipped_tags()
	_drop_selection_if_used_up()
	# O item selecionado pode ter acabado.
	if _selected != null and _inventory.get_amount(_selected) > 0:
		_pending_select = null
	if _selected and _inventory.get_amount(_selected) <= 0 and _selected != _pending_select:
		_selected = null
	_refresh_selection()
	_update_detail()


## Reavalia as linhas de receita: material e bancada por perto.
func _refresh_rows() -> void:
	if _inventory == null:
		return
	for row in _rows:
		var in_reach: bool = row.recipe.requires_station == &"" or _station_check.call(row.recipe.requires_station)
		row.refresh(_inventory, in_reach, _level_source.call())
	_mark_and_filter_rows()


## A ordem é sempre a do Catalog: a receita do passo atual só ganha a marca, e "Posso fazer
## agora" esconde as outras sem mexer na ordem.
func _mark_and_filter_rows() -> void:
	var pinned: RecipeData = _pinned_source.call()
	for row in _rows:
		row.set_marked(row.recipe == pinned)
		row.visible = _get_recipe_tab(row.recipe) == _tab \
				and (not _can_craft_filter.button_pressed or row.get_rank() == 0)


func _build_craft_filter() -> void:
	_can_craft_filter = CheckBox.new()
	_can_craft_filter.text = "INV_CAN_CRAFT_NOW"
	_can_craft_filter.add_theme_font_size_override("font_size", 13)
	_can_craft_filter.modulate.a = 0.85
	_can_craft_filter.toggled.connect(func(_on: bool) -> void: _mark_and_filter_rows())
	var scroll := _recipe_list.get_parent()
	scroll.add_sibling(_can_craft_filter)
	scroll.get_parent().move_child(_can_craft_filter, scroll.get_index())


func get_craft_filter() -> CheckBox:
	return _can_craft_filter


## Rola a lista até a receita, depois de o layout se assentar.
func _scroll_to(row: RecipeRow) -> void:
	await get_tree().process_frame
	if is_instance_valid(row) and row.is_visible_in_tree():
		(_recipe_list.get_parent() as ScrollContainer).ensure_control_visible(row)


## Comeu (ou bebeu) a última unidade da pilha escolhida: nada fica selecionado, para o próximo
## clique em "Comer" não gastar outra pilha sem querer.
func _drop_selection_if_used_up() -> void:
	if _use_from < 0:
		return
	var stack := _inventory.get_slot_stack(_use_from)
	if stack.get("item") != _selected:
		_selected = null
		_selected_index = -1
		_use_from = -1
	elif int(stack.get("amount", 0)) != _use_amount:
		_use_from = -1


## Pede para usar o item escolhido, lembrando de que pilha se falava.
func _request_use(item: ItemData) -> void:
	var slot := _get_selected_slot()
	_use_from = slot.stack_index if slot != null else -1
	_use_amount = slot.amount if slot != null else 0
	use_requested.emit(item)


func _refresh_selection() -> void:
	var chosen := _get_selected_slot()
	for slot in _slots:
		slot.set_pressed_no_signal(slot == chosen)


## O quadrado escolhido: o mesmo lugar, se ainda tem o item; senão o primeiro que o tiver.
func _get_selected_slot() -> InventorySlot:
	if _selected == null:
		return null
	for slot in _slots:
		if slot.stack_index == _selected_index and slot.item == _selected:
			return slot
	return get_slot_for(_selected)


## Unidades da pilha escolhida (0 sem seleção).
func _get_selected_amount() -> int:
	var slot := _get_selected_slot()
	return slot.amount if slot != null else 0


func _resize_slots(count: int) -> void:
	while _slots.size() < count:
		var slot := InventorySlot.new()
		slot.button_group = _slot_group
		slot.pressed.connect(_on_slot_pressed.bind(slot))
		slot.activated.connect(func(_item: ItemData) -> void: _on_slot_activated(slot))
		slot.context_requested.connect(func(_item: ItemData, at: Vector2) -> void: open_slot_menu(slot, at))
		slot.mouse_entered.connect(func() -> void: _hovered_slot = slot)
		slot.mouse_exited.connect(func() -> void: _hovered_slot = null if _hovered_slot == slot else _hovered_slot)
		# Sem função de arrastar: o slot continua usando a dele.
		slot.set_drag_forwarding(
			Callable(),
			func(_at: Vector2, data: Variant) -> bool: return _can_drop(data, slot),
			func(_at: Vector2, data: Variant) -> void: _on_drop(data, slot)
		)
		_slot_grid.add_child(slot)
		_slots.append(slot)
	while _slots.size() > count:
		var last: InventorySlot = _slots.pop_back()
		if _hovered_slot == last:
			_hovered_slot = null
		_slot_grid.remove_child(last)
		last.queue_free()


## Arrasto dentro da mochila: de um quadrado com pilha para outro. O vestido não entra nisso.
func _can_drop(data: Variant, target: InventorySlot) -> bool:
	if _inventory == null or not data is Dictionary or not (data as Dictionary).get("source") is InventorySlot:
		return false
	var source: InventorySlot = (data as Dictionary)["source"]
	return source != target and _slots.has(source) and target.stack_index < Inventory.SLOTS \
			and not _inventory.is_worn_slot(source.stack_index) and not _inventory.is_worn_slot(target.stack_index)


## Shift leva a metade e Ctrl 1 unidade (o resto fica onde estava).
func _on_drop(data: Variant, target: InventorySlot) -> void:
	var source: InventorySlot = (data as Dictionary)["source"]
	if source.item == null:
		return
	var count := source.amount
	if Input.is_key_pressed(KEY_CTRL):
		count = 1
	elif Input.is_key_pressed(KEY_SHIFT):
		count = ceili(source.amount / 2.0)
	arrange_requested.emit(source.stack_index, target.stack_index, count)


## Põe metade da pilha num lugar vazio (menu: serve ao mouse e ao controle).
func _split(from: int) -> void:
	var amount := int(_inventory.get_slot_stack(from).get("amount", 0))
	for index in Inventory.SLOTS:
		if _inventory.get_slot_stack(index).is_empty():
			arrange_requested.emit(from, index, ceili(amount / 2.0))
			return


func _update_detail() -> void:
	var item := _selected
	_detail_empty.visible = item == null
	_detail_content.visible = item != null
	_install_button.visible = item != null and (item.is_placeable() or item.is_equippable() or _is_consumable(item))
	if item != null and item.is_placeable():
		_install_button.text = tr(_place_key(item)).format({"name": tr(item.name_key)})
	elif item != null and item.is_equippable():
		_install_button.text = tr("INV_UNEQUIP" if _is_equipped(item) else "INV_EQUIP")
	elif item != null and _is_consumable(item):
		_install_button.text = tr(_use_key(item))
	if item == null:
		return
	var amount := _get_selected_amount()
	_detail_icon.set_item(item)
	_drop_one_button.visible = amount > 1
	_detail_name.text = tr(item.name_key)
	_detail_kind.text = tr(ItemText.KIND_KEYS[item.get_kind()])
	_detail_amount.text = tr("INV_DETAIL_AMOUNT").format({"amount": amount})
	_detail_weight.text = ItemText.weight_line(item, amount)
	_detail_effect.text = ItemText.describe(item, _inventory, _equipment)
	_egg_info.show_item(item, _inventory)
	var slot := _get_selected_slot()
	if item.is_perishable() and _inventory != null and slot != null:
		var left := float(_inventory.get_slot_stack(slot.stack_index).get("left", item.spoil_epoch_seconds))
		_detail_effect.text += "\n" + ItemText.spoil_line(item, left)


func _on_slot_pressed(slot: InventorySlot) -> void:
	select_item(slot.item, slot.stack_index)


## Duplo clique: kit é instalado, ferramenta e roupa equipam (ou tiram); outros itens só ficam selecionados.
func _on_slot_activated(slot: InventorySlot) -> void:
	var item := slot.item
	if item == null:
		return
	select_item(item, slot.stack_index)
	if item.is_placeable():
		install_requested.emit(item)
	elif item.is_equippable():
		equip_requested.emit(item)
	elif _is_consumable(item):
		_request_use(item)


## Botões pequenos no pé do detalhe: "Largar" (a pilha toda) e "Largar 1". São botões com foco:
## servem ao mouse, ao teclado e ao controle, sem tecla nova.
func _build_drop_buttons() -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_drop_button = _make_drop_button("INV_DROP")
	_drop_button.pressed.connect(_drop_selected.bind(false))
	_drop_one_button = _make_drop_button("INV_DROP_ONE")
	_drop_one_button.pressed.connect(_drop_selected.bind(true))
	row.add_child(_drop_button)
	row.add_child(_drop_one_button)
	_detail_content.add_child(row)


func _make_drop_button(text_key: String) -> Button:
	var button := Button.new()
	button.text = text_key
	button.add_theme_font_size_override("font_size", 13)
	return button


func get_drop_button(one: bool = false) -> Button:
	return _drop_one_button if one else _drop_button


func _drop_selected(one: bool) -> void:
	if _selected != null:
		_drop(_selected, one)


## Larga a pilha escolhida (ou 1 dela).
func _drop(item: ItemData, one: bool) -> void:
	var slot := _get_selected_slot() if item == _selected else get_slot_for(item)
	if slot != null and slot.amount > 0:
		drop_requested.emit(item, 1 if one else slot.amount, slot.stack_index)


func _on_install_pressed() -> void:
	if _selected and _selected.is_placeable():
		install_requested.emit(_selected)
	elif _selected and _selected.is_equippable():
		equip_requested.emit(_selected)
	elif _selected and _is_consumable(_selected):
		_request_use(_selected)


## Texto do botão principal de um item que se coloca no mundo.
func _place_key(item: ItemData) -> String:
	return "INV_PLACE_BUTTON" if item.is_egg() else "INV_INSTALL_BUTTON"


## Dá para comer ou beber (fruta, carne, cantil).
func _is_consumable(item: ItemData) -> bool:
	return item.is_canteen() or item.is_edible_by_player() or item.narcotic_torpor > 0.0 or item.resets_points


## Texto do botão de uso: beber, aplicar (narcótico) ou comer.
func _use_key(item: ItemData) -> String:
	if item.is_canteen() or item.resets_points:
		return "BTN_DRINK"
	return "BTN_APPLY" if item.narcotic_torpor > 0.0 else "BTN_EAT"


## Foco inicial: o primeiro slot com item (ou o primeiro slot), para o teclado e o controle.
func _focus_start() -> void:
	for slot in _slots:
		if slot.item:
			slot.grab_focus()
			return
	_slots[0].grab_focus()


## Seleciona o item que acabou de ser criado. A seleção sobrevive até o inventário
## mostrar o item (no co-op, a resposta do host pode chegar em ordem diferente).
func select_new_item(item: ItemData) -> void:
	_pending_select = item
	select_item(item)


## O menu do clique direito (para os testes).
func get_popup() -> PopupMenu:
	return _popup


## Abre o menu do clique direito de um slot, na posição pedida: "Instalar" (só em kit),
## "Pôr na barra" e "Cancelar". Slot vazio não tem menu (devolve false).
func open_slot_menu(slot: InventorySlot, at: Vector2) -> bool:
	if slot.item == null:
		return false
	select_item(slot.item, slot.stack_index)
	_popup_item = slot.item
	_popup_index = slot.stack_index
	_popup.clear()
	if slot.item.is_placeable():
		_popup.add_item(tr("INV_MENU_PLACE" if slot.item.is_egg() else "INV_MENU_INSTALL"), POPUP_INSTALL)
	if slot.item.is_equippable():
		_popup.add_item(tr("INV_UNEQUIP" if _is_equipped(slot.item) else "INV_EQUIP"), POPUP_EQUIP)
	if _is_consumable(slot.item):
		_popup.add_item(tr(_use_key(slot.item)), POPUP_USE)
	_popup.add_item(tr("INV_MENU_TO_BAR"), POPUP_TO_BAR)
	_popup.add_item(tr("INV_DROP"), POPUP_DROP)
	if slot.amount > 1:
		_popup.add_item(tr("INV_DROP_ONE"), POPUP_DROP_ONE)
		_popup.add_item(tr("INV_MENU_SPLIT"), POPUP_SPLIT)
	_popup.add_item(tr("INV_MENU_CANCEL"), POPUP_CANCEL)
	_popup.popup(Rect2i(Vector2i(at), Vector2i.ZERO))
	return true


func _on_popup_id(id: int) -> void:
	if _popup_item != null and _inventory.get_amount(_popup_item) > 0:
		if id == POPUP_INSTALL and _popup_item.is_placeable():
			install_requested.emit(_popup_item)
		elif id == POPUP_EQUIP and _popup_item.is_equippable():
			equip_requested.emit(_popup_item)
		elif id == POPUP_USE and _is_consumable(_popup_item):
			_request_use(_popup_item)
		elif id == POPUP_DROP or id == POPUP_DROP_ONE:
			_drop(_popup_item, id == POPUP_DROP_ONE)
		elif id == POPUP_SPLIT:
			_split(_popup_index)
		elif id == POPUP_TO_BAR:
			hotbar_assign_requested.emit(-1, _popup_item)
	_popup_item = null


## Dá ao "Instalar" a cor de destaque do tema (dourado do título) e tamanho maior.
func _style_install_button() -> void:
	_install_button.custom_minimum_size = Vector2(0, 52)
	_install_button.add_theme_font_size_override("font_size", 20)
	_install_button.add_theme_color_override("font_color", Color(0.1, 0.08, 0.04))
	_install_button.add_theme_color_override("font_hover_color", Color(0.1, 0.08, 0.04))
	_install_button.add_theme_color_override("font_pressed_color", Color(0.1, 0.08, 0.04))
	_install_button.add_theme_color_override("font_focus_color", Color(0.1, 0.08, 0.04))
	var fills := {"normal": Color(0.95, 0.8, 0.4), "hover": Color(1.0, 0.88, 0.55), "pressed": Color(0.8, 0.65, 0.3)}
	for state in fills:
		var box := StyleBoxFlat.new()
		box.bg_color = fills[state]
		box.set_corner_radius_all(6)
		box.set_content_margin_all(8)
		_install_button.add_theme_stylebox_override(state, box)


## Liga a barra rápida: os slots da mochila mostram o número em que o item está.
func bind_hotbar(hotbar: Hotbar) -> void:
	_hotbar = hotbar
	hotbar.changed.connect(_refresh_hotbar_tags)
	hotbar.changed.connect(_refresh_pad_hint)
	_refresh_hotbar_tags()
	_refresh_pad_hint()


## Liga a pergunta "há esta estação ao alcance?" (o HUD passa Player.is_near_station).
func set_station_check(check: Callable) -> void:
	_station_check = check
	_refresh_rows()


## A receita do passo atual vai para o topo, com uma marca; as demais não mudam de ordem.
func set_pinned_source(source: Callable) -> void:
	_pinned_source = source
	_refresh_rows()


func refresh_pinned() -> void:
	_refresh_rows()


## De onde a lista tira o nível do jogador (receitas com `required_level`).
func set_level_source(source: Callable) -> void:
	_level_source = source
	_refresh_rows()


func _refresh_hotbar_tags() -> void:
	if _hotbar == null:
		return
	for slot in _slots:
		slot.set_hotbar_number(_hotbar.find_slot_of(slot.item) + 1 if slot.item else 0)


## Teclas 1 a 9 com o painel aberto: põem na barra o item do slot sob o mouse
## (ou, sem mouse, o do slot com foco do teclado ou controle).
func _assign_to_hotbar_key(event: InputEvent) -> bool:
	for index in Hotbar.SLOT_COUNT:
		if not event.is_action_pressed(Hotbar.SLOT_ACTIONS[index]):
			continue
		var slot := _hovered_slot
		if slot == null or slot.item == null:
			slot = get_viewport().gui_get_focus_owner() as InventorySlot
		if slot != null and slot.item != null:
			hotbar_assign_requested.emit(index, slot.item)
		return true
	return false


## Controle com o painel aberto: LB/RB andam o cursor da barra (o mesmo do D-pad no jogo)
## e X põe o item no slot do cursor, ou o tira se já está nele. Reaproveita as ações de girar
## construção e de interagir, só pelo botão do controle (o teclado não muda).
func _assign_to_hotbar_pad(event: InputEvent) -> bool:
	if _hotbar == null or not event is InputEventJoypadButton or not event.is_pressed():
		return false
	if not _pad_seen:
		_pad_seen = true
		_refresh_pad_hint()
	if event.is_action_pressed(&"build_rotate_left"):
		_hotbar.select_slot(_hotbar.selected_slot - 1)
	elif event.is_action_pressed(&"build_rotate_right"):
		_hotbar.select_slot(_hotbar.selected_slot + 1)
	elif event.is_action_pressed(&"interact"):
		var item := _pad_item()
		if item == null:
			return true
		if _hotbar.get_slot_item(_hotbar.selected_slot) == item:
			hotbar_clear_requested.emit(_hotbar.selected_slot)
		else:
			hotbar_assign_requested.emit(_hotbar.selected_slot, item)
	else:
		return false
	return true


## O item que o controle está apontando: o do slot com foco; com o foco em um botão, o selecionado.
func _pad_item() -> ItemData:
	var slot := get_viewport().gui_get_focus_owner() as InventorySlot
	return slot.item if slot != null else _selected


func _build_pad_hint() -> void:
	_pad_hint = Label.new()
	_pad_hint.add_theme_font_size_override("font_size", 12)
	_pad_hint.modulate.a = 0.7
	_pad_hint.visible = false
	_slot_grid.get_parent().add_child(_pad_hint)


func _refresh_pad_hint() -> void:
	if _hotbar == null:
		return
	_pad_hint.visible = _pad_seen or not Input.get_connected_joypads().is_empty()
	_pad_hint.text = tr("INV_PAD_HOTBAR").format({"slot": _hotbar.selected_slot + 1})


func get_pad_hint() -> Label:
	return _pad_hint


## Com o painel aberto, reavalia a bancada de tempos em tempos (o jogador pode ser empurrado).
func _process(delta: float) -> void:
	if not visible:
		return
	_station_timer -= delta
	if _station_timer <= 0.0:
		_station_timer = STATION_CHECK_SECONDS
		_refresh_rows()


## Liga a coluna de atributos à vida, ao vigor, ao equipamento, à progressão e à carga do jogador (e a refaz quando mudam).
func bind_player_stats(
	health: Health, stamina: Stamina, equipment: Equipment, progress: PlayerProgress = null, inventory: Inventory = null,
	needs: PlayerNeeds = null
) -> void:
	_stats_health = health
	_stats_stamina = stamina
	_equipment = equipment
	_stats_progress = progress
	_stats_inventory = inventory
	_stats_needs = needs
	if needs != null:
		needs.changed.connect(_refresh_player_stats)
	if progress != null:
		progress.changed.connect(_refresh_player_stats)
		_player_stats.spend_requested.connect(progress.request_spend_point)
	if inventory != null:
		inventory.changed.connect(_refresh_player_stats)
	health.changed.connect(_refresh_player_stats.unbind(2))
	stamina.stamina_changed.connect(_refresh_player_stats.unbind(2))
	equipment.changed.connect(_refresh_player_stats)
	visibility_changed.connect(_refresh_player_stats)
	_refresh_player_stats()


func get_player_stats() -> PlayerStatsColumn:
	return _player_stats


func _refresh_player_stats() -> void:
	if visible:
		_player_stats.set_rows(PlayerStatsColumn.build_rows(_stats_health, _stats_stamina, _equipment, _stats_progress, _stats_inventory, _stats_needs))


## Liga a faixa e os selos ao equipamento do jogador.
func bind_equipment(equipment: Equipment) -> void:
	_equipment = equipment
	_strip.bind_equipment(equipment)
	if not equipment.changed.is_connected(_on_equipment_changed):
		equipment.changed.connect(_on_equipment_changed)
	_on_equipment_changed()


func get_equipment_strip() -> EquipmentStrip:
	return _strip


func _on_equipment_changed() -> void:
	_refresh_equipped_tags()
	_update_detail()


## O item está vestido ou na mão (sem equipamento ligado, nunca está)?
func _is_equipped(item: ItemData) -> bool:
	return _equipment != null and _equipment.is_equipped(item)


func _refresh_equipped_tags() -> void:
	for slot in _slots:
		slot.set_equipped(slot.item != null and _inventory != null and _inventory.is_worn_slot(slot.stack_index))


## Encolhe o painel (sem mexer no desenho) quando a janela é baixa demais para ele: em
## 1280x720 ou mais nada muda; em 1152x648 ele cabe acima da barra rápida em vez de passar
## do topo da tela. A escala é em torno do centro, que já fica acima do centro da tela.
func _fit_to_viewport() -> void:
	if not is_inside_tree():
		return
	var view := get_viewport_rect().size
	var free_height := view.y - FIT_TOP_MARGIN - FIT_BOTTOM_RESERVE
	var free_width := view.x - 2.0 * FIT_SIDE_MARGIN
	var factor := 1.0
	if size.y > 0.0 and size.x > 0.0:
		factor = minf(1.0, minf(free_height / size.y, free_width / size.x))
	pivot_offset = size * 0.5
	scale = Vector2(factor, factor)
	# Centrado um pouco acima do meio, mas nunca descendo sobre a barra de atalhos: o centro
	# sobe o quanto for preciso para a base (já escalada) parar antes da reserva.
	var center := minf(view.y * 0.5 - FIT_CENTER_LIFT, view.y - FIT_BOTTOM_RESERVE - size.y * factor * 0.5)
	var top := center - size.y * 0.5 - view.y * anchor_top
	if not is_equal_approx(offset_top, top):
		var height := size.y
		offset_top = top
		offset_bottom = top + height
