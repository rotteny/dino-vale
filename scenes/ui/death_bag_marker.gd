class_name DeathBagMarker
extends Control
## Marcador discreto das sacolinhas de morte do jogador deste computador: um ícone pequeno e a
## distância, no ponto da tela ou preso na borda, do lado em que ela está. Só mostra; a
## sacolinha é do host (`LootBag`) e o marcador some quando ela é recolhida.

## Folga até as bordas, em pixels. A de baixo passa por cima da barra rápida.
const MARGIN: float = 28.0
const BOTTOM_MARGIN: float = 170.0
## A esta distância (m) o facho da sacolinha já basta.
const HIDE_DISTANCE: float = 4.0
const HEIGHT: float = 0.8
const COLOR: Color = Color(1.0, 0.85, 0.45, 0.85)
const FONT_SIZE: int = 12

var _player: Player
## {"position": ponto na tela, "distance": metros} de cada marcador, para o desenho e os testes.
var _marks: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func bind_player(player: Player) -> void:
	_player = player


func _process(_delta: float) -> void:
	tick()


## Público para os testes não esperarem quadros.
func tick() -> void:
	var before := _marks.size()
	_marks.clear()
	var camera := get_viewport().get_camera_3d()
	if _player != null and camera != null and not _player.is_menu_open() and not _player.is_dead():
		for node: Node in get_tree().get_nodes_in_group(LootBag.GROUP):
			var bag := node as LootBag
			if bag == null or bag.is_queued_for_deletion() or bag.dropped_item != &"" \
					or bag.owner_name != _player.player_name:
				continue
			var distance := bag.global_position.distance_to(_player.global_position)
			if distance <= HIDE_DISTANCE:
				continue
			var point := bag.global_position + Vector3.UP * HEIGHT
			var local := camera.global_transform.affine_inverse() * point
			var projected := camera.unproject_position(point) if local.z < -camera.near else Vector2.ZERO
			_marks.append({
				"position": place(local, projected, local.z < -camera.near, size),
				"distance": roundi(distance),
			})
	if before > 0 or not _marks.is_empty():
		queue_redraw()


func get_marks() -> Array[Dictionary]:
	return _marks


## Onde desenhar: no ponto projetado, se ele cabe na tela; senão na borda, na direção do
## alvo (`local` é o alvo visto pela câmera; atrás dela, sem lado, vai para baixo).
static func place(local: Vector3, projected: Vector2, in_front: bool, screen: Vector2) -> Vector2:
	var area := Rect2(MARGIN, MARGIN, screen.x - MARGIN * 2.0, screen.y - MARGIN - BOTTOM_MARGIN)
	if in_front and area.has_point(projected):
		return projected
	var direction := Vector2(local.x, -local.y)
	if in_front:
		direction = projected - area.get_center()
	if direction.length_squared() < 0.0001:
		direction = Vector2.DOWN
	var half := area.size * 0.5
	var reach := minf(
		half.x / maxf(absf(direction.x), 0.0001), half.y / maxf(absf(direction.y), 0.0001)
	)
	return area.get_center() + direction * reach


func _draw() -> void:
	var font := ThemeDB.fallback_font
	for mark in _marks:
		var at: Vector2 = mark["position"]
		# A sacolinha: corpo redondo e o nó em cima.
		draw_circle(at, 7.5, Color(0.0, 0.0, 0.0, 0.55))
		draw_circle(at + Vector2(0.0, 1.0), 5.0, COLOR)
		draw_circle(at + Vector2(0.0, -5.0), 2.2, COLOR)
		var text := "%d m" % mark["distance"]
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
		var corner := at + Vector2(-width * 0.5, 20.0)
		draw_string_outline(font, corner, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 4, Color.BLACK)
		draw_string(font, corner, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, COLOR)
