class_name PadUiActions
extends RefCounted
## Dá botões de controle às ações embutidas da interface, que o motor traz só com teclado.
## Feito por código para não sobrescrever o padrão no project.godot.
## Start faz o papel do Esc: fecha a tela aberta, cancela a digitação e a construção e, sem nada
## aberto, abre a pausa.
## B também monta e cancela construção, e A pula e confirma: os comandos do mundo param com um menu
## aberto, e a tela que fecha consome o toque.


## Pode ser chamada mais de uma vez sem duplicar.
static func apply() -> void:
	_add_button(&"ui_accept", JOY_BUTTON_A)
	_add_button(&"ui_cancel", JOY_BUTTON_B)
	_add_button(&"ui_cancel", JOY_BUTTON_START)
	_add_button(&"build_cancel", JOY_BUTTON_START)


static func _add_button(action: StringName, button: JoyButton) -> void:
	for existing in InputMap.action_get_events(action):
		var pad := existing as InputEventJoypadButton
		if pad and pad.button_index == button:
			return
	var event := InputEventJoypadButton.new()
	event.device = -1
	event.button_index = button
	InputMap.action_add_event(action, event)
