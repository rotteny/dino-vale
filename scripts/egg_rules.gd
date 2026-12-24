class_name EggRules
extends RefCounted
## Regras puras do ovo fértil, valendo no chão (FertileEgg), no inventário e na sacolinha.
##
## O estado de um ovo é um dicionário compatível com JSON: {"species", "genes", "owner",
## "age", "incubation", "integrity", "brooded"}. Os genes têm o potencial, que é segredo do host:
## o dicionário inteiro nunca vai pela rede.

## Temperatura do ovo conforme o calor que ele recebe.
enum Temperature { COLD, IDEAL, HOT }

## Segundos de incubação no calor até nascer.
const HATCH_SECONDS: float = 300.0
## Segundos de idade até estragar. A idade anda em qualquer lugar.
const SPOIL_SECONDS: float = 900.0
## Integridade perdida por segundo fora da temperatura ideal, no chão (100 em 300 s).
const BAD_TEMPERATURE_LOSS: float = 100.0 / 300.0
## Integridade perdida por segundo guardado (inventário ou sacolinha): 100 em 20 min.
const CARRIED_LOSS: float = 100.0 / 1200.0
## Integridade recuperada por segundo sob um chocador (100 em 600 s).
const BROOD_RECOVERY: float = 100.0 / 600.0
## Quanto a fome do chocador anda enquanto há ovo sob cuidado.
const BROOD_HUNGER_MULT: float = 2.0
const MAX_OWNER_LENGTH: int = 20
## Folga de arredondamento na soma das fontes: o calor igual ao mínimo ou ao máximo vale.
const HEAT_EPSILON: float = 0.001
## Segundos sem perder integridade dados ao ovo no chão vindo de um save com a regra antiga
## (a idade anda).
const MIGRATION_GRACE: float = 300.0
## Teto de ovos num inventário ou sacolinha vindos de um save.
const MAX_STORED_EGGS: int = 500


## A temperatura para a espécie com este calor (unidades do Climate).
static func temperature_at(species: DinoSpecies, heat: float) -> Temperature:
	if heat < species.egg_heat_min - HEAT_EPSILON:
		return Temperature.COLD
	if heat > species.egg_heat_max + HEAT_EPSILON:
		return Temperature.HOT
	return Temperature.IDEAL


## O calor em que o chocador segura o ovo: o meio da faixa da espécie.
static func ideal_heat(species: DinoSpecies) -> float:
	return (species.egg_heat_min + species.egg_heat_max) * 0.5


## Carência vinda do save, conferida e limitada.
static func sanitize_grace(value: Variant) -> float:
	return _read_number(value, 0.0, MIGRATION_GRACE)


## Segundos que restam: o que acabar primeiro entre a idade e a integridade, com a perda de
## agora (0 quando o ovo não está perdendo). `grace` é o tempo ainda sem perda.
static func spoil_left(age: float, integrity: float, loss_per_second: float, grace: float = 0.0,
		spoil_seconds: float = SPOIL_SECONDS) -> float:
	var by_age := maxf(spoil_seconds - age, 0.0)
	if loss_per_second <= 0.0:
		return by_age
	return minf(by_age, grace + maxf(integrity, 0.0) / loss_per_second)


## Verdadeiro se a integridade acaba antes da idade (mesmos parâmetros de spoil_left).
static func spoils_by_integrity(age: float, integrity: float, loss_per_second: float,
		grace: float = 0.0, spoil_seconds: float = SPOIL_SECONDS) -> bool:
	return spoil_left(age, integrity, loss_per_second, grace, spoil_seconds) \
			< maxf(spoil_seconds - age, 0.0)


## Assim como está não vai nascer: o tempo que resta não paga o choco que falta, mesmo que ele
## passe a andar já, no ritmo `pace` (1 no calor; mais sob um chocador).
static func is_doomed(left: float, incubation: float, pace: float,
		hatch_seconds: float = HATCH_SECONDS) -> bool:
	return left * pace < hatch_seconds - incubation


## Linha do registro para o dono quando a fêmea domada bota, conforme o calor onde o ovo caiu.
static func laid_log_key(temperature: Temperature) -> String:
	match temperature:
		Temperature.IDEAL:
			return "LOG_EGG_LAID_WARM"
		Temperature.HOT:
			return "LOG_EGG_LAID_HOT"
		_:
			return "LOG_EGG_LAID_COLD"


## Estado de um ovo vindo de fora (save, pacote): cada campo conferido e limitado.
## Devolve vazio se não é um ovo de uma espécie que existe.
static func sanitize(raw: Variant) -> Dictionary:
	if not raw is Dictionary:
		return {}
	var data := raw as Dictionary
	var id := StringName(str(data.get("species", "")))
	if not Catalog.has_species(id):
		return {}
	return {
		"species": String(id),
		"genes": DinoGenes.from_dict(data.get("genes", {})).to_dict(),
		"owner": str(data.get("owner", "")).strip_edges().left(MAX_OWNER_LENGTH),
		"age": _read_number(data.get("age"), 0.0, SPOIL_SECONDS),
		"incubation": _read_number(data.get("incubation"), 0.0, HATCH_SECONDS),
		"integrity": _read_number(data.get("integrity"), 100.0, 100.0),
		"brooded": _read_number(data.get("brooded"), 0.0, HATCH_SECONDS),
	}


## Lista de ovos vinda de fora; o que não é ovo é descartado.
static func sanitize_list(raw: Variant) -> Array[Dictionary]:
	var eggs: Array[Dictionary] = []
	if raw is Array:
		for entry: Variant in raw:
			if eggs.size() >= MAX_STORED_EGGS:
				break
			var egg := sanitize(entry)
			if not egg.is_empty():
				eggs.append(egg)
	return eggs


## Um passo dos ovos guardados: envelhecem e perdem integridade devagar, sem chocar.
## Tira da lista os que estragaram e devolve as espécies deles.
static func tick_carried(eggs: Array[Dictionary], delta: float) -> Array[StringName]:
	var spoiled: Array[StringName] = []
	for index in range(eggs.size() - 1, -1, -1):
		var egg := eggs[index]
		egg["age"] = minf(float(egg["age"]) + delta, SPOIL_SECONDS)
		egg["integrity"] = maxf(float(egg["integrity"]) - CARRIED_LOSS * delta, 0.0)
		if egg["age"] >= SPOIL_SECONDS or egg["integrity"] <= 0.0:
			spoiled.append(StringName(egg["species"]))
			eggs.remove_at(index)
	return spoiled


## Número vindo de fora: só finito e entre 0 e o máximo; senão, o padrão.
static func _read_number(value: Variant, fallback: float, maximum: float) -> float:
	if (value is float or value is int) and is_finite(float(value)):
		return clampf(float(value), 0.0, maximum)
	return fallback
