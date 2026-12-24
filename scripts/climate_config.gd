class_name ClimateConfig
extends Resource
## Números da temperatura ambiente (spec `docs/specs/temperatura-do-jogador.md`, 3.1 e 3.2), em
## unidades de calor: 0 é o dia ameno da clareira. Tudo é @export: o host ajusta trocando o .tres.

const DEFAULT_PATH: String = "res://data/clima/clima.tres"

@export_group("Altitude")
## Altura até onde o ar não esfria, em metros.
@export var altitude_start: float = 22.0
## Frio ganho por metro acima dela.
@export var cold_per_meter: float = 3.0
## Maior frio que a altitude dá sozinha.
@export var max_altitude_cold: float = 140.0

@export_group("Vulcão e lava")
@export var volcano_heat: float = 260.0
## Até esta distância do centro do vulcão (no plano do chão) o calor é o máximo.
@export var volcano_full_radius: float = 25.0
## Daqui para fora o vulcão não esquenta mais; entre os dois, cai em linha reta.
@export var volcano_reach: float = 135.0

@export_group("Noite")
## Somado ao ambiente na noite cheia (negativo esfria). O ciclo é o bloco 194k.
@export var night_heat: float = -40.0
