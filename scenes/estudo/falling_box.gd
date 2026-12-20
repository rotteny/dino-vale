class_name FallingBox
extends RigidBody3D
## Caixa com física de verdade (gravidade, colisão, empurrões).
##
## Lição 3: corpos físicos e cenas instanciáveis.
## O class_name registra o tipo "FallingBox" no projeto inteiro, então
## outros scripts podem perguntar "isso é uma FallingBox?" com o operador is.

## Abaixo dessa altura a caixa caiu para fora do mundo e é apagada.
const FALL_LIMIT_Y: float = -20.0


func _physics_process(_delta: float) -> void:
	# _physics_process roda num ritmo fixo (60 vezes por segundo por padrão),
	# separado dos quadros desenhados. Tudo que envolve física fica aqui.
	if global_position.y < FALL_LIMIT_Y:
		queue_free()
