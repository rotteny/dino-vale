class_name RandomSize
extends Node
## Dá ao pai (árvore, rocha, arbusto) um tamanho e um giro sorteados, para o mundo não parecer repetido.
##
## O sorteio usa a posição como semente. Assim todos os computadores do co-op
## chegam ao mesmo tamanho sem nada viajar pela rede.

## Meta do pai: lugar que serve de semente no lugar do atual (recurso movido para um monte).
const SEED_META: StringName = &"size_seed"

@export var min_scale: float = 0.7
@export var max_scale: float = 1.4
@export var random_turn: bool = true


func _ready() -> void:
	var parent := get_parent() as Node3D
	var rng := RandomNumberGenerator.new()
	rng.seed = hash((parent.get_meta(SEED_META, parent.global_position) as Vector3).snappedf(0.01))
	var size := rng.randf_range(min_scale, max_scale)
	# Escala os filhos (desenho e colisão), não o corpo: a física não aceita
	# corpo com escala, e a colisão ficaria sem efeito.
	for child: Node in parent.get_children():
		if child is Node3D:
			(child as Node3D).position *= size
			(child as Node3D).scale *= size
	if random_turn:
		parent.rotation.y = rng.randf() * TAU
