class_name PlayerHud
extends CanvasLayer
## Interface do jogador. Só mostra o que o PlayerStats informa.

@onready var _stamina_bar: ProgressBar = %StaminaBar


## Liga a interface ao estado de um jogador.
func bind_stats(stats: PlayerStats) -> void:
	stats.stamina_changed.connect(_on_stamina_changed)
	_on_stamina_changed(stats.get_stamina(), stats.max_stamina)


func _on_stamina_changed(current: float, maximum: float) -> void:
	_stamina_bar.max_value = maximum
	_stamina_bar.value = current
