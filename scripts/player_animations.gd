class_name PlayerAnimations
extends RefCounted
## Biblioteca de animações do boneco, tirada do pacote Universal Animation Library.
##
## O pacote traz 43 animações com os mesmos nomes de osso dos bonecos, então os
## trilhos servem direto. Só as usadas entram na biblioteca; o manequim do pacote
## não vai para o jogo. O modo de loop é definido aqui, porque o do arquivo varia.

const SOURCE: PackedScene = preload("res://assets/models/characters/universal_animation_library.glb")
## Animações que ficam em repetição.
const LOOPED: Array[StringName] = [
	&"Idle", &"Walk", &"Jog_Fwd", &"Sprint", &"Jump", &"Sitting_Idle", &"Driving",
	&"Pistol_Aim_Neutral",
]
## Animações que tocam uma vez e param no último quadro.
const ONE_SHOT: Array[StringName] = [
	&"Jump_Start", &"Jump_Land", &"Sword_Attack", &"Pistol_Shoot", &"Punch_Cross", &"Punch_Jab", &"Hit_Chest",
	&"Death01",
]


## Monta a biblioteca de um boneco. As animações em si são recursos do pacote, carregados
## uma vez e compartilhados: o que se repete por boneco é só a lista.
## (Sem cache em variável estática: ela seguraria o recurso até o fim e a Godot
## reclamaria de recurso em uso ao fechar o jogo.)
static func build_library() -> AnimationLibrary:
	var source := SOURCE.instantiate()
	var player := source.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var library := AnimationLibrary.new()
	for animation_name: StringName in LOOPED + ONE_SHOT:
		if not player.has_animation(animation_name):
			push_error("Animação ausente no pacote: %s" % animation_name)
			continue
		var animation := player.get_animation(animation_name)
		animation.loop_mode = Animation.LOOP_LINEAR if animation_name in LOOPED else Animation.LOOP_NONE
		library.add_animation(animation_name, animation)
	source.free()
	return library
