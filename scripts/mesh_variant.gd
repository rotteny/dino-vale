class_name MeshVariant
extends Node
## Sorteia, por instância, qual das malhas do pacote de natureza o pai usa (pinheiro, rocha, arbusto).
##
## Só muda o desenho: colisão, escala e giro ficam como estão (a escala e o giro vêm do RandomSize).
## O sorteio usa a posição como semente, como o RandomSize, então todos os computadores do co-op
## escolhem a mesma variação sem nada viajar pela rede. A segunda lista é opcional (a copa da
## árvore): usa o mesmo número sorteado, e o nó dela vai para o centro da copa gravado na malha.

## Meta da malha da copa com o centro dela, na escala do modelo (gravado por tools/natureza).
const CROWN_CENTER_META: StringName = &"crown_center"
## Soma à semente para o sorteio não repetir o do RandomSize.
const SEED_SALT: int = 7919

@export var primary: MeshInstance3D
@export var primary_meshes: Array[Mesh] = []
@export var secondary: MeshInstance3D
@export var secondary_meshes: Array[Mesh] = []


func _ready() -> void:
	if primary_meshes.is_empty():
		return
	var parent := get_parent() as Node3D
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(parent.global_position.snappedf(0.01)) + SEED_SALT
	var index := rng.randi() % primary_meshes.size()
	primary.mesh = primary_meshes[index]
	if secondary == null or secondary_meshes.is_empty():
		return
	var crown := secondary_meshes[index % secondary_meshes.size()]
	secondary.mesh = crown
	if crown.has_meta(CROWN_CENTER_META):
		secondary.position = crown.get_meta(CROWN_CENTER_META) as Vector3
