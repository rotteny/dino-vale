class_name Interactable
extends Area3D
## Base de tudo com que o jogador interage apertando a ação "interact".
##
## Quem herda desta classe troca as duas funções abaixo. Assim o Interactor
## não precisa saber se o alvo é um item, uma fogueira ou, no futuro, um dino.

## Emitido quando o texto muda com o jogador ainda por perto.
signal prompt_changed


## Texto mostrado na tela quando o jogador está perto.
func get_prompt() -> String:
	return ""


func interact(_player: Player) -> void:
	pass


## Verdadeiro se o [E] deste alvo é coleta (recurso, corpo ou item no chão): não se faz através de parede.
func is_gathering() -> bool:
	return false


## Verdadeiro se o [E] deste alvo abre uma tela só do jogador local (sem pedir nada ao host).
func opens_local_ui(_player: Player) -> bool:
	return false
