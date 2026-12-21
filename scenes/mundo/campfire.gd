class_name Campfire
extends Interactable
## Fogueira: queima por um tempo e aceita combustível para durar mais.
##
## Cada combustível (FuelEntry) acrescenta os seus segundos. O [E] gasta o mais barato
## (o que dá menos segundos) que ainda caiba sob o teto de `max_seconds`: palha antes de madeira.

## Combustíveis aceitos. A ordem não importa: o gasto vai do que dá menos tempo ao que dá mais.
@export var fuels: Array[FuelEntry] = []
## Segundos de fogo ao ser construída.
@export var initial_seconds: float = 120.0
@export var max_seconds: float = 300.0

var _seconds_left: float = 0.0
## Último segundo inteiro mostrado no prompt (para só reatualizar quando mudar).
var _shown_second: int = -1

@onready var _fire: Node3D = $Fire


func _ready() -> void:
	# Aquece ovos férteis por perto enquanto estiver acesa (ver FertileEgg).
	add_to_group(FertileEgg.HEAT_GROUP)
	$StateSync.delta_synchronized.connect(_refresh_fire)
	if is_multiplayer_authority():
		_set_seconds_left(initial_seconds)
	else:
		set_physics_process(false)
		_refresh_fire()


func _physics_process(delta: float) -> void:
	if is_lit():
		_set_seconds_left(_seconds_left - delta)


func is_lit() -> bool:
	return _seconds_left > 0.0


## Segundos de fogo que restam.
func get_seconds_left() -> float:
	return _seconds_left


## "Fogueira acesa — 2:15" (ou apagada) e, se ainda cabe combustível, a ação do [E].
func get_prompt() -> String:
	var status := tr("PROMPT_CAMPFIRE_LIT").format({"time": format_time(_seconds_left)}) \
			if is_lit() else tr("PROMPT_CAMPFIRE_OUT")
	var next := _cheapest_fitting(null)
	if next == null:
		return status
	return status + "  " + tr("PROMPT_ADD_FUEL").format({"item": tr(next.item.name_key)})


func interact(player: Player) -> void:
	# Cheia (nada cabe sob o teto): não gasta combustível à toa.
	var entry := _cheapest_fitting(player.inventory)
	if entry != null and player.inventory.spend({entry.item: 1}):
		_set_seconds_left(_seconds_left + entry.seconds)


## "m:ss" de uma quantidade de segundos (arredonda para cima).
static func format_time(seconds: float) -> String:
	var total := ceili(maxf(seconds, 0.0))
	return "%d:%02d" % [total / 60, total % 60]


## O combustível mais barato que caberia agora sob o teto. Com `inventory`, só os
## que o jogador tem; sem, vale para o prompt (qualquer um).
func _cheapest_fitting(inventory: Inventory) -> FuelEntry:
	var best: FuelEntry = null
	for entry in fuels:
		if entry == null or entry.item == null:
			continue
		if _seconds_left + entry.seconds > max_seconds:
			continue
		if inventory != null and inventory.get_amount(entry.item) < 1:
			continue
		if best == null or entry.seconds < best.seconds:
			best = entry
	return best


func _set_seconds_left(value: float) -> void:
	_seconds_left = maxf(value, 0.0)
	_refresh_fire()


func _refresh_fire() -> void:
	_fire.visible = is_lit()
	var second := ceili(_seconds_left)
	if second != _shown_second:
		_shown_second = second
		prompt_changed.emit()


func get_save_data() -> Dictionary:
	return {"seconds_left": _seconds_left}


func load_save_data(data: Dictionary) -> void:
	_set_seconds_left(data["seconds_left"])
