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


## Raio aproximado do alvo no chão (m): quanto maior, mais fácil é estar "na mira".
func get_aim_radius() -> float:
	return 0.4


## Falso se o [E] deste jogador não faria nada: então a mira não o prefere ao que está mais perto.
func is_useful_to(_player: Player) -> bool:
	return true


## Verdadeiro se é um dino domado: o [E] só vai para ele se a mira estiver nele (ver Interactor).
func is_companion() -> bool:
	return false


## Quanto este alvo cede na disputa do [E], em "graus" de desvio da mira. 0: não cede.
func get_aim_penalty() -> float:
	return 0.0


## Verdadeiro se o [E] deste alvo é coleta (recurso, corpo ou item no chão): não se faz através de parede.
func is_gathering() -> bool:
	return false


## Verdadeiro se o [E] deste alvo abre uma tela só do jogador local (sem pedir nada ao host).
func opens_local_ui(_player: Player) -> bool:
	return false
