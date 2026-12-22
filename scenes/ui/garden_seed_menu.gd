class_name GardenSeedMenu
extends CanvasLayer
## Escolha da semente para o canteiro vazio (só no computador de quem apertou [E]). Se a barra
## rápida já tem uma semente selecionada, ou só há um tipo na mochila, planta direto.

var _player: Player
var _bed: GardenBed


## Planta ou abre a lista. Devolve a chave de um aviso ("" se não há o que avisar).
static func plant_or_ask(parent: Node, player: Player, bed: GardenBed) -> String:
	var config := GardenConfig.get_default()
	var held: Array[CropData] = []
	for crop in config.crops:
		if player.inventory.get_amount(crop.seed_item) > 0:
			held.append(crop)
	if held.is_empty():
		return "NOTICE_GARDEN_NO_SEED"
	var selected := player.hotbar.get_slot_item(player.hotbar.selected_slot)
	for crop in held:
		if crop.seed_item == selected or held.size() == 1:
			bed.request_plant.rpc_id(1, String(crop.seed_item.id if held.size() == 1 else selected.id))
			return ""
	var menu := GardenSeedMenu.new()
	menu._player = player
	menu._bed = bed
	parent.add_child(menu)
	menu._build(held)
	return ""


func _build(crops: Array[CropData]) -> void:
	_player.set_menu_open(true)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(panel)
	var list := VBoxContainer.new()
	panel.add_child(list)
	var title := Label.new()
	title.text = tr("GARDEN_PICK_SEED")
	list.add_child(title)
	for crop in crops:
		var button := Button.new()
		button.text = "%s x%d" % [tr(crop.seed_item.name_key), _player.inventory.get_amount(crop.seed_item)]
		button.pressed.connect(_choose.bind(crop.seed_item.id))
		list.add_child(button)
	var cancel := Button.new()
	cancel.text = tr("GARDEN_CANCEL")
	cancel.pressed.connect(_close)
	list.add_child(cancel)
	(list.get_child(1) as Button).grab_focus()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _process(_delta: float) -> void:
	# Outro plantou, desmontaram ou o jogador morreu: a lista não vale mais.
	if not is_instance_valid(_bed) or not _bed.is_inside_tree() or _bed.crop_id != &"" or _player.is_dead():
		_close()


func _choose(seed_id: StringName) -> void:
	if is_instance_valid(_bed) and _bed.is_inside_tree():
		_bed.request_plant.rpc_id(1, String(seed_id))
	_close()


func _close() -> void:
	if is_queued_for_deletion():
		return
	if is_instance_valid(_player):
		_player.set_menu_open(false)
	queue_free()
