class_name PlayerHud
extends CanvasLayer
## Interface do jogador. Só mostra o que os nós do Player informam.

## Segundos que um aviso fica na tela antes de sumir.
@export var notice_seconds: float = 2.0

var _notice_tween: Tween
var _target: Interactable
var _player: Player

@onready var _health_bar: ProgressBar = %HealthBar
@onready var _stamina_bar: ProgressBar = %StaminaBar
@onready var _prompt_label: Label = %PromptLabel
@onready var _notice_label: Label = %NoticeLabel
@onready var _inventory_panel: InventoryPanel = %InventoryPanel
@onready var _taming_panel: TamingPanel = %TamingPanel
@onready var _mount_panel: MountPanel = %MountPanel
@onready var _build_hint_label: Label = %BuildHintLabel


## Aviso fixo, até o jogador aparecer no mundo.
func show_connecting() -> void:
	_notice_label.text = tr("NET_CONNECTING")
	_notice_label.modulate.a = 1.0


## Liga a interface a um jogador.
func bind_player(player: Player) -> void:
	_player = player
	_notice_label.text = ""
	player.stamina.stamina_changed.connect(_on_stamina_changed)
	_on_stamina_changed(player.stamina.get_stamina(), player.stamina.max_stamina)
	player.health.changed.connect(_on_health_changed)
	player.died.connect(_show_notice.bind("NOTICE_DIED"))
	_on_health_changed(player.health.get_health(), player.health.max_health)
	player.interactor.target_changed.connect(_on_target_changed)
	player.inventory.item_rejected.connect(_on_item_rejected)
	player.builder.build_failed.connect(_show_notice)
	player.builder.placement_started.connect(_on_placement_started)
	player.builder.placement_ended.connect(_build_hint_label.hide)
	player.rider.mounted.connect(_on_mounted)
	player.rider.dismounted.connect(_mount_panel.bind_mount.bind(null))
	player.crafter.craft_failed.connect(_show_notice)
	player.interactor.mate_failed.connect(_show_notice)
	player.interactor.feed_failed.connect(_show_notice)
	player.crafter.crafted.connect(_on_crafted)
	player.dart_thrower.throw_failed.connect(_show_notice)
	_inventory_panel.build_requested.connect(player.builder.start_placement)
	_inventory_panel.craft_requested.connect(_on_craft_requested)
	_inventory_panel.visibility_changed.connect(_on_inventory_visibility_changed)
	_inventory_panel.bind_inventory(player.inventory, {
		&"build_campfire": player.builder.campfire_recipe,
		&"build_feeder": player.builder.feeder_recipe,
		&"build_sawmill": player.builder.sawmill_recipe,
		&"build_henhouse": player.builder.henhouse_recipe,
		&"build_cooking_pot": player.builder.cooking_pot_recipe,
		&"craft_darts": player.crafter.darts_recipe,
	})


func _on_health_changed(current: float, maximum: float) -> void:
	_health_bar.max_value = maximum
	_health_bar.value = current


func _on_stamina_changed(current: float, maximum: float) -> void:
	_stamina_bar.max_value = maximum
	_stamina_bar.value = current


func _on_target_changed(target: Interactable) -> void:
	if is_instance_valid(_target):
		_target.prompt_changed.disconnect(_refresh_prompt)
	_target = target
	if _target:
		_target.prompt_changed.connect(_refresh_prompt)
	_refresh_prompt()
	var dino_target := target as DinoInteraction
	_taming_panel.bind_taming(dino_target.dino.taming if dino_target else null)


func _refresh_prompt() -> void:
	_prompt_label.text = _target.get_prompt() if is_instance_valid(_target) else ""


func _on_mounted(dino: Dino) -> void:
	_mount_panel.bind_mount(dino)
	_show_notice("NOTICE_MOUNTED")


func _on_crafted(item: ItemData, amount: int) -> void:
	_show_text(tr("NOTICE_CRAFTED").format({"item": tr(item.name_key), "amount": amount}))


func _on_item_rejected(_item: ItemData) -> void:
	_show_notice("NOTICE_TOO_HEAVY")


func _show_notice(text_key: String) -> void:
	_show_text(tr(text_key))


func _show_text(text: String) -> void:
	if _notice_tween:
		_notice_tween.kill()
	_notice_label.text = text
	_notice_label.modulate.a = 1.0
	_notice_tween = create_tween()
	_notice_tween.tween_interval(notice_seconds)
	_notice_tween.tween_property(_notice_label, "modulate:a", 0.0, 0.5)


## O painel abriu ou fechou: avisa o jogador (mouse livre, comandos do mundo parados).
func _on_inventory_visibility_changed() -> void:
	_player.set_menu_open(_inventory_panel.visible)
	# Abrir o menu desiste de uma construção que estava sendo posicionada.
	if _inventory_panel.visible:
		_player.builder.cancel_placement()


## Entrou no modo de posicionamento: fecha o painel e mostra a dica de comandos.
func _on_placement_started(_recipe: RecipeData) -> void:
	_inventory_panel.set_open(false)
	var hint := tr("BUILD_HINT")
	if not Input.get_connected_joypads().is_empty():
		hint += "\n" + tr("BUILD_HINT_PAD")
	_build_hint_label.text = hint
	_build_hint_label.show()


## As receitas de item (hoje só os dardos) são criadas na hora.
func _on_craft_requested(_recipe: RecipeData) -> void:
	_player.crafter.craft_darts()
