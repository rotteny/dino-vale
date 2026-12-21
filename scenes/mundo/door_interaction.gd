class_name DoorInteraction
extends Interactable
## A área em volta da porta onde o jogador aperta [E] para abrir ou fechar.

@export var door: ThatchDoor


func _ready() -> void:
	# O texto muda junto com o estado da porta (que chega pela rede).
	door.get_node("StateSync").synchronized.connect(prompt_changed.emit)


func get_prompt() -> String:
	return door.get_prompt()


func interact(player: Player) -> void:
	door.toggle(player)
