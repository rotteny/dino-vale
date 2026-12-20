extends Node
## Estado central do laboratório. Registrado como Autoload com o nome "LabStats".
##
## Lição 5: Autoload. A Godot cria este nó sozinha ao abrir o jogo e ele
## fica vivo o tempo todo, acessível de qualquer script como LabStats.
##
## Por que isso importa para o Dino Vale: o estado importante (vida, inventário,
## vínculo) fica num lugar só. Quando o multiplayer chegar, é esse lugar que
## vai ser sincronizado pela rede, e não dezenas de nós espalhados.

## Emitido sempre que o total muda. A interface escuta isso para se atualizar.
signal boxes_changed(total: int)

var _boxes_in_zone: int = 0


func get_boxes_in_zone() -> int:
	return _boxes_in_zone


func register_box() -> void:
	_boxes_in_zone += 1
	boxes_changed.emit(_boxes_in_zone)


func reset() -> void:
	_boxes_in_zone = 0
	boxes_changed.emit(_boxes_in_zone)
