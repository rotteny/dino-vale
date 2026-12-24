class_name Climate
extends RefCounted
## Serviço de temperatura, consultado por posição (ovo, jogador e abrigo). Junta o ambiente do
## lugar (HeatRules.ambient_at) com as fontes acesas (índice HeatGrid). Não roda nada sozinho:
## quem decide estado do jogo consulta só no host.

## Fontes acesas no mundo. Cada HeatSource entra e sai sozinho.
static var sources := HeatGrid.new()
## Gancho do ciclo de dia e noite (bloco 194k): 0 de dia, 1 na noite cheia.
static var night_factor: float = 0.0

static var _layout: MapLayout
static var _config: ClimateConfig


## O que se sente no ponto, sem abrigo nem proteção de roupa e comida.
static func heat_at(point: Vector3) -> float:
	return ambient_at(point) + sources_at(point)


## Só o lugar (o abrigo do bloco 194j reduz esta parcela, não as fontes).
static func ambient_at(point: Vector3) -> float:
	if _layout == null:
		_layout = MapLayout.load_default()
		_config = load(ClimateConfig.DEFAULT_PATH) as ClimateConfig
	return HeatRules.ambient_at(point, _layout, _config, night_factor)


static func sources_at(point: Vector3) -> float:
	return HeatRules.sources_at(point, sources)
