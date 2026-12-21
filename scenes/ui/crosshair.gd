class_name Crosshair
extends ColorRect
## A mira no centro da tela: um ponto no dia a dia; mirando com arma de disparo,
## também uma cruz aberta, com contorno escuro para aparecer sobre céu e grama.

const GAP: float = 7.0
const LENGTH: float = 11.0
const LINE_WIDTH: float = 2.0
const OUTLINE_WIDTH: float = 4.0
const COLOR_LINE: Color = Color(1.0, 1.0, 1.0, 0.95)
const COLOR_OUTLINE: Color = Color(0.0, 0.0, 0.0, 0.55)

var is_aiming: bool = false


func set_aiming(on: bool) -> void:
	is_aiming = on
	queue_redraw()


func _draw() -> void:
	if not is_aiming:
		return
	var center := size / 2.0
	for direction: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var from := center + direction * GAP
		var to := from + direction * LENGTH
		draw_line(from - direction, to + direction, COLOR_OUTLINE, OUTLINE_WIDTH)
		draw_line(from, to, COLOR_LINE, LINE_WIDTH)
