extends SceneTree
## Fechar o jogo com música tocando (menu e mundo) não deixa "resources still in use at exit".
## godot --headless --path <worktree> -s tests/music_exit_test.gd
## (use APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados.)
## Cada caso é outro processo: o aviso só sai quando a engine fecha.

const ROLE: String = "--role="
const ROLES: PackedStringArray = ["menu", "world"]

var _role: String = ""


func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(ROLE):
			_role = argument.trim_prefix(ROLE)
	if _role.is_empty():
		_judge()
	else:
		_play()


## O processo filho: toca a música e sai no meio.
func _play() -> void:
	await process_frame
	if _role == "menu":
		change_scene_to_file("res://scenes/ui/main_menu.tscn")
		for i in 30:
			await process_frame
		print("PLAYING=", current_scene.get_music().is_playing())
	else:
		var music: Node = load("res://scenes/mundo/world_music.gd").new()
		root.add_child(music)
		await process_frame
		music.advance(10.0)
		print("PLAYING=", music.get_current_track() >= 0)
		for i in 10:
			await process_frame
	quit()


func _judge() -> void:
	var fails := 0
	for role: String in ROLES:
		var output: Array = []
		var code := OS.execute(OS.get_executable_path(), [
			"--headless", "--path", ProjectSettings.globalize_path("res://"),
			"-s", "tests/music_exit_test.gd", "--", ROLE + role,
		], output, true)
		var text := str(output)
		var ok := code == 0 and text.contains("PLAYING=true") and not text.contains("still in use") \
				and not text.contains("leaked") and not text.contains("SCRIPT ERROR")
		if not ok:
			fails += 1
			print(text)
		print("ok: " if ok else "FALHA: ", role, ": sai sem recurso em uso")
	print("FINAL checks=%d fails=%d" % [ROLES.size(), fails])
	quit(1 if fails > 0 else 0)
