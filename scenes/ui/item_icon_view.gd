class_name ItemIconView
extends Control
## Mostra o ícone de um item: a imagem de ItemIcons ou, se o item não
## tem arte nem malha, um quadrado colorido com as iniciais do nome.
##
## Os filhos são criados no código porque o widget é pequeno e usado em vários
## lugares (slot, receita, detalhe). Ele não recebe cliques: quem está em volta responde.

var _texture_rect: TextureRect
var _fallback: ColorRect
var _initials: Label


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_texture_rect = TextureRect.new()
	_texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_texture_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_texture_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_fallback = ColorRect.new()
	_fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_initials = Label.new()
	_initials.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_initials.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_initials.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fallback.add_child(_initials)
	for child: Control in [_texture_rect, _fallback]:
		child.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(child)
	_initials.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_item(null)


## Troca o item mostrado (null esvazia o ícone).
func set_item(item: ItemData) -> void:
	_texture_rect.texture = null
	_texture_rect.hide()
	_fallback.hide()
	if item == null:
		return
	var icon := ItemIcons.get_icon(item)
	if icon != null:
		_texture_rect.texture = icon
		_texture_rect.show()
	else:
		_fallback.color = ItemIcons.get_fallback_color(item)
		_initials.text = ItemIcons.get_initials(tr(item.name_key))
		_fallback.show()


func is_showing_icon() -> bool:
	return _texture_rect.visible


func is_showing_fallback() -> bool:
	return _fallback.visible
