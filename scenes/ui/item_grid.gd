class_name ItemGrid
extends ScrollContainer
## Grade de slots (os mesmos InventorySlot da mochila) com rolagem, para mostrar uma lista de itens
## com ícone e quantidade. Os slots são reaproveitados a cada atualização, então o foco do
## controle não se perde quando o conteúdo muda.

## Um slot foi clicado (ou escolhido com A/Enter). Pode estar vazio.
signal slot_pressed(slot: InventorySlot)
## Duplo clique ou Y do controle num item.
signal item_activated(item: ItemData)
## Clique direito num item.
signal item_context(item: ItemData)

const COLUMNS: int = 4
## Linhas à vista; o que passar disso rola.
const VISIBLE_ROWS: int = 3
const SEPARATION: int = 4

var _grid: GridContainer
var _slots: Array[InventorySlot] = []
var _group: ButtonGroup
var _can_drop: Callable
var _drop: Callable


func _init() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	follow_focus = true
	custom_minimum_size.y = VISIBLE_ROWS * InventorySlot.SLOT_SIZE.y + (VISIBLE_ROWS - 1) * SEPARATION
	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override("h_separation", SEPARATION)
	_grid.add_theme_constant_override("v_separation", SEPARATION)
	add_child(_grid)


## Grupo de seleção (duas grades podem dividir o mesmo) e o que aceitar ao soltar um arrasto
## sobre um slot: `can_drop(data) -> bool` e `drop(data)`.
func setup(group: ButtonGroup, can_drop: Callable, drop: Callable) -> void:
	_group = group
	_can_drop = can_drop
	_drop = drop
	_resize(COLUMNS * VISIBLE_ROWS)


## Mostra os itens na ordem do dicionário; o resto da grade fica vazio.
func set_items(amounts: Dictionary[ItemData, int]) -> void:
	_resize(maxi(VISIBLE_ROWS, ceili(amounts.size() / float(COLUMNS))) * COLUMNS)
	var items: Array = amounts.keys()
	for i in _slots.size():
		if i < items.size():
			_slots[i].set_content(items[i], amounts[items[i]])
		else:
			_slots[i].set_content(null, 0)


func get_slots() -> Array[InventorySlot]:
	return _slots


## O slot que guarda este item, ou null.
func get_slot_for(item: ItemData) -> InventorySlot:
	for slot in _slots:
		if slot.item == item:
			return slot
	return null


func _resize(count: int) -> void:
	while _slots.size() < count:
		var slot := InventorySlot.new()
		slot.button_group = _group
		slot.always_activates = true
		slot.pressed.connect(slot_pressed.emit.bind(slot))
		slot.activated.connect(item_activated.emit)
		slot.context_requested.connect(func(item: ItemData, _at: Vector2) -> void: item_context.emit(item))
		# Sem função de arrastar: o slot continua usando a dele.
		slot.set_drag_forwarding(
			Callable(),
			func(_at: Vector2, data: Variant) -> bool: return _can_drop.call(data),
			func(_at: Vector2, data: Variant) -> void: _drop.call(data)
		)
		_grid.add_child(slot)
		_slots.append(slot)
	while _slots.size() > count:
		var last: InventorySlot = _slots.pop_back()
		_grid.remove_child(last)
		last.queue_free()
