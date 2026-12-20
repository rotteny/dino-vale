class_name MainMenu
extends Control
## Tela inicial: jogar sozinho, hospedar ou entrar na partida de alguém.

const SETTINGS_PATH: String = "user://settings.cfg"

@onready var _name_edit: LineEdit = %NameEdit
@onready var _address_edit: LineEdit = %AddressEdit
@onready var _alone_button: Button = %AloneButton
@onready var _host_button: Button = %HostButton
@onready var _join_button: Button = %JoinButton
@onready var _status_label: Label = %StatusLabel


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_load_settings()
	_alone_button.pressed.connect(_on_alone_pressed)
	_host_button.pressed.connect(_on_host_pressed)
	_join_button.pressed.connect(_on_join_pressed)
	_show_error()
	_alone_button.grab_focus()
	if not Network.run_command_line():
		_show_error()


func _on_alone_pressed() -> void:
	_save_settings()
	Network.play_alone()


func _on_host_pressed() -> void:
	_save_settings()
	if Network.host() != OK:
		_show_error()


func _on_join_pressed() -> void:
	_save_settings()
	if Network.join(_address_edit.text.strip_edges()) != OK:
		_show_error()


func _show_error() -> void:
	_status_label.text = tr(Network.last_error_key) if Network.last_error_key else ""


func _load_settings() -> void:
	var settings := ConfigFile.new()
	settings.load(SETTINGS_PATH)
	_name_edit.text = settings.get_value("player", "name", "")
	_address_edit.text = settings.get_value("player", "address", "127.0.0.1")


func _save_settings() -> void:
	Network.player_name = _name_edit.text
	var settings := ConfigFile.new()
	settings.set_value("player", "name", _name_edit.text)
	settings.set_value("player", "address", _address_edit.text)
	settings.save(SETTINGS_PATH)
