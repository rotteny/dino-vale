class_name TamingPanel
extends PanelContainer
## Barras de doma e torpor do dino ao lado do jogador (dormindo, ou na doma sem nocaute).

const NARCOTIC_ID: StringName = &"narcotic"

var _taming: Taming
var _inventory: Inventory
## Há uma tela cheia por cima: o painel não aparece.
var _covered: bool = false

@onready var _progress_bar: ProgressBar = %ProgressBar
@onready var _torpor_bar: ProgressBar = %TorporBar
@onready var _effectiveness_label: Label = %EffectivenessLabel
@onready var _narcotic_label: Label = %NarcoticLabel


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
	if not visible:
		return
	_progress_bar.value = _taming.get_progress()
	_torpor_bar.value = _taming.get_torpor_fraction()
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
