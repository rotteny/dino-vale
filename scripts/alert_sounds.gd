class_name AlertSounds
extends RefCounted
## Sons do alerta gerados por código (sem arquivo de terceiros): a nota suave do aviso
## leve e a trompa do Parasauro. Cada um é montado uma vez e guardado.

const MIX_RATE: int = 22050

static var _note: AudioStreamWAV
static var _horn: AudioStreamWAV


## Nota curta, baixa e suave (aviso leve).
static func get_note() -> AudioStreamWAV:
	if _note == null:
		_note = _build_note()
	return _note


## Trompa ressonante da crista do Parasauro: dois toques graves, o segundo mais agudo.
static func get_horn() -> AudioStreamWAV:
	if _horn == null:
		_horn = _build_horn()
	return _horn


static func _build_note() -> AudioStreamWAV:
	var seconds := 0.45
	var count := int(seconds * MIX_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	for i in count:
		var t := float(i) / MIX_RATE
		var attack := minf(t / 0.03, 1.0)
		var decay := exp(-t * 7.0)
		var wave := sin(TAU * 330.0 * t) + 0.25 * sin(TAU * 660.0 * t)
		samples[i] = wave * attack * decay * 0.45
	return _to_stream(samples)


static func _build_horn() -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	# Dois toques: [início, duração, frequência inicial, frequência final]
	var blasts: Array[Vector4] = [Vector4(0.0, 0.55, 140.0, 165.0), Vector4(0.7, 0.6, 165.0, 190.0)]
	var total := int(1.4 * MIX_RATE)
	samples.resize(total)
	for blast in blasts:
		_add_blast(samples, blast.x, blast.y, blast.z, blast.w)
	return _to_stream(samples)


## Soma um toque de trompa: harmônicos realçados perto de 500 a 900 Hz (a ressonância
## do tubo da crista), leve vibrato e subida de tom no começo.
static func _add_blast(samples: PackedFloat32Array, start: float, length: float, f0: float, f1: float) -> void:
	var first := int(start * MIX_RATE)
	var count := int(length * MIX_RATE)
	var phase := 0.0
	for i in count:
		if first + i >= samples.size():
			break
		var t := float(i) / MIX_RATE
		var glide := clampf(t / 0.18, 0.0, 1.0)
		var freq := lerpf(f0 * 0.8, f1, glide) * (1.0 + 0.012 * sin(TAU * 6.0 * t))
		phase += TAU * freq / MIX_RATE
		var wave := 0.0
		for h in range(1, 13):
			var harmonic_freq := freq * float(h)
			var resonance := 1.0 + 2.2 * exp(-pow((harmonic_freq - 700.0) / 260.0, 2.0))
			wave += sin(phase * float(h)) * resonance / float(h)
		var attack := minf(t / 0.05, 1.0)
		var release := minf((length - t) / 0.2, 1.0)
		samples[first + i] += wave * attack * maxf(release, 0.0) * 0.28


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
