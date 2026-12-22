class_name DinoLod
extends RefCounted
## Nível de detalhe dos dinos: quem está longe pensa e anima menos. Só regras e números, sem nó,
## para testar sem cena. Tudo conta o tempo decorrido, então fome, regeneração, doma e os
## relógios do golpe continuam certos; só a frequência com que são conferidos cai.
##
## Dois eixos independentes:
## - Animação (visual, cada computador decide pela PRÓPRIA câmera): perto ou à vista, a cada
##   quadro como sempre; longe ou fora da câmera, o esqueleto avança em passos maiores.
## - IA e física (só o host): a mais de AI_FAR_RANGE de qualquer jogador, o dino pensa a ~4 Hz.

## Dentro deste raio da câmera a animação nunca é reduzida, nem fora do quadro (virar a câmera
## não mostra bicho congelado).
const ANIM_ALWAYS_RANGE: float = 25.0
## Até aqui, e à vista, a animação roda a cada quadro, igual a antes.
const ANIM_NEAR_RANGE: float = 60.0
## Daqui para a frente, à vista, a animação cai para o passo ANIM_FAR_STEP.
const ANIM_FAR_RANGE: float = 120.0
## Passos da animação (segundos entre uma atualização e outra). 0 = a cada quadro.
const ANIM_MID_STEP: float = 1.0 / 20.0
const ANIM_FAR_STEP: float = 1.0 / 10.0
const ANIM_OFFSCREEN_STEP: float = 1.0 / 8.0
## De quanto em quanto tempo cada dino reavalia o próprio nível (escalonado por dino).
const ANIM_EVAL_SECONDS: float = 0.25

## A mais disso de todo jogador, a IA do dino pensa devagar.
const AI_FAR_RANGE: float = 80.0
## Intervalo entre os pensamentos de um dino longe (4 Hz).
const AI_THINK_STEP: float = 0.25
## De quanto em quanto tempo o host reavalia quem está longe.
const AI_EVAL_SECONDS: float = 1.0

## Desliga o LOD inteiro (medição e teste: comparar com e sem).
static var enabled: bool = true
static var _players_frame: int = -1
static var _players: PackedVector3Array = PackedVector3Array()


## Passo da animação para um dino a `distance` m da câmera. 0 = a cada quadro.
static func animation_step(distance: float, on_screen: bool) -> float:
	if distance <= ANIM_ALWAYS_RANGE:
		return 0.0
	if not on_screen:
		return ANIM_OFFSCREEN_STEP
	if distance <= ANIM_NEAR_RANGE:
		return 0.0
	if distance <= ANIM_FAR_RANGE:
		return ANIM_MID_STEP
	return ANIM_FAR_STEP


## Este ponto está longe de todos os jogadores? Sem jogadores, só o servidor dedicado
## (onde ninguém vê) conta como longe.
static func is_far_from_players(tree: SceneTree, point: Vector3, dedicated: bool) -> bool:
	_refresh_players(tree)
	if _players.is_empty():
		return dedicated
	var limit := AI_FAR_RANGE * AI_FAR_RANGE
	for spot in _players:
		if spot.distance_squared_to(point) <= limit:
			return false
	return true


## Posições dos jogadores, lidas uma vez por quadro de física para todos os dinos.
static func _refresh_players(tree: SceneTree) -> void:
	var frame := Engine.get_physics_frames()
	if frame == _players_frame:
		return
	_players_frame = frame
	_players.clear()
	for node: Node in tree.get_nodes_in_group(&"players"):
		var player := node as Node3D
		if player != null and player.is_inside_tree():
			_players.append(player.global_position)
