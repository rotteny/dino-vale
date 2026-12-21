class_name EquipBadge
extends Control
## Selo "E" no canto do item que está equipado (vestido ou na mão). Mesmo estilo do selo
## de martelo dos kits (KitBadge). Não recebe cliques.

const BADGE_SIZE: Vector2 = Vector2(20, 20)
const COLOR_BACK: Color = Color(0.1, 0.09, 0.07, 0.9)
const COLOR_RIM: Color = Color(0.55, 0.85, 0.5, 1)


func _init() -> void:
	custom_minimum_size = BADGE_SIZE
	size = BADGE_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var center := BADGE_SIZE / 2.0
	draw_circle(center, 9.5, COLOR_BACK)
	draw_arc(center, 9.0, 0.0, TAU, 24, COLOR_RIM, 1.5)
	var font := ThemeDB.fallback_font
	var text_size := font.get_string_size("E", HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
	draw_string(font, Vector2(center.x - text_size.x / 2.0, center.y + 4.5), "E", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, COLOR_RIM)
