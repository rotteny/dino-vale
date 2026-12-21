class_name InventoryPanel
extends PanelContainer
## Menu do Tab, no estilo RPG: grade de slots, detalhe do item e lista de receitas.
##
## - Esquerda: a mochila (grade de slots) e a barra de Carga.
## - Meio: detalhe do item selecionado, com o botão "Instalar {nome}" (em destaque) quando é um kit.
## - Direita: "Criar", com filtros Construções e Itens. Criar uma construção só
##   gera o kit; instalar é uma ação separada: botão do detalhe, "Instalar (N)" na receita,
##   duplo clique, Y do controle ou clique direito no kit (menu "Instalar").
##
## O painel só avisa (sinais) o que o jogador escolheu; quem instala é o Builder
## e quem cria é o Crafter. Funciona com mouse, teclado e controle (foco de UI).

## O jogador quer instalar este kit: o HUD fecha o painel e inicia o posicionamento.
signal install_requested(kit: ItemData)
## O jogador quer criar esta receita (a criação é imediata).
signal craft_requested(recipe: RecipeData)

## Quantos slots a grade tem (6 colunas x 5 linhas).
const SLOT_COUNT: int = 30
## Chave do texto de cada tipo de item.
const KIND_KEYS: Dictionary[ItemData.Kind, String] = {
	ItemData.Kind.RESOURCE: "INV_KIND_RESOURCE",
	ItemData.Kind.FOOD: "INV_KIND_FOOD",
	ItemData.Kind.RATION: "INV_KIND_RATION",
	ItemData.Kind.BUILDING: "INV_KIND_BUILDING",
}

## Ids das entradas do menu de clique direito.
const POPUP_INSTALL: int = 0
const POPUP_CANCEL: int = 1

var _inventory: Inventory
var _slots: Array[InventorySlot] = []
var _rows: Array[RecipeRow] = []
## O item selecionado na grade (null = nenhum).
var _selected: ItemData
## Verdadeiro mostra as receitas de construção; falso, as de item.
var _show_buildings: bool = true
var _slot_group := ButtonGroup.new()
var _detail_icon: ItemIconView
## Item que acabou de ser criado: continua selecionado mesmo antes de o inventário
## (que chega pela rede) mostrar a quantidade.
var _pending_select: ItemData
var _popup: PopupMenu
## O kit do menu de clique direito aberto agora.
var _popup_kit: ItemData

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
@onready var _items_tab: Button = %ItemsTab


func _ready() -> void:
	_detail_icon = ItemIconView.new()
	_detail_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_detail_icon_holder.add_child(_detail_icon)
	for i in SLOT_COUNT:
		var slot := InventorySlot.new()
		slot.button_group = _slot_group
		slot.pressed.connect(_on_slot_pressed.bind(slot))
		slot.activated.connect(_on_slot_activated)
		slot.context_requested.connect(_on_slot_context)
		_slot_grid.add_child(slot)
		_slots.append(slot)
	var tabs := ButtonGroup.new()
	_buildings_tab.button_group = tabs
	_items_tab.button_group = tabs
	_buildings_tab.pressed.connect(_set_filter.bind(true))
	_items_tab.pressed.connect(_set_filter.bind(false))
	_install_button.pressed.connect(_on_install_pressed)
	_style_install_button()
	_popup = PopupMenu.new()
	_popup.add_item(tr("INV_MENU_INSTALL"), POPUP_INSTALL)
	_popup.add_item(tr("INV_MENU_CANCEL"), POPUP_CANCEL)
	_popup.id_pressed.connect(_on_popup_id)
	add_child(_popup)
	_set_filter(true)
	_update_detail()


## Tab abre e fecha; Esc fecha. Usa _input (e não _unhandled_input) porque, com um
## botão em foco, a interface consumiria o Tab para trocar de foco.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_inventory"):
		set_open(not visible)
	elif visible and event.is_action_pressed("ui_cancel"):
		set_open(false)
	else:
		return
	get_viewport().set_input_as_handled()


func set_open(open: bool) -> void:
	visible = open
	if open:
		_refresh()
		_focus_start()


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
	_set_filter(_show_buildings)
	_refresh()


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


## Seleciona o item (null limpa a seleção) e atualiza o detalhe.
func select_item(item: ItemData) -> void:
	_selected = item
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
	return _show_buildings


func _set_filter(show_buildings: bool) -> void:
	_show_buildings = show_buildings
	_buildings_tab.set_pressed_no_signal(show_buildings)
	_items_tab.set_pressed_no_signal(not show_buildings)
	for row in _rows:
		row.visible = row.recipe.is_building() == show_buildings


func _refresh() -> void:
	if _inventory == null:
		return
	# A ordem dos slots segue o Catalog, assim a grade não embaralha a cada mudança.
	var index := 0
	for item in Catalog.get_items():
		var amount := _inventory.get_amount(item)
		if amount > 0 and index < SLOT_COUNT:
			_slots[index].set_content(item, amount)
			index += 1
	while index < SLOT_COUNT:
		_slots[index].set_content(null, 0)
		index += 1
	_carry_bar.max_value = _inventory.max_weight
	_carry_bar.value = _inventory.get_weight()
	_carry_label.text = tr("INVENTORY_WEIGHT").format(
		{"current": "%.1f" % _inventory.get_weight(), "max": "%.0f" % _inventory.max_weight}
	)
	for row in _rows:
		row.refresh(_inventory)
	# O item selecionado pode ter acabado.
	if _selected != null and _inventory.get_amount(_selected) > 0:
		_pending_select = null
	if _selected and _inventory.get_amount(_selected) <= 0 and _selected != _pending_select:
		_selected = null
	_refresh_selection()
	_update_detail()


func _refresh_selection() -> void:
	for slot in _slots:
		slot.set_pressed_no_signal(_selected != null and slot.item == _selected)


func _update_detail() -> void:
	var item := _selected
	_detail_empty.visible = item == null
	_detail_content.visible = item != null
	_install_button.visible = item != null and item.is_kit()
	if item != null and item.is_kit():
		_install_button.text = tr("INV_INSTALL_BUTTON").format({"name": tr(item.name_key)})
	if item == null:
		return
	var amount := _inventory.get_amount(item) if _inventory else 0
	_detail_icon.set_item(item)
	_detail_name.text = tr(item.name_key)
	_detail_kind.text = tr(KIND_KEYS[item.get_kind()])
	_detail_amount.text = tr("INV_DETAIL_AMOUNT").format({"amount": amount})
	_detail_weight.text = tr("INV_DETAIL_WEIGHT").format(
		{"weight": "%.1f" % item.weight, "total": "%.1f" % (item.weight * amount)}
	)
	_detail_effect.text = _describe_effect(item)


## O que o item faz, em uma frase. Só o que já existe no jogo.
func _describe_effect(item: ItemData) -> String:
	match item.get_kind():
		ItemData.Kind.BUILDING:
			return tr("INV_EFFECT_KIT")
		ItemData.Kind.RATION:
			return tr("INV_EFFECT_RATION").format({
				"diet": tr("DIET_" + String(item.ration_diet).to_upper()),
				"speed": "%.1f" % item.taming_speed,
			})
		ItemData.Kind.FOOD:
			return tr("INV_EFFECT_FOOD").format({"value": "%.0f" % item.food_value})
	return tr("INV_EFFECT_RESOURCE")


func _on_slot_pressed(slot: InventorySlot) -> void:
	select_item(slot.item)


## Duplo clique: kit é instalado; outros itens só ficam selecionados.
func _on_slot_activated(item: ItemData) -> void:
	select_item(item)
	if item.is_kit():
		install_requested.emit(item)


func _on_install_pressed() -> void:
	if _selected and _selected.is_kit():
		install_requested.emit(_selected)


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


## Abre o menu "Instalar / Cancelar" de um slot de kit, na posição pedida.
## Slot sem kit não tem menu (devolve false).
func open_slot_menu(slot: InventorySlot, at: Vector2) -> bool:
	if slot.item == null or not slot.item.is_kit():
		return false
	select_item(slot.item)
	_popup_kit = slot.item
	_popup.popup(Rect2i(Vector2i(at), Vector2i.ZERO))
	return true


func _on_slot_context(item: ItemData, at: Vector2) -> void:
	var slot := get_slot_for(item)
	if slot:
		open_slot_menu(slot, at)


func _on_popup_id(id: int) -> void:
	if id == POPUP_INSTALL and _popup_kit != null and _inventory.get_amount(_popup_kit) > 0:
		install_requested.emit(_popup_kit)
	_popup_kit = null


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
