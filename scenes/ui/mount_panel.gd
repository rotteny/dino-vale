class_name MountPanel
extends PanelContainer
## Vida, Vigor e carga do dino montado.

## O golpe não coletou porque a carga está cheia (o host espaça o aviso).
signal cargo_full(dino_title: String)

var _mount: Dino

@onready var _sex_icon: TextureRect = %SexIcon
@onready var _name_label: Label = %NameLabel
@onready var _health_bar: ProgressBar = %HealthBar
@onready var _stamina_bar: ProgressBar = %StaminaBar
@onready var _cargo_label: Label = %CargoLabel
@onready var _dismount_hint_label: Label = %DismountHintLabel


## Mostra um dino. Com null, esconde o painel.
func bind_mount(dino: Dino) -> void:
	if is_instance_valid(_mount):
		_mount.genes_changed.disconnect(_on_genes_changed)
		_mount.health.changed.disconnect(_on_health_changed)
		_mount.stamina.stamina_changed.disconnect(_on_stamina_changed)
		if _mount.bag != null:
			_mount.bag.cargo_status.disconnect(_on_cargo_status)
			_mount.bag.cargo_full.disconnect(_on_cargo_full)
	_mount = dino
	visible = _mount != null
	_cargo_label.visible = false
	_dismount_hint_label.visible = _mount != null
	_dismount_hint_label.text = "%s   %s" % [
		tr("HUD_DISMOUNT_HINT").format({"key": get_action_key_name("mount")}),
		tr("HUD_DINO_HINT").format({"key": get_action_key_name("whistle_follow_one")}),
	]
	if not visible:
		return
	_name_label.text = _mount.get_title()
	_sex_icon.texture = SexIcon.get_texture(_mount.genes.sex)
	_sex_icon.modulate = SexIcon.get_color(_mount.genes.sex)
	_mount.genes_changed.connect(_on_genes_changed)
	_mount.health.changed.connect(_on_health_changed)
	_mount.stamina.stamina_changed.connect(_on_stamina_changed)
	if _mount.bag != null:
		# A linha só aparece quando o host manda o primeiro peso.
		_mount.bag.cargo_status.connect(_on_cargo_status)
		_mount.bag.cargo_full.connect(_on_cargo_full)
	_on_health_changed(_mount.health.get_health(), _mount.health.max_health)
	_on_stamina_changed(_mount.stamina.get_stamina(), _mount.stamina.max_stamina)


## Texto da linha de carga (para os testes). Vazio se o dino não carrega.
func get_cargo_text() -> String:
	return _cargo_label.text if _cargo_label.visible else ""


## O dino subiu de nível (ou os genes chegaram do host): o nome, com o nível, se refaz.
func _on_genes_changed() -> void:
	if is_instance_valid(_mount):
		_name_label.text = _mount.get_title()


func _on_health_changed(current: float, maximum: float) -> void:
	_health_bar.max_value = maximum
	_health_bar.value = current


func _on_stamina_changed(current: float, maximum: float) -> void:
	_stamina_bar.max_value = maximum
	_stamina_bar.value = current


func _on_cargo_status(weight: float, capacity: float) -> void:
	_cargo_label.visible = true
	_cargo_label.text = tr("HUD_CARGO").format({"current": "%.1f" % weight, "max": "%.1f" % capacity})


func _on_cargo_full() -> void:
	if is_instance_valid(_mount):
		cargo_full.emit(_mount.get_title())


## Texto da dica de desmontar (para os testes). Vazio se a dica está escondida.
func get_dismount_hint() -> String:
	return _dismount_hint_label.text if _dismount_hint_label.visible else ""


## Nome da tecla (ou botão) ligada a uma ação, lida do InputMap: se o jogador trocar a
## tecla, a dica acompanha. Prefere teclado; sem teclado, devolve o nome da ação.
static func get_action_key_name(action: StringName) -> String:
	if not InputMap.has_action(action):
		return String(action)
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			var key := event as InputEventKey
			var code := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
			return OS.get_keycode_string(code)
	return String(action)
