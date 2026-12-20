class_name TamingPanel
extends PanelContainer
## Barras de doma e torpor do dino dormindo ao lado do jogador.

var _taming: Taming

@onready var _progress_bar: ProgressBar = %ProgressBar
@onready var _torpor_bar: ProgressBar = %TorporBar
@onready var _effectiveness_label: Label = %EffectivenessLabel


## Mostra a doma de um dino. Com null, esconde o painel.
func bind_taming(taming: Taming) -> void:
	if is_instance_valid(_taming):
		_taming.changed.disconnect(_refresh)
	_taming = taming
	if _taming:
		_taming.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	visible = _taming != null and _taming.is_asleep()
	if not visible:
		return
	_progress_bar.value = _taming.get_progress()
	_torpor_bar.value = _taming.get_torpor_fraction()
	_effectiveness_label.text = tr("TAMING_EFFECTIVENESS").format({
		"percent": roundi(_taming.get_effectiveness() * 100.0),
		"from": _taming.get_level(),
		"to": _taming.get_tamed_level(),
	})
