class_name NestConfig
extends Resource
## Números do ninho selvagem (docs/specs/ovo-selvagem.md), para o servidor ajustar.

const DEFAULT_PATH: String = "res://data/mapa/ninhos.tres"

## Segundos até a zona poder ter outro ninho da espécie, contados de quando o anterior some.
@export var recharge_seconds: float = 1200.0
## Quanto um ninho dura no chão, em segundos.
@export var nest_seconds: float = 900.0
## De quanto em quanto tempo o host procura quem possa botar, em segundos.
@export var check_seconds: float = 10.0
## Distância mínima entre um ninho novo e qualquer fundação, em metros.
@export var foundation_clearance: float = 50.0
## Até onde a mãe se afasta do ninho passeando, em metros.
@export var mother_radius: float = 10.0
## Quem da espécie está a até isto do ninho se irrita quando levam o ovo, em metros.
@export var anger_radius: float = 30.0
## Quanto dura a raiva, em segundos.
@export var anger_seconds: float = 60.0


static func load_default() -> NestConfig:
	return load(DEFAULT_PATH) as NestConfig
