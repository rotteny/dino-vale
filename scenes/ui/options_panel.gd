class_name OptionsPanel
extends Control
## Opções: volume da música e dos efeitos, tela cheia, primeiros passos e rever a introdução.
## Usado no menu principal e na pausa. Os valores vão para o settings.cfg.

signal closed
signal replay_intro_requested

## O botão de rever a introdução só faz sentido no menu.
@export var show_replay: bool = false

@onready var _music_slider: HSlider = %MusicSlider
@onready var _sfx_slider: HSlider = %SfxSlider
@onready var _fullscreen_check: CheckBox = %FullscreenCheck
@onready var _first_steps_check: CheckBox = %FirstStepsCheck
@onready var _replay_button: Button = %ReplayButton
@onready var _close_button: Button = %CloseButton


func _ready() -> void:
	visible = false
	_music_slider.value_changed.connect(UiSettings.set_music_volume)
	_sfx_slider.value_changed.connect(UiSettings.set_sfx_volume)
	_fullscreen_check.toggled.connect(UiSettings.set_fullscreen)
	_first_steps_check.toggled.connect(_on_first_steps_toggled)
	_replay_button.pressed.connect(replay_intro_requested.emit)
	_close_button.pressed.connect(close)


func open() -> void:
	# Ajusta os controles sem disparar o salvamento.
	_music_slider.set_value_no_signal(UiSettings.get_music_volume())
	_sfx_slider.set_value_no_signal(UiSettings.get_sfx_volume())
	_fullscreen_check.set_pressed_no_signal(UiSettings.is_fullscreen())
	_first_steps_check.set_pressed_no_signal(UiSettings.is_first_steps_enabled())
	_replay_button.visible = show_replay
	visible = true
	_close_button.grab_focus()


func _on_first_steps_toggled(on: bool) -> void:
	UiSettings.set_first_steps_enabled(on)
	get_tree().call_group(FirstStepsHint.GROUP, "set_enabled", on)


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


## Esc fecha as opções antes de qualquer outra coisa (usa _input: vem antes da pausa).
func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
