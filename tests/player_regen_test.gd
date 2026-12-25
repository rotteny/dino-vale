extends SceneTree
## Vida do jogador (bloco 250): carne assada cura 1/s por 5 s (não com fome cheia, sem somar),
## regeneração leve de 1 a cada 20 s (não com fome ou sede em 0) e renascer com fome e sede cheias.
## godot --headless --fixed-fps 60 --path <worktree> -s tests/player_regen_test.gd
## (use APPDATA, DINO_VALE_SAVE e DINO_VALE_SETTINGS isolados.)

const ErrorCounter = preload("res://tests/error_counter.gd")

var _checks: int = 0
var _fails: int = 0
var _errors := ErrorCounter.new()
var _player: Player
var _needs: PlayerNeeds


func _initialize() -> void:
	OS.add_logger(_errors)
	_run()


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
	print("ok: " if ok else "FALHA: ", what)


func _run() -> void:
	await process_frame
	change_scene_to_file("res://scenes/ui/main_menu.tscn")
	for i in 20:
		await process_frame
	current_scene.get_node("%TestWorldCheck").button_pressed = true
	current_scene.get_node("%AloneButton").pressed.emit()
	for i in 30:
		await physics_frame
	for node: Node in current_scene.get_node("Dinos").get_children():
		node.free()
	_player = Player.get_local(self)
	_needs = _player.needs
	# Daqui em diante o tempo só anda quando o teste manda.
	_needs.set_physics_process(false)

	_test_cooked_meat()
	_test_full_hunger()
	_test_passive()
	_test_save()
	_test_respawn()

	root.get_node("Network").leave()
	for i in 20:
		await process_frame
	_check(_errors.count == 0, "sem erros de script (%d)" % _errors.count)
	print("FINAL player_regen checks=%d fails=%d" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)


## Quadros de 1/60 s, como no jogo.
func _pass(seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		_needs.tick(1.0 / 60.0)


## Vida, fome e sede num ponto conhecido, sem efeito nem contagem em andamento.
func _set_up(health: float, hunger: float = 50.0, thirst: float = 80.0) -> void:
	_needs.load_save_data({"hunger": hunger, "thirst": thirst, "sips": 0})
	_player.health.reset(100.0)
	_player.health.set_health(health)
	_pass(1.0)


func _hp() -> float:
	return _player.health.get_health()


func _eat() -> String:
	var meat := Catalog.find_item(&"meat_cooked")
	if _player.inventory.get_amount(meat) < 1:
		_player.inventory.add_item(meat, 1)
	return _needs.use_item(meat)


func _test_cooked_meat() -> void:
	print("-- carne assada")
	_set_up(50.0)
	_check(_eat() == "", "come com fome")
	_check(is_equal_approx(_hp(), 50.0), "não cura de uma vez")
	_pass(1.0)
	_check(is_equal_approx(_hp(), 51.0), "1 PV no primeiro segundo: %.2f" % _hp())
	_pass(4.0)
	_check(is_equal_approx(_hp(), 55.0), "5 PV em 5 s: %.2f" % _hp())
	_pass(5.0)
	_check(is_equal_approx(_hp(), 55.0) and _needs.get_heal_left() == 0.0, "acaba em 5 s: %.2f" % _hp())

	_set_up(50.0, 10.0)
	_eat()
	_pass(3.0)
	_eat()
	_check(is_equal_approx(_needs.get_heal_left(), 5.0), "comer de novo recomeça os 5 s")
	_pass(8.0)
	_check(is_equal_approx(_hp(), 58.0), "sem somar efeitos: 3 + 5 PV, deu %.2f" % (_hp() - 50.0))
	var meat := Catalog.find_item(&"meat_cooked")
	_check(ItemText.describe(meat, _player.inventory, _player.equipment).contains(
			tr("INV_EFFECT_PLAYER_HEAL").format({"rate": "1", "seconds": "5"})), "o texto do item diz a cura")


func _test_full_hunger() -> void:
	print("-- fome cheia")
	_set_up(50.0, 100.0)
	var meat := Catalog.find_item(&"meat_cooked")
	_player.inventory.add_item(meat, 1)
	var before := _player.inventory.get_amount(meat)
	_check(_eat() == "NOTICE_NOT_HUNGRY", "de barriga cheia o jogo recusa comer")
	_pass(5.0)
	_check(is_equal_approx(_hp(), 50.0) and _player.inventory.get_amount(meat) == before,
			"não cura e não gasta: %.2f" % _hp())


func _test_passive() -> void:
	print("-- regeneração leve")
	_set_up(50.0)
	# O _set_up já andou 1 s.
	_pass(18.5)
	_check(is_equal_approx(_hp(), 50.0), "antes dos 20 s não cura: %.2f" % _hp())
	_pass(0.5)
	_check(is_equal_approx(_hp(), 51.0), "1 PV aos 20 s: %.2f" % _hp())
	_pass(40.0)
	_check(is_equal_approx(_hp(), 53.0), "1 PV a cada 20 s: %.2f" % _hp())
	_set_up(100.0)
	_pass(19.0)
	_player.health.set_health(50.0)
	_pass(10.0)
	_check(is_equal_approx(_hp(), 50.0), "a contagem não acumula de vida cheia")
	for empty: Array in [[0.0, 80.0, "fome"], [50.0, 0.0, "sede"]]:
		_set_up(50.0, empty[0], empty[1])
		var before := _hp()
		_pass(45.0)
		_check(_hp() < before, "com %s em 0 não regenera: %.2f > %.2f" % [empty[2], before, _hp()])


func _test_save() -> void:
	print("-- save")
	_set_up(50.0, 10.0)
	_eat()
	_pass(2.0)
	var data: Dictionary = JSON.parse_string(JSON.stringify(_needs.get_save_data()))
	_needs.load_save_data({})
	_check(_needs.get_heal_left() == 0.0, "save antigo: sem efeito")
	_needs.load_save_data(data)
	_check(is_equal_approx(_needs.get_heal_left(), 3.0), "o efeito volta com 3 s: %.2f" % _needs.get_heal_left())
	_pass(10.0)
	_check(is_equal_approx(_hp(), 55.0), "e completa os 5 PV: %.2f" % _hp())
	_needs.load_save_data({"heal_item": "meat_cooked", "heal_left": 9999.0})
	_check(is_equal_approx(_needs.get_heal_left(), 5.0), "tempo do save é limitado")
	_needs.load_save_data({"heal_item": "meat", "heal_left": 5.0})
	_check(_needs.get_heal_left() == 0.0, "item que não cura é ignorado")


func _test_respawn() -> void:
	print("-- renascer")
	_set_up(50.0, 10.0, 5.0)
	_eat()
	_player.health.take_damage(1000.0, null)
	_check(_player.is_dead(), "morreu")
	_player.revive_at(_player.global_position)
	_check(is_equal_approx(_needs.hunger, 100.0) and is_equal_approx(_needs.thirst, 100.0),
			"renasce com fome e sede cheias: %.0f e %.0f" % [_needs.hunger, _needs.thirst])
	_check(_needs.get_heal_left() == 0.0, "a cura da comida não passa para a vida nova")
