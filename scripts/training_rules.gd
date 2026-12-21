class_name TrainingRules
extends RefCounted
## Regras puras do treino por uso (docs/specs/niveis-unicos.md, seção 7): quanto cada
## ação rende de XP, a curva de níveis e os limites contra repetição vazia. Só o host
## aplica (DinoTraining); aqui não há nó, tela nem rede.

## Níveis de treino por dino, ao todo (cerca de 10 h usando a função).
const MAX_TRAINED: int = 20
## XP do primeiro nível de treino e quanto cada nível seguinte pede a mais.
const BASE_XP: int = 300
const XP_STEP: int = 60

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
## O alvo precisa ter nível pelo menos esta fração do nível do dino (sem farmar o Comp).
const MIN_TARGET_LEVEL_RATIO: float = 0.5
## Descansos: o mesmo animal só rende alerta de novo depois disto, e o mesmo filhote, cuidado.
const ALERT_COOLDOWN_SECONDS: float = 300.0
const CARE_COOLDOWN_SECONDS: float = 60.0
## Subidas de nível dentro desta janela viram uma só linha de aviso.
const NOTICE_GROUP_SECONDS: float = 10.0


## XP que falta para o próximo nível, com `trained` níveis de treino já ganhos. Treino
## completo não pede mais nada (0).
static func xp_for_next(trained: int) -> int:
	if trained >= MAX_TRAINED:
		return 0
	return BASE_XP + XP_STEP * maxi(trained, 0)


## O treino acabou: 20 níveis ganhos ou o dino já está no nível máximo.
static func is_complete(trained: int, level: int) -> bool:
	return trained >= MAX_TRAINED or level >= DinoGenes.MAX_LEVEL


## O alvo conta para o XP do dino? Nível do alvo pelo menos metade do do dino.
static func counts_as_target(dino_level: int, target_level: int) -> bool:
	return float(target_level) >= float(dino_level) * MIN_TARGET_LEVEL_RATIO
