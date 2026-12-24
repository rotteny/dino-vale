class_name OrganizeBar
extends HBoxContainer
## Botão "Organizar" e a escolha do critério, em cima de uma grade. A escolha fica nas
## configurações; escolher já organiza e o botão repete o critério atual.

signal organize_requested(mode: ItemSort.Mode)

var _choice: OptionButton
var _button: Button


func _init() -> void:
	add_theme_constant_override("separation", 4)
	_choice = OptionButton.new()
	_choice.add_theme_font_size_override("font_size", 12)
	_choice.fit_to_longest_item = true
	for mode in ItemSort.MODE_KEYS.size():
		_choice.add_item(ItemSort.MODE_KEYS[mode], mode)
	_choice.item_selected.connect(_on_selected)
	add_child(_choice)
	_button = Button.new()
	_button.add_theme_font_size_override("font_size", 12)
	_button.text = "ORGANIZE_BUTTON"
	_button.pressed.connect(func() -> void: organize_requested.emit(get_mode()))
	add_child(_button)


func _ready() -> void:
	_load()


## Outra tela pode ter trocado o critério: relê ao aparecer.
func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and is_node_ready() and is_visible_in_tree():
		_load()


func get_mode() -> ItemSort.Mode:
	return _choice.selected as ItemSort.Mode


func get_choice() -> OptionButton:
	return _choice


func get_button() -> Button:
	return _button


func _load() -> void:
	_choice.select(UiSettings.get_sort_mode())


func _on_selected(index: int) -> void:
	UiSettings.set_sort_mode(index as ItemSort.Mode)
	organize_requested.emit(get_mode())
