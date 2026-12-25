class_name TamingPanel
extends PanelContainer
## Barras de doma e torpor do dino ao lado do jogador (dormindo, ou na doma sem nocaute).

const NARCOTIC_ID: StringName = &"narcotic"
## Piscadas por segundo da barra quando o dino vai acordar.
const BLINK_HZ: float = 2.0

var _taming: Taming
var _inventory: Inventory
## Há uma tela cheia por cima: o painel não aparece.
var _covered: bool = false

@onready var _progress_bar: ProgressBar = %ProgressBar
@onready var _torpor_bar: ProgressBar = %TorporBar
@onready var _effectiveness_label: Label = %EffectivenessLabel
@onready var _narcotic_label: Label = %NarcoticLabel

var _wake_label: Label
var _cause_label: Label


func _ready() -> void:
	_cause_label = _add_small_label(_effectiveness_label, "TAMING_EFFECTIVENESS_CAUSE", Color(0.78, 0.76, 0.68, 0.9))
	_wake_label = _add_small_label(_torpor_bar, "TAMING_WAKING", Color(1.0, 0.72, 0.3))
	_refresh()


func _add_small_label(after: Control, key: String, color: Color) -> Label:
	var label := Label.new()
	label.text = key
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", color)
	after.add_sibling(label)
	return label


func _process(_delta: float) -> void:
	if not visible:
		return
	var waking := _taming != null and _taming.is_waking_soon()
	_wake_label.visible = waking
	var lit := int(Time.get_ticks_msec() * BLINK_HZ * 2.0 / 1000.0) % 2 == 0
	_torpor_bar.modulate.a = 0.35 if waking and not lit else 1.0


func is_wake_warning_visible() -> bool:
	return visible and _wake_label.visible


## Liga ao inventário do jogador para mostrar quantos narcóticos ele carrega.
func bind_inventory(inventory: Inventory) -> void:
	if is_instance_valid(_inventory):
		_inventory.changed.disconnect(_refresh)
	_inventory = inventory
	if _inventory:
		_inventory.changed.connect(_refresh)
	_refresh()


## Mostra a doma de um dino. Com null, esconde o painel.
func bind_taming(taming: Taming) -> void:
	if is_instance_valid(_taming):
		_taming.changed.disconnect(_refresh)
		_taming.tree_exiting.disconnect(bind_taming)
	_taming = taming
	if _taming:
		_taming.changed.connect(_refresh)
		_taming.tree_exiting.connect(bind_taming.bind(null))
	_refresh()


func set_covered(covered: bool) -> void:
	_covered = covered
	_refresh()


func _refresh() -> void:
	visible = not _covered and _taming != null and _taming.is_in_progress()
	if not visible or _wake_label == null:
		return
	_progress_bar.value = _taming.get_progress()
	_torpor_bar.value = _taming.get_torpor_fraction()
	_wake_label.visible = _taming.is_waking_soon()
	_effectiveness_label.text = tr("TAMING_EFFECTIVENESS").format({
		"percent": roundi(_taming.get_effectiveness() * 100.0),
		"from": _taming.get_level(),
		"to": _taming.get_tamed_level(),
	})
	# Dica discreta: o painel só aparece com o dino nocauteado.
	var narcotic := Catalog.find_item(NARCOTIC_ID)
	_narcotic_label.visible = _taming.is_asleep() and _inventory != null and narcotic != null
	if _narcotic_label.visible:
		_narcotic_label.text = tr("TAMING_NARCOTIC_HINT").format({"n": _inventory.get_amount(narcotic)})
