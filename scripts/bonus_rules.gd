class_name BonusRules
extends RefCounted
## Conta dos bônus de um dino e a trava de dano contra jogador (docs/specs/niveis-unicos.md,
## seção 8). Ordem da conta: 1) valor da espécie; 2) níveis sorteados; 3) bônus (aqui);
## 4) o específico da ação (defesa do alvo, Aptidão, rendimento da espécie).
##
## Bônus de CAUSAR (dano e coleta: casal e vínculo) SOMAM entre si, com teto.
## Bônus de RECEBER (sela, casal, vínculo) MULTIPLICAM, com piso: a redução nunca passa de 45%.

## Quanto os bônus de causar podem somar: no máximo +30%.
const CAUSE_CAP: float = 0.30
## Piso do fator de quem recebe o golpe: 0,55 (no máximo 45% de redução).
const RECEIVE_FLOOR: float = 0.55
## Vínculo (0 a BOND_MAX): o piso de cada nível acima de Arisco (Leal, Companheiro, Inseparável).
const BOND_LEVEL_FLOORS: Array[int] = [25, 50, 75]
const BOND_MAX: int = 100
## Vínculo de quem nasce de um ovo na fogueira (Leal).
const BOND_NEWBORN: int = 25
## Vínculo de quem foi chocado por um Citipati (mais da metade da incubação).
const BOND_BROODED: int = 50
## Por nível: quanto soma ao causar/coletar e por quanto multiplica o golpe recebido.
const BOND_CAUSE_BONUS: Array[float] = [0.0, 0.03, 0.06, 0.10]
const BOND_RECEIVE_FACTOR: Array[float] = [1.0, 0.98, 0.96, 0.94]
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


## Nível do vínculo: 0 Arisco, 1 Leal, 2 Companheiro, 3 Inseparável.
static func bond_level(bond: int) -> int:
	var level := 0
	for floor_value in BOND_LEVEL_FLOORS:
		if bond >= floor_value:
			level += 1
	return level


static func bond_cause_bonus(bond: int) -> float:
	return BOND_CAUSE_BONUS[bond_level(bond)]


static func bond_receive_factor(bond: int) -> float:
	return BOND_RECEIVE_FACTOR[bond_level(bond)]


## O dano final de um golpe de dino contra um jogador, limitado a uma fração da Vida máxima dele.
static func cap_player_hit(amount: float, max_health: float) -> float:
	return minf(amount, max_health * PLAYER_MAX_HIT_FRACTION)
