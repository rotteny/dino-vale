class_name MapLayout
extends Resource
## O mapa de teste: tamanho, zonas e relevo. Só dados e contas de terreno (sem nós), para o
## terreno, o espalhador de recursos e a população usarem as mesmas respostas em todo
## computador. O relevo é determinístico: mesma semente, mesma altura em qualquer máquina.

const DEFAULT_PATH: String = "res://data/mapa/mapa.tres"
## Morros, montanhas e vulcão.
const RELIEF_PATH: String = "res://data/mapa/relevo.tres"
## Passo das diferenças que medem a inclinação, em metros.
const SLOPE_STEP: float = 1.0
## Quanto um ponto salvo pode estar abaixo do chão antes de ser posto em cima dele.
const BURIED_TOLERANCE: float = 0.2

## Metade do lado do mapa, em metros (200 dá 400 x 400).
@export var half_size: float = 200.0
@export var seed: int = 62
## Até que distância do centro o chão é plano (o mapa antigo cabia em 40 m).
@export var flat_radius: float = 70.0
@export var flat_fade: float = 40.0
## Altura máxima do relevo, em metros, e frequência do ruído.
@export var relief_height: float = 3.2
@export var relief_frequency: float = 0.007
## Nos últimos metros do mapa o chão sobe como uma serra, para ninguém sair andando.
@export var edge_width: float = 22.0
@export var edge_rise: float = 7.0
@export var zones: Array[ZoneData] = []
## Recursos fora das zonas (o "resto" do mapa).
@export var rest_trees: int = 40
@export var rest_rocks: int = 30
@export var rest_bushes: int = 20

var relief: MapRelief:
	get:
		if relief == null:
			relief = load(RELIEF_PATH) as MapRelief
		return relief

var _noise: FastNoiseLite


static func load_default() -> MapLayout:
	return load(DEFAULT_PATH) as MapLayout


## Altura do chão em (x, z), em metros.
func height_at(x: float, z: float) -> float:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.seed = seed
		_noise.frequency = relief_frequency
		_noise.fractal_octaves = 3
	var mask := smoothstep(flat_radius, flat_radius + flat_fade, Vector2(x, z).length())
	var open := 1.0
	for zone in zones:
		if zone.flat:
			open = minf(open, smoothstep(zone.radius, zone.radius + 25.0, Vector2(x, z).distance_to(zone.center)))
	var height := _noise.get_noise_2d(x, z) * relief_height * 1.6 * minf(mask, open) + relief.height_at(x, z) * open
	var into_edge := maxf(absf(x), absf(z)) - (half_size - edge_width)
	if into_edge > 0.0:
		height += pow(minf(into_edge / edge_width, 1.2), 2.0) * edge_rise
	return height


func ground_point(x: float, z: float) -> Vector3:
	return Vector3(x, height_at(x, z), z)


## Inclinação do chão em (x, z), em graus.
func slope_at(x: float, z: float) -> float:
	var dx := height_at(x + SLOPE_STEP, z) - height_at(x - SLOPE_STEP, z)
	var dz := height_at(x, z + SLOPE_STEP) - height_at(x, z - SLOPE_STEP)
	return rad_to_deg(atan(Vector2(dx, dz).length() / (2.0 * SLOPE_STEP)))


## Posição guardada num save: quem ficou debaixo de um relevo que não existia sobe para o chão.
func lift_above_ground(point: Vector3) -> Vector3:
	var ground := height_at(point.x, point.z)
	if point.y < ground - BURIED_TOLERANCE:
		point.y = ground + 0.15
	return point


## A zona que contém o ponto, ou null (as zonas não se sobrepõem).
func zone_at(point: Vector3) -> ZoneData:
	for zone in zones:
		if zone.contains(point):
			return zone
	return null


func get_zone(zone_id: StringName) -> ZoneData:
	for zone in zones:
		if zone.id == zone_id:
			return zone
	return null


## Zona que mantém a espécie e fica mais perto do ponto. Null se nenhuma mantém.
func find_zone_for(species_id: StringName, near: Vector3) -> ZoneData:
	var best: ZoneData = null
	var best_distance := INF
	for zone in zones:
		if zone.get_spawn(species_id) == null:
			continue
		var distance := Vector2(near.x, near.z).distance_to(zone.center) - zone.radius
		if distance < best_distance:
			best_distance = distance
			best = zone
	return best
