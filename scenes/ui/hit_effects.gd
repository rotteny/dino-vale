class_name HitEffects
extends Node
## Efeitos de um golpe no computador do jogador: número de dano, respingo de sangue e o som.
##
## Quem hospeda decide o dano e avisa só os jogadores próximos (`report`); cada um mostra com o
## seu par de reservas de tamanho fixo. Com a reserva cheia, o efeito novo é descartado, então
## centenas de dinos brigando não criam nós sem limite. Os filhos são 3D soltos no mundo (este
## nó não é Node3D, então eles não seguem o jogador).

## Só quem está a até esta distância do golpe recebe o efeito, em metros.
const MAX_DISTANCE: float = 60.0
## Teto de avisos por segundo para um jogador (os golpes dele mesmo não contam no corte).
const MAX_PER_SECOND: int = 60
const MAX_NUMBERS: int = 24
const MAX_SPLASHES: int = 16
const MAX_SOUNDS: int = 8
## Volume cheio até perto e sem som depois de MAX_DISTANCE.
const SOUND_UNIT_SIZE: float = 8.0

const NUMBER_SECONDS: float = 0.9
const NUMBER_RISE: float = 0.8
## Golpes na mesma vítima dentro desta janela somam no mesmo número, em segundos.
const MERGE_SECONDS: float = 0.25
## Desvio sorteado de cada número, em metros.
const JITTER: float = 0.25
## Até esta distância o número tem o tamanho natural; depois cresce para continuar legível,
## até MAX_SCALE.
const NEAR_DISTANCE: float = 8.0
const MAX_SCALE: float = 2.5

const SPLASH_SECONDS: float = 0.5
const MIN_DROPS: int = 4
const MAX_DROPS: int = 16

const DEALT_COLOR := Color(0.45, 0.95, 0.4)
const TAKEN_COLOR := Color(1.0, 0.3, 0.25)
const BLOOD_COLOR := Color(0.35, 0.02, 0.02)


class FloatingNumber:
	var label: Label3D
	var origin: Vector3
	var age: float = 0.0
	var total: float = 0.0
	var key: int = 0
	var kind: int = 0


class Splash:
	var particles: CPUParticles3D
	var age: float = 0.0


var _numbers: Array[FloatingNumber] = []
var _splashes: Array[Splash] = []
var _sounds: Array[AudioStreamPlayer3D] = []
var _rng := RandomNumberGenerator.new()
var _drop_mesh: SphereMesh


## Ligado ao `Health.struck` de cada ser vivo. Só quem hospeda avisa alguém.
static func report(amount: float, source: Node3D, point: Vector3, victim: Node3D) -> void:
	if not victim.is_inside_tree() or not victim.multiplayer.is_server():
		return
	var at := point if point.is_finite() else DamageRules.get_impact_point(victim, source)
	var kind := DamageRules.get_kind(source, victim)
	var sound := get_sound_code(source, point, victim)
	for player: Player in victim.get_tree().get_nodes_in_group(Player.PLAYERS_GROUP):
		if player.global_position.distance_squared_to(at) > MAX_DISTANCE * MAX_DISTANCE:
			continue
		var own := player == source or player == victim
		player.send_hit_effect(at, amount, kind, victim.get_instance_id(), own, sound)


## O som do golpe num número só (tipo e tamanho do HitSounds), para viajar pela rede.
## Dino: o golpe e o porte da espécie. Jogador: soco, ferramenta ou flecha (só a flecha
## informa o ponto do impacto), no porte de quem apanha.
static func get_sound_code(source: Node3D, point: Vector3, victim: Node3D) -> int:
	var kind := HitSounds.HIT
	var size := HitSounds.MEDIUM
	if source is Dino:
		var id := (source as Dino).species.id
		kind = HitSounds.kind_for_species(id)
		size = HitSounds.size_for_species(id)
	else:
		if source is Player:
			if point.is_finite():
				kind = HitSounds.ARROW
			else:
				kind = HitSounds.TOOL if (source as Player).hotbar.get_equipped_tool() else HitSounds.PUNCH
		if victim is Dino:
			size = HitSounds.size_for_species((victim as Dino).species.id)
	return HitSounds.KINDS.find(kind) * HitSounds.SIZES.size() + HitSounds.SIZES.find(size)


## Mostra o sangue, toca o som e, se o golpe tiver cor, mostra o número. `key` identifica a
## vítima; `sound` vem de get_sound_code (negativo: sem som).
func show_hit(point: Vector3, amount: float, kind: int, key: int, sound: int = -1) -> void:
	_splash(point, amount)
	_play_sound(point, sound)
	if kind != DamageRules.Kind.NONE:
		_show_number(point, amount, kind, key)


func get_active_numbers() -> Array[Label3D]:
	var labels: Array[Label3D] = []
	for number: FloatingNumber in _numbers:
		if number.label.visible:
			labels.append(number.label)
	return labels


func get_active_splashes() -> Array[CPUParticles3D]:
	var active: Array[CPUParticles3D] = []
	for splash: Splash in _splashes:
		if splash.particles.visible:
			active.append(splash.particles)
	return active


func get_active_sounds() -> Array[AudioStreamPlayer3D]:
	var active: Array[AudioStreamPlayer3D] = []
	for player: AudioStreamPlayer3D in _sounds:
		if player.playing:
			active.append(player)
	return active


func _ready() -> void:
	_rng.randomize()
	set_process(false)


func _process(delta: float) -> void:
	tick(delta)


## Sobe e apaga os números, e libera o que já acabou.
func tick(delta: float) -> void:
	var busy := false
	for number: FloatingNumber in _numbers:
		if not number.label.visible:
			continue
		number.age += delta
		var progress := number.age / NUMBER_SECONDS
		if progress >= 1.0:
			number.label.visible = false
			continue
		busy = true
		number.label.global_position = number.origin + Vector3.UP * NUMBER_RISE * progress
		var alpha := clampf((1.0 - progress) * 2.0, 0.0, 1.0)
		number.label.modulate.a = alpha
		number.label.outline_modulate.a = alpha
	for splash: Splash in _splashes:
		if not splash.particles.visible:
			continue
		splash.age += delta
		if splash.age >= SPLASH_SECONDS + 0.1:
			splash.particles.visible = false
			continue
		busy = true
	set_process(busy)


## Reserva fixa de tocadores; com todos ocupados, o golpe fica sem som.
func _play_sound(point: Vector3, code: int) -> void:
	var sizes := HitSounds.SIZES.size()
	if code < 0 or code >= HitSounds.KINDS.size() * sizes:
		return
	var camera := get_viewport().get_camera_3d()
	if camera != null and camera.global_position.distance_to(point) > MAX_DISTANCE:
		return
	var free: AudioStreamPlayer3D = null
	for player: AudioStreamPlayer3D in _sounds:
		if not player.playing:
			free = player
			break
	if free == null:
		if _sounds.size() >= MAX_SOUNDS:
			return
		free = AudioStreamPlayer3D.new()
		free.bus = UiSettings.BUS_SFX
		free.unit_size = SOUND_UNIT_SIZE
		free.max_distance = MAX_DISTANCE
		add_child(free)
		_sounds.append(free)
	@warning_ignore("integer_division")
	free.stream = HitSounds.get_stream(HitSounds.KINDS[code / sizes], HitSounds.SIZES[code % sizes], _rng.randi())
	free.global_position = point
	free.play()


func _show_number(point: Vector3, amount: float, kind: int, key: int) -> void:
	var free: FloatingNumber = null
	for number: FloatingNumber in _numbers:
		if not number.label.visible:
			free = number
		elif number.key == key and number.kind == kind and number.age < MERGE_SECONDS:
			number.total += amount
			number.label.text = DamageRules.format_amount(number.total)
			return
	if free == null:
		if _numbers.size() >= MAX_NUMBERS:
			return
		free = _create_number()
	free.age = 0.0
	free.total = amount
	free.key = key
	free.kind = kind
	free.origin = point + Vector3(_rng.randf_range(-JITTER, JITTER),
			_rng.randf_range(0.0, JITTER), _rng.randf_range(-JITTER, JITTER))
	free.label.text = DamageRules.format_amount(amount)
	free.label.modulate = DEALT_COLOR if kind == DamageRules.Kind.DEALT else TAKEN_COLOR
	free.label.outline_modulate = Color(0.0, 0.0, 0.0)
	free.label.global_position = free.origin
	free.label.scale = Vector3.ONE * _get_scale(point)
	free.label.visible = true
	set_process(true)


func _get_scale(point: Vector3) -> float:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return 1.0
	return clampf(camera.global_position.distance_to(point) / NEAR_DISTANCE, 1.0, MAX_SCALE)


func _create_number() -> FloatingNumber:
	var label := Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 48
	label.outline_size = 10
	label.pixel_size = 0.006
	add_child(label)
	var number := FloatingNumber.new()
	number.label = label
	_numbers.append(number)
	return number


func _splash(point: Vector3, amount: float) -> void:
	var free: Splash = null
	for splash: Splash in _splashes:
		if not splash.particles.visible:
			free = splash
			break
	if free == null:
		if _splashes.size() >= MAX_SPLASHES:
			return
		free = _create_splash()
	free.age = 0.0
	var particles := free.particles
	particles.amount = clampi(MIN_DROPS + roundi(amount * 0.5), MIN_DROPS, MAX_DROPS)
	particles.global_position = point
	particles.visible = true
	particles.restart()
	set_process(true)


## CPUParticles3D: são poucas gotas, custam pouco e funcionam igual em qualquer renderizador.
func _create_splash() -> Splash:
	var particles := CPUParticles3D.new()
	particles.emitting = false
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.lifetime = SPLASH_SECONDS
	particles.mesh = _get_drop_mesh()
	particles.direction = Vector3.UP
	particles.spread = 70.0
	particles.initial_velocity_min = 1.2
	particles.initial_velocity_max = 3.0
	particles.gravity = Vector3(0.0, -9.8, 0.0)
	particles.scale_amount_min = 0.6
	particles.scale_amount_max = 1.4
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(particles)
	var splash := Splash.new()
	splash.particles = particles
	_splashes.append(splash)
	return splash


## Uma malha só para todas as gotas: esfera de poucas faces.
func _get_drop_mesh() -> SphereMesh:
	if _drop_mesh == null:
		var material := StandardMaterial3D.new()
		material.albedo_color = BLOOD_COLOR
		material.roughness = 0.4
		_drop_mesh = SphereMesh.new()
		_drop_mesh.radius = 0.04
		_drop_mesh.height = 0.08
		_drop_mesh.radial_segments = 4
		_drop_mesh.rings = 2
		_drop_mesh.material = material
	return _drop_mesh
