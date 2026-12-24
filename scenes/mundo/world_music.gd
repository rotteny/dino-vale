class_name WorldMusic
extends Node
## Música de fundo do mundo: faixas CC0 (ver CREDITS.md) alternadas com silêncio, como em
## jogos de sobrevivência, para não cansar. Cada faixa entra e sai com fade, então não há
## emenda para ouvir. Toca no bus Music (o controle de Opções já vale) e some com o mundo.
##
## O mundo cria o nó; o Network chama release_all() antes de voltar ao menu, para o
## fade-out. Cada jogador ouve a sua, nada vai pela rede.

## file: nome em assets/audio/music; gain_db: iguala o volume entre as faixas;
## seconds: quanto tocar (maior que a faixa = repete, só em faixa que faz loop).
const TRACKS: Array[Dictionary] = [
	{"file": "forest_exploration.ogg", "gain_db": -4.0, "seconds": 95.0},
	{"file": "forest_whisper.ogg", "gain_db": 10.0, "seconds": 164.0},
	{"file": "beautiful_forest.ogg", "gain_db": -4.0, "seconds": 70.0},
]
const FOLDER: String = "res://assets/audio/music/"
const GROUP: StringName = &"world_music"
const FIRST_DELAY_SECONDS: float = 6.0
const MIN_SILENCE_SECONDS: float = 45.0
const MAX_SILENCE_SECONDS: float = 100.0
const FADE_IN_SECONDS: float = 5.0
const FADE_OUT_SECONDS: float = 7.0
const RELEASE_SECONDS: float = 1.5
const SILENT_DB: float = -60.0

var _player: AudioStreamPlayer
var _order: Array[int] = []
var _current: int = -1
var _elapsed: float = 0.0
var _silence: float = FIRST_DELAY_SECONDS
var _releasing: bool = false


## Faz o fade-out de toda música de mundo tocando; chamar antes de trocar de cena.
static func release_all(tree: SceneTree) -> void:
	for node in tree.get_nodes_in_group(GROUP):
		(node as WorldMusic).fade_out_and_release()


static func load_track(index: int) -> AudioStreamOggVorbis:
	var path: String = FOLDER + String(TRACKS[index]["file"])
	return load(path) as AudioStreamOggVorbis if ResourceLoader.exists(path) else null


func _ready() -> void:
	add_to_group(GROUP)
	_player = AudioStreamPlayer.new()
	_player.bus = UiSettings.BUS_MUSIC
	_player.volume_db = SILENT_DB
	add_child(_player)


func _process(delta: float) -> void:
	advance(delta)


## Avança o relógio da música (separado do _process para o teste acelerar).
func advance(delta: float) -> void:
	if _releasing:
		return
	if _current < 0:
		_silence -= delta
		if _silence <= 0.0:
			_start_next()
		return
	_elapsed += delta
	var seconds := float(TRACKS[_current]["seconds"])
	if _elapsed >= seconds:
		_player.stop()
		_current = -1
		_silence = randf_range(MIN_SILENCE_SECONDS, MAX_SILENCE_SECONDS)
		return
	# Fade em amplitude (não em dB), para a entrada e a saída soarem por igual.
	var fade := minf(minf(_elapsed / FADE_IN_SECONDS, (seconds - _elapsed) / FADE_OUT_SECONDS), 1.0)
	_player.volume_db = maxf(linear_to_db(fade) + float(TRACKS[_current]["gain_db"]), SILENT_DB)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _current >= 0:
		MusicRelease.on_predelete(self, _player)


## Índice da faixa tocando, ou -1 no silêncio.
func get_current_track() -> int:
	return _current


func get_volume_db() -> float:
	return _player.volume_db


func get_bus_name() -> StringName:
	return _player.bus


## Sai da cena do mundo, baixa o volume e some.
func fade_out_and_release() -> void:
	if _releasing:
		return
	_releasing = true
	remove_from_group(GROUP)
	if _current < 0:
		queue_free()
		return
	reparent(get_tree().root)
	var tween := create_tween()
	tween.tween_property(_player, "volume_db", SILENT_DB, RELEASE_SECONDS)
	tween.tween_callback(queue_free)


## Toca as faixas em ordem sorteada, sem repetir antes de passar por todas.
func _start_next() -> void:
	if _order.is_empty():
		_order.assign(range(TRACKS.size()))
		_order.shuffle()
	var next: int = _order.pop_front()
	var stream := load_track(next)
	if stream == null:
		push_warning("Música do mundo não encontrada: %s" % TRACKS[next]["file"])
		_silence = MIN_SILENCE_SECONDS
		return
	stream.loop = float(TRACKS[next]["seconds"]) > stream.get_length()
	_current = next
	_elapsed = 0.0
	_player.stream = stream
	_player.volume_db = SILENT_DB
	_player.play()
