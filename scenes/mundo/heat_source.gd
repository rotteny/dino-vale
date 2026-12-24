class_name HeatSource
extends Node3D
## Fonte de calor: filho de quem esquenta (fogueira; depois forja, panela, tocha e lampião).
## Entra no índice do Climate enquanto está na árvore e `active`, e o acompanha quando se move.
## Existe em todo computador (a prévia vai consultar no cliente), mas não muda nada no jogo:
## quem aplica efeito pela temperatura é o host.

## Calor a até 1 m (`I` na spec).
@export var intensity: float = 100.0:
	set(value):
		intensity = value
		_register()
## Distância em que o calor chega a zero, em metros (`R` na spec).
@export var reach: float = 7.0:
	set(value):
		reach = value
		_register()
## Desligada não esquenta nem pesa na consulta.
@export var active: bool = true:
	set(value):
		if active == value:
			return
		active = value
		_register()


func _enter_tree() -> void:
	set_notify_transform(true)
	_register()


func _exit_tree() -> void:
	Climate.sources.remove(get_instance_id())


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		_register()


func _register() -> void:
	if not is_inside_tree():
		return
	if active:
		Climate.sources.put(get_instance_id(), global_position, intensity, reach)
	else:
		Climate.sources.remove(get_instance_id())
