class_name ResetConfirmPanel
extends PanelContainer
## Confirmação simples do Chá da memória: "Devolver todos os pontos gastos?". Só pergunta; quem
## consome o item e devolve os pontos é o host (PlayerProgress). Esc ou "Não" fecham sem gastar.

## O jogador confirmou: o dono manda o pedido ao host.
signal confirmed(item: ItemData)

var _player: Player
var _item: ItemData
## O menu já estava aberto (mochila) antes da pergunta: ao fechar, volta a como estava.
var _menu_was_open: bool = false

@onready var _message_label: Label = %MessageLabel
@onready var _yes_button: Button = %YesButton
@onready var _no_button: Button = %NoButton


func _ready() -> void:
	visible = false
	_yes_button.pressed.connect(_on_yes_pressed)
	_no_button.pressed.connect(close)


func bind_player(player: Player) -> void:
	_player = player
	player.progress.reset_asked.connect(open_for)


func is_open() -> bool:
	return visible


func get_yes_button() -> Button:
	return _yes_button


func get_no_button() -> Button:
	return _no_button


func open_for(item: ItemData) -> void:
	if _player == null or item == null or visible or _player.is_dead():
		return
	_item = item
	_menu_was_open = _player.is_menu_open()
	_message_label.text = tr("RESET_CONFIRM").format({"points": _player.progress.get_spent_total()})
	show()
	_player.set_menu_open(true)
	_no_button.grab_focus()


func close() -> void:
	if not visible:
		return
	hide()
	_item = null
	if _player != null and _player.is_inside_tree():
		_player.set_menu_open(_menu_was_open)


func _on_yes_pressed() -> void:
	var item := _item
	close()
	if item != null:
		confirmed.emit(item)
		_player.progress.request_reset(item)


## Esc e Tab fecham a pergunta antes do inventário e da pausa, que ouvem as mesmas teclas.
func _input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("toggle_inventory")):
		close()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if visible and (_player == null or _player.is_dead()):
		close()
