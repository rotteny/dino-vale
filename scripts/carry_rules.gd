class_name CarryRules
extends RefCounted
## Regra de peso do autor (spec da progressão, seção 3), a mesma para o jogador e para o dino:
## a partir de 80% da Carga não corre nem pula; em 100% ou mais não anda. Pura: recebe números.

enum Band { NORMAL, HEAVY, OVERLOADED }

## Folga contra erro de decimais na comparação das frações.
const EPSILON: float = 0.000001


## A faixa de peso. Sem capacidade (dino sem sacola), nunca pesa.
static func band_of(weight: float, capacity: float, heavy_ratio: float = 0.8, stop_ratio: float = 1.0) -> Band:
	if capacity <= 0.0 or not is_finite(weight) or not is_finite(capacity):
		return Band.NORMAL
	var ratio := weight / capacity
	if ratio >= stop_ratio - EPSILON:
		return Band.OVERLOADED
	if ratio >= heavy_ratio - EPSILON:
		return Band.HEAVY
	return Band.NORMAL


static func band_for(weight: float, capacity: float) -> Band:
	var config := ProgressionConfig.get_default()
	return band_of(weight, capacity, config.heavy_ratio, config.stop_ratio)


static func can_run(band: Band) -> bool:
	return band == Band.NORMAL


static func can_jump(band: Band) -> bool:
	return band == Band.NORMAL


static func can_walk(band: Band) -> bool:
	return band != Band.OVERLOADED
