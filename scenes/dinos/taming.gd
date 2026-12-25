class_name Taming
extends Node
## Doma de um dino: torpor, alimentação e eficiência.
##
## Flechas de sono e golpes de porrete enchem o torpor. Cheio, o dino dorme e pode ser alimentado. A cada
## comida a doma avança; se o torpor acabar antes, ele acorda e ela recomeça.
## Uma espécie com passive_taming também comeria acordada, sem nocaute (hoje nenhuma).

## Emitido quando torpor, doma ou eficiência mudam.
signal changed
signal knocked_out
signal woke_up
signal tamed

## Torpor perdido por segundo dormindo.
@export var asleep_decay: float = 1.0
## Eficiência perdida a cada golpe que o dino leva dormindo.
@export var hit_penalty: float = 0.15
## Eficiência perdida quando ele acorda no meio da doma.
@export var wake_penalty: float = 0.3

## A partir deste tanto de sono restante, o aviso "vai acordar" aparece.
const WAKE_WARN_SECONDS: float = 10.0

## Vínculo com o dono, de 0 a BonusRules.BOND_MAX (o nível sai de BonusRules.bond_level). Nasce
## da doma com ração ou do choco; quem hospeda altera e ele vai pela rede e pelo save.
var bond: int = 0:
	set(value):
		var clamped := clampi(value, 0, BonusRules.BOND_MAX)
		if clamped == bond:
			return
		bond = clamped
		changed.emit()

var _species: DinoSpecies
var _genes: DinoGenes
var _max_torpor: float = 0.0
var _food_needed: int = 1
var _torpor: float = 0.0
var _progress: float = 0.0
var _effectiveness: float = 1.0
var _digestion_left: float = 0.0
## Soma de ration_bond x progresso feito com ração, nesta tentativa de doma.
var _ration_points: float = 0.0
var _since_last_torpor: float = 0.0
var _is_asleep: bool = false
## Nome do dono, ou vazio se é selvagem. Guardar o nome, e não o jogador, faz o
## dino continuar dele se ele sair da partida e voltar.
var _owner_name: String = ""


func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority():
		return
	# A mastigação corre mesmo sem torpor (doma sem nocaute).
	if _digestion_left > 0.0:
		_digestion_left = maxf(_digestion_left - delta, 0.0)
		if _torpor <= 0.0:
			changed.emit()
	if _torpor <= 0.0:
		return
	_since_last_torpor += delta
	if _is_asleep:
		_torpor = maxf(_torpor - get_asleep_decay() * delta, 0.0)
		if _torpor <= 0.0:
			_wake_up()
	elif _since_last_torpor > _species.torpor_hold_seconds:
		_torpor = maxf(_torpor - _species.torpor_awake_decay * delta, 0.0)
	changed.emit()


func setup(species: DinoSpecies, genes: DinoGenes) -> void:
	_species = species
	_genes = genes
	var levels_above_one := genes.get_level() - 1
	_max_torpor = species.max_torpor * (1.0 + species.torpor_per_level * levels_above_one)
	_food_needed = roundi(
		species.taming_food_amount * (1.0 + species.food_per_level * levels_above_one)
	)


func get_level() -> int:
	return _genes.get_level()


## Nível com que ele acordaria se a doma terminasse agora.
func get_tamed_level() -> int:
	var bonus := roundi(get_level() * _species.max_level_bonus * _effectiveness)
	var limit := maxi(TrainingRules.lineage_cap(_genes.mutations), get_level())
	return mini(get_level() + bonus, limit)


func is_asleep() -> bool:
	return _is_asleep


func is_tamed() -> bool:
	return not _owner_name.is_empty()


func get_owner_name() -> String:
	return _owner_name


## O dono deste dino, ou null se ele é selvagem ou o dono não está na partida.
func get_tamer() -> Player:
	return Player.find_by_name(get_tree(), _owner_name) if is_tamed() else null


func is_owned_by(player: Player) -> bool:
	return is_tamed() and player != null and player.player_name == _owner_name


func get_food() -> ItemData:
	return _species.taming_food


## Torpor perdido por segundo dormindo, já com o ritmo da espécie.
func get_asleep_decay() -> float:
	return asleep_decay * _species.asleep_decay_scale


## Segundos de sono que restam, sem novo torpor (0 acordado). Vale em todos os computadores.
func get_asleep_seconds_left() -> float:
	if not _is_asleep or get_asleep_decay() <= 0.0:
		return 0.0
	return _torpor / get_asleep_decay()


func is_waking_soon() -> bool:
	return _is_asleep and get_asleep_seconds_left() <= WAKE_WARN_SECONDS


func is_digesting() -> bool:
	return _digestion_left > 0.0


## Frações de 0 a 1, para a interface.
func get_torpor_fraction() -> float:
	return _torpor / _max_torpor


## Quantas porções da comida comum ainda faltam (nível alto pede mais).
func get_food_remaining() -> int:
	return maxi(ceili((1.0 - _progress) * _food_needed - 0.001), 0)


func get_progress() -> float:
	return _progress


func get_effectiveness() -> float:
	return _effectiveness


func add_torpor(amount: float) -> void:
	if is_tamed():
		return
	_since_last_torpor = 0.0
	_torpor = minf(_torpor + amount, _max_torpor)
	if not _is_asleep and _torpor >= _max_torpor:
		_is_asleep = true
		_digestion_left = 0.0
		knocked_out.emit()
	changed.emit()


## A ração da dieta desta espécie que o jogador tem, ou null. Ração de outra
## dieta não conta: não é "comida ruim", é como se não existisse.
func find_ration(player: Player) -> ItemData:
	if player == null or _species.diet.is_empty() or not _species.tameable:
		return null
	for item: ItemData in player.inventory.get_items().keys():
		if item.ration_diet == _species.diet and player.inventory.get_amount(item) > 0:
			return item
	return null


## A comida preferida da espécie que o jogador tem, ou null.
func find_favorite(player: Player) -> ItemData:
	var favorite := _species.favorite_food
	if player == null or favorite == null or not _species.tameable or player.inventory.get_amount(favorite) <= 0:
		return null
	return favorite


## A comida que o próximo [E] gasta: ração, preferida e, por último, a comum.
func get_next_food(player: Player) -> ItemData:
	var food := find_ration(player)
	if food == null:
		food = find_favorite(player)
	return food if food != null else get_food()


## Dá para dar comida agora? Dormindo, ou acordado na doma sem nocaute.
func can_take_food() -> bool:
	if not _species.tameable or is_tamed():
		return false
	return _is_asleep or _species.passive_taming


## Há uma doma em andamento (para o painel)? Dormindo, ou já comeu sem nocaute.
func is_in_progress() -> bool:
	return _is_asleep or (_species != null and _species.passive_taming and not is_tamed() and _progress > 0.0)


## Dá a ração, a comida preferida ou a comum (nesta ordem). Devolve false se não deu.
func feed(player: Player) -> bool:
	if not can_take_food() or is_digesting():
		return false
	var ration := find_ration(player)
	var favorite := find_favorite(player) if ration == null else null
	var speed := 1.0
	var loss := _species.food_effectiveness_loss
	var digestion := _species.digestion_seconds
	if ration != null:
		if not player.inventory.spend({ration: 1}):
			return false
		speed = ration.taming_speed
		loss = ration.effectiveness_loss
		digestion *= ration.digestion_factor
	elif favorite != null:
		if not player.inventory.spend({favorite: 1}):
			return false
		speed = _species.favorite_food_portions
		loss = _species.favorite_food_loss
	elif not player.inventory.spend({_species.taming_food: 1}):
		return false
	var before := _progress
	_progress = minf(_progress + speed / _food_needed, 1.0)
	if ration != null:
		_ration_points += ration.ration_bond * (_progress - before)
	_lose_effectiveness(loss)
	_digestion_left = digestion
	# Comer segura o sono: ele não acorda entre uma fruta e a seguinte.
	if _is_asleep:
		_torpor = maxf(_torpor, minf(_species.asleep_food_hold_seconds * get_asleep_decay(), _max_torpor))
	# A folga evita que 5 x 0,2 pare em 0,9999 por arredondamento.
	if _progress >= 0.999:
		_finish(player)
	changed.emit()
	return true


## Chamado quando o dino leva um golpe dormindo. `weight` é o peso do golpe de quem bateu.
func register_hit(weight: float = 1.0) -> void:
	_lose_effectiveness(hit_penalty * weight)
	changed.emit()


func _wake_up() -> void:
	_is_asleep = false
	if _progress > 0.0:
		_lose_effectiveness(wake_penalty)
	_progress = 0.0
	_ration_points = 0.0
	woke_up.emit()


## Um filhote nasce domado, sem passar pela doma. Não emite tamed: quem nasce
## não ganha níveis de eficiência.
func adopt(owner_name: String, start_bond: int = 0) -> void:
	_owner_name = owner_name
	bond = start_bond
	_is_asleep = false
	_torpor = 0.0
	changed.emit()


func _finish(player: Player) -> void:
	_owner_name = player.player_name
	_is_asleep = false
	_torpor = 0.0
	# Fração do progresso feita com ração, vezes a eficiência (a folga evita 49,9999).
	bond = floori(_ration_points / maxf(_progress, 0.001) * _effectiveness + 0.001)
	tamed.emit()


func _lose_effectiveness(amount: float) -> void:
	# Arredonda para as subtrações seguidas não acumularem erro de decimais.
	_effectiveness = snappedf(maxf(_effectiveness - amount, 0.0), 0.001)


func get_save_data() -> Dictionary:
	return {
		"owner": _owner_name,
		"torpor": _torpor,
		"progress": _progress,
		"effectiveness": _effectiveness,
		"digestion": _digestion_left,
		"asleep": _is_asleep,
		"bond": bond,
		"ration_points": _ration_points,
	}


func load_save_data(data: Dictionary) -> void:
	_owner_name = data["owner"]
	_torpor = data["torpor"]
	_progress = data["progress"]
	_effectiveness = data["effectiveness"]
	_digestion_left = data["digestion"]
	_is_asleep = data["asleep"]
	# Save antigo não tem vínculo: começa em 0, sem mudar nada no dino.
	bond = DinoGenes.to_int(data.get("bond"), 0)
	var points: Variant = data.get("ration_points", 0.0)
	_ration_points = 0.0
	if (points is float or points is int) and is_finite(float(points)):
		_ration_points = clampf(float(points), 0.0, float(BonusRules.BOND_MAX))
	changed.emit()
