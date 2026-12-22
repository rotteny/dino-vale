class_name DeathScreen
extends Control
## Tela de morte: aparece enquanto o jogador local está morto e some quando ele renasce.
## O mundo continua rodando por baixo (nada é pausado). Só mostra e pede: quem decide onde
## o jogador renasce, e confere o pedido, é quem hospeda.
##
## As opções vêm de RespawnRules.POINT_KINDS (hoje só o saco de dormir; a cama entra sem
## mexer aqui), mais o lugar aleatório e sair. Uma trava curta logo depois de abrir evita
## clicar sem querer no calor da luta.

signal opened
signal closed
## O jogador escolheu um jeito de renascer (tipo de ponto ou "random").
signal respawn_chosen(kind: StringName)
## O jogador escolheu sair para o menu (o mesmo caminho da pausa).
signal quit_requested

## Segundos em que os botões ficam travados depois de a tela abrir.
const LOCK_SECONDS: float = 1.0
## Segundos entre uma releitura dos pontos de renascimento e outra.
const REFRESH_SECONDS: float = 0.25
## Segundos sem aceitar outro clique depois de pedir para renascer (a resposta do host demora).
const PENDING_SECONDS: float = 1.5

var _player: Player
var _lock_left: float = 0.0
var _pending_left: float = 0.0
var _refresh_left: float = 0.0
## Botão e linha de motivo de cada tipo de ponto, na ordem de RespawnRules.POINT_KINDS.
var _point_buttons: Dictionary[StringName, Button] = {}
var _point_reasons: Dictionary[StringName, Label] = {}
var _random_button: Button

@onready var _belongings_label: Label = %BelongingsLabel
@onready var _options: VBoxContainer = %Options
@onready var _message_label: Label = %MessageLabel
@onready var _quit_button: Button = %QuitButton


func _ready() -> void:
	visible = false
	_build_options()
	_quit_button.pressed.connect(_on_quit_pressed)


## Liga a tela ao jogador local.
func bind_player(player: Player) -> void:
	_player = player
	player.respawn_refused.connect(_on_refused)
	_sync()


func is_open() -> bool:
	return visible


## Segundos que faltam para os botões destravarem (para os testes).
func get_lock_left() -> float:
	return _lock_left


func get_random_button() -> Button:
	return _random_button


func get_point_button(kind: StringName) -> Button:
	return _point_buttons.get(kind)


func get_quit_button() -> Button:
	return _quit_button


func get_message() -> String:
	return _message_label.text


func get_belongings_text() -> String:
	return _belongings_label.text


## Põe o foco no primeiro botão que dá para apertar (teclado e controle).
func focus_first() -> void:
	if not visible:
		return
	for kind in _point_buttons:
		if not _point_buttons[kind].disabled:
			_point_buttons[kind].grab_focus()
			return
	if not _random_button.disabled:
		_random_button.grab_focus()
	elif not _quit_button.disabled:
		_quit_button.grab_focus()


func _process(delta: float) -> void:
	if _player == null:
		return
	_sync()
	if not visible:
		return
	if _lock_left > 0.0:
		_lock_left -= delta
		if _lock_left <= 0.0:
			_refresh_options()
			focus_first()
	if _pending_left > 0.0:
		_pending_left -= delta
		if _pending_left <= 0.0:
			_refresh_options()
	_refresh_left -= delta
	if _refresh_left <= 0.0:
		_refresh_left = REFRESH_SECONDS
		_refresh_options()


## Esc não abre a pausa por baixo: a tela de morte tem o próprio "Sair".
func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()


func _build_options() -> void:
	for entry in RespawnRules.POINT_KINDS:
		var kind: StringName = entry["kind"]
		var button := _make_button(entry["label"])
		button.pressed.connect(_on_option_pressed.bind(kind))
		_options.add_child(button)
		_point_buttons[kind] = button
		var reason := Label.new()
		reason.add_theme_font_size_override("font_size", 11)
		reason.text = tr(entry["missing"])
		reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		reason.modulate = Color(1.0, 1.0, 1.0, 0.7)
		reason.visible = false
		_options.add_child(reason)
		_point_reasons[kind] = reason
	_random_button = _make_button("DEATH_OPT_RANDOM")
	_random_button.pressed.connect(_on_option_pressed.bind(RespawnRules.KIND_RANDOM))
	_options.add_child(_random_button)


func _make_button(text_key: String) -> Button:
	var button := Button.new()
	button.text = text_key
	button.custom_minimum_size = Vector2(0, 34)
	button.theme_type_variation = &"StoneButton"
	return button


## A tela acompanha a vida do jogador: abre ao morrer e fecha ao renascer. Pelo estado, e não
## por um aviso, para valer também ao voltar ao jogo ainda morto.
func _sync() -> void:
	var dead := _player.is_dead()
	if dead and not visible:
		_open()
	elif not dead and visible:
		_close()


func _open() -> void:
	visible = true
	_lock_left = LOCK_SECONDS
	_pending_left = 0.0
	_refresh_left = 0.0
	_message_label.text = ""
	_refresh_options()
	opened.emit()


func _close() -> void:
	visible = false
	_lock_left = 0.0
	closed.emit()


## Reconfere o que dá para escolher agora (o saco pode ter sido tirado ou posto) e onde
## ficaram os pertences.
func _refresh_options() -> void:
	if _player == null:
		return
	var locked := _lock_left > 0.0 or _pending_left > 0.0
	var focus_lost := false
	# Tela limpa: só aparece a linha do ponto que o jogador tem; sem nenhum, só a do primeiro tipo.
	var has_any := not RespawnRules.get_available_kinds(get_tree(), _player.player_name).is_empty()
	var first_kind: StringName = RespawnRules.POINT_KINDS[0]["kind"]
	for kind in _point_buttons:
		var has_point := RespawnRules.find_point(get_tree(), kind, _player.player_name) != null
		var button := _point_buttons[kind]
		var disabled := locked or not has_point
		focus_lost = focus_lost or (disabled and button.has_focus())
		button.disabled = disabled
		var shown := has_point or (not has_any and kind == first_kind)
		button.visible = shown
		_point_reasons[kind].visible = shown and not has_point
	focus_lost = focus_lost or (locked and _random_button.has_focus())
	_random_button.disabled = locked
	_quit_button.disabled = _lock_left > 0.0
	_belongings_label.text = tr("DEATH_BELONGINGS" if _has_bag() else "DEATH_NO_BELONGINGS")
	if _lock_left > 0.0:
		_message_label.text = tr("DEATH_WAIT")
	elif _message_label.text == tr("DEATH_WAIT"):
		_message_label.text = ""
	if focus_lost:
		focus_first.call_deferred()


func _has_bag() -> bool:
	for bag: Node in get_tree().get_nodes_in_group(LootBag.GROUP):
		if bag is LootBag and (bag as LootBag).owner_name == _player.player_name and not bag.is_queued_for_deletion():
			return true
	return false


func _on_option_pressed(kind: StringName) -> void:
	if _lock_left > 0.0 or _pending_left > 0.0 or _player == null:
		return
	_pending_left = PENDING_SECONDS
	_message_label.text = ""
	_refresh_options()
	respawn_chosen.emit(kind)


func _on_refused(reason_key: String) -> void:
	_pending_left = 0.0
	_message_label.text = tr(reason_key)
	_refresh_options()
	focus_first()


func _on_quit_pressed() -> void:
	if _lock_left > 0.0:
		return
	quit_requested.emit()
