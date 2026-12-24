class_name UiSettings
extends RefCounted
## Preferências do jogador (settings.cfg): nome, modelo do boneco, endereço, introdução vista,
## volumes e tela cheia. Nunca vão para o save do mundo.
##
## A variável de ambiente troca o arquivo, para os testes não mexerem nas
## preferências de verdade.

const DEFAULT_PATH: String = "user://settings.cfg"
const PATH_VARIABLE: String = "DINO_VALE_SETTINGS"
const BUS_MUSIC: StringName = &"Music"
const BUS_SFX: StringName = &"SFX"
## Música em -8 dB por padrão (linear ~0,4); efeitos em 0 dB.
const DEFAULT_MUSIC_VOLUME: float = 0.4
const DEFAULT_SFX_VOLUME: float = 1.0


static func get_file_path() -> String:
	var custom := OS.get_environment(PATH_VARIABLE)
	return custom if not custom.is_empty() else DEFAULT_PATH


static func load_file() -> ConfigFile:
	var settings := ConfigFile.new()
	settings.load(get_file_path())
	return settings


static func set_value(section: String, key: String, value: Variant) -> void:
	var settings := load_file()
	settings.set_value(section, key, value)
	settings.save(get_file_path())


## Modelo do boneco escolhido no menu. Arquivo editado à mão com valor estranho cai no padrão.
static func get_gender() -> StringName:
	return PlayerAppearance.sanitize(load_file().get_value("player", "gender", PlayerAppearance.DEFAULT))


static func set_gender(value: StringName) -> void:
	set_value("player", "gender", String(PlayerAppearance.sanitize(value)))


static func is_intro_seen() -> bool:
	return bool(load_file().get_value("intro", "seen", false))


static func mark_intro_seen() -> void:
	set_value("intro", "seen", true)


static func is_first_steps_enabled() -> bool:
	return bool(load_file().get_value("display", "first_steps", true))


static func set_first_steps_enabled(on: bool) -> void:
	set_value("display", "first_steps", on)


static func get_music_volume() -> float:
	return clampf(float(load_file().get_value("audio", "music", DEFAULT_MUSIC_VOLUME)), 0.0, 1.0)


static func get_sfx_volume() -> float:
	return clampf(float(load_file().get_value("audio", "sfx", DEFAULT_SFX_VOLUME)), 0.0, 1.0)


static func set_music_volume(volume: float) -> void:
	set_value("audio", "music", clampf(volume, 0.0, 1.0))
	apply_bus_volume(BUS_MUSIC, volume)


static func set_sfx_volume(volume: float) -> void:
	set_value("audio", "sfx", clampf(volume, 0.0, 1.0))
	apply_bus_volume(BUS_SFX, volume)


## Critério do botão "Organizar", salvo pelo nome.
static func get_sort_mode() -> ItemSort.Mode:
	var index := ItemSort.MODE_NAMES.find(str(load_file().get_value("inventory", "sort", "")))
	return maxi(index, 0) as ItemSort.Mode


static func set_sort_mode(mode: ItemSort.Mode) -> void:
	set_value("inventory", "sort", ItemSort.MODE_NAMES[mode])


static func is_fullscreen() -> bool:
	return bool(load_file().get_value("display", "fullscreen", false))


static func set_fullscreen(on: bool) -> void:
	set_value("display", "fullscreen", on)
	_apply_fullscreen(on)


## Aplica o que está salvo: volumes dos buses e tela cheia.
static func apply() -> void:
	apply_bus_volume(BUS_MUSIC, get_music_volume())
	apply_bus_volume(BUS_SFX, get_sfx_volume())
	if is_fullscreen():
		_apply_fullscreen(true)


static func apply_bus_volume(bus_name: StringName, volume: float) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index >= 0:
		AudioServer.set_bus_volume_db(index, linear_to_db(clampf(volume, 0.0, 1.0)))


static func _apply_fullscreen(on: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)


## Distância da câmera escolhida com a roda do mouse, a pé ou montado. 0 = nunca escolheu.
static func get_camera_distance(mounted: bool) -> float:
	var value: Variant = load_file().get_value("camera", "mounted" if mounted else "foot", 0.0)
	if not (value is float or value is int) or not is_finite(float(value)):
		return 0.0
	return clampf(float(value), 0.0, 100.0)


static func set_camera_distance(mounted: bool, distance: float) -> void:
	if is_finite(distance):
		set_value("camera", "mounted" if mounted else "foot", clampf(distance, 0.0, 100.0))
