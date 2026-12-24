class_name Carcass
extends Node
## O que o corpo de um dino rende e o relógio do apodrecimento. Fica em todo dino: vivo, o
## estoque só espera; morto, ele é o que o jogador pega com [E] (carne e, com o machado,
## couro e quitina), o que o golpe de ferramenta recolhe e o que o carnívoro domado tira com o golpe
## (StrikeGatherer). Spec: docs/specs/coleta-no-golpe.md, seção 6.
##
## Só quem hospeda decide e conta o tempo. O estoque viaja pela rede (só para o aviso da
## interação) e vai no save junto de `rot_left`. A sela e a carga do dino domado NÃO são
## daqui: elas ficam no corpo até alguém recuperar (Dino.harvest) e não apodrecem.

## O estoque mudou (nos dois lados).
signal changed
## Só quem hospeda: passou o tempo de apodrecer e carne, couro e quitina sumiram.
signal rotted

## Grupo dos dinos mortos com o relógio andando: são eles que o golpe procura.
const GROUP: StringName = &"carcasses"
## Segundos da morte até apodrecer.
const ROT_SECONDS: float = 600.0
## Quem estiver a esta distância do corpo recebe o aviso de que apodreceu, em metros.
const NOTICE_RADIUS: float = 10.0
## Limite do que um save de fora pode trazer por tipo.
const MAX_STORED: int = 1000

enum Kind { MEAT, HIDE, CHITIN }

@export var dino: Dino

## Quanto resta de cada coisa. Replicados (a interação mostra o que dá para pegar).
var meat_left: int = 0:
	set(value):
		if value != meat_left:
			meat_left = value
			changed.emit()
var hide_left: int = 0:
	set(value):
		if value != hide_left:
			hide_left = value
			changed.emit()
var chitin_left: int = 0:
	set(value):
		if value != chitin_left:
			chitin_left = value
			changed.emit()
## Segundos até apodrecer (só no host; o relógio só anda com o dino morto).
var rot_left: float = ROT_SECONDS

## Só no host, volátil (não vai no save): quem já devorou este corpo, por id de instância.
## Cada carnívoro devora uma carcaça uma única vez (Regeneration).
var devoured_by: Dictionary = {}

var _is_rotting: bool = false


func _ready() -> void:
	set_physics_process(is_multiplayer_authority())
	if is_multiplayer_authority() and dino != null and dino.species != null:
		meat_left = _full_amount(dino.species.meat_item, dino.species.meat_amount)
		hide_left = _full_amount(dino.species.hide_item, dino.species.hide_amount)
		chitin_left = _full_amount(dino.species.chitin_item, dino.species.chitin_amount)


func _physics_process(delta: float) -> void:
	tick(delta)


## Faz o relógio de apodrecer andar `delta` segundos. Público para os testes.
func tick(delta: float) -> void:
	if not _is_rotting:
		return
	rot_left -= delta
	if rot_left <= 0.0:
		_rot()


## Só quem hospeda: o dino morreu, o relógio começa e o corpo vira alvo do golpe.
func start_rotting() -> void:
	_is_rotting = true
	rot_left = ROT_SECONDS
	_update_group()


func is_rotting() -> bool:
	return _is_rotting


func get_left(kind: Kind) -> int:
	match kind:
		Kind.MEAT:
			return meat_left
		Kind.HIDE:
			return hide_left
	return chitin_left


func get_item(kind: Kind) -> ItemData:
	if dino == null or dino.species == null:
		return null
	match kind:
		Kind.MEAT:
			return dino.species.meat_item
		Kind.HIDE:
			return dino.species.hide_item
	return dino.species.chitin_item


## Quanto o corpo cheio desta espécie rende (carne + couro + quitina).
func get_full_total() -> int:
	if dino == null or dino.species == null:
		return 0
	var species := dino.species
	return (_full_amount(species.meat_item, species.meat_amount) + _full_amount(species.hide_item, species.hide_amount)
			+ _full_amount(species.chitin_item, species.chitin_amount))


func has_stock() -> bool:
	return meat_left > 0 or hide_left > 0 or chitin_left > 0


## Só quem hospeda: o que o carnívoro tira agora, ou -1 se nada serve. É o tipo com mais
## sobrando (carne e couro saem juntos, a carne primeiro no empate) entre os que a carga
## aceita e ainda comportam. Não tira nada: quem usa confirma com take_one.
func pick_for(bag: DinoBag) -> int:
	var best := -1
	var best_left := 0
	for kind: int in [Kind.MEAT, Kind.HIDE, Kind.CHITIN]:
		var left := get_left(kind as Kind)
		var item := get_item(kind as Kind)
		if left <= best_left or item == null or not bag.is_allowed(item) or bag.get_room_for(item) <= 0:
			continue
		best = kind
		best_left = left
	return best


## Só quem hospeda. Tira uma unidade do tipo. Devolve false se não havia.
func take_one(kind: Kind) -> bool:
	if get_left(kind) <= 0:
		return false
	_set_left(kind, get_left(kind) - 1)
	return true


## Carne que um carnívoro deve devorar deste corpo para curar por inteiro: `fraction` da carne
## cheia da espécie, arredondada para cima, no mínimo 1. Zero se o corpo não rende carne.
func get_devour_due(fraction: float) -> int:
	if dino == null or dino.species == null or fraction <= 0.0:
		return 0
	var full := _full_amount(dino.species.meat_item, dino.species.meat_amount)
	return maxi(ceili(full * fraction), 1) if full > 0 else 0


## O carnívoro `devourer_id` já devorou este corpo?
func was_devoured_by(devourer_id: int) -> bool:
	return devoured_by.has(devourer_id)


## Só quem hospeda. O carnívoro devora: tira da carne que sobra até a quantia devida e marca
## que ele já comeu aqui. Devolve {"taken": carne tirada, "due": carne devida}. Sem carne
## sobrando, corpo que já apodreceu ou já devorado por ele, não tira nada (taken 0).
func take_for_devour(devourer_id: int, fraction: float) -> Dictionary:
	var due := get_devour_due(fraction)
	if due <= 0 or not _is_rotting or devoured_by.has(devourer_id) or meat_left <= 0:
		return {"taken": 0, "due": due}
	var taken := mini(due, meat_left)
	meat_left -= taken
	devoured_by[devourer_id] = true
	return {"taken": taken, "due": due}


## Só quem hospeda: [E] à mão. A carne vai toda para a mochila (o que couber); com o
## machado, o couro e a quitina também. Devolve quantas unidades passaram ao inventário.
func give_to_player(player: Player, with_axe: bool) -> int:
	var kinds: Array[Kind] = [Kind.MEAT]
	if with_axe:
		kinds.append(Kind.HIDE)
		kinds.append(Kind.CHITIN)
	var given := 0
	for kind in kinds:
		var item := get_item(kind)
		var left := get_left(kind)
		if item == null or left <= 0:
			continue
		# A carne leva a idade do corpo: fresca, velha ou até podre (SpoilRules, spec A3).
		var moved := player.inventory.add_item_aged(item, left, get_age_seconds())
		_set_left(kind, left - moved)
		given += moved
	return given


## Só quem hospeda: um golpe de ferramenta na carcaça. Sai até `amount` do tipo da ferramenta
## (`main`; o couro leva junto a quitina) e até `side_amount` do resto, nunca mais que o
## principal. Acabado o tipo da ferramenta, o golpe inteiro tira do resto. O que o inventário
## não comporta fica no corpo. Devolve {ItemData: unidades} do que entrou.
func strike_for(player: Player, main: Kind, amount: int, side_amount: int) -> Dictionary:
	var main_kinds: Array[Kind] = [Kind.MEAT]
	var side_kinds: Array[Kind] = [Kind.HIDE, Kind.CHITIN]
	if main != Kind.MEAT:
		main_kinds = [Kind.HIDE, Kind.CHITIN]
		side_kinds = [Kind.MEAT]
	var had_main := main_kinds.any(func(kind: Kind) -> bool: return get_left(kind) > 0)
	var gained: Dictionary = {}
	var taken := _give_up_to(player, main_kinds, amount, gained)
	var side := mini(side_amount, taken) if had_main else amount + side_amount
	_give_up_to(player, side_kinds, side, gained)
	return gained


## Passa ao inventário até `limit` unidades dos tipos, na ordem dada. Devolve quantas.
func _give_up_to(player: Player, kinds: Array[Kind], limit: int, gained: Dictionary) -> int:
	var given := 0
	for kind in kinds:
		var item := get_item(kind)
		var count := mini(limit - given, get_left(kind))
		if item == null or count <= 0:
			continue
		# A carne leva a idade do corpo, como no [E].
		var moved := player.inventory.add_item_aged(item, count, get_age_seconds())
		if moved <= 0:
			continue
		_set_left(kind, get_left(kind) - moved)
		gained[item] = int(gained.get(item, 0)) + moved
		given += moved
	return given


## O que sobra, em texto para o aviso: "2 Carne, 1 Couro" (vazio se não resta nada).
func describe_stock() -> String:
	var parts: PackedStringArray = []
	for kind: int in [Kind.MEAT, Kind.HIDE, Kind.CHITIN]:
		var item := get_item(kind as Kind)
		if item != null and get_left(kind as Kind) > 0:
			parts.append("%d %s" % [get_left(kind as Kind), tr(item.name_key)])
	return ", ".join(parts)


## O que o save guarda (campos aditivos do dino morto).
func get_save_data() -> Dictionary:
	return {"meat_left": meat_left, "hide_left": hide_left, "chitin_left": chitin_left, "rot_left": rot_left}


## Devolve o estoque e o relógio do save, sem disparar nada (nem `rotted`). Dado de
## fora: cada valor preso ao que a espécie tem; ausente = cheio e 600 s. O relógio só
## anda se o dino já estava morto.
func load_save_data(data: Dictionary, is_dead: bool) -> void:
	var species := dino.species
	meat_left = _read_amount(data.get("meat_left"), _full_amount(species.meat_item, species.meat_amount))
	hide_left = _read_amount(data.get("hide_left"), _full_amount(species.hide_item, species.hide_amount))
	chitin_left = _read_amount(data.get("chitin_left"), _full_amount(species.chitin_item, species.chitin_amount))
	var saved_rot: Variant = data.get("rot_left")
	var is_number := (saved_rot is float or saved_rot is int) and is_finite(float(saved_rot))
	rot_left = clampf(float(saved_rot), 0.0, ROT_SECONDS) if is_number else ROT_SECONDS
	_is_rotting = is_dead
	_update_group()


func _full_amount(item: ItemData, amount: int) -> int:
	return maxi(amount, 0) if item != null else 0


func _read_amount(value: Variant, maximum: int) -> int:
	if not (value is float or value is int) or not is_finite(float(value)):
		return maximum
	return clampi(int(value), 0, mini(maximum, MAX_STORED))


func _set_left(kind: Kind, value: int) -> void:
	match kind:
		Kind.MEAT:
			meat_left = value
		Kind.HIDE:
			hide_left = value
		Kind.CHITIN:
			chitin_left = value


## Carne, couro e quitina apodrecem e somem; o resto do corpo decide o que fazer (Dino).
func _rot() -> void:
	_is_rotting = false
	var had_stock := has_stock()
	meat_left = 0
	hide_left = 0
	chitin_left = 0
	_update_group()
	if had_stock:
		_warn_nearby()
	rotted.emit()


func _warn_nearby() -> void:
	for player: Player in get_tree().get_nodes_in_group(Player.PLAYERS_GROUP):
		if player.global_position.distance_to(dino.global_position) <= NOTICE_RADIUS:
			player.send_activity(&"info", "LOG_CARCASS_ROTTEN")


## Só o dino morto com o relógio andando é alvo do golpe.
func _update_group() -> void:
	if dino == null:
		return
	if _is_rotting:
		dino.add_to_group(GROUP)
	else:
		dino.remove_from_group(GROUP)


## Segundos desde que o corpo começou a apodrecer (a morte). Vivo ou ainda sem relógio: 0.
func get_age_seconds() -> float:
	return clampf(ROT_SECONDS - rot_left, 0.0, ROT_SECONDS) if _is_rotting else 0.0
