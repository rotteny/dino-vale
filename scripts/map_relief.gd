class_name MapRelief
extends Resource
## Morros, montanhas e o vulcão do mapa: só dados e contas (sem nós). Soma-se ao relevo suave
## do MapLayout e nunca desce o chão. Perto do centro não existe (`protected_radius`), então o
## mapa antigo e o que se construiu nele ficam como estavam.
##
## Cada elevação é um Vector4: x e z do centro, raio da base e altura, tudo em metros.

## Até esta distância do centro o relevo novo é zero; cresce suave nos `protected_fade` metros seguintes.
@export var protected_radius: float = 95.0
@export var protected_fade: float = 30.0
## Morros de encosta suave (dá para subir a pé em qualquer lado).
@export var hills: Array[Vector4] = []
## Montanhas: encostas até ~40 graus, com paredões onde o ruído aperta.
@export var mountains: Array[Vector4] = []
@export var rough_amount: float = 0.07
@export var rough_frequency: float = 0.03

@export_group("Vulcão")
@export var volcano_center: Vector2 = Vector2(-140.0, -125.0)
## Altura da borda da cratera.
@export var volcano_height: float = 90.0
## Raio da base nos lados íngremes e no lado da subida a pé.
@export var volcano_radius: float = 80.0
@export var volcano_ramp_radius: float = 135.0
## Para onde desce a subida a pé (x, z).
@export var volcano_ramp_direction: Vector2 = Vector2(0.0, 1.0)
@export var crater_radius: float = 17.0
@export var crater_depth: float = 9.0

@export_group("Pedregulhos")
@export var boulders_volcano: int = 55
@export var boulders_serra: int = 40
@export var boulders_elsewhere: int = 45
## Centro e raio da serra, onde os pedregulhos se juntam.
@export var serra_center: Vector2 = Vector2(40.0, 150.0)
@export var serra_radius: float = 70.0

var _noise: FastNoiseLite


## Quanto o relevo novo soma ao chão em (x, z).
func height_at(x: float, z: float) -> float:
	var here := Vector2(x, z)
	var mask := smoothstep(protected_radius, protected_radius + protected_fade, here.length())
	if mask <= 0.0:
		return 0.0
	var height := 0.0
	for hill in hills:
		var t := here.distance_to(Vector2(hill.x, hill.y)) / hill.z
		if t < 1.0:
			height = maxf(height, hill.w * (1.0 - smoothstep(0.0, 1.0, t)))
	var peaks := 0.0
	for mountain in mountains:
		var t := here.distance_to(Vector2(mountain.x, mountain.y)) / mountain.z
		if t < 1.0:
			# Meio cone, meia curva suave: pé e cume arredondados sem encosta a pique.
			peaks = maxf(peaks, mountain.w * lerpf(1.0 - t, 1.0 - smoothstep(0.0, 1.0, t), 0.5))
	if peaks > 0.0:
		peaks *= 1.0 + _rough(x, z) * rough_amount
	var volcano := _volcano_height_at(here)
	if volcano > 0.0:
		# A subida a pé fica lisa; os outros lados são rugosos.
		volcano *= 1.0 + _rough(x, z) * rough_amount * (1.0 - _ramp_facing(here))
	return maxf(height, maxf(peaks, volcano)) * mask


## Raio da base do vulcão na direção do ponto (maior do lado da subida).
func volcano_reach(point: Vector2) -> float:
	return lerpf(volcano_radius, volcano_ramp_radius, _ramp_facing(point))


## Quanto o ponto está no lado da subida a pé (0 a 1).
func _ramp_facing(point: Vector2) -> float:
	var away := point - volcano_center
	if away.is_zero_approx():
		return 0.0
	return pow(maxf(away.normalized().dot(volcano_ramp_direction.normalized()), 0.0), 4.0)


func _volcano_height_at(here: Vector2) -> float:
	var distance := here.distance_to(volcano_center)
	if distance <= crater_radius:
		return volcano_height - crater_depth * (1.0 - smoothstep(0.0, 1.0, distance / crater_radius))
	var reach := volcano_reach(here)
	if distance >= reach:
		return 0.0
	var t := (reach - distance) / (reach - crater_radius)
	# Lados íngremes: curva que aperta perto do topo. Subida: quase reta.
	var ramp := (reach - volcano_radius) / maxf(volcano_ramp_radius - volcano_radius, 0.01)
	return volcano_height * pow(t, lerpf(1.35, 1.0, ramp))


func _rough(x: float, z: float) -> float:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.seed = 72
		_noise.frequency = rough_frequency
		_noise.fractal_octaves = 2
	return _noise.get_noise_2d(x, z)
