class_name SeedPanel
extends ScreenPanel
## Tela do canteiro vazio: as sementes da mochila à esquerda e a cova à direita; levar a semente
## para a cova planta. Os botões ligam e desligam o replantio e a adubação automática. O host
## (GardenBed) confere quem pede, a distância, a semente e se a cova está vazia.
##
## Com uma semente já selecionada na barra rápida, o [E] planta direto, sem abrir a tela.

var _bed: GardenBed
var _replant_button: Button
var _fertilize_button: Button


func _init() -> void:
	super()
	_view.set_single_unit(true)
	_view.set_target_rows(1, 1)
	var actions := HBoxContainer.new()
	_view.get_extra().add_child(actions)
	_replant_button = _make_button(actions)
	_replant_button.pressed.connect(func() -> void: _bed.request_toggle_replant.rpc_id(1))
	_fertilize_button = _make_button(actions)
	_fertilize_button.pressed.connect(func() -> void: _bed.request_fertilize.rpc_id(1))


## Planta direto ou abre a tela. Devolve a chave de um aviso ("" se não há o que avisar).
func plant_or_ask(bed: GardenBed) -> String:
	if _player == null or bed == null or bed.crop_id != &"":
		return ""
	if _bag_stacks(_is_seed).is_empty():
		return "NOTICE_GARDEN_NO_SEED"
	var selected := _player.hotbar.get_slot_item(_player.hotbar.selected_slot)
	if selected != null and _is_seed(selected) and _player.inventory.get_amount(selected) > 0:
		bed.request_plant.rpc_id(1, String(selected.id))
		return ""
	if _can_open():
		_bed = bed
		_show_screen(tr("ITEM_KIT_GARDEN_BED"))
	return ""


func get_bed() -> GardenBed:
	return _bed


func get_replant_button() -> Button:
	return _replant_button


func get_fertilize_button() -> Button:
	return _fertilize_button


func _is_seed(item: ItemData) -> bool:
	return GardenConfig.get_default().get_crop_for_seed(item.id) != null


func _release_target() -> void:
	_bed = null


## Outro plantou, desmontaram ou o jogador se afastou: a tela não vale mais.
func _is_target_valid() -> bool:
	return _bed != null and is_instance_valid(_bed) and _bed.is_inside_tree() and _bed.crop_id == &"" \
			and _player.global_position.distance_to(_bed.global_position) <= GardenBed.REACH


func _refresh() -> void:
	if not visible or _bed == null or not is_instance_valid(_bed):
		return
	_view.set_content(_bag_stacks(_is_seed), [], tr("GARDEN_SEED_SLOT"), 1)


func _update_live() -> void:
	_replant_button.text = tr("GARDEN_REPLANT_ON" if _bed.replant else "GARDEN_REPLANT_OFF")
	_fertilize_button.text = tr("GARDEN_FERTILIZE_ON" if _bed.auto_fertilize else "GARDEN_FERTILIZE_OFF")


func _on_move_requested(item: ItemData, _amount: int, from_target: bool, _slot: int) -> void:
	if from_target or _bed == null or not is_instance_valid(_bed):
		return
	_bed.request_plant.rpc_id(1, String(item.id))
	close()


func _make_button(parent: Node) -> Button:
	var button := Button.new()
	button.add_theme_font_size_override("font_size", 12)
	parent.add_child(button)
	return button
