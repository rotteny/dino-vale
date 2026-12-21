class_name LoadingScreen
extends CanvasLayer
## Tela de carregamento entre o menu e o mundo.
##
## Fica na raiz da árvore (sobrevive à troca de cena). Aparece primeiro, e só
## então manda carregar o mundo, então a carga trava a barra, não o menu. O
## progresso é de mentira (tempo): trocar de cena é uma chamada só. Some quando
## o mundo está pronto para jogar e já passou o tempo mínimo.

## Carregada sob demanda: a cena referencia este script (preload daria ciclo).
const SCENE_PATH: String = "res://scenes/ui/loading_screen.tscn"
const NODE_NAME: String = "LoadingScreen"
const MIN_SECONDS: float = 1.0
## Desiste de esperar o mundo (conexão que não fecha) e mostra o que houver.
const MAX_SECONDS: float = 25.0
const TIP_SECONDS: float = 6.0
const FADE_SECONDS: float = 0.4
const TIP_COUNT: int = 7
## Segundos até a barra chegar a 90% (os outros 10% são do fim da carga).
const BAR_SECONDS: float = 3.0

var _world_path: String = ""
var _elapsed: float = 0.0
var _tip_left: float = TIP_SECONDS
var _changing: bool = false
var _ready_to_close: bool = false
var _finishing: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

@onready var _art: KeyArtView = %Art
@onready var _bar: ProgressBar = %Bar
@onready var _tip_label: Label = %TipLabel
@onready var _root: Control = %Root


## Mostra a tela e manda abrir o mundo. Devolve a tela, ou a que já existe.
static func begin(tree: SceneTree, world_path: String) -> LoadingScreen:
	var existing := get_current(tree)
	if existing:
		return existing
	var screen := (load(SCENE_PATH) as PackedScene).instantiate() as LoadingScreen
	screen.name = NODE_NAME
	screen._world_path = world_path
	tree.root.add_child(screen)
	return screen


static func get_current(tree: SceneTree) -> LoadingScreen:
	return tree.root.get_node_or_null(NODE_NAME) as LoadingScreen


## Tira a tela na hora (partida que falhou, volta ao menu).
static func dismiss(tree: SceneTree) -> void:
	var screen := get_current(tree)
	if screen:
		screen.name = "LoadingScreenClosed"
		screen.queue_free()


func _ready() -> void:
	layer = 100
	_rng.randomize()
	_art.anim_zoom = KeyArtView.ZOOM_MAX
	_art.zoom_animated = false
	_art.parallax_enabled = false
	_art.darken = 0.6
	_bar.value = 0.0
	_show_tip()
	_change_scene_after_draw.call_deferred()


func _process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	if _finishing:
		return
	_elapsed += delta
	_tip_left -= delta
	if _tip_left <= 0.0:
		_tip_left = TIP_SECONDS
		_show_tip()
	_bar.value = minf(_elapsed / BAR_SECONDS, 1.0) * 0.9
	if _ready_to_close and _elapsed >= MIN_SECONDS and (_world_is_ready() or _elapsed >= MAX_SECONDS):
		_finish()


func get_tip_text() -> String:
	return _tip_label.text


## A tela precisa ser desenhada antes da carga (que bloqueia por um instante).
func _change_scene_after_draw() -> void:
	if _world_path.is_empty():
		_ready_to_close = true
		return
	await get_tree().process_frame
	await get_tree().process_frame
	if is_queued_for_deletion():
		return
	_changing = true
	get_tree().change_scene_to_file(_world_path)
	await get_tree().process_frame
	_ready_to_close = true


func _world_is_ready() -> bool:
	var scene := get_tree().current_scene
	if scene == null or scene.scene_file_path != _world_path:
		return false
	return not scene.has_method("is_play_ready") or bool(scene.call("is_play_ready"))


func _show_tip() -> void:
	_tip_label.text = "LOAD_TIP_%d" % (_rng.randi() % TIP_COUNT + 1)


func _finish() -> void:
	_finishing = true
	_bar.value = 1.0
	var tween := create_tween()
	tween.tween_property(_root, "modulate:a", 0.0, FADE_SECONDS)
	tween.tween_callback(queue_free)
