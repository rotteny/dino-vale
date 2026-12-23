class_name DinoVoicePool
extends Node
## Poucos tocadores 3D para as vozes de todos os dinos: com centenas deles, ninguém tem o
## próprio. Longe de quem ouve (a câmera) não toca, e com a reserva cheia o chamado é
## descartado; ameaça e dor podem tomar o lugar de um chamado calmo. Um por computador,
## criado no primeiro som, filho da cena atual (sai junto com o mundo).

const MAX_PLAYERS: int = 8
## Além disto da câmera a voz não toca, em metros.
const MAX_DISTANCE: float = 60.0
const UNIT_SIZE: float = 7.0
## Intervalo mínimo entre dois chamados calmos, de quaisquer dinos, em segundos.
const IDLE_GAP: float = 0.7

static var _instance: DinoVoicePool

var _players: Array[AudioStreamPlayer3D] = []
var _speakers: Array[Dino] = []
var _kinds: Array[StringName] = []
var _idle_gap_left: float = 0.0


## O tocador que ficou com a voz, ou null se ela não vai soar.
static func speak(dino: Dino, kind: StringName) -> AudioStreamPlayer3D:
	if not dino.is_inside_tree():
		return null
	var camera := dino.get_viewport().get_camera_3d()
	var reach := maxf(MAX_DISTANCE, dino.species.roar_range)
	if camera == null or camera.global_position.distance_squared_to(dino.global_position) > reach * reach:
		return null
	return _get_instance(dino.get_tree())._play(dino, kind)


static func _get_instance(tree: SceneTree) -> DinoVoicePool:
	if not is_instance_valid(_instance) or _instance.is_queued_for_deletion():
		_instance = DinoVoicePool.new()
		_instance.name = "DinoVoicePool"
		var host: Node = tree.current_scene if tree.current_scene != null else tree.root
		host.add_child(_instance)
	return _instance


func get_active_players() -> Array[AudioStreamPlayer3D]:
	var active: Array[AudioStreamPlayer3D] = []
	for player in _players:
		if player.playing:
			active.append(player)
	return active


## A voz acompanha o dino que corre enquanto soa.
func _process(delta: float) -> void:
	_idle_gap_left -= delta
	for index in _players.size():
		if _players[index].playing and is_instance_valid(_speakers[index]) and _speakers[index].is_inside_tree():
			_players[index].global_position = _speakers[index].global_position


func _play(dino: Dino, kind: StringName) -> AudioStreamPlayer3D:
	if kind == DinoVoices.IDLE and _idle_gap_left > 0.0:
		return null
	var index := _find_free(dino, kind)
	if index < 0:
		return null
	var stream := DinoVoices.get_stream(dino.species.id, kind, randi())
	if stream == null:
		return null
	if kind == DinoVoices.IDLE:
		_idle_gap_left = IDLE_GAP
	var player := _players[index]
	_speakers[index] = dino
	_kinds[index] = kind
	player.stream = stream
	player.pitch_scale = DinoVoices.pitch_for_scale(dino.get_growth_scale())
	player.global_position = dino.global_position
	# O rugido do caçador grande se ouve de longe; o tocador volta ao normal no próximo dono.
	var reach := maxf(MAX_DISTANCE, dino.species.roar_range)
	player.max_distance = reach
	player.unit_size = UNIT_SIZE * pow(reach / MAX_DISTANCE, 1.5)
	player.play()
	return player


## O mesmo dino usa o mesmo tocador (não fala por cima de si), senão um livre.
func _find_free(dino: Dino, kind: StringName) -> int:
	for index in _players.size():
		if _speakers[index] == dino and _players[index].playing:
			return index if kind != DinoVoices.IDLE else -1
	for index in _players.size():
		if not _players[index].playing:
			return index
	if _players.size() < MAX_PLAYERS:
		var player := AudioStreamPlayer3D.new()
		player.bus = UiSettings.BUS_SFX
		player.unit_size = UNIT_SIZE
		player.max_distance = MAX_DISTANCE
		add_child(player)
		_players.append(player)
		_speakers.append(null)
		_kinds.append(&"")
		return _players.size() - 1
	if kind != DinoVoices.IDLE:
		return _kinds.find(DinoVoices.IDLE)
	return -1
