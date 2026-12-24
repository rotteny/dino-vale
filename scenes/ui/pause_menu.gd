class_name PauseMenu
extends Control
## Tela de pausa SEM pausar a árvore: o mundo continua rodando (co-op). Quem
## joga só fica parado (o HUD avisa o Player por set_menu_open).
##
## Esc (ou Start no controle) abre se nada mais consumiu o toque (inventário, construção, opções já
## o tratam antes, em _input).

signal opened
signal closed
## O jogador escolheu sair; quem cuida da partida (o mundo) fecha e salva.
signal quit_requested

@onready var _continue_button: Button = %ContinueButton
@onready var _options_button: Button = %OptionsButton
@onready var _quit_button: Button = %QuitButton
@onready var _options_panel: OptionsPanel = %OptionsPanel


func _ready() -> void:
	visible = false
	_continue_button.pressed.connect(close)
	_options_button.pressed.connect(_options_panel.open)
	_quit_button.pressed.connect(_on_quit_pressed)
	_options_panel.closed.connect(_options_button.grab_focus)


func is_open() -> bool:
	return visible


func open() -> void:
	if visible:
		return
	visible = true
	_continue_button.grab_focus()
	opened.emit()


func close() -> void:
	if not visible:
		return
	_options_panel.close()
	visible = false
	closed.emit()


## Só Esc, Start e B chegam aqui: o inventário e as opções já os consumiram em _input. O B só
## fecha a pausa (com ela fechada ele é a montaria); o Start abre e fecha.
func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	var pad := event as InputEventJoypadButton
	if not visible and pad != null and pad.button_index != JOY_BUTTON_START:
		return
	if visible:
		close()
	else:
		open()
	get_viewport().set_input_as_handled()


## Com a pausa aberta o Tab não abre o inventário por baixo.
func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("toggle_inventory"):
		get_viewport().set_input_as_handled()


func _on_quit_pressed() -> void:
	close()
	quit_requested.emit()
