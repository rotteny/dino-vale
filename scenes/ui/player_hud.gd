class_name PlayerHud
extends CanvasLayer
## Interface do jogador. Só mostra o que os nós do Player informam.

## Segundos que um aviso fica na tela antes de sumir.
@export var notice_seconds: float = 2.0

var _notice_tween: Tween

@onready var _health_bar: ProgressBar = %HealthBar
@onready var _stamina_bar: ProgressBar = %StaminaBar
@onready var _prompt_label: Label = %PromptLabel
@onready var _notice_label: Label = %NoticeLabel
@onready var _inventory_panel: InventoryPanel = %InventoryPanel


## Liga a interface a um jogador.
func bind_player(player: Player) -> void:
	player.stats.stamina_changed.connect(_on_stamina_changed)
	_on_stamina_changed(player.stats.get_stamina(), player.stats.max_stamina)
	player.health.changed.connect(_on_health_changed)
	player.health.died.connect(_show_notice.bind("NOTICE_DIED"))
	_on_health_changed(player.health.get_health(), player.health.max_health)
	player.interactor.target_changed.connect(_on_target_changed)
	player.inventory.item_rejected.connect(_on_item_rejected)
	player.builder.build_failed.connect(_show_notice)
	_inventory_panel.bind_inventory(player.inventory, player.builder.campfire_recipe)


func _on_health_changed(current: float, maximum: float) -> void:
	_health_bar.max_value = maximum
	_health_bar.value = current


func _on_stamina_changed(current: float, maximum: float) -> void:
	_stamina_bar.max_value = maximum
	_stamina_bar.value = current


func _on_target_changed(target: Interactable) -> void:
	_prompt_label.text = "" if target == null else target.get_prompt()


func _on_item_rejected(_item: ItemData) -> void:
	_show_notice("NOTICE_TOO_HEAVY")


func _show_notice(text_key: String) -> void:
	if _notice_tween:
		_notice_tween.kill()
	_notice_label.text = tr(text_key)
	_notice_label.modulate.a = 1.0
	_notice_tween = create_tween()
	_notice_tween.tween_interval(notice_seconds)
	_notice_tween.tween_property(_notice_label, "modulate:a", 0.0, 0.5)
