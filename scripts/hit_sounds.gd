class_name HitSounds
extends RefCounted
## Sons de golpe e impacto gerados por código (sem arquivo de terceiros), no mesmo espírito
## do DinoVoices. Cada som é montado só quando é pedido pela primeira vez e fica guardado.
##
## Quem toca é o HitEffects. Uso direto:
##   var player := AudioStreamPlayer3D.new()
##   player.stream = HitSounds.get_stream(HitSounds.BITE, HitSounds.size_for_species(id), randi())
##   player.bus = UiSettings.BUS_SFX
##   player.position = hit_point # no local do impacto
##   player.finished.connect(player.queue_free)
##   world.add_child(player)
##   player.play()
## Golpe de dino: kind_for_species(id). Jogador: PUNCH, TOOL (machado ou picareta em corpo),
## ARROW (flecha na carne). HIT é o "acertou" seco, para o retorno de quem atacou. O tamanho
## é o de quem bate; no golpe do jogador e na flecha, o de quem apanha.
##
## Como o som é feito: camadas somadas. "noise" = ruído num filtro que desliza (estalo, raspão,
## vento), "thump" = seno grave que cai (o peso do golpe), "grains" = estalinhos em sequência
## (mordida, carne) e "tone" = parcial que ressoa (madeira, haste da flecha).

const BITE: StringName = &"bite"
const HORN: StringName = &"horn"
const TAIL: StringName = &"tail"
const CLAW: StringName = &"claw"
const PUNCH: StringName = &"punch"
const TOOL: StringName = &"tool"
const ARROW: StringName = &"arrow"
const HIT: StringName = &"hit"
const KINDS: Array[StringName] = [BITE, HORN, TAIL, CLAW, PUNCH, TOOL, ARROW, HIT]

const SMALL: StringName = &"small"
const MEDIUM: StringName = &"medium"
const LARGE: StringName = &"large"
const SIZES: Array[StringName] = [SMALL, MEDIUM, LARGE]

const VARIANTS: int = 3
const MIX_RATE: int = 22050
const MAX_SECONDS: float = 0.5
const HIGH_PASS_HZ: float = 35.0
## Rampas contra estalo, em amostras (1 ms na entrada, 8 ms na saída).
const EDGE_IN: int = 22
const EDGE_OUT: int = 176

## Por tamanho: multiplicador de frequência, de duração e pico final.
const SIZE_SHAPE: Dictionary[StringName, Vector3] = {
	&"small": Vector3(1.45, 0.75, 0.5),
	&"medium": Vector3(1.0, 1.0, 0.65),
	&"large": Vector3(0.68, 1.3, 0.8),
}
## Golpe principal e tamanho de cada espécie.
const SPECIES: Dictionary[StringName, Array] = {
	&"compsognathus": [BITE, SMALL],
	&"deinonychus": [CLAW, MEDIUM],
	&"parasaurolophus": [TAIL, MEDIUM],
	&"stegosaurus": [TAIL, LARGE],
	&"triceratops": [HORN, LARGE],
	&"carnotaurus": [BITE, LARGE],
	&"tyrannosaurus": [BITE, LARGE],
	&"brontosaurus": [TAIL, LARGE],
	&"ankylosaurus": [TAIL, LARGE],
	&"citipati": [BITE, MEDIUM],
	&"therizinosaurus": [CLAW, LARGE],
	&"doedicurus": [TAIL, LARGE],
}

static var _cache: Dictionary[String, AudioStreamWAV] = {}


## O som pedido (a variação dá a volta, então vale passar randi()); null se o tipo ou o
## tamanho não existem.
static func get_stream(kind: StringName, size: StringName, variant: int) -> AudioStreamWAV:
	if not KINDS.has(kind) or not SIZES.has(size):
		return null
	var index := posmod(variant, VARIANTS)
	var key := "%s/%s/%d" % [kind, size, index]
	if not _cache.has(key):
		_cache[key] = _build(kind, size, key.hash())
	return _cache[key]


static func kind_for_species(species_id: StringName) -> StringName:
	return SPECIES[species_id][0] if SPECIES.has(species_id) else BITE


static func size_for_species(species_id: StringName) -> StringName:
	return SPECIES[species_id][1] if SPECIES.has(species_id) else MEDIUM


static func _build(kind: StringName, size: StringName, seed_value: int) -> AudioStreamWAV:
	var shape: Vector3 = SIZE_SHAPE[size]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	# A variação muda um pouco o tom, o tempo e a textura.
	var pitch := shape.x * rng.randf_range(0.9, 1.1)
	var stretch := shape.y * rng.randf_range(0.9, 1.08)
	var layers := _layers(kind, rng)
	var length := 0.0
	for layer: Dictionary in layers:
		length = maxf(length, float(layer["at"]) + float(layer["len"]))
	var samples := PackedFloat32Array()
	samples.resize(int(minf(length * stretch, MAX_SECONDS) * MIX_RATE))
	for layer: Dictionary in layers:
		_add_layer(samples, layer, pitch, stretch, rng)
	_finish(samples, shape.z)
	return _to_stream(samples)


static func _layers(kind: StringName, rng: RandomNumberGenerator) -> Array[Dictionary]:
	match kind:
		BITE: # estalo dos dentes, carne rasgando e o peso da cabeça
			return [
				_noise(0.0, 0.03, 2600.0, 1500.0, 0.6, 1.0),
				_grains(0.015, 0.14, 1400.0, 600.0, 0.9, 9),
				_thump(0.008, 0.16, 150.0, 60.0, 0.8),
				_noise(0.06, 0.16, 800.0, 300.0, 0.8, 0.35),
			]
		HORN: # pancada surda e funda, com o chifre entrando
			return [
				_thump(0.0, 0.3, 130.0, 42.0, 1.0),
				_noise(0.0, 0.05, 1800.0, 700.0, 0.8, 0.8),
				_grains(0.03, 0.12, 700.0, 300.0, 0.7, 6),
				_noise(0.04, 0.22, 500.0, 160.0, 0.9, 0.5),
			]
		TAIL: # vento curto da cauda e a chicotada pesada
			return [
				_noise(0.0, 0.06, 300.0, 1500.0, 0.35, 0.3, 0.045),
				_noise(0.05, 0.07, 1600.0, 400.0, 1.0, 0.9),
				_thump(0.05, 0.3, 110.0, 38.0, 1.0),
				_noise(0.075, 0.24, 450.0, 150.0, 1.0, 0.4),
			]
		CLAW: # três garras raspando em seguida
			var layers: Array[Dictionary] = []
			for i in 3:
				var at := i * rng.randf_range(0.024, 0.036)
				layers.append(_noise(at, 0.09, rng.randf_range(3200.0, 3900.0), 900.0, 0.35, 0.75, 0.012))
				layers.append(_grains(at, 0.07, 2200.0, 1100.0, 0.4, 5))
			layers.append(_thump(0.02, 0.12, 140.0, 70.0, 0.45))
			return layers
		PUNCH: # soco abafado
			return [
				_thump(0.0, 0.15, 160.0, 65.0, 1.0),
				_noise(0.0, 0.05, 900.0, 300.0, 1.2, 0.9),
				_noise(0.0, 0.015, 2200.0, 1800.0, 0.8, 0.3),
			]
		TOOL: # lâmina cortando: estalo, cabo de madeira e carne
			return [
				_noise(0.0, 0.025, 3300.0, 2000.0, 0.7, 0.8),
				_tone(0.004, 0.09, rng.randf_range(300.0, 360.0), 0.35),
				_tone(0.004, 0.05, rng.randf_range(820.0, 950.0), 0.2),
				_thump(0.006, 0.18, 140.0, 55.0, 0.9),
				_grains(0.02, 0.11, 900.0, 400.0, 0.8, 7),
			]
		ARROW: # assobio mínimo, fincada seca e a haste tremendo
			return [
				_noise(0.0, 0.025, 1500.0, 3200.0, 0.3, 0.3, 0.02),
				_noise(0.022, 0.035, 2000.0, 500.0, 0.9, 1.0),
				_thump(0.022, 0.1, 190.0, 80.0, 0.7),
				_tone(0.03, 0.2, rng.randf_range(175.0, 210.0), 0.35, 38.0),
				_grains(0.03, 0.06, 1100.0, 600.0, 0.5, 4),
			]
		_: # HIT: "toc" limpo de retorno
			return [
				_noise(0.0, 0.012, 2500.0, 2000.0, 0.8, 0.6),
				_thump(0.0, 0.09, 620.0, 330.0, 0.8),
				_thump(0.0, 0.15, 160.0, 90.0, 0.6),
			]


static func _noise(at: float, length: float, from: float, to: float, damping: float,
		gain: float, attack: float = 0.001) -> Dictionary:
	return {"type": &"noise", "at": at, "len": length, "from": from, "to": to,
			"damping": damping, "gain": gain, "attack": attack}


static func _thump(at: float, length: float, from: float, to: float, gain: float) -> Dictionary:
	return {"type": &"thump", "at": at, "len": length, "from": from, "to": to, "gain": gain}


static func _grains(at: float, length: float, from: float, to: float, gain: float,
		count: int) -> Dictionary:
	return {"type": &"grains", "at": at, "len": length, "from": from, "to": to, "gain": gain,
			"count": count}


static func _tone(at: float, length: float, freq: float, gain: float, tremor: float = 0.0) -> Dictionary:
	return {"type": &"tone", "at": at, "len": length, "freq": freq, "gain": gain, "tremor": tremor}


static func _add_layer(samples: PackedFloat32Array, layer: Dictionary, pitch: float,
		stretch: float, rng: RandomNumberGenerator) -> void:
	var at := float(layer["at"]) * stretch
	var length := float(layer["len"]) * stretch
	var gain := float(layer["gain"])
	match layer["type"]:
		&"noise":
			_add_noise(samples, at, length, float(layer["from"]) * pitch, float(layer["to"]) * pitch,
					float(layer["damping"]), gain, float(layer["attack"]), rng)
		&"grains":
			var count := int(layer["count"])
			for i in count:
				var x := (i + rng.randf()) / count
				var freq := lerpf(float(layer["from"]), float(layer["to"]), x) * pitch
				_add_noise(samples, at + x * length, rng.randf_range(0.006, 0.018), freq, freq * 0.7,
						0.4, gain * rng.randf_range(0.4, 1.0) * (1.0 - x * 0.6), 0.0005, rng)
		&"thump":
			_add_sine(samples, at, length, float(layer["from"]) * pitch, float(layer["to"]) * pitch,
					gain, 0.0)
		&"tone":
			var freq := float(layer["freq"]) * pitch
			_add_sine(samples, at, length, freq, freq * 0.97, gain, float(layer["tremor"]))


## Ruído em filtro passa-banda (variável de estado) com a frequência deslizando. A camada é
## levada a pico 1 antes do ganho: o filtro grave sai fraco e sumiria atrás do thump.
static func _add_noise(samples: PackedFloat32Array, at: float, length: float, from: float,
		to: float, damping: float, gain: float, attack: float, rng: RandomNumberGenerator) -> void:
	var first := int(at * MIX_RATE)
	var count := mini(int(length * MIX_RATE), samples.size() - first)
	var rise := maxf(attack * MIX_RATE, 1.0)
	var layer := PackedFloat32Array()
	layer.resize(maxi(count, 0))
	var peak := 0.0001
	var low := 0.0
	var band := 0.0
	for i in count:
		var x := float(i) / count
		var cutoff := 2.0 * sin(PI * minf(lerpf(from, to, x), 3600.0) / MIX_RATE)
		low += cutoff * band
		band += cutoff * (rng.randf() * 2.0 - 1.0 - low - damping * band)
		var envelope := minf(i / rise, 1.0) * exp(-4.0 * x) * (1.0 - x)
		layer[i] = band * envelope
		peak = maxf(peak, absf(layer[i]))
	for i in count:
		samples[first + i] += layer[i] * gain / peak


## Seno que cai de tom e morre; "tremor" (Hz) faz o volume tremer, como a haste fincada.
static func _add_sine(samples: PackedFloat32Array, at: float, length: float, from: float,
		to: float, gain: float, tremor: float) -> void:
	var first := int(at * MIX_RATE)
	var count := mini(int(length * MIX_RATE), samples.size() - first)
	var phase := 0.0
	for i in count:
		var x := float(i) / count
		phase += TAU * (to + (from - to) * exp(-5.0 * x)) / MIX_RATE
		var envelope := minf(i / 30.0, 1.0) * exp(-4.5 * x) * (1.0 - x)
		if tremor > 0.0:
			envelope *= 0.55 + 0.45 * cos(TAU * tremor * i / MIX_RATE)
		samples[first + i] += sin(phase) * gain * envelope


## Tira a componente contínua, leva o pico ao volume pedido e suaviza as pontas.
static func _finish(samples: PackedFloat32Array, peak_target: float) -> void:
	var keep := 1.0 - TAU * HIGH_PASS_HZ / MIX_RATE
	var previous_in := 0.0
	var previous_out := 0.0
	var peak := 0.0001
	var count := samples.size()
	for i in count:
		var value := samples[i]
		previous_out = value - previous_in + keep * previous_out
		previous_in = value
		var edge := minf(minf(i / float(EDGE_IN), (count - 1 - i) / float(EDGE_OUT)), 1.0)
		var faded := previous_out * edge
		samples[i] = faded
		peak = maxf(peak, absf(faded))
	var gain := peak_target / peak
	for i in count:
		samples[i] *= gain


static func _to_stream(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, clampi(roundi(samples[i] * 32767.0), -32768, 32767))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	stream.data = bytes
	return stream
