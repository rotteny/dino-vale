class_name PlayerAppearance
extends RefCounted
## Aparência do jogador: por enquanto só o modelo masculino ou feminino.
##
## O valor vem do menu (UiSettings), viaja até quem hospeda ao entrar na partida e
## é replicado no spawn do jogador. Como é dado de rede, quem recebe confere com
## `is_valid` antes de usar: só os valores conhecidos passam.

const MALE: StringName = &"male"
const FEMALE: StringName = &"female"
const DEFAULT: StringName = MALE
const ALL: Array[StringName] = [MALE, FEMALE]
const MODEL_PATHS: Dictionary[StringName, String] = {
	MALE: "res://assets/models/characters/survivor_male.glb",
	FEMALE: "res://assets/models/characters/survivor_female.glb",
}


## Verdadeiro só para um dos valores conhecidos (texto ou StringName).
static func is_valid(value: Variant) -> bool:
	return (value is String or value is StringName) and StringName(value) in ALL


## O valor, se for conhecido; senão o padrão. Para o que vem de arquivo de preferências.
static func sanitize(value: Variant) -> StringName:
	return StringName(value) if is_valid(value) else DEFAULT
