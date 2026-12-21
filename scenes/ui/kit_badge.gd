class_name KitBadge
extends Control
## Selo de "construção": um martelo desenhado com formas, no canto do slot de um kit.
##
## Não recebe cliques. O desenho é todo em _draw, então não precisa de arte.

const BADGE_SIZE: Vector2 = Vector2(20, 20)
const COLOR_BACK: Color = Color(0.1, 0.09, 0.07, 0.9)
const COLOR_RIM: Color = Color(0.95, 0.8, 0.4, 1)
const COLOR_HANDLE: Color = Color(0.75, 0.55, 0.3, 1)
const COLOR_HEAD: Color = Color(0.85, 0.87, 0.9, 1)


func _init() -> void:
	custom_minimum_size = BADGE_SIZE
	size = BADGE_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var center := BADGE_SIZE / 2.0
	draw_circle(center, 9.5, COLOR_BACK)
	draw_arc(center, 9.0, 0.0, TAU, 24, COLOR_RIM, 1.5)
	# Cabo na diagonal e cabeça do martelo no alto à direita.
	draw_line(Vector2(5.5, 14.5), Vector2(12.0, 8.0), COLOR_HANDLE, 2.5)
	var head := PackedVector2Array([
		Vector2(9.0, 4.5), Vector2(15.5, 11.0), Vector2(13.0, 13.0), Vector2(7.0, 7.0)
	])
	draw_colored_polygon(head, COLOR_HEAD)
