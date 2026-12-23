class_name NestBook
extends RefCounted
## Quais zonas têm ninho e quanto falta para as outras poderem ter. Só quem hospeda usa.
## Sem nó: o mundo cria e apaga os ninhos, aqui ficam as contas.

var config: NestConfig
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _cooldowns: Dictionary[String, float] = {}
var _open: Dictionary[String, bool] = {}


func _init(nest_config: NestConfig) -> void:
	config = nest_config
	rng.randomize()


## Chave nova (mundo novo ou save antigo): a primeira espera é sorteada.
func ensure(key: String) -> void:
	if not _cooldowns.has(key):
		_cooldowns[key] = rng.randf_range(0.0, config.recharge_seconds)


func tick(delta: float) -> void:
	for key: String in _cooldowns:
		if not _open.has(key):
			_cooldowns[key] = maxf(_cooldowns[key] - delta, 0.0)


func can_open(key: String) -> bool:
	ensure(key)
	return not _open.has(key) and _cooldowns[key] <= 0.0


func is_open(key: String) -> bool:
	return _open.has(key)


func open(key: String) -> void:
	ensure(key)
	_open[key] = true


## O ninho sumiu (ovo pego ou vencido): a recarga começa agora.
func close(key: String) -> void:
	_open.erase(key)
	_cooldowns[key] = config.recharge_seconds


func get_cooldown(key: String) -> float:
	ensure(key)
	return _cooldowns[key]


func set_cooldown(key: String, seconds: float) -> void:
	_cooldowns[key] = clampf(seconds, 0.0, config.recharge_seconds)


## Das candidatas (dinos selvagens das zonas), sorteia uma fêmea por chave que pode botar
## agora. Cada candidata: {"key", "species": DinoSpecies, "sex", "adult", "dead", "asleep",
## "tamed", "fighting"}; o que mais vier nela volta junto.
func pick_mothers(candidates: Array[Dictionary]) -> Array[Dictionary]:
	var fathers: Dictionary[String, bool] = {}
	var mothers: Dictionary[String, Array] = {}
	for entry in candidates:
		var key: String = entry["key"]
		if NestRules.can_father(entry["sex"], entry["adult"], entry["dead"], entry["tamed"]):
			fathers[key] = true
		elif NestRules.can_lay(entry["species"], entry["sex"], entry["adult"], entry["dead"],
				entry["asleep"], entry["tamed"], entry["fighting"]):
			if not mothers.has(key):
				mothers[key] = []
			mothers[key].append(entry)
	var picked: Array[Dictionary] = []
	for key: String in mothers:
		if fathers.has(key) and can_open(key):
			picked.append(mothers[key][rng.randi_range(0, mothers[key].size() - 1)])
	return picked


## Recargas para o save.
func get_save_data() -> Dictionary:
	var data := {}
	for key: String in _cooldowns:
		data[key] = _cooldowns[key]
	return data


## Só as chaves que o mapa tem entram; o resto do save é ignorado.
func load_save_data(saved: Variant, valid_keys: Array[String]) -> void:
	_cooldowns.clear()
	_open.clear()
	if not saved is Dictionary:
		return
	for key in valid_keys:
		var value: Variant = (saved as Dictionary).get(key)
		if (value is float or value is int) and is_finite(float(value)):
			set_cooldown(key, float(value))
