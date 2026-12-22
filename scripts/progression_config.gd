class_name ProgressionConfig
extends Resource
## Números da progressão do jogador (spec `docs/specs/progressao-jogador.md`): curva de nível,
## pontos, atributos, XP de cada fonte, cotas anti-abuso, XP passivo dos dinos e faixas de
## carga. Tudo é @export, então o host de servidor dedicado pode ajustar trocando o .tres.
## Os valores marcados (P) na spec são provisórios e só se confirmam jogando.

const DEFAULT_PATH: String = "res://data/progressao/progressao.tres"

## Atributos que sobem com pontos. O nome é o que viaja na rede e vai para o save.
const ATTR_HEALTH: StringName = &"health"
const ATTR_STAMINA: StringName = &"stamina"
const ATTR_CARRY: StringName = &"carry"
const ATTRIBUTES: Array[StringName] = [ATTR_HEALTH, ATTR_STAMINA, ATTR_CARRY]

static var _default: ProgressionConfig

@export_group("Nível")
@export var max_level: int = 50
## XP do nível n ao n+1: floor(xp_scale x n^xp_exponent / xp_step) x xp_step + xp_flat.
@export var xp_scale: float = 50.0
@export var xp_exponent: float = 1.5
@export var xp_step: int = 5
@export var xp_flat: int = 50
@export var points_per_level: int = 1

@export_group("Atributos")
## Teto de pontos em um mesmo atributo.
@export var max_points_per_attribute: int = 25
@export var health_base: float = 100.0
@export var health_per_point: float = 4.0
@export var stamina_base: float = 100.0
@export var stamina_per_point: float = 4.0
@export var carry_base: float = 60.0
@export var carry_per_point: float = 3.0

@export_group("Carga")
## A partir desta fração da Carga: não corre e não pula.
@export_range(0.0, 2.0) var heavy_ratio: float = 0.8
## A partir desta fração: não anda.
@export_range(0.0, 2.0) var stop_ratio: float = 1.0

@export_group("XP: fontes")
@export var gather_hand_xp: int = 2
@export var gather_tool_xp: int = 5
@export var craft_base_xp: int = 4
@export var craft_tier_xp: int = 2
@export var first_craft_xp: int = 50
## XP de uma peça posta, pelo material (prefixo do nome da cena: thatch_, wood_, stone_, garden_).
@export var build_xp: Dictionary[String, int] = {"thatch": 3, "wood": 6, "stone": 10, "garden": 3}
@export var tame_base_xp: int = 80
@export var tame_per_level_xp: int = 6
@export var kill_base_xp: int = 10
@export var kill_per_level_xp: int = 3
## Fração do dano total que o jogador precisa ter causado para ganhar o XP da morte.
@export_range(0.0, 1.0) var kill_min_damage_share: float = 0.2
@export var carcass_min_xp: int = 8
@export var carcass_max_xp: int = 40
## Tamanhos de corpo (m) que dão o mínimo e o máximo de XP de carcaça.
@export var carcass_small_length: float = 0.6
@export var carcass_large_length: float = 8.0
@export var discovery_xp: int = 40
@export var discovery_radius: float = 30.0
## Tier pelo material do resultado (palavra no id do item fabricado): vale mais que os ingredientes,
## porque a parede de palha também leva madeira.
@export var material_tiers: Dictionary[String, int] = {"thatch": 1, "wood": 2, "stone": 3, "iron": 4}
## Tier de material de cada ingrediente, quando o resultado não diz o material.
@export var item_tiers: Dictionary[String, int] = {
	"fiber": 1, "thatch": 1, "herb": 1, "hide": 1,
	"wood": 2, "plank": 2,
	"stone": 3, "flint": 3,
	"iron_ingot": 4,
}

@export_group("XP: cotas por hora de jogo")
@export var hour_seconds: float = 3600.0
@export var gather_quota_xp: int = 600
@export_range(0.0, 1.0) var gather_over_rate: float = 0.2
@export var craft_full_per_recipe: int = 5
@export_range(0.0, 1.0) var craft_over_rate: float = 0.1
@export var build_quota_xp: int = 400
@export_range(0.0, 1.0) var build_over_rate: float = 0.1
## Matar de novo a mesma espécie na mesma hora: perde isto a cada morte, até o piso.
@export_range(0.0, 1.0) var kill_repeat_penalty: float = 0.1
@export_range(0.0, 1.0) var kill_repeat_floor: float = 0.4
## Selvagem morto a menos disto de uma construção (base) não dá XP.
@export var kill_base_radius: float = 20.0

@export_group("XP: dinos do jogador")
@export var passive_range: float = 80.0
@export_range(0.0, 1.0) var passive_gather_share: float = 0.25
@export_range(0.0, 1.0) var passive_kill_mounted_share: float = 0.75
@export_range(0.0, 1.0) var passive_kill_free_share: float = 0.25
@export var passive_cap_xp: int = 300


## A configuração do jogo (o .tres). Sem o arquivo, usa os valores padrão do script.
static func get_default() -> ProgressionConfig:
	if _default == null:
		_default = load(DEFAULT_PATH) as ProgressionConfig
		if _default == null:
			_default = ProgressionConfig.new()
	return _default


## XP para ir do nível `level` ao seguinte (0 no nível máximo).
func xp_to_next(level: int) -> int:
	if level >= max_level or level < 1:
		return 0
	return int(floor(xp_scale * pow(float(level), xp_exponent) / float(xp_step))) * xp_step + xp_flat


## XP acumulado total para chegar a este nível.
func total_xp_for_level(level: int) -> int:
	var total := 0
	for n in range(1, mini(level, max_level)):
		total += xp_to_next(n)
	return total


func is_attribute(attr: StringName) -> bool:
	return attr in ATTRIBUTES


## Valor do atributo com `points` pontos gastos.
func attribute_value(attr: StringName, points: int) -> float:
	match attr:
		ATTR_HEALTH:
			return health_base + health_per_point * points
		ATTR_STAMINA:
			return stamina_base + stamina_per_point * points
		ATTR_CARRY:
			return carry_base + carry_per_point * points
	return 0.0


## Ganho de um ponto no atributo (para o tooltip do botão +).
func attribute_step(attr: StringName) -> float:
	return attribute_value(attr, 1) - attribute_value(attr, 0)
