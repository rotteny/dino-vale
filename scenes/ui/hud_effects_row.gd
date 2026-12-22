class_name HudEffectsRow
extends Control
## Linha de ícones pequenos de estado, cada um com um número opcional (fome, sede, efeitos...).
##
## `set_effect` mostra ou esconde um ícone; a ordem é a da primeira vez que ele aparece.
## Cresce para a direita; passando de `columns`, quebra para a linha de baixo (ou de cima).

const ICON_SIZE: float = 18.0
const PITCH_X: float = 32.0
const PITCH_Y: float = 25.0

## Ícones por linha antes de quebrar.
var columns: int = 16
## 1 quebra para baixo, -1 para cima.
var wrap_direction: int = 1

var _slots: Dictionary[StringName, Dictionary] = {}
var _order: Array[StringName] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Mostra o efeito `effect_id` (nome do PNG em assets/ui/hud/icons). Com `count` 0 ou menos
## ele some, a não ser que `always_show` esteja ligado (fome e sede mostram até o 0).
## O número só aparece com mais de 1, ou sempre com `show_number`.
func set_effect(effect_id: StringName, count: int, color: Color, show_number: bool = false, always_show: bool = false) -> void:
	if not _slots.has(effect_id):
		_create_slot(effect_id)
	var slot := _slots[effect_id]
	var shown := always_show or count > 0
	slot["shown"] = shown
	slot["count"] = count
	slot["color"] = color
	var icon: TextureRect = slot["icon"]
	var label: Label = slot["label"]
	icon.modulate = color
	label.text = str(count)
	label.visible = shown and (show_number or count > 1)
	icon.visible = shown
	_relayout()


func clear_effects() -> void:
	for effect_id in _order:
		set_effect(effect_id, 0, Color.WHITE)


func has_effect(effect_id: StringName) -> bool:
	return _slots.has(effect_id) and _slots[effect_id]["shown"]


func get_count(effect_id: StringName) -> int:
	return _slots[effect_id]["count"] if _slots.has(effect_id) else 0


func get_color(effect_id: StringName) -> Color:
	return _slots[effect_id]["color"] if _slots.has(effect_id) else Color.WHITE


func get_label_text(effect_id: StringName) -> String:
	return (_slots[effect_id]["label"] as Label).text if has_effect(effect_id) and (_slots[effect_id]["label"] as Label).visible else ""


func get_shown_count() -> int:
	var total := 0
	for effect_id in _order:
		if _slots[effect_id]["shown"]:
			total += 1
	return total


func _create_slot(effect_id: StringName) -> void:
	var icon := HudStyle.make_icon(HudStyle.px(ICON_SIZE))
	icon.texture = HudStyle.get_icon(String(effect_id))
	icon.visible = false
	add_child(icon)
	var label := HudStyle.make_label(10, HORIZONTAL_ALIGNMENT_LEFT)
	label.visible = false
	add_child(label)
	_slots[effect_id] = {"icon": icon, "label": label, "shown": false, "count": 0, "color": Color.WHITE}
	_order.append(effect_id)


func _relayout() -> void:
	var index := 0
	for effect_id in _order:
		var slot := _slots[effect_id]
		if not slot["shown"]:
			continue
		var origin := Vector2(
			(index % columns) * HudStyle.px(PITCH_X),
			wrap_direction * floori(index / float(columns)) * HudStyle.px(PITCH_Y))
		(slot["icon"] as Control).position = origin
		(slot["label"] as Control).position = origin + Vector2(HudStyle.px(ICON_SIZE) - 2.0, HudStyle.px(ICON_SIZE) - 8.0)
		index += 1
