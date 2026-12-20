extends MeshInstance3D
## Cubo que gira e flutua no lugar.
##
## Lição 2: ciclo de vida de um nó (_ready e _process), uso do delta e @export.
## É puramente visual, por isso usa _process (e não _physics_process).

## Velocidade do giro, em graus por segundo.
@export var spin_speed_degrees: float = 90.0
## Altura máxima da flutuação, em metros.
@export var bob_height: float = 0.25
## Quantas "ondas" de flutuação por segundo (em radianos por segundo).
@export var bob_speed: float = 2.0

var _base_y: float = 0.0
var _elapsed: float = 0.0


func _ready() -> void:
	# _ready roda uma vez, quando o nó e todos os filhos já estão na árvore.
	# Guardamos a altura inicial para flutuar em volta dela.
	_base_y = position.y


func _process(delta: float) -> void:
	# _process roda uma vez por quadro. delta = segundos desde o quadro anterior.
	# Multiplicar por delta deixa a velocidade igual em 30 ou 144 FPS.
	_elapsed += delta
	rotate_y(deg_to_rad(spin_speed_degrees) * delta)
	position.y = _base_y + sin(_elapsed * bob_speed) * bob_height
