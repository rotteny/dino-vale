class_name MenuMusic
extends Node
## Música do menu e da introdução, em loop, no bus Music.
##
## Mora no menu (a introdução é uma camada dentro dele, então a música não
## reinicia). Ao sair para o mundo, passa para a raiz da árvore só para
## terminar o fade-out e some.

const STREAM_PATH: String = "res://assets/audio/music/welcome_to_the_ancient.mp3"
const FADE_IN_SECONDS: float = 2.0
const FADE_OUT_SECONDS: float = 1.5
const SILENT_DB: float = -60.0

var _player: AudioStreamPlayer
var _tween: Tween


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.bus = UiSettings.BUS_MUSIC
	var stream := load(STREAM_PATH) as AudioStreamMP3 if ResourceLoader.exists(STREAM_PATH) else null
	if stream == null:
		push_warning("Música do menu não encontrada: %s" % STREAM_PATH)
		return
	stream.loop = true
	_player.stream = stream
	_player.volume_db = SILENT_DB
	add_child(_player)
	_player.play()
	_tween = create_tween()
	_tween.tween_property(_player, "volume_db", 0.0, FADE_IN_SECONDS)


func is_playing() -> bool:
	return _player != null and _player.playing


func get_stream_loops() -> bool:
	return _player != null and _player.stream is AudioStreamMP3 and (_player.stream as AudioStreamMP3).loop


func get_bus_name() -> StringName:
	return _player.bus if _player else &""


## Baixa o volume e some. Sobrevive à troca de cena durante o fade.
func fade_out_and_release() -> void:
	if _player == null or _tween == null or is_queued_for_deletion():
		queue_free()
		return
	var tree := get_tree()
	if _tween.is_valid():
		_tween.kill()
	reparent(tree.root)
	_tween = create_tween()
	_tween.tween_property(_player, "volume_db", SILENT_DB, FADE_OUT_SECONDS)
	_tween.tween_callback(queue_free)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		MusicRelease.on_predelete(self, _player)
