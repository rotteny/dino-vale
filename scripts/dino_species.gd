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
## Quanto cada ponto de nível acrescenta, em fração do valor do nível 1.
@export var health_per_point: float = 0.15
@export var strength_per_point: float = 0.1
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
## Distância em que caça outros seres. Com 0, nunca ataca primeiro.
@export var sight_range: float = 0.0
## Segundos sem caçar depois de matar uma presa.
@export var hunt_rest: float = 60.0
## Até onde ele passeia em volta do ponto de origem.
@export var wander_radius: float = 8.0

@export_group("Doma")
## Torpor necessário para dormir no nível 1 e o aumento por nível, em fração.
@export var max_torpor: float = 100.0
@export var torpor_per_level: float = 0.07
## Comida aceita durante a doma e quantas são necessárias no nível 1.
@export var taming_food: ItemData
@export var taming_food_amount: int = 5
## Aumento da quantidade de comida por nível, em fração.
@export var food_per_level: float = 0.035
## Eficiência perdida a cada comida. As rações, no futuro, não vão tirar nada.
@export var food_effectiveness_loss: float = 0.03
## Segundos entre uma comida e outra.
@export var digestion_seconds: float = 5.0
## Níveis ganhos numa doma com 100% de eficiência, em fração do nível.
@export var max_level_bonus: float = 0.5
## Distância que ele mantém do dono ao seguir, em metros.
@export var follow_distance: float = 5.0

@export_group("Corpo")
## Carne que o corpo rende.
@export var meat_item: ItemData
@export var meat_amount: int = 5
