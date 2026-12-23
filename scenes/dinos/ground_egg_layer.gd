class_name GroundEggLayer
extends Node
## Fêmea selvagem adulta que larga um ovo de comida no chão (dodô, docs/specs/dodo.md 5.1).
## Só no host. O relógio só anda com jogador por perto; quem põe o ovo no mundo (e confere o
## teto da zona) é o test_world.

signal laid

const PLAYER_RANGE: float = 60.0
## Teto de ovos no chão por zona e o tempo até sumirem.
const ZONE_CAP: int = 3
const EGG_LIFE_SECONDS: float = 900.0

var dino: Dino
var left: float = 0.0


func _ready() -> void:
	left = dino.species.ground_egg_seconds


func _physics_process(delta: float) -> void:
	tick(delta)


## Avança o relógio. Público para os testes.
func tick(delta: float) -> void:
	if not can_lay():
		return
	left -= delta
	if left <= 0.0:
		left = dino.species.ground_egg_seconds
		laid.emit()


func can_lay() -> bool:
	if dino.taming.is_tamed() or dino.health.is_dead() or dino.taming.is_asleep() \
			or dino.genes.sex != DinoGenes.Sex.FEMALE or not dino.is_adult():
		return false
	for player: Player in get_tree().get_nodes_in_group(Player.PLAYERS_GROUP):
		if player.global_position.distance_to(dino.global_position) <= PLAYER_RANGE:
			return true
	return false


## Valor do save (dado não confiável); ausente, o relógio começa cheio.
func load_left(value: Variant) -> void:
	if (value is float or value is int) and is_finite(float(value)):
		left = clampf(float(value), 0.0, dino.species.ground_egg_seconds)
