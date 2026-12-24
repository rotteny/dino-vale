class_name HeatRules
extends RefCounted
## Contas de temperatura, iguais para ovo, jogador e abrigo (specs `temperatura-do-jogador.md`,
## seção 3, e `calor-do-ovo.md`, seção 2). Só contas: sem nós e sem estado.

## Até esta distância a fonte dá o calor cheio, em metros.
const FULL_HEAT_DISTANCE: float = 1.0


## Calor de uma fonte a `distance` metros: `intensity` cheia até 1 m, em linha reta até 0 em `reach`.
static func source_heat(intensity: float, reach: float, distance: float) -> float:
	if distance >= reach:
		return 0.0
	if distance <= FULL_HEAT_DISTANCE:
		return intensity
	return intensity * (reach - distance) / (reach - FULL_HEAT_DISTANCE)


## Soma do calor de todas as fontes que chegam ao ponto. Parede e andar não bloqueiam.
static func sources_at(point: Vector3, grid: HeatGrid) -> float:
	var total := 0.0
	for source: HeatGrid.Entry in grid.get_near(point):
		total += source_heat(source.intensity, source.reach, source.position.distance_to(point))
	return total


## Temperatura do lugar, sem fontes, roupa nem abrigo: zona + vulcão - altitude + noite.
## Perto do vulcão o frio da altitude some. `night` vai de 0 (dia) a 1 (noite cheia).
static func ambient_at(point: Vector3, layout: MapLayout, config: ClimateConfig, night: float = 0.0) -> float:
	var zone := layout.zone_at(point)
	var zone_heat := zone.ambient_heat if zone != null else 0.0
	var volcano := volcano_factor(point, layout.relief.volcano_center, config)
	var cold := minf(config.max_altitude_cold,
			config.cold_per_meter * maxf(point.y - config.altitude_start, 0.0))
	return zone_heat + config.volcano_heat * volcano - cold * (1.0 - volcano) \
			+ config.night_heat * clampf(night, 0.0, 1.0)


## Quanto o vulcão pesa no ponto, de 0 (longe) a 1 (no centro dele).
static func volcano_factor(point: Vector3, center: Vector2, config: ClimateConfig) -> float:
	var distance := Vector2(point.x, point.z).distance_to(center)
	var span := maxf(config.volcano_reach - config.volcano_full_radius, 0.01)
	return clampf((config.volcano_reach - distance) / span, 0.0, 1.0)
