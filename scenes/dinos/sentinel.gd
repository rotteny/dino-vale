class_name Sentinel
extends Node
## Vigia do Parasauro: um dino com species.alert_radius > 0 que avisa o dono e quem está
## por perto de selvagens chegando. A conta toda (quem avisar, quando, o que dizer) é do
## AlertHub, que enxerga todos os vigias de uma vez para um animal não avisar duas vezes.
## Aqui ficam só o que é deste dino: se está de guarda, o raio dele e a trompa.
##
## O nó existe em todos os computadores (o nome é fixo para o RPC achar o caminho); só
## quem hospeda registra o vigia no AlertHub.

const GROUP: StringName = &"sentinels"
const NODE_NAME: StringName = &"Sentinel"

var dino: Dino
var _horn: AudioStreamPlayer3D


static func create() -> Sentinel:
	var sentinel := Sentinel.new()
	sentinel.name = NODE_NAME
	return sentinel


func _ready() -> void:
	dino = get_parent() as Dino
	if dino != null and dino.is_multiplayer_authority():
		add_to_group(GROUP)
		AlertHub.ensure(get_tree())


## De guarda agora? Domado, vivo, adulto e acordado (montado continua valendo).
func is_active() -> bool:
	return (
		is_instance_valid(dino) and dino.species.alert_radius > 0.0 and dino.taming.is_tamed()
		and not dino.health.is_dead() and not dino.taming.is_asleep() and dino.is_adult()
		and not dino.get_state() in [Dino.State.UNCONSCIOUS, Dino.State.DEAD]
	)


## Raio de percepção em metros, com a Aptidão do dino.
func get_radius() -> float:
	var points := dino.genes.get_effective_points(DinoGenes.Attribute.APTITUDE)
	return AlertRules.get_radius(dino.species.alert_radius, points)


## Só quem hospeda: toca a trompa em todos os computadores.
func honk() -> void:
	_play_horn.rpc()


@rpc("authority", "call_local", "reliable")
func _play_horn() -> void:
	if not is_instance_valid(dino):
		return
	if _horn == null:
		_horn = AudioStreamPlayer3D.new()
		_horn.stream = AlertSounds.get_horn()
		_horn.max_distance = AlertRules.HORN_RADIUS
		_horn.unit_size = 25.0
		_horn.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
		dino.add_child(_horn)
	_horn.play()
