class_name MountPanel
extends PanelContainer
## Vida e Vigor do dino montado.

var _mount: Dino

@onready var _sex_icon: TextureRect = %SexIcon
@onready var _name_label: Label = %NameLabel
@onready var _health_bar: ProgressBar = %HealthBar
@onready var _stamina_bar: ProgressBar = %StaminaBar


## Mostra um dino. Com null, esconde o painel.
func bind_mount(dino: Dino) -> void:
	if is_instance_valid(_mount):
		_mount.health.changed.disconnect(_on_health_changed)
		_mount.stamina.stamina_changed.disconnect(_on_stamina_changed)
	_mount = dino
	visible = _mount != null
	if not visible:
		return
	_name_label.text = _mount.get_title()
	_sex_icon.texture = SexIcon.get_texture(_mount.genes.sex)
	_sex_icon.modulate = SexIcon.get_color(_mount.genes.sex)
	_mount.health.changed.connect(_on_health_changed)
	_mount.stamina.stamina_changed.connect(_on_stamina_changed)
	_on_health_changed(_mount.health.get_health(), _mount.health.max_health)
	_on_stamina_changed(_mount.stamina.get_stamina(), _mount.stamina.max_stamina)


func _on_health_changed(current: float, maximum: float) -> void:
	_health_bar.max_value = maximum
	_health_bar.value = current


func _on_stamina_changed(current: float, maximum: float) -> void:
	_stamina_bar.max_value = maximum
	_stamina_bar.value = current
