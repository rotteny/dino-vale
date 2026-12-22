class_name GateInteraction
extends Interactable
## A área em volta do portão onde o jogador aperta [E] para abrir ou fechar.

@export var gate: WoodGate


func _ready() -> void:
	# O texto muda junto com o estado do portão (que chega pela rede).
	gate.get_node("StateSync").synchronized.connect(prompt_changed.emit)


func get_prompt() -> String:
	return gate.get_prompt()


func interact(player: Player) -> void:
	gate.toggle(player)
