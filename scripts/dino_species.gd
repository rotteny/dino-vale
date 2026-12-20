class_name DinoSpecies
extends Resource
## Ficha de uma espécie. Todos os dinos usam a mesma cena e mudam só a ficha.

## Identificador único e estável. Será usado em saves e na rede.
@export var id: StringName
## Chave do nome em data/traducoes/texts.csv.
@export var name_key: String

@export_group("Modelo")
@export var model: PackedScene
@export var model_scale: float = 1.0
## Começo do nome das animações no modelo. O resto é Idle, Walk, Run...
@export var animation_prefix: String
## Cápsula de colisão deitada, em metros.
@export var body_radius: float = 1.0
@export var body_length: float = 4.0

@export_group("Atributos")
@export var max_health: float = 100.0
## Dano de cada golpe (atributo Força).
@export var strength: float = 10.0
## Velocidades fixas da espécie, em metros por segundo (GDD).
@export var walk_speed: float = 1.5
@export var run_speed: float = 6.0

@export_group("Comportamento")
## Ferido e com a vida abaixo desta fração, ele foge em vez de revidar.
## Com 1.0, a espécie sempre foge.
@export_range(0.0, 1.0) var flee_health_fraction: float = 0.25
## Distância do centro do dino em que o golpe alcança, em metros.
@export var attack_range: float = 4.0
## Segundos entre o começo do golpe e o impacto.
@export var attack_hit_time: float = 0.35
@export var attack_cooldown: float = 1.5
## Acima desta distância ele desiste de perseguir ou para de fugir.
@export var forget_distance: float = 25.0
## Até onde ele passeia em volta do ponto de origem.
@export var wander_radius: float = 8.0
