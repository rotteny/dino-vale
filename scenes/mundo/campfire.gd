class_name Campfire
extends Interactable
## Fogueira: queima por um tempo e aceita galhos para durar mais.

@export var fuel_item: ItemData
## Segundos de fogo que cada galho acrescenta.
@export var seconds_per_fuel: float = 60.0
## Segundos de fogo ao ser construída.
@export var initial_seconds: float = 120.0
@export var max_seconds: float = 300.0

var _seconds_left: float = 0.0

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


func get_prompt() -> String:
	return tr("PROMPT_ADD_FUEL").format({"item": tr(fuel_item.name_key)})


func interact(player: Player) -> void:
	# Cheia: não gasta o galho à toa.
	if _seconds_left + seconds_per_fuel > max_seconds:
		return
	if player.inventory.spend({fuel_item: 1}):
		_set_seconds_left(_seconds_left + seconds_per_fuel)


func _set_seconds_left(value: float) -> void:
	_seconds_left = maxf(value, 0.0)
	_refresh_fire()


func _refresh_fire() -> void:
	_fire.visible = is_lit()


func get_save_data() -> Dictionary:
	return {"seconds_left": _seconds_left}


func load_save_data(data: Dictionary) -> void:
	_set_seconds_left(data["seconds_left"])
