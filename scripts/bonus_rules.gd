class_name BonusRules
extends RefCounted
## Conta dos bônus de um dino e a trava de dano contra jogador (docs/specs/niveis-unicos.md,
## seção 8). Ordem da conta: 1) valor da espécie; 2) níveis sorteados; 3) bônus (aqui);
## 4) o específico da ação (defesa do alvo, Aptidão, rendimento da espécie).
##
## Bônus de CAUSAR (dano e coleta: casal, e no futuro o vínculo) SOMAM entre si, com teto.
## Bônus de RECEBER (sela, casal, vínculo) MULTIPLICAM, com piso: a redução nunca passa de 45%.

## Quanto os bônus de causar podem somar: no máximo +30%.
const CAUSE_CAP: float = 0.30
## Piso do fator de quem recebe o golpe: 0,55 (no máximo 45% de redução).
const RECEIVE_FLOOR: float = 0.55
## Um golpe de dino nunca tira mais que esta fração da Vida máxima de um jogador de uma vez.
const PLAYER_MAX_HIT_FRACTION: float = 0.90


## Fator do dano e da coleta: 1 mais a soma dos bônus (cada um, por exemplo 0,10 para +10%),
## com a soma limitada a CAUSE_CAP. Bônus negativo não conta.
static func cause_multiplier(bonuses: Array[float]) -> float:
	var total := 0.0
	for bonus in bonuses:
		total += maxf(bonus, 0.0)
	return 1.0 + minf(total, CAUSE_CAP)


## Fator do golpe recebido: o produto dos fatores (cada um de 0 a 1), nunca abaixo de RECEIVE_FLOOR.
static func receive_multiplier(factors: Array[float]) -> float:
	var product := 1.0
	for factor in factors:
		product *= clampf(factor, 0.0, 1.0)
	return maxf(product, RECEIVE_FLOOR)


## O dano final de um golpe de dino contra um jogador, limitado a uma fração da Vida máxima dele.
static func cap_player_hit(amount: float, max_health: float) -> float:
	return minf(amount, max_health * PLAYER_MAX_HIT_FRACTION)
