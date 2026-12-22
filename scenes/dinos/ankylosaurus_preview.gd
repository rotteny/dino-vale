extends Node3D
## Vitrine do modelo do Ankylosaurus, ao lado do Stego e do boneco do jogador (escala do jogo).
## Só visualização: não cria espécie nem entra no jogo.
##
## No editor: abrir a cena e apertar F6. Teclas 1 a 4: parado, andando, correndo, golpe;
## setas esquerda/direita giram a câmera.
## Fotos (janela): godot --path . scenes/dinos/ankylosaurus_preview.tscn -- --shots=<pasta>

const ANKY := preload("res://assets/models/dinos/ankylosaurus.scn")
const STEGO := preload("res://assets/models/dinos/stegosaurus.fbx")
## Mesma escala da ficha do Stego.
const DINO_SCALE := 0.3
const PREFIX := "Armature|Stegosaurus_"
const KEYS := {KEY_1: "Idle", KEY_2: "Walk", KEY_3: "Run", KEY_4: "Attack"}

var _anky: Node3D
var _stego: Node3D
var _human: Node3D
var _camera: Camera3D
var _orbit: float = 0.8


func _ready() -> void:
	_build_stage()
	_anky = _add_dino(ANKY)
	_stego = _add_dino(STEGO)
	_human = (load("res://scenes/player/player_avatar.tscn") as PackedScene).instantiate() as Node3D
	add_child(_human)
	(_human as PlayerAvatar).set_gender(&"male")
	_place(Vector3(-2.6, 0, 0), Vector3(2.6, 0, 0), Vector3(0, 0, 2.2))
	_play("Idle")
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--shots="):
			_take_shots(argument.trim_prefix("--shots="))
			return
	_look(Vector3(sin(_orbit) * 12.0, 4.0, cos(_orbit) * 12.0), Vector3(0, 1.0, 0))


func _process(delta: float) -> void:
	var turn := Input.get_axis(&"ui_left", &"ui_right")
	if turn != 0.0:
		_orbit += turn * delta
		_look(Vector3(sin(_orbit) * 12.0, 4.0, cos(_orbit) * 12.0), Vector3(0, 1.0, 0))


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key.pressed and KEYS.has(key.keycode):
		_play(KEYS[key.keycode])


func _build_stage() -> void:
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(0.62, 0.75, 0.86)
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color(0.75, 0.78, 0.85)
	environment.environment.ambient_light_energy = 0.55
	add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 38, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	(ground.mesh as PlaneMesh).size = Vector2(120, 120)
	var grass := StandardMaterial3D.new()
	grass.albedo_color = Color(0.32, 0.44, 0.22)
	ground.material_override = grass
	add_child(ground)
	_camera = Camera3D.new()
	_camera.fov = 40.0
	add_child(_camera)


func _add_dino(scene: PackedScene) -> Node3D:
	var dino := scene.instantiate() as Node3D
	dino.scale = Vector3.ONE * DINO_SCALE
	add_child(dino)
	return dino


func _place(anky: Vector3, stego: Vector3, human: Vector3) -> void:
	_anky.position = anky
	_stego.position = stego
	_human.position = human


## Toca a animação nos dois dinos; com `at` >= 0, congela nesse instante (fração do ciclo).
func _play(action: String, at: float = -1.0) -> void:
	for dino in [_anky, _stego]:
		var player := dino.get_node("AnimationPlayer") as AnimationPlayer
		var animation := player.get_animation(PREFIX + action)
		animation.loop_mode = Animation.LOOP_LINEAR
		player.play(PREFIX + action)
		if at >= 0.0:
			player.seek(animation.length * at, true)
			player.pause()


func _look(from: Vector3, to: Vector3) -> void:
	_camera.look_at_from_position(from, to)


func _take_shots(folder: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	# Em fila (olhando para +Z), para a foto de lado; o Stego à frente.
	var line := [Vector3(0, 0, -3.8), Vector3(0, 0, 3.8), Vector3(0.6, 0, 0.0)]
	var row := [Vector3(-2.4, 0, 0), Vector3(2.4, 0, 0), Vector3(0, 0, 2.4)]
	var quarter := [Vector3(-2.3, 0, 1.2), Vector3(3.0, 0, -1.8), Vector3(0.2, 0, 3.6)]
	var side := [Vector3(23, 2.2, 0), Vector3(0, 1.3, 0)]
	var front := [Vector3(0, 2.6, 17), Vector3(0, 1.2, 0)]
	var three := [Vector3(-11, 5.0, 13), Vector3(0.3, 0.9, 0)]
	var solo := [Vector3(0, 0, 0), Vector3(40, 0, 0), Vector3(1.9, 0, 1.4)]
	var shots := [
		["01_lado_parado", line, side, "Idle", 0.0],
		["02_frente_parado", row, front, "Idle", 0.0],
		["03_tres_quartos_parado", quarter, three, "Idle", 0.0],
		["04_lado_andando", line, side, "Walk", 0.3],
		["05_tres_quartos_andando", quarter, three, "Walk", 0.7],
		["06_lado_correndo_a", line, side, "Run", 0.2],
		["07_lado_correndo_b", line, side, "Run", 0.7],
		["08_tres_quartos_correndo", quarter, three, "Run", 0.45],
		["09_perto_lado", solo, [Vector3(10, 2.0, 0.2), Vector3(0, 0.9, 0.2)], "Idle", 0.0],
		["10_perto_frente", solo, [Vector3(3.2, 2.4, 7.2), Vector3(0, 0.9, 0.6)], "Idle", 0.0],
		["11_perto_tras_clava", solo, [Vector3(5.0, 3.0, -7.0), Vector3(0, 0.8, -0.8)], "Idle", 0.0],
		["12_de_cima", solo, [Vector3(0.01, 13, 0), Vector3(0, 0, 0)], "Idle", 0.0],
		["13_golpe_a", solo, [Vector3(8, 4.0, -6), Vector3(0, 0.9, -0.6)], "Attack", 0.2],
		["14_golpe_b", solo, [Vector3(8, 4.0, -6), Vector3(0, 0.9, -0.6)], "Attack", 0.4],
		["15_golpe_c", solo, [Vector3(8, 4.0, -6), Vector3(0, 0.9, -0.6)], "Attack", 0.6],
		["16_morte", solo, [Vector3(8, 4.0, 6), Vector3(0, 0.5, 0)], "Death", 0.99],
		["17_de_longe", row, [Vector3(-22, 12, 36), Vector3(0, 0, 0)], "Idle", 0.0],
	]
	for shot: Array in shots:
		var places: Array = shot[1]
		_place(places[0], places[1], places[2])
		_look(shot[2][0], shot[2][1])
		_play(shot[3], shot[4])
		for frame in 4:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(folder.path_join(shot[0] + ".png"))
	print("fotos em ", folder)
	get_tree().quit()
