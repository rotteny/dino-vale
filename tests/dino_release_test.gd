extends SceneTree
## Bloco 214: o dino que some enquanto a interface o mostra é solto antes de sair da árvore.
## No cliente, o despawn faz `remove_child` + `queue_free` no meio do quadro: o objeto ainda é
## válido, mas está fora da árvore, e quem o consultava dava `!is_inside_tree()` e
## `is_server on a null value`. O teste repete essa sequência; `queue_free` sozinho é o caminho
## do host (corpo removido).
## godot --headless --fixed-fps 60 --path <worktree> -s tests/dino_release_test.gd
## (use APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados.)

const ErrorCounter = preload("res://tests/error_counter.gd")

const BASE := Vector3(30.0, 0.0, 30.0)

var _checks: int = 0
var _fails: int = 0
var _errors := ErrorCounter.new()
var _world: Node3D
var _player: Player
var _hud: Node


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
	print("ok: " if ok else "FALHA: ", what)


func _initialize() -> void:
	OS.add_logger(_errors)
	_run()


func _run() -> void:
	await _open_world()
	await _case("cartão com dino mirado, despawn do cliente", _aimed_card)
	await _case("cartão relido enquanto o dino sai da árvore", _card_refresh_while_exiting)
	await _case("cartão e contornos com dino montado", _mounted_card)
	await _case("tela do dino aberta", _dino_screen.bind(false))
	await _case("tela do dino aberta, corpo removido pelo host", _dino_screen.bind(true))
	await _case("tela do dino esperando o host abrir a carga", _dino_screen_loading)
	await _case("painel de doma", _taming_panel)
	await _case("sair do jogo com a tela do dino aberta", _leave_with_screen)
	await _frames(1)
	print("RESULT checks=%d fails=%d errors=%d" % [_checks, _fails, _errors.count])
	quit(1 if _fails > 0 or _errors.count > 0 else 0)


## Um caso passa se as conferências dele passarem e a engine não registrar erro nenhum.
func _case(title: String, body: Callable) -> void:
	print("-- ", title)
	var before := _errors.count
	await body.call()
	_check(_errors.count == before, "%s: sem erro (%d)" % [title, _errors.count - before])


func _frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame


func _open_world() -> void:
	change_scene_to_file("res://scenes/ui/main_menu.tscn")
	for i in 20:
		await process_frame
	current_scene.get_node("%TestWorldCheck").button_pressed = true
	current_scene.get_node("%AloneButton").pressed.emit()
	await _frames(30)
	_world = current_scene as Node3D
	for node: Node in _world.get_node("Dinos").get_children():
		node.free()
	_player = get_first_node_in_group(&"players") as Player
	_player.place_at(BASE)
	_hud = root.find_children("*", "PlayerHud", true, false)[0]
	await _frames(3)


func _spawn(species: StringName, tamed: bool) -> Dino:
	var at := Transform3D(Basis.IDENTITY, BASE + Vector3(0.0, 0.1, -3.0))
	var dino: Dino = _world.call("spawn_dino_by_id", species, 1, at)
	dino.set_physics_process(false)
	if tamed:
		dino.taming.set("_owner_name", _player.player_name)
		dino.taming.set("_is_tamed", true)
	return dino


## Espera o começo de um quadro e força os relógios: o HUD e o cartão relêem o dino nele.
func _before_refresh() -> void:
	await process_frame
	_hud.set("_card_clock", 1.0)
	(_hud.call("get_dino_card") as DinoCard).set("_clock", 1.0)


## O que o MultiplayerSpawner faz no cliente quando o host despawna.
func _despawn(dino: Dino) -> void:
	dino.get_parent().remove_child(dino)
	dino.queue_free()


func _aim_at(dino: Dino) -> void:
	_hud.call("_on_target_changed", dino.find_children("*", "DinoInteraction", true, false)[0])


func _aimed_card() -> void:
	var dino := _spawn(&"triceratops", true)
	_aim_at(dino)
	var card := _hud.call("get_dino_card") as DinoCard
	_check(card.visible and card.get_dino() == dino, "o cartão mostra o dino mirado")
	await _before_refresh()
	_despawn(dino)
	# A mochila muda no mesmo quadro: o texto de interação não pode consultar o dino.
	_player.inventory.changed.emit()
	_check(card.get_dino() == null and not card.visible, "o cartão solta o dino na hora")
	await _frames(20)


## Outra tela fechando na saída do dino manda o cartão reler antes de ele ter soltado o dino.
func _card_refresh_while_exiting() -> void:
	var dino := _spawn(&"triceratops", true)
	var card := _hud.call("get_dino_card") as DinoCard
	dino.tree_exiting.connect(card.refresh)
	_aim_at(dino)
	await _before_refresh()
	_despawn(dino)
	_check(card.get_dino() == null, "o cartão solta o dino")
	await _frames(20)


func _mounted_card() -> void:
	var dino := _spawn(&"triceratops", true)
	_hud.call("_on_mounted", dino)
	var card := _hud.call("get_dino_card") as DinoCard
	_check(card.visible and card.get_dino() == dino, "o cartão mostra o dino montado")
	await _before_refresh()
	_despawn(dino)
	_check(card.get_dino() == null and not card.visible, "o cartão solta o dino na hora")
	await _frames(20)
	_hud.call("_on_dismounted")


func _open_screen(dino: Dino) -> DinoScreen:
	_player.place_at(dino.global_position + Vector3(0.0, 0.1, 2.0))
	_aim_at(dino)
	var screen := root.find_children("*", "DinoScreen", true, false)[0] as DinoScreen
	_check(screen.open_for(dino), "a tela do dino abre")
	await _frames(3)
	_check(screen.visible and screen.get_bag_panel().visible, "com a carga à vista")
	return screen


func _dino_screen(as_host: bool) -> void:
	var dino := _spawn(&"triceratops", true)
	await _frames(2)
	var screen := await _open_screen(dino)
	await _before_refresh()
	if as_host:
		dino.queue_free()
		await _frames(1)
	else:
		_despawn(dino)
		_player.inventory.changed.emit()
	_check(not screen.visible and screen.get_dino() == null, "a tela fecha")
	_check(screen.get_bag_panel().get_dino() == null and screen.get_stats_panel().get_dino() == null,
			"os dois painéis soltam o dino")
	_check(not _player.is_menu_open(), "o jogador volta a andar")
	await _frames(20)


func _dino_screen_loading() -> void:
	var dino := _spawn(&"triceratops", true)
	await _frames(2)
	_player.place_at(dino.global_position + Vector3(0.0, 0.1, 2.0))
	var screen := root.find_children("*", "DinoScreen", true, false)[0] as DinoScreen
	var panel := screen.get_bag_panel()
	# Como no cliente: o pedido foi feito e a resposta do host ainda não chegou.
	dino.bag.set_block_signals(true)
	screen.open_for(dino)
	_check(panel.is_waiting() and not screen.visible, "esperando o host")
	await process_frame
	_despawn(dino)
	_check(not panel.is_waiting() and not screen.visible and panel.get_dino() == null,
			"a espera é cancelada e a tela não abre")
	await _frames(20)


func _taming_panel() -> void:
	var dino := _spawn(&"triceratops", false)
	dino.taming.add_torpor(100000.0)
	await _frames(3)
	_aim_at(dino)
	var panel := _hud.get("_taming_panel") as TamingPanel
	_check(panel.visible, "o painel mostra a doma")
	await _before_refresh()
	_despawn(dino)
	panel.set_covered(true)
	panel.set_covered(false)
	_check(not panel.visible, "o painel some")
	await _frames(20)


func _leave_with_screen() -> void:
	var dino := _spawn(&"triceratops", true)
	await _frames(2)
	await _open_screen(dino)
	root.get_node("Network").leave()
	for i in 30:
		await process_frame
