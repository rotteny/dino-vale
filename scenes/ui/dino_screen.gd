class_name DinoScreen
extends PanelContainer
## Tela única do dino domado: a carga (o que o jogador leva e o que o dino leva, com a troca
## nos dois sentidos) e os atributos lado a lado, mais as ordens e o comportamento do dino.
##
## Não duplica regra: compõe o DinoBagPanel e o DinoStatsPanel (modo `embedded`). A carga
## continua falando com o host pelo DinoBag; a ordem vai pelo DinoInteraction.request_order
## o comportamento pelo Defender.request_mode e o
## modo vigilante (só quem tem vigia) pelo Sentinel.request_watch. Aqui só se abre, se fecha e se mostram os botões.
##
## Abre com [E] no próprio dino (o HUD liga o Interactor.local_ui_requested), com [B] ou [I]
## mirando nele e, montado, com [I], [B] ou [F] (o dino montado).

const BAG_SCENE: PackedScene = preload("res://scenes/ui/dino_bag_panel.tscn")
const STATS_SCENE: PackedScene = preload("res://scenes/ui/dino_stats_panel.tscn")
## Mesmo ajuste do inventário: a tela encolhe se a janela for baixa ou estreita demais.
const FIT_MARGIN: float = 8.0
const FIT_BOTTOM_RESERVE: float = 122.0
## De quanto em quanto tempo o botão "Trabalhar" reavalia se há posto perto.
const STATION_CHECK_SECONDS: float = 0.25

var _player: Player
var _dino: Dino
var _bag: DinoBagPanel
var _stats: DinoStatsPanel
## Esperando o host abrir a carga (a tela só aparece quando ele responde).
var _is_loading: bool = false
var _is_closing: bool = false
var _station_timer: float = 0.0
## O posto da função do dino mais perto (reavaliado de tempos em tempos), ou nada.
var _station: WorkStation
## Botão do modo vigilante, só para espécies com vigia. Criado em código: a cena não muda.
var _watch_button: Button
## Linha da sela: a atual, o "Tirar" e um botão por sela da espécie que está na mochila.
## Criada em código: a cena não muda.
var _saddle_row: HFlowContainer
var _saddle_label: Label
## Aviso de fome sem comida na bolsa (Dino.is_hungry).
var _hunger_label: Label
var _saddle_buttons: Dictionary[StringName, Button] = {}
var _saddle_state: String = ""

@onready var _title_label: Label = %TitleLabel
@onready var _columns: HBoxContainer = %Columns
@onready var _separator: VSeparator = %Separator
@onready var _orders_label: Label = %OrdersLabel
@onready var _follow_button: Button = %FollowButton
@onready var _stay_button: Button = %StayButton
@onready var _work_button: Button = %WorkButton
@onready var _mode_button: Button = %ModeButton
@onready var _notice_label: Label = %NoticeLabel


func _ready() -> void:
	hide()
	_bag = BAG_SCENE.instantiate() as DinoBagPanel
	_bag.embedded = true
	_stats = STATS_SCENE.instantiate() as DinoStatsPanel
	_stats.embedded = true
	_columns.add_child(_bag)
	_columns.move_child(_bag, 0)
	_columns.add_child(_stats)
	_bag.loaded.connect(_on_bag_loaded)
	_bag.denied.connect(_on_bag_denied)
	_bag.closed.connect(_on_bag_closed)
	_stats.closed.connect(_on_stats_closed)
	_follow_button.pressed.connect(_on_order_pressed.bind(Dino.State.FOLLOW))
	_stay_button.pressed.connect(_on_order_pressed.bind(Dino.State.STAY))
	_work_button.pressed.connect(_on_order_pressed.bind(Dino.State.WORK))
	_mode_button.pressed.connect(_stats.toggle_mode)
	_watch_button = Button.new()
	_watch_button.focus_mode = Control.FOCUS_NONE
	_watch_button.tooltip_text = "UI_DINO_WATCH_HINT"
	_watch_button.add_theme_font_size_override("font_size", _mode_button.get_theme_font_size("font_size"))
	_watch_button.pressed.connect(_on_watch_pressed)
	_mode_button.add_sibling(_watch_button)
	_saddle_row = HFlowContainer.new()
	_saddle_label = Label.new()
	_saddle_label.add_theme_font_size_override("font_size", 14)
	_saddle_row.add_child(_saddle_label)
	_columns.add_sibling(_saddle_row)
	_hunger_label = Label.new()
	_hunger_label.text = "PROMPT_HUNGRY"
	_hunger_label.add_theme_font_size_override("font_size", 14)
	_hunger_label.add_theme_color_override("font_color", HudStyle.FOOD_COLOR)
	_hunger_label.hide()
	_columns.add_sibling(_hunger_label)
	resized.connect(_fit_to_viewport)
	visibility_changed.connect(_fit_to_viewport)
	get_viewport().size_changed.connect(_fit_to_viewport)


## Liga a tela ao jogador local. Só quem controla um jogador usa.
func bind_player(player: Player) -> void:
	_player = player
	_bag.bind_player(player)
	_stats.bind_player(player)
	player.interactor.saddle_notice.connect(_on_saddle_notice)
	player.inventory.changed.connect(_refresh_saddle_row)


func get_dino() -> Dino:
	return _dino


func get_bag_panel() -> DinoBagPanel:
	return _bag


func get_stats_panel() -> DinoStatsPanel:
	return _stats


func get_order_button(order: Dino.State) -> Button:
	match order:
		Dino.State.STAY:
			return _stay_button
		Dino.State.WORK:
			return _work_button
	return _follow_button


func get_mode_button() -> Button:
	return _mode_button


func get_watch_button() -> Button:
	return _watch_button


## O botão que põe a sela `item_id` (vazio: o "Tirar"), ou null se não está à vista.
func get_saddle_button(item_id: StringName) -> Button:
	return _saddle_buttons.get(item_id)


func get_saddle_text() -> String:
	return _saddle_label.text


func get_notice_text() -> String:
	return _notice_label.text


## O dino pode ter a tela aberta agora? Dono, vivo, acordado e, se há montaria, só a montada.
func can_open(dino: Dino) -> bool:
	if _player == null or dino == null or not is_instance_valid(dino) or dino.health.is_dead():
		return false
	if not dino.taming.is_owned_by(_player) or dino.taming.is_asleep() or _player.is_dead():
		return false
	if _player.rider.is_mounted():
		return _player.rider.get_mount() == dino
	return dino.get_state() != Dino.State.MOUNTED


## Abre a tela deste dino. Com bolsa (também o filhote), espera o host liberar; sem carga, ou se
## ele recusar, abre só com atributos e ordens. Devolve false se não pôde abrir.
func open_for(dino: Dino) -> bool:
	if visible or _is_loading or not can_open(dino):
		return false
	_dino = dino
	# Antes dos painéis: a tela fecha primeiro e não reabre sem carga um dino que está saindo.
	dino.tree_exiting.connect(close)
	dino.saddle_changed.connect(_on_saddle_changed)
	_saddle_state = ""
	_notice_label.text = ""
	if dino.bag != null:
		_is_loading = true
		_bag.open_for(dino)
		# O host responde por _on_bag_loaded; recusa ou demora, por _on_bag_denied e _on_bag_closed.
		# Se o painel nem chegou a pedir (e nada abriu), a tela abre sem a carga.
		if _is_loading and not _bag.is_waiting() and not _bag.visible:
			_show_screen(false)
	else:
		_show_screen(false)
	return true


func close() -> void:
	if _is_closing:
		return
	_is_closing = true
	_is_loading = false
	_bag.close()
	_stats.close()
	if is_instance_valid(_dino) and _dino.tree_exiting.is_connected(close):
		_dino.tree_exiting.disconnect(close)
	if is_instance_valid(_dino) and _dino.saddle_changed.is_connected(_on_saddle_changed):
		_dino.saddle_changed.disconnect(_on_saddle_changed)
	_dino = null
	if visible:
		hide()
		_player.set_menu_open(false)
	_is_closing = false


func _show_screen(with_bag: bool) -> void:
	_is_loading = false
	_separator.visible = with_bag
	_bag.visible = with_bag
	show()
	_player.set_menu_open(true)
	_stats.open_for(_dino)
	if with_bag:
		_bag.focus_start()
	_station_timer = 0.0
	_refresh()


func _on_bag_loaded() -> void:
	if _is_loading:
		_show_screen(true)


func _on_bag_denied(text_key: String) -> void:
	if _is_loading:
		_show_screen(false)
		_notice_label.text = tr(text_key)


func _on_bag_closed() -> void:
	if _is_closing:
		return
	if _is_loading:
		_show_screen(false)
	else:
		close()


func _on_stats_closed() -> void:
	close()


## Teclas fora da tela: [B] e [I] mirando no próprio dino; montado, [I], [B] e [F]. O [E] chega
## pelo Interactor (local_ui_requested), que é quem sabe qual dino está na mira.
func _unhandled_input(event: InputEvent) -> void:
	if _player == null or visible or _is_loading or _player.is_ui_busy():
		return
	var mounted_key := (
		event.is_action_pressed(&"whistle_follow_one")
		or event.is_action_pressed(DinoStatsPanel.ACTION)
		or event.is_action_pressed(DinoBagPanel.ACTION)
	)
	if _player.rider.is_mounted():
		if mounted_key and open_for(_player.rider.get_mount()):
			get_viewport().set_input_as_handled()
		return
	if not (event.is_action_pressed(DinoStatsPanel.ACTION) or event.is_action_pressed(DinoBagPanel.ACTION)):
		return
	var target := _player.interactor.get_target() as DinoInteraction
	if target != null and open_for(target.dino):
		get_viewport().set_input_as_handled()


## Aberta, as teclas de abrir, Tab e Esc fecham (antes do inventário e da pausa, que também as ouvem).
func _input(event: InputEvent) -> void:
	if not visible or _player == null:
		return
	var closes := (
		event.is_action_pressed(&"interact")
		or event.is_action_pressed(&"toggle_inventory")
		or event.is_action_pressed(&"ui_cancel")
		or event.is_action_pressed(DinoStatsPanel.ACTION)
		or event.is_action_pressed(DinoBagPanel.ACTION)
		or (_player.rider.is_mounted() and event.is_action_pressed(&"whistle_follow_one"))
	)
	if closes:
		close()
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if not visible:
		return
	if _dino == null or not is_instance_valid(_dino):
		close()
		return
	_station_timer -= delta
	if _station_timer <= 0.0:
		_station_timer = STATION_CHECK_SECONDS
		_refresh()
	else:
		_refresh_buttons()


func _refresh() -> void:
	if _dino == null:
		return
	_title_label.text = _dino.get_title()
	_hunger_label.visible = _dino.is_hungry
	_station = _dino.find_work_station()
	_refresh_buttons()
	_refresh_saddle_row()


func _on_saddle_changed() -> void:
	_refresh()
	_stats.refresh()
	if _bag.visible:
		_bag.refresh()


func _on_saddle_notice(notice_key: String) -> void:
	if visible:
		_notice_label.text = tr(notice_key)


## Refaz a linha só quando a sela, as selas da mochila ou a montaria mudam (os botões não podem
## ser recriados a cada quadro).
func _refresh_saddle_row() -> void:
	if not visible or _dino == null or not is_instance_valid(_dino) or not _dino.is_inside_tree():
		return
	var shown := _dino.species.is_rideable and _dino.species.saddle != null and _dino.is_adult() \
			and not _player.rider.is_mounted()
	_saddle_row.visible = shown
	if not shown:
		return
	var current := _dino.get_saddle_item()
	var owned: Array[ItemData] = []
	for item: ItemData in _player.inventory.get_items():
		if item.is_saddle() and item.saddle_species == _dino.species.id and item != current:
			owned.append(item)
	var state := str(current.id if current != null else &"", owned.map(func(item: ItemData) -> StringName: return item.id))
	if state == _saddle_state:
		return
	_saddle_state = state
	for button: Button in _saddle_buttons.values():
		_saddle_row.remove_child(button)
		button.queue_free()
	_saddle_buttons.clear()
	_saddle_label.text = tr("DINO_SADDLE_CURRENT").format({
		"saddle": tr(current.name_key) if current != null else tr("DINO_SADDLE_NONE"),
		"percent": roundi(_dino.get_saddle_reduction() * 100.0), "slots": _dino.get_bag_slots(),
	})
	if current != null:
		_add_saddle_button(&"", tr("DINO_SADDLE_OFF"))
	for item in owned:
		_add_saddle_button(item.id, tr("DINO_SADDLE_USE").format({"saddle": tr(item.name_key)}))


func _add_saddle_button(item_id: StringName, text: String) -> void:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 14)
	button.text = text
	button.pressed.connect(_on_saddle_pressed.bind(item_id))
	_saddle_row.add_child(button)
	_saddle_buttons[item_id] = button


func _on_saddle_pressed(item_id: StringName) -> void:
	if _dino == null or not is_instance_valid(_dino):
		return
	_player.interactor.request_saddle_item(_dino.get_node_or_null(^"Interaction") as DinoInteraction, item_id)


## Marca a ordem de agora e mostra "Trabalhar" só com posto perto (ou se já trabalha). Montado,
## as ordens somem: o dino segue o jogador.
func _refresh_buttons() -> void:
	var order := _dino.get_order()
	var is_riding := _player.rider.is_mounted()
	_orders_label.visible = not is_riding
	_follow_button.visible = not is_riding
	_stay_button.visible = not is_riding
	_follow_button.set_pressed_no_signal(order == Dino.State.FOLLOW)
	_stay_button.set_pressed_no_signal(order == Dino.State.STAY)
	_work_button.set_pressed_no_signal(order == Dino.State.WORK)
	_work_button.visible = not is_riding and (_station != null or order == Dino.State.WORK)
	_work_button.text = tr("DINO_ORDER_WORK").format({"station": tr(_station.name_key) if _station != null else ""})
	_mode_button.text = DinoStatsPanel.build_mode_text(_dino.behavior)
	_watch_button.visible = _dino.species.alert_radius > 0.0
	_watch_button.text = build_watch_text(_dino.watch_mode)


func _on_order_pressed(order: Dino.State) -> void:
	if _dino == null or not is_instance_valid(_dino):
		return
	_dino.request_owner_order(order)


## Só pede; o host confere o dono e o novo estado volta pela rede (o texto acompanha).
func _on_watch_pressed() -> void:
	if _dino == null or not is_instance_valid(_dino) or not _dino.taming.is_owned_by(_player):
		return
	var sentinel := _dino.get_node_or_null(NodePath(Sentinel.NODE_NAME)) as Sentinel
	if sentinel != null:
		sentinel.request_watch(not _dino.watch_mode)


## Texto do botão: "Modo vigilante: ligado" ou "Modo vigilante: desligado".
static func build_watch_text(on: bool) -> String:
	return TranslationServer.translate("UI_DINO_WATCH_ON" if on else "UI_DINO_WATCH_OFF")


## Encolhe a tela (sem mexer no desenho) quando a janela é pequena demais para ela.
func _fit_to_viewport() -> void:
	if not is_inside_tree():
		return
	var view := get_viewport_rect().size
	var factor := 1.0
	if size.y > 0.0 and size.x > 0.0:
		factor = minf(1.0, minf((view.y - FIT_MARGIN - FIT_BOTTOM_RESERVE) / size.y, (view.x - 2.0 * FIT_MARGIN) / size.x))
	pivot_offset = size * 0.5
	scale = Vector2(factor, factor)
