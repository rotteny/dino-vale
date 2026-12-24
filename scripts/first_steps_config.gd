class_name FirstStepsConfig
extends Resource
## Os primeiros passos, em ordem, e os números deles.

const PATH: String = "res://data/progressao/primeiros_passos.tres"

@export var steps: Array[FirstStep] = []
## XP por passo concluído jogando (0 desliga). Passo marcado por save antigo não paga.
@export var xp_per_step: int = 20
## Fabricar qualquer item numa destas estações prova os passos de `bench_proves`
## (co-op com base pronta).
@export var bench_stations: Array[StringName] = []
@export var bench_proves: Array[StringName] = []
## Espécie sugerida como primeira montaria (id), só para o contador dos passos de doma e de
## sela; qualquer montável conclui. Vazio = nenhuma sugestão.
@export var suggested_mount: StringName = &""
## Save sem os primeiros passos e neste nível ou acima: tudo conta como feito.
@export var veteran_level: int = 3


static func get_default() -> FirstStepsConfig:
	return load(PATH) as FirstStepsConfig


## A versão da lista: a do passo mais novo.
func get_version() -> int:
	var version := 1
	for step: FirstStep in steps:
		version = maxi(version, step.since)
	return version


func find(id: StringName) -> FirstStep:
	for step: FirstStep in steps:
		if step.id == id:
			return step
	return null
