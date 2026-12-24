class_name DinoXpConfig
extends Resource
## Números do XP do dino por atividades (docs/specs/genetica-e-niveis.md, seção 3): quanto
## cada atividade rende, a cota por hora de cada uma e a reserva geral. Tudo é @export, então
## o servidor dedicado pode ajustar trocando o .tres. A curva de níveis e o teto ficam em
## TrainingRules. Só o host usa (DinoTraining).

const DEFAULT_PATH: String = "res://data/progressao/treino_dinos.tres"

## Atividades com cota. O nome é o que vai para o save e a chave de `quotas`.
const GATHER: StringName = &"gather"
const COMBAT: StringName = &"combat"
const WORK: StringName = &"work"
const TERRAIN: StringName = &"terrain"
const CARRY: StringName = &"carry"
const BROOD: StringName = &"brood"
const WATCH: StringName = &"watch"
const CARE: StringName = &"care"
const ACTIVITIES: Array[StringName] = [GATHER, COMBAT, WORK, TERRAIN, CARRY, BROOD, WATCH, CARE]

@export_group("Limites")
## A reserva geral: enche este tanto por minuto e guarda até o máximo.
@export var reserve_max: float = 400.0
@export var reserve_per_minute: float = 40.0
## Quanto a atividade rende em cheio a cada janela, por dino. Sem a chave, não há cota.
@export var quotas: Dictionary[StringName, float] = {
	&"gather": 1200.0, &"combat": 1200.0, &"work": 480.0, &"terrain": 600.0,
	&"carry": 400.0, &"brood": 900.0, &"watch": 400.0, &"care": 600.0,
}
@export var quota_window_seconds: float = 3600.0
## Fração que a atividade rende depois de estourar a cota.
@export_range(0.0, 1.0) var over_quota_rate: float = 0.2

@export_group("Coleta e posto")
## Por golpe que pôs item na carga.
@export var gather_xp: float = 1.0
## Por produto guardado no posto de trabalho.
@export var work_xp: float = 8.0

@export_group("Luta")
## Valor de um alvo: fight_base_xp + fight_level_xp x nível. Paga na fração da Vida tirada.
@export var fight_base_xp: float = 10.0
@export var fight_level_xp: float = 4.0
## Parte do valor do alvo paga a mais a quem abate.
@export var kill_bonus: float = 0.25
## Alvo que não está atacando, a menos disto de uma construção, não rende.
@export var building_radius: float = 20.0

@export_group("Explorar e carregar")
## Uma vez por dino em cada zona do mapa, montado.
@export var zone_xp: float = 100.0
## Por quadrado não pisado há cell_memory_seconds, montado.
@export var terrain_xp: float = 2.0
@export var cell_size: float = 24.0
@export var cell_memory_seconds: float = 1200.0
## Por quadrado novo com pelo menos carry_min_ratio da Carga, montado ou seguindo.
@export var carry_xp: float = 1.0
@export_range(0.0, 1.0) var carry_min_ratio: float = 0.4

@export_group("Choco, vigia e cuidado")
## Por minuto de incubação feito pelo dino, em cada ovo.
@export var brood_xp_per_egg_minute: float = 5.0
## Bônus ao chocar, se o chocador fez mais da metade.
@export var hatch_xp: float = 30.0
@export var alert_xp: float = 60.0
@export var alert_cooldown_seconds: float = 300.0
@export var care_xp: float = 10.0
@export var care_cooldown_seconds: float = 60.0


static func load_default() -> DinoXpConfig:
	return load(DEFAULT_PATH) as DinoXpConfig
