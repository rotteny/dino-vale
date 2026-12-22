class_name SaddleBack
extends Resource
## O dorso de uma espécie, em cortes, medido no modelo: é por ele que a manta da
## sela se molda (SaddleMesh). Gerado por tools/selas/build_saddle_backs.gd; não editar à mão.
##
## As coordenadas são as da sela (origem no meio do assento, frente em -Z). Cada
## corte é uma linha que desce do alto do dorso para os dois lados, com pontos a
## cada `spacing` metros: os índices vão de -samples (lado -X) a +samples (+X).

## Posição de cada corte no comprimento, da frente para trás.
@export var stations: PackedFloat32Array
@export var spacing: float = 0.08
@export var samples: int = 20
## Por fora: o ponto mais alto do corpo nas animações (parado, andando e correndo).
@export var outer: PackedVector2Array
## Por dentro: o corpo parado. A manta preenche o vão entre os dois.
@export var inner: PackedVector2Array
## Altura mínima do topo do assento (o Stego senta entre as placas, acima do couro).
@export var seat_floor: float = -10.0


## Ponto do corte `station` a `arc` metros do alto do dorso (negativo = lado -X).
func get_point(station: int, arc: float, inside: bool = false) -> Vector2:
	var points := inner if inside else outer
	var at := clampf(arc / spacing + samples, 0.0, samples * 2.0)
	var first := mini(int(at), samples * 2 - 1)
	var row := station * (samples * 2 + 1)
	return points[row + first].lerp(points[row + first + 1], at - first)


## Como get_point, entre dois cortes, na posição `z`.
func get_point_at(z: float, arc: float, inside: bool = false) -> Vector2:
	var last := stations.size() - 1
	var next := 1
	while next < last and stations[next] < z:
		next += 1
	var weight := clampf(inverse_lerp(stations[next - 1], stations[next], z), 0.0, 1.0)
	return get_point(next - 1, arc, inside).lerp(get_point(next, arc, inside), weight)
