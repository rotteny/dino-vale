class_name PlayerHud
extends CanvasLayer
## Interface do jogador. Só mostra o que os nós do Player informam.

## Segundos que um aviso fica na tela antes de sumir.
@export var notice_seconds: float = 2.0

var _notice_tween: Tween
var _target: Interactable
var _player: Player
## Vida na última leitura, para perceber que caiu.
var _last_health: float = -1.0
var _damage_flash: Panel
var _flash_tween: Tween

@onready var _health_bar: ProgressBar = %HealthBar
@onready var _stamina_bar: ProgressBar = %StaminaBar
@onready var _prompt_label: Label = %PromptLabel
@onready var _notice_label: Label = %NoticeLabel
@onready var _inventory_panel: InventoryPanel = %InventoryPanel
@onready var _taming_panel: TamingPanel = %TamingPanel
@onready var _mount_panel: MountPanel = %MountPanel
@onready var _build_hint_label: Label = %BuildHintLabel
@onready var _hotbar_bar: HotbarBar = %HotbarBar


func _ready() -> void:
	_build_damage_flash()


## Moldura vermelha que pisca na borda da tela quando o jogador leva dano com o
## inventário aberto. Fica atrás de tudo e não recebe cliques.
func _build_damage_flash() -> void:
	_damage_flash = Panel.new()
	_damage_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_damage_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	box.border_color = Color(0.85, 0.1, 0.08, 0.85)
	box.set_border_width_all(36)
	box.border_blend = true
	_damage_flash.add_theme_stylebox_override("panel", box)
	_damage_flash.modulate.a = 0.0
	add_child(_damage_flash)
	move_child(_damage_flash, 0)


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
	_last_health = player.health.get_health()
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
	_inventory_panel.install_requested.connect(player.builder.start_placement)
	_inventory_panel.craft_requested.connect(player.crafter.craft)
	_inventory_panel.visibility_changed.connect(_on_inventory_visibility_changed)
	_inventory_panel.bind_inventory(player.inventory)
	_inventory_panel.set_station_check(player.is_near_station)
	_inventory_panel.bind_hotbar(player.hotbar)
	_inventory_panel.hotbar_assign_requested.connect(player.hotbar.assign)
	_hotbar_bar.bind_hotbar(player.hotbar)
	_hotbar_bar.assign_requested.connect(player.hotbar.assign)
	_hotbar_bar.clear_requested.connect(player.hotbar.clear_slot)
	player.hotbar.assign_failed.connect(_show_notice)
	player.melee_attack.gathered.connect(_on_gathered)


func _on_health_changed(current: float, maximum: float) -> void:
	_health_bar.max_value = maximum
	_health_bar.value = current
	var lost := current < _last_health
	_last_health = current
	# Com o inventário aberto o jogador não vê o mundo direito: avisa que está apanhando.
	if lost and current > 0.0 and _inventory_panel.visible:
		flash_damage()


## Pisca a borda da tela e mostra o aviso de dano. Não mexe no painel aberto.
func flash_damage() -> void:
	if _flash_tween:
		_flash_tween.kill()
	_damage_flash.modulate.a = 1.0
	_flash_tween = create_tween()
	_flash_tween.tween_property(_damage_flash, "modulate:a", 0.0, 0.6)
	_show_notice("NOTICE_UNDER_ATTACK")


## Intensidade atual do flash (0 a 1), para os testes.
func get_damage_flash_alpha() -> float:
	return _damage_flash.modulate.a


func get_notice_text() -> String:
	return _notice_label.text


func get_inventory_panel() -> InventoryPanel:
	return _inventory_panel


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
	if item.is_kit():
		# Kit novo: já fica selecionado no painel, com o botão Instalar à vista.
		_inventory_panel.select_new_item(item)
		_show_text(tr("NOTICE_KIT_CRAFTED").format({"item": tr(item.name_key)}))
		return
	_show_text(tr("NOTICE_CRAFTED").format({"item": tr(item.name_key), "amount": amount}))


## O golpe de ferramenta rendeu material: "+1 Madeira".
func _on_gathered(item: ItemData, amount: int) -> void:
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
func _on_placement_started(_kit: ItemData) -> void:
	_inventory_panel.set_open(false)
	var hint := tr("BUILD_HINT")
	if not Input.get_connected_joypads().is_empty():
		hint += "\n" + tr("BUILD_HINT_PAD")
	_build_hint_label.text = hint
	_build_hint_label.show()

