class_name TrainingRules
extends RefCounted
## Regras puras do treino por uso (docs/specs/niveis-unicos.md, seção 7): quanto cada
## ação rende de XP, a curva de níveis e os limites contra repetição vazia. Só o host
## aplica (DinoTraining); aqui não há nó, tela nem rede.

## XP do primeiro nível depois da doma (ou do nascimento) e quanto cada seguinte pede a mais.
const BASE_XP: int = 80
const XP_STEP: int = 20

## Teto de nível por dino (docs/specs/genetica-e-niveis.md, seção 3): o dobro do nível
## inicial, com um mínimo, limitado pela linhagem (mutações) e por DinoGenes.MAX_LEVEL.
const MIN_LEVEL_CAP: int = 39
const BASE_LEVEL_CAP: int = 90
const CAP_PER_MUTATION: int = 3

## XP por evento (spec, tabela da seção 7).
const XP_GATHER: int = 1
const XP_HIT: int = 1
const XP_KILL: int = 15
const XP_ALERT: int = 60
const XP_CARE: int = 10

## Teto de ganho por dino, em qualquer janela deste tamanho.
const XP_PER_WINDOW: int = 40
const WINDOW_SECONDS: float = 60.0
## O mais que um mesmo alvo selvagem rende em golpes (o abate fica fora da conta).
const MAX_XP_PER_TARGET: int = 100
## Descansos: o mesmo animal só rende alerta de novo depois disto, e o mesmo filhote, cuidado.
const ALERT_COOLDOWN_SECONDS: float = 300.0
const CARE_COOLDOWN_SECONDS: float = 60.0
## Subidas de nível dentro desta janela viram uma só linha de aviso.
const NOTICE_GROUP_SECONDS: float = 10.0


## XP que o próximo nível pede, com `gained` níveis já ganhos desde a doma ou o nascimento.
static func xp_for_next(gained: int) -> int:
	return BASE_XP + XP_STEP * maxi(gained, 0)


## O mais que uma linhagem com tantas mutações alcança, qualquer que seja o nível inicial.
static func lineage_cap(mutations: int) -> int:
	return mini(BASE_LEVEL_CAP + CAP_PER_MUTATION * maxi(mutations, 0), DinoGenes.MAX_LEVEL)


## Até onde o XP leva um dino que começou em `initial_level`.
static func level_cap(initial_level: int, mutations: int) -> int:
	return mini(maxi(2 * initial_level, MIN_LEVEL_CAP), lineage_cap(mutations))
