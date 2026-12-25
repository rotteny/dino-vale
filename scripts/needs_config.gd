class_name NeedsConfig
extends Resource
## Números da fome e da sede do jogador (spec `docs/specs/progressao-jogador.md`, seção 4, e
## `docs/specs/fogueira-comida-pilao.md`, A2). Tudo é @export: o host ajusta trocando o .tres.
## Fome ou sede em 0 dão dano até a morte, sem piso (autor, 2026-12-21).

const DEFAULT_PATH: String = "res://data/progressao/necessidades.tres"

static var _default: NeedsConfig

@export_group("Fome")
@export var max_hunger: float = 100.0
## Segundos para o cheio chegar a 0 (60 min).
@export var hunger_full_to_empty: float = 3600.0
## Vida perdida por segundo com a fome em 0.
@export var hunger_damage_per_second: float = 0.1
@export var hunger_start: float = 80.0

@export_group("Sede")
@export var max_thirst: float = 100.0
## Segundos para o cheio chegar a 0 (40 min).
@export var thirst_full_to_empty: float = 2400.0
## Vida perdida por segundo com a sede em 0 (soma com a da fome).
@export var thirst_damage_per_second: float = 0.15
@export var thirst_start: float = 80.0
## Pontos de sede por gole do cantil.
@export var sip_value: float = 25.0

@export_group("Cantil e poço")
## Goles que um cantil leva.
@export var canteen_sips: int = 4
## Peso de um gole de água, em kg (0,175 x 4 = 0,7 kg: cantil cheio pesa 1 kg com os 0,3 do vazio).
@export var sip_weight: float = 0.175
## Segundos entre um uso do poço e outro, por jogador.
@export var well_cooldown: float = 10.0

@export_group("Cura")
## Regeneração leve do jogador: `passive_heal_amount` de vida a cada `passive_heal_interval` s.
## Para com fome ou sede em 0.
@export var passive_heal_amount: float = 1.0
@export var passive_heal_interval: float = 20.0

@export_group("Geral")
## Ao renascer, fome e sede voltam a este valor (cheias; autor, 2026-12-25).
@export var respawn_value: float = 100.0
## Aviso "Com fome" / "Com sede" quando o valor cai a este ponto ou menos.
@export var warn_at: float = 25.0
## A sede avisa antes: "Com sede" neste ponto e "Muita sede" no crítico (autor, QA rodada 2).
@export var thirst_warn_at: float = 30.0
@export var thirst_critical_at: float = 10.0
## Comer ou beber com o valor neste ponto ou acima recusa ("Sem fome").
@export var refuse_at: float = 95.0
## Segundos entre um comer/beber e outro.
@export var use_cooldown: float = 1.0
## O dano da fome e da sede é aplicado a cada tantos segundos (em pedaços, não a cada quadro).
@export var damage_interval: float = 1.0


## A configuração do jogo (o .tres). Sem o arquivo, usa os valores padrão do script.
static func get_default() -> NeedsConfig:
	if _default == null:
		_default = load(DEFAULT_PATH) as NeedsConfig
		if _default == null:
			_default = NeedsConfig.new()
	return _default


## Vida perdida por segundo com estes valores: cada necessidade zerada soma a sua.
func damage_rate(hunger: float, thirst: float) -> float:
	var rate := 0.0
	if hunger <= 0.0:
		rate += hunger_damage_per_second
	if thirst <= 0.0:
		rate += thirst_damage_per_second
	return rate
