extends SceneTree
## Barra rápida (bloco 236): a tecla e a quantidade não podem se confundir.
## godot --headless --path <worktree> -s tests/hotbar_labels_test.gd

const ErrorCounter = preload("res://tests/error_counter.gd")

var _checks: int = 0
var _fails: int = 0
var _errors := ErrorCounter.new()


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
	print("ok: " if ok else "FALHA: ", what)


func _initialize() -> void:
	OS.add_logger(_errors)
	_run()


func _run() -> void:
	await process_frame
	var view := HotbarSlotView.new()
	view.setup(1)
	root.add_child(view)
	var bag := InventorySlot.new()
	root.add_child(bag)
	bag.position = Vector2(200.0, 0.0)

	var arrow := _find_item(true)
	var tool := _find_item(false)
	_check(arrow != null and tool != null, "catálogo tem munição e ferramenta")
	view.show_state(arrow, 12, false, false)
	bag.set_content(arrow, 12)
	bag.set_hotbar_number(2)
	for i in 3:
		await process_frame

	var key: Label = view._number_label
	var amount: Label = view._amount_label
	_check(key.text == "2", "a tecla é o número do slot")
	_check(view.get_amount_text() == "x12", "a quantidade leva o x")
	var box := view.get_global_rect()
	var key_rect := key.get_global_rect()
	_check(key_rect.get_center().x < box.get_center().x and key_rect.get_center().y < box.get_center().y, "tecla no canto superior esquerdo")
	_check(key_rect.size.x < box.size.x / 2.0 and key_rect.size.y < box.size.y / 2.0, "plaquinha da tecla é pequena: %s em %s" % [key_rect.size, box.size])
	_check(amount.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT and amount.vertical_alignment == VERTICAL_ALIGNMENT_BOTTOM, "quantidade no canto inferior direito")
	_check(key.get_theme_stylebox("normal") is StyleBoxFlat and not amount.get_theme_stylebox("normal") is StyleBoxFlat, "só a tecla tem fundo")
	_check(key.get_theme_color("font_color") != amount.get_theme_color("font_color"), "cores diferentes")
	_check(amount.get_theme_font_size("font_size") > key.get_theme_font_size("font_size"), "quantidade maior que a tecla")
	_check(amount.get_theme_constant("outline_size") > 0 and key.get_theme_constant("outline_size") == 0, "contorno só na quantidade")

	var tag: Label = bag._hotbar_label
	var bag_box := bag.get_global_rect()
	var tag_rect := tag.get_global_rect()
	_check(bag.get_hotbar_text() == "2" and tag.get_theme_stylebox("normal") is StyleBoxFlat, "inventário usa a mesma plaquinha")
	_check(bag_box.encloses(tag_rect) and tag_rect.get_center().x > bag_box.get_center().x and tag_rect.size.y < bag_box.size.y / 2.0,
			"plaquinha no canto superior direito do inventário: %s em %s" % [tag_rect, bag_box])

	view.show_state(tool, 1, true, false)
	_check(view.get_amount_text() == "", "ferramenta não mostra quantidade 1")
	view.show_state(arrow, 0, false, false)
	_check(view.get_amount_text() == "" and view.is_dimmed() and key.modulate.a == 1.0, "sem estoque: apagado, tecla continua legível")

	view.queue_free()
	bag.queue_free()
	await process_frame
	print("RESULT checks=%d fails=%d errors=%d" % [_checks, _fails, _errors.count])
	quit(1 if _fails > 0 or _errors.count > 0 else 0)


func _find_item(ammo: bool) -> ItemData:
	for item in Catalog.get_items():
		if (item.is_ammo() if ammo else item.is_tool()):
			return item
	return null
