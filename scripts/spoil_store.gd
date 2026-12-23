class_name SpoilStore
extends RefCounted
## Relógio de estrago de um recipiente que estraga mais devagar que o inventário do jogador
## (bolsa do dino 2x, comedouro 2x, geladeira 5x). Quem guarda os itens (frescos e velhos,
## SpoilRules) é o recipiente; aqui fica só o tempo, para os três contarem do mesmo jeito.
##
## Cada item tem o seu relógio, que anda a 1/`factor` do global e começa na mesma fase dele
## quando o recipiente está sem o item. Ao pôr ou tirar, a fase de dentro e a de fora podem
## diferir: a diferença (em épocas) vai somando numa conta por item e, quando passa de meia
## unidade, uma unidade envelhece um passo. Assim mover nunca rejuvenesce. O jogador (e a
## sacolinha de morte) é o ritmo 1x: usa o relógio global direto.
##
## Só quem hospeda usa.

## Quantas vezes mais devagar estraga.
var factor: float = 1.0

## Segundos (no ritmo normal) que faltam para a virada de cada item guardado, por id.
var _left: Dictionary = {}
## Diferença de fase ainda não cobrada, por item, em épocas.
var _debt: Dictionary = {}


func _init(slowdown: float = 1.0) -> void:
	factor = slowdown


static func find_clock(tree: SceneTree) -> SpoilClock:
	return tree.get_first_node_in_group(SpoilClock.NODE_GROUP) as SpoilClock


## É o resultado do estrago de algum perecível (carne podre, comida estragada)?
static func is_rotten_form(item: ItemData) -> bool:
	for other in Catalog.get_items():
		if other.is_perishable() and other.spoils_into == item:
			return true
	return false


## Anda o relógio do item e devolve quantas viradas de época aconteceram (o recipiente
## chama SpoilRules.turn uma vez para cada).
func advance(item: ItemData, delta: float, clock: SpoilClock) -> int:
	var speed := clock.speed_mult if clock != null else 1.0
	if speed <= 0.0 or factor <= 0.0 or delta <= 0.0 or not is_finite(delta):
		return 0
	var left := get_left(item, clock) - delta * speed / factor
	var turns := 0
	while left <= 0.0:
		left += item.spoil_epoch_seconds
		turns += 1
	_left[String(item.id)] = left
	return turns


## O recipiente estava sem o item e vai receber unidades: o relógio de dentro começa na fase
## do global.
func start(item: ItemData, clock: SpoilClock) -> void:
	_left[String(item.id)] = _outside_left(item, clock)


## Unidades que entram, vindas do ritmo 1x. `has_item` diz se o recipiente já tinha o item.
## Devolve como elas ficam: (podres, velhas, frescas).
func put(item: ItemData, count: int, old_part: int, has_item: bool, clock: SpoilClock) -> Vector3i:
	if not has_item:
		start(item, clock)
	var diff := (get_left(item, clock) - _outside_left(item, clock)) / item.spoil_epoch_seconds
	return _age(item, count, old_part, diff)


## Unidades que saem para o ritmo 1x. Devolve (podres, velhas, frescas).
func leave(item: ItemData, count: int, old_part: int, clock: SpoilClock) -> Vector3i:
	var diff := (_outside_left(item, clock) - get_left(item, clock)) / item.spoil_epoch_seconds
	return _age(item, count, old_part, diff)


## Para o save: os dicionários vivos {id: segundos} e {id: conta}.
func get_left_data() -> Dictionary:
	return _left


func get_debt_data() -> Dictionary:
	return _debt


## Save é dado não confiável: só perecíveis conhecidos, dentro da faixa.
func load_data(saved_left: Variant, saved_debt: Variant) -> void:
	_left.clear()
	_debt.clear()
	if not saved_left is Dictionary and not saved_debt is Dictionary:
		return
	for item in Catalog.get_items():
		if not item.is_perishable():
			continue
		var id := String(item.id)
		var left := _read(saved_left, id)
		if left > 0.0:
			_left[id] = minf(left, item.spoil_epoch_seconds)
		var debt := _read(saved_debt, id)
		if debt != 0.0:
			_debt[id] = clampf(debt, -1.0, 1.0)


static func _read(data: Variant, id: String) -> float:
	if not data is Dictionary:
		return 0.0
	var value: Variant = (data as Dictionary).get(id)
	if not (value is float or value is int) or not is_finite(float(value)):
		return 0.0
	return float(value)


## Cobra a diferença de fase de `count` unidades (`old_part` delas velhas) que mudam de lugar.
## `diff` é quantas épocas cada unidade tem a mais do que o destino mostra; negativo fica de
## crédito. Nunca rejuvenesce.
func _age(item: ItemData, count: int, old_part: int, diff: float) -> Vector3i:
	var id := String(item.id)
	var debt := float(_debt.get(id, 0.0)) + diff * count
	var steps := clampi(floori(debt + 0.5), 0, count)
	_debt[id] = clampf(debt - steps, -1.0, 1.0)
	# A velha primeiro, como no consumo.
	var rotted := mini(steps, old_part)
	var fresh := count - old_part
	var turned := mini(steps - rotted, fresh)
	return Vector3i(rotted, old_part - rotted + turned, fresh - turned)


## Segundos (no ritmo normal) que faltam para a virada do item aqui dentro.
func get_left(item: ItemData, clock: SpoilClock) -> float:
	return float(_left.get(String(item.id), _outside_left(item, clock)))


## Segundos até a virada do item no ritmo 1x (relógio global).
func _outside_left(item: ItemData, clock: SpoilClock) -> float:
	return clock.get_left(item) if clock != null else item.spoil_epoch_seconds
