class_name MainMenu
extends Control
## Tela inicial: jogar sozinho, hospedar ou entrar na partida de alguém.
##
## Fundo: a arte-chave (KeyArtView). Telas largas: botões em coluna à esquerda;
## telas estreitas (4:3): coluna embaixo, à esquerda dos sobreviventes. A introdução aparece
## na primeira execução, por cima do menu.

const INTRO_SCENE: PackedScene = preload("res://scenes/ui/intro.tscn")
## Posição da coluna: fração da largura/altura, ou da altura para a margem de baixo.
const COLUMN_LEFT: float = 0.06
const COLUMN_TOP: float = 0.27
const COLUMN_BOTTOM_MARGIN: float = 0.04
## Em tela estreita a coluna fica abaixo do título, à esquerda do centro: o centro é dos sobreviventes.
const NARROW_CENTER_X: float = 0.30

var _music: MenuMusic
var _intro: Intro

@onready var _art: KeyArtView = %Art
@onready var _column: VBoxContainer = %Column
@onready var _backdrop: ColorRect = %Backdrop
@onready var _name_edit: LineEdit = %NameEdit
@onready var _male_button: Button = %MaleButton
@onready var _female_button: Button = %FemaleButton
@onready var _male_icon: TextureRect = %MaleIcon
@onready var _female_icon: TextureRect = %FemaleIcon
@onready var _address_edit: LineEdit = %AddressEdit
@onready var _alone_button: Button = %AloneButton
@onready var _host_button: Button = %HostButton
@onready var _join_button: Button = %JoinButton
@onready var _options_button: Button = %OptionsButton
@onready var _quit_button: Button = %QuitButton
@onready var _status_label: Label = %StatusLabel
@onready var _new_world_check: CheckBox = %NewWorldCheck
@onready var _test_world_check: CheckBox = %TestWorldCheck
@onready var _options_panel: OptionsPanel = %OptionsPanel


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	UiSettings.apply()
	var gender_group := ButtonGroup.new()
	_male_button.button_group = gender_group
	_female_button.button_group = gender_group
	_male_button.toggled.connect(_refresh_gender_icons.unbind(1))
	_load_settings()
	_alone_button.pressed.connect(_on_alone_pressed)
	_host_button.pressed.connect(_on_host_pressed)
	_join_button.pressed.connect(_on_join_pressed)
	_options_button.pressed.connect(_options_panel.open)
	_quit_button.pressed.connect(get_tree().quit)
	_options_panel.closed.connect(_options_button.grab_focus)
	_options_panel.replay_intro_requested.connect(_on_replay_intro)
	_show_error()
	_alone_button.grab_focus()
	# Voltou do mundo de teste: o menu fala de novo do mundo do jogador.
	SaveGame.is_test_world = false
	# Ferramenta de quem desenvolve: não aparece no jogo exportado para os jogadores.
	_test_world_check.visible = OS.is_debug_build()
	# Só faz sentido oferecer um mundo novo se já existe um salvo.
	_new_world_check.visible = SaveGame.exists()
	resized.connect(_apply_layout)
	_apply_layout.call_deferred()
	if Network.run_command_line():
		return
	_show_error()
	_music = MenuMusic.new()
	add_child(_music)
	if not UiSettings.is_intro_seen():
		start_intro()


## Mostra a introdução por cima do menu. Devolve a cena criada.
func start_intro() -> Intro:
	if is_instance_valid(_intro) and not _intro.is_finished():
		return _intro
	_intro = INTRO_SCENE.instantiate() as Intro
	add_child(_intro)
	return _intro


func get_music() -> MenuMusic:
	return _music


func get_intro() -> Intro:
	return _intro if is_instance_valid(_intro) else null


func _on_alone_pressed() -> void:
	_save_settings()
	_start_new_world_if_asked()
	_release_music()
	Network.play_alone()


func _on_host_pressed() -> void:
	_save_settings()
	_start_new_world_if_asked()
	if Network.host() != OK:
		_show_error()
		return
	_release_music()


func _on_join_pressed() -> void:
	_save_settings()
	if Network.join(_address_edit.text.strip_edges()) != OK:
		_show_error()
		return
	_release_music()


func _on_replay_intro() -> void:
	_options_panel.close()
	start_intro()


func _release_music() -> void:
	if _music:
		_music.fade_out_and_release()
		_music = null


## O mundo atual não se perde: vira uma cópia de segurança. O de teste começa sempre do
## zero, no arquivo dele, e não toca no mundo do jogador.
func _start_new_world_if_asked() -> void:
	SaveGame.is_test_world = _test_world_check.visible and _test_world_check.button_pressed
	if SaveGame.is_test_world:
		SaveGame.start_new()
		return
	if _new_world_check.visible and _new_world_check.button_pressed:
		SaveGame.start_new()


func _show_error() -> void:
	_status_label.text = tr(Network.last_error_key) if Network.last_error_key else ""


## Coluna à esquerda em tela larga; embaixo e centralizada em tela estreita.
func _apply_layout() -> void:
	var view := size
	var narrow := KeyArtView.is_narrow(view)
	_column.size = _column.get_combined_minimum_size()
	if narrow:
		_column.position = Vector2(view.x * NARROW_CENTER_X - _column.size.x / 2.0, view.y * (1.0 - COLUMN_BOTTOM_MARGIN) - _column.size.y)
		# Sem a mata escura da esquerda, um fundo escuro mantém o texto legível.
		_backdrop.position = _column.position - Vector2(10, 8)
		_backdrop.size = _column.size + Vector2(20, 16)
	else:
		_column.position = Vector2(view.x * COLUMN_LEFT, view.y * COLUMN_TOP)
	_backdrop.visible = narrow


func _load_settings() -> void:
	var settings := UiSettings.load_file()
	_name_edit.text = settings.get_value("player", "name", "")
	_address_edit.text = settings.get_value("player", "address", "127.0.0.1")
	set_gender(UiSettings.get_gender())


## O modelo do boneco que está marcado.
func get_gender() -> StringName:
	return PlayerAppearance.FEMALE if _female_button.button_pressed else PlayerAppearance.MALE


func set_gender(value: StringName) -> void:
	var gender := PlayerAppearance.sanitize(value)
	_male_button.button_pressed = gender == PlayerAppearance.MALE
	_female_button.button_pressed = gender == PlayerAppearance.FEMALE
	_refresh_gender_icons()


## O ícone do modelo escolhido fica forte; o outro, apagado.
func _refresh_gender_icons() -> void:
	_male_icon.modulate.a = 1.0 if _male_button.button_pressed else 0.4
	_female_icon.modulate.a = 1.0 if _female_button.button_pressed else 0.4


func _save_settings() -> void:
	Network.player_name = _name_edit.text
	Network.player_gender = get_gender()
	# Lê o arquivo antes de gravar: ele também guarda a introdução vista e os volumes.
	var settings := UiSettings.load_file()
	settings.set_value("player", "name", _name_edit.text)
	settings.set_value("player", "address", _address_edit.text)
	settings.set_value("player", "gender", String(get_gender()))
	settings.save(UiSettings.get_file_path())
