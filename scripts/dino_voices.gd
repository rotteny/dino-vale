class_name DinoVoices
extends RefCounted
## Vozes dos dinos geradas por código (sem arquivo de terceiros), no mesmo espírito do
## AlertSounds. Cada espécie tem três tipos de som: IDLE (chamado calmo de passeio, com
## variações), AGGRO (ameaça, ataque ou alerta de fuga) e HURT (dor). DEATH (morte) é
## opcional: por ora só o dodô tem. Cada som é montado só quando é
## pedido pela primeira vez e fica guardado.
##
## Quem toca é o DinoVoice, pelo DinoVoicePool. Uso direto:
##   var player := AudioStreamPlayer3D.new()
##   player.stream = DinoVoices.get_stream(species.id, DinoVoices.IDLE, randi())
##   player.pitch_scale = DinoVoices.pitch_for_scale(get_growth_scale())
##   dino.add_child(player)
##   player.play()
##
## Como o som é feito: um ciclo de onda com os harmônicos realçados nos formantes (o
## "corpo" da voz) é lido numa frequência que desliza ao longo de cada sílaba; por cima vão
## o tremor de tom, a aspereza (volume pulsando) e o sopro (ruído filtrado).

const IDLE: StringName = &"idle"
const AGGRO: StringName = &"aggro"
const HURT: StringName = &"hurt"
const DEATH: StringName = &"death"

const MIX_RATE: int = 22050
const TABLE_SIZE: int = 1024
const MAX_HARMONICS: int = 32
## Harmônico mais agudo da tabela, em Hz: folga para o deslize e o pitch sem serrilhar.
const HARMONIC_CEILING: float = 4500.0
## Passo do tremor de tom, em amostras.
const JITTER_STEP: int = 64
## Corte do filtro que tira a componente contínua, em Hz.
# Anky: ronco grave e fechado, de peito largo, mais fundo que o Stego.
static func _ankylosaurus() -> Dictionary:
	var timbre := {
		"formants": [Vector3(150.0, 80.0, 3.0), Vector3(380.0, 140.0, 1.4)], "tilt": 1.35,
		"noise": 0.1, "noise_freq": 300.0, "rough_rate": 22.0, "rough_depth": 0.55, "jitter": 0.015,
		"vibrato_rate": 4.0, "vibrato_depth": 0.012, "attack": 0.07, "release": 0.25, "peak": 0.6,
	}
	return {
		IDLE: _recipe(timbre, {}, [
			[[0.0, 0.9, 52.0, 66.0, 50.0, 1.0]],
			[[0.0, 0.35, 60.0, 72.0, 56.0, 0.85], [0.48, 0.6, 55.0, 62.0, 44.0, 1.0]],
			[[0.0, 0.22, 70.0, 82.0, 62.0, 0.8], [0.3, 0.22, 66.0, 76.0, 58.0, 0.9],
				[0.62, 0.45, 58.0, 68.0, 46.0, 1.0]],
		]),
		AGGRO: _recipe(timbre, {"rough_depth": 0.75, "noise": 0.3, "noise_freq": 500.0, "peak": 0.75}, [
			[[0.0, 0.4, 62.0, 90.0, 72.0, 0.9], [0.5, 0.8, 70.0, 100.0, 52.0, 1.0]],
		]),
		HURT: _recipe(timbre, {"attack": 0.02, "jitter": 0.03, "peak": 0.7}, [
			[[0.0, 0.6, 130.0, 150.0, 68.0, 1.0]],
		]),
	}


const HIGH_PASS_HZ: float = 22.0
## Rampa final contra estalo, em amostras (8 ms).
const EDGE_FADE: int = 176
## Faixa do pitch conforme o tamanho do dino.
const MIN_PITCH: float = 0.8
const MAX_PITCH: float = 1.35

static var _cache: Dictionary[String, AudioStreamWAV] = {}
static var _recipes: Dictionary = {}


## Quantas variações existem; 0 se a espécie ou o tipo não têm voz.
static func variant_count(species_id: StringName, kind: StringName) -> int:
	var recipe := _get_recipe(species_id, kind)
	if recipe.is_empty():
		return 0
	return (recipe["variants"] as Array).size()


## O som pedido (a variação dá a volta, então vale passar randi()); null se não houver voz.
static func get_stream(species_id: StringName, kind: StringName, variant: int) -> AudioStreamWAV:
	var count := variant_count(species_id, kind)
	if count == 0:
		return null
	var index := posmod(variant, count)
	var key := "%s/%s/%d" % [species_id, kind, index]
	if not _cache.has(key):
		_cache[key] = _build(_get_recipe(species_id, kind), index, key.hash())
	return _cache[key]


## pitch_scale para o tamanho: filhote e dino pequeno soam mais agudos, grande mais grave.
static func pitch_for_scale(size: float) -> float:
	return clampf(pow(maxf(size, 0.01), -0.35), MIN_PITCH, MAX_PITCH)


static func species_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	ids.assign(_get_recipes().keys())
	return ids


static func _get_recipe(species_id: StringName, kind: StringName) -> Dictionary:
	var by_kind: Dictionary = _get_recipes().get(species_id, {})
	return by_kind.get(kind, {})


static func _build(recipe: Dictionary, index: int, seed_value: int) -> AudioStreamWAV:
	var syllables: Array = (recipe["variants"] as Array)[index]
	var length := 0.0
	var mean_freq := 0.0
	for syllable: Array in syllables:
		length = maxf(length, float(syllable[0]) + float(syllable[1]))
		mean_freq += float(syllable[3]) / syllables.size()
	var samples := PackedFloat32Array()
	samples.resize(int(length * MIX_RATE))
	var table := _build_table(recipe, mean_freq)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for syllable: Array in syllables:
		_add_syllable(samples, table, recipe, syllable, rng)
	_finish(samples, float(recipe["peak"]))
	return _to_stream(samples)


## Um ciclo de onda: harmônicos caindo com "tilt" e realçados nos formantes, que são
## Vector3(frequência, largura, ganho).
static func _build_table(recipe: Dictionary, base_freq: float) -> PackedFloat32Array:
	var table := PackedFloat32Array()
	table.resize(TABLE_SIZE)
	var harmonics := clampi(int(HARMONIC_CEILING / base_freq), 1, MAX_HARMONICS)
	var tilt := float(recipe["tilt"])
	var formants: Array = recipe["formants"]
	var peak := 0.0001
	for h in range(1, harmonics + 1):
		var freq := base_freq * h
		var resonance := 1.0
		for formant: Vector3 in formants:
			var distance := (freq - formant.x) / formant.y
			resonance += formant.z * exp(-distance * distance)
		var amplitude := resonance / pow(float(h), tilt)
		var step := TAU * h / TABLE_SIZE
		for i in TABLE_SIZE:
			table[i] += sin(step * i) * amplitude
	for value in table:
		peak = maxf(peak, absf(value))
	for i in TABLE_SIZE:
		table[i] /= peak
	return table


## Sílaba: [início, duração, freq. inicial, freq. do meio, freq. final, volume].
static func _add_syllable(samples: PackedFloat32Array, table: PackedFloat32Array,
		recipe: Dictionary, syllable: Array, rng: RandomNumberGenerator) -> void:
	var first := int(float(syllable[0]) * MIX_RATE)
	var count := mini(int(float(syllable[1]) * MIX_RATE), samples.size() - first)
	var f_start := float(syllable[2])
	var f_middle := float(syllable[3])
	var f_end := float(syllable[4])
	var volume := float(syllable[5])
	var attack := maxf(float(recipe["attack"]) * MIX_RATE, 1.0)
	var release := maxf(minf(float(recipe["release"]) * MIX_RATE, count * 0.6), 1.0)
	var rough_step := TAU * float(recipe["rough_rate"]) / MIX_RATE
	var rough_depth := float(recipe["rough_depth"])
	var vibrato_step := TAU * float(recipe["vibrato_rate"]) / MIX_RATE
	var vibrato_depth := float(recipe["vibrato_depth"])
	var jitter := float(recipe["jitter"])
	var breath := float(recipe["noise"])
	# Filtro de variável de estado em passa-banda para o sopro.
	var cutoff := 2.0 * sin(PI * minf(float(recipe["noise_freq"]), 3600.0) / MIX_RATE)
	var low := 0.0
	var band := 0.0
	var phase := 0.0
	var rough_phase := rng.randf() * TAU
	var wobble := 0.0
	var wobble_speed := 1.0
	for i in count:
		if i % JITTER_STEP == 0:
			wobble = rng.randf_range(-jitter, jitter)
			wobble_speed = 1.0 + rng.randf_range(-0.25, 0.25)
		var x := float(i) / count
		var freq := lerpf(f_start, f_middle, x * 2.0) if x < 0.5 else lerpf(f_middle, f_end, x * 2.0 - 1.0)
		freq *= 1.0 + wobble + vibrato_depth * sin(vibrato_step * i)
		phase = fposmod(phase + freq * TABLE_SIZE / MIX_RATE, TABLE_SIZE)
		var at := int(phase)
		var tone := lerpf(table[at], table[(at + 1) % TABLE_SIZE], phase - at)
		var white := rng.randf() * 2.0 - 1.0
		low += cutoff * band
		band += cutoff * (white - low - 0.5 * band)
		rough_phase += rough_step * wobble_speed
		var rough := 1.0 - rough_depth * (0.5 + 0.5 * sin(rough_phase))
		var envelope := minf(minf(i / attack, (count - 1 - i) / release), 1.0)
		samples[first + i] += (tone * (1.0 - breath) + band * breath * 0.6) * rough * envelope * volume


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
		var edge := minf(minf(i, count - 1 - i) / float(EDGE_FADE), 1.0)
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


static func _get_recipes() -> Dictionary:
	if _recipes.is_empty():
		_recipes = {
			&"compsognathus": _compsognathus(),
			&"deinonychus": _deinonychus(),
			&"parasaurolophus": _parasaurolophus(),
			&"stegosaurus": _stegosaurus(),
			&"triceratops": _triceratops(),
			&"carnotaurus": _carnotaurus(),
			&"tyrannosaurus": _tyrannosaurus(),
			&"brontosaurus": _brontosaurus(),
			&"ankylosaurus": _ankylosaurus(),
			&"citipati": _citipati(),
			&"dodo": _dodo(),
			&"therizinosaurus": _therizinosaurus(),
			&"doedicurus": _doedicurus(),
		}
	return _recipes


## Junta o timbre da espécie, os ajustes do tipo de som e as sílabas.
static func _recipe(timbre: Dictionary, changes: Dictionary, variants: Array) -> Dictionary:
	var recipe := timbre.duplicate()
	recipe.merge(changes, true)
	recipe["variants"] = variants
	return recipe


# Citi: arrulho e grasnado de ave grande, mais grave que o Comp.
static func _citipati() -> Dictionary:
	var timbre := {
		"formants": [Vector3(750.0, 260.0, 2.2), Vector3(1700.0, 500.0, 1.2)], "tilt": 1.5,
		"noise": 0.05, "noise_freq": 1400.0, "rough_rate": 30.0, "rough_depth": 0.25, "jitter": 0.012,
		"vibrato_rate": 11.0, "vibrato_depth": 0.03, "attack": 0.02, "release": 0.09, "peak": 0.45,
	}
	return {
		IDLE: _recipe(timbre, {}, [
			[[0.0, 0.18, 380.0, 520.0, 430.0, 0.8], [0.24, 0.28, 420.0, 560.0, 360.0, 1.0]],
			[[0.0, 0.1, 500.0, 620.0, 540.0, 0.7], [0.16, 0.1, 520.0, 660.0, 560.0, 0.85],
				[0.32, 0.22, 460.0, 580.0, 330.0, 1.0]],
		]),
		AGGRO: _recipe(timbre, {"rough_depth": 0.55, "noise": 0.2, "peak": 0.65}, [
			[[0.0, 0.2, 520.0, 820.0, 600.0, 0.9], [0.27, 0.4, 600.0, 900.0, 420.0, 1.0]],
		]),
		HURT: _recipe(timbre, {"attack": 0.008, "jitter": 0.03, "peak": 0.65}, [
			[[0.0, 0.32, 900.0, 1150.0, 480.0, 1.0]],
		]),
	}


# Therizino: mugido grave e anasalado; a ameaça é um sopro seguido de bramido que sobe.
static func _therizinosaurus() -> Dictionary:
	var timbre := {
		"formants": [Vector3(300.0, 110.0, 2.6), Vector3(900.0, 260.0, 1.4)], "tilt": 1.6,
		"noise": 0.07, "noise_freq": 600.0, "rough_rate": 20.0, "rough_depth": 0.4, "jitter": 0.012,
		"vibrato_rate": 5.0, "vibrato_depth": 0.035, "attack": 0.07, "release": 0.18, "peak": 0.7,
	}
	return {
		IDLE: _recipe(timbre, {}, [
			[[0.0, 0.8, 110.0, 150.0, 95.0, 1.0]],
			[[0.0, 0.3, 100.0, 130.0, 120.0, 0.7], [0.36, 0.6, 130.0, 160.0, 90.0, 1.0]],
			[[0.0, 1.0, 95.0, 125.0, 105.0, 0.9]],
		]),
		AGGRO: _recipe(timbre, {"rough_depth": 0.6, "noise": 0.25, "noise_freq": 1100.0, "peak": 0.85}, [
			[[0.0, 0.3, 90.0, 100.0, 90.0, 0.45], [0.34, 0.95, 130.0, 260.0, 220.0, 1.0]],
		]),
		HURT: _recipe(timbre, {"attack": 0.01, "release": 0.1, "jitter": 0.03, "noise": 0.15, "peak": 0.8}, [
			[[0.0, 0.34, 280.0, 320.0, 150.0, 1.0]],
		]),
	}


# Doedi: bufo pelo nariz e grunhidos curtos em par; a ameaça são dois bufos e um grunhido que sobe.
static func _doedicurus() -> Dictionary:
	var timbre := {
		"formants": [Vector3(220.0, 100.0, 2.6), Vector3(700.0, 240.0, 1.3)], "tilt": 1.6,
		"noise": 0.1, "noise_freq": 500.0, "rough_rate": 24.0, "rough_depth": 0.45, "jitter": 0.015,
		"vibrato_rate": 4.0, "vibrato_depth": 0.012, "attack": 0.03, "release": 0.12, "peak": 0.6,
	}
	var snort := {"noise": 0.85, "noise_freq": 900.0, "attack": 0.02}
	return {
		IDLE: _recipe(timbre, {}, [
			[[0.0, 0.16, 90.0, 120.0, 90.0, 0.9], [0.24, 0.2, 100.0, 130.0, 80.0, 1.0]],
			[[0.0, 0.3, 120.0, 130.0, 85.0, 1.0]],
			[[0.0, 0.14, 85.0, 105.0, 90.0, 0.7], [0.2, 0.14, 95.0, 115.0, 100.0, 0.8]],
		]),
		AGGRO: _recipe(timbre, snort.merged({"noise": 0.45, "peak": 0.75}, true), [
			[[0.0, 0.16, 90.0, 95.0, 80.0, 0.8], [0.22, 0.16, 90.0, 95.0, 80.0, 0.8],
				[0.46, 0.55, 90.0, 170.0, 150.0, 1.0]],
		]),
		HURT: _recipe(timbre, {"attack": 0.01, "release": 0.1, "jitter": 0.03, "peak": 0.75}, [
			[[0.0, 0.36, 240.0, 260.0, 120.0, 1.0]],
		]),
	}


# Dodô: arrulho grave de pombo grande, meio desajeitado, e grasnado curto e anasalado.
static func _dodo() -> Dictionary:
	var timbre := {
		"formants": [Vector3(380.0, 160.0, 2.5), Vector3(900.0, 300.0, 1.0)], "tilt": 1.7,
		"noise": 0.06, "noise_freq": 700.0, "rough_rate": 17.0, "rough_depth": 0.45, "jitter": 0.012,
		"vibrato_rate": 7.0, "vibrato_depth": 0.025, "attack": 0.045, "release": 0.12, "peak": 0.45,
	}
	var squawk := {
		"formants": [Vector3(850.0, 250.0, 3.0), Vector3(1800.0, 450.0, 1.6)], "tilt": 1.1,
		"noise": 0.18, "noise_freq": 1300.0, "rough_rate": 38.0, "attack": 0.012, "release": 0.06,
		"peak": 0.65,
	}
	return {
		IDLE: _recipe(timbre, {}, [
			[[0.0, 0.2, 190.0, 250.0, 215.0, 0.8], [0.27, 0.42, 210.0, 265.0, 160.0, 1.0]],
			[[0.0, 0.13, 230.0, 255.0, 220.0, 0.7], [0.18, 0.13, 225.0, 250.0, 215.0, 0.8],
				[0.37, 0.36, 200.0, 290.0, 175.0, 1.0]],
			[[0.0, 0.55, 165.0, 230.0, 150.0, 1.0]],
		]),
		AGGRO: _recipe(timbre, squawk, [
			[[0.0, 0.11, 330.0, 470.0, 380.0, 0.85], [0.16, 0.11, 350.0, 500.0, 400.0, 0.95],
				[0.33, 0.22, 380.0, 540.0, 290.0, 1.0]],
		]),
		HURT: _recipe(timbre, squawk.merged({"jitter": 0.035}), [
			[[0.0, 0.28, 520.0, 600.0, 270.0, 1.0]],
		]),
		DEATH: _recipe(timbre, squawk.merged({"release": 0.3, "jitter": 0.03, "peak": 0.6}, true), [
			[[0.0, 0.22, 450.0, 520.0, 330.0, 1.0], [0.3, 0.75, 310.0, 230.0, 95.0, 0.9]],
		]),
	}


# Comp: chilreio agudo e curto, de ave pequena.
static func _compsognathus() -> Dictionary:
	var timbre := {
		"formants": [Vector3(3000.0, 800.0, 1.5)], "tilt": 1.8, "noise": 0.03, "noise_freq": 3200.0,
		"rough_rate": 45.0, "rough_depth": 0.15, "jitter": 0.012,
		"vibrato_rate": 28.0, "vibrato_depth": 0.04, "attack": 0.008, "release": 0.04, "peak": 0.4,
	}
	return {
		IDLE: _recipe(timbre, {}, [
			[[0.0, 0.09, 1500.0, 2300.0, 1900.0, 0.8], [0.14, 0.11, 1700.0, 2600.0, 2100.0, 1.0],
				[0.3, 0.07, 2000.0, 2400.0, 1800.0, 0.7]],
			[[0.0, 0.13, 1600.0, 2100.0, 2700.0, 1.0], [0.2, 0.14, 1700.0, 2200.0, 2850.0, 0.85]],
			[[0.0, 0.06, 2300.0, 2000.0, 1700.0, 0.7], [0.1, 0.06, 2350.0, 2050.0, 1750.0, 0.8],
				[0.2, 0.06, 2400.0, 2100.0, 1800.0, 0.9], [0.32, 0.12, 1800.0, 2700.0, 2000.0, 1.0]],
		]),
		AGGRO: _recipe(timbre, {"rough_depth": 0.5, "rough_rate": 70.0, "noise": 0.12, "peak": 0.55}, [
			[[0.0, 0.11, 2400.0, 3000.0, 2200.0, 0.9], [0.14, 0.11, 2500.0, 3100.0, 2300.0, 1.0],
				[0.28, 0.2, 2200.0, 3200.0, 1900.0, 1.0]],
		]),
		HURT: _recipe(timbre, {"noise": 0.08, "jitter": 0.03, "peak": 0.55}, [
			[[0.0, 0.32, 2600.0, 3300.0, 1500.0, 1.0]],
		]),
	}


# Nychus: estalos secos na garganta e guinchos roucos de rapina.
static func _deinonychus() -> Dictionary:
	var timbre := {
		"formants": [Vector3(1300.0, 350.0, 3.0), Vector3(2600.0, 600.0, 2.0)], "tilt": 1.0,
		"noise": 0.22, "noise_freq": 1900.0, "rough_rate": 55.0, "rough_depth": 0.55, "jitter": 0.035,
		"vibrato_rate": 11.0, "vibrato_depth": 0.02, "attack": 0.012, "release": 0.09, "peak": 0.55,
	}
	var clicks := {"attack": 0.002, "release": 0.022, "noise": 0.35, "rough_depth": 0.2}
	return {
		IDLE: _recipe(timbre, clicks.merged({"peak": 0.45}), [
			[[0.0, 0.03, 420.0, 350.0, 250.0, 0.8], [0.08, 0.03, 440.0, 360.0, 260.0, 0.9],
				[0.15, 0.03, 460.0, 370.0, 260.0, 1.0], [0.24, 0.11, 500.0, 720.0, 520.0, 0.8]],
			[[0.0, 0.035, 350.0, 300.0, 220.0, 0.9], [0.13, 0.035, 370.0, 310.0, 230.0, 1.0],
				[0.24, 0.03, 380.0, 320.0, 240.0, 0.7], [0.31, 0.03, 400.0, 330.0, 240.0, 0.8]],
			[[0.0, 0.18, 620.0, 900.0, 640.0, 0.9], [0.24, 0.03, 420.0, 340.0, 250.0, 0.7],
				[0.31, 0.03, 420.0, 340.0, 250.0, 0.6]],
		]),
		AGGRO: _recipe(timbre, {"rough_depth": 0.7, "peak": 0.75}, [
			[[0.0, 0.22, 700.0, 1150.0, 900.0, 0.9], [0.27, 0.5, 850.0, 1300.0, 650.0, 1.0]],
		]),
		HURT: _recipe(timbre, {"jitter": 0.07, "peak": 0.7}, [
			[[0.0, 0.42, 1200.0, 1000.0, 520.0, 1.0]],
		]),
	}


# Parasauro: trompa grave, longa e redonda da crista (o "trombone"), sem os dois toques
# brilhantes da trompa de alarme.
static func _parasaurolophus() -> Dictionary:
	var timbre := {
		"formants": [Vector3(240.0, 110.0, 2.5), Vector3(480.0, 150.0, 1.8)], "tilt": 1.3,
		"noise": 0.04, "noise_freq": 500.0, "rough_rate": 24.0, "rough_depth": 0.08, "jitter": 0.004,
		"vibrato_rate": 4.5, "vibrato_depth": 0.014, "attack": 0.18, "release": 0.4, "peak": 0.6,
	}
	return {
		IDLE: _recipe(timbre, {}, [
			[[0.0, 1.7, 82.0, 108.0, 98.0, 1.0]],
			[[0.0, 0.8, 100.0, 118.0, 112.0, 0.85], [0.85, 1.3, 95.0, 88.0, 76.0, 1.0]],
			[[0.0, 2.0, 92.0, 80.0, 116.0, 1.0]],
		]),
		AGGRO: _recipe(timbre, {"rough_depth": 0.45, "noise": 0.1, "attack": 0.07, "peak": 0.75,
				"formants": [Vector3(320.0, 140.0, 2.0), Vector3(750.0, 250.0, 2.2)]}, [
			[[0.0, 0.35, 130.0, 160.0, 150.0, 0.85], [0.42, 0.8, 140.0, 190.0, 130.0, 1.0]],
		]),
		HURT: _recipe(timbre, {"attack": 0.03, "release": 0.25, "jitter": 0.02, "peak": 0.65}, [
			[[0.0, 0.75, 200.0, 230.0, 105.0, 1.0]],
		]),
	}


# Stego: bufos (mais sopro que voz) e grunhidos graves e curtos.
static func _stegosaurus() -> Dictionary:
	var timbre := {
		"formants": [Vector3(220.0, 100.0, 3.0), Vector3(600.0, 200.0, 1.2)], "tilt": 1.2,
		"noise": 0.15, "noise_freq": 450.0, "rough_rate": 30.0, "rough_depth": 0.45, "jitter": 0.02,
		"vibrato_rate": 5.0, "vibrato_depth": 0.01, "attack": 0.04, "release": 0.18, "peak": 0.55,
	}
	var huff := {"noise": 0.85, "attack": 0.025, "release": 0.25}
	return {
		IDLE: _recipe(timbre, {}, [
			[[0.0, 0.25, 75.0, 92.0, 70.0, 0.9], [0.36, 0.42, 82.0, 88.0, 60.0, 1.0]],
			[[0.0, 0.7, 66.0, 84.0, 68.0, 1.0]],
			[[0.0, 0.2, 95.0, 110.0, 80.0, 0.9], [0.28, 0.2, 90.0, 104.0, 76.0, 0.8],
				[0.56, 0.3, 78.0, 90.0, 62.0, 1.0]],
		]),
		AGGRO: _recipe(timbre, huff.merged({"noise_freq": 700.0, "peak": 0.7}), [
			[[0.0, 0.35, 90.0, 110.0, 80.0, 1.0], [0.45, 0.6, 80.0, 125.0, 70.0, 1.0]],
		]),
		HURT: _recipe(timbre, {"noise": 0.2, "attack": 0.02, "peak": 0.65}, [
			[[0.0, 0.55, 165.0, 190.0, 90.0, 1.0]],
		]),
	}


# Trike: mugido grave que abre e fecha, e bufo forte na ameaça.
static func _triceratops() -> Dictionary:
	var timbre := {
		"formants": [Vector3(300.0, 120.0, 3.0), Vector3(850.0, 220.0, 2.0)], "tilt": 1.2,
		"noise": 0.1, "noise_freq": 550.0, "rough_rate": 27.0, "rough_depth": 0.2, "jitter": 0.012,
		"vibrato_rate": 5.0, "vibrato_depth": 0.015, "attack": 0.12, "release": 0.3, "peak": 0.6,
	}
	return {
		IDLE: _recipe(timbre, {}, [
			[[0.0, 1.1, 90.0, 122.0, 82.0, 1.0]],
			[[0.0, 0.35, 105.0, 118.0, 100.0, 0.8], [0.45, 0.9, 100.0, 130.0, 78.0, 1.0]],
			[[0.0, 0.9, 80.0, 96.0, 112.0, 1.0]],
		]),
		AGGRO: _recipe(timbre, {"noise": 0.55, "noise_freq": 800.0, "rough_depth": 0.55,
				"attack": 0.03, "peak": 0.75}, [
			[[0.0, 0.25, 110.0, 130.0, 100.0, 0.9], [0.34, 0.85, 120.0, 165.0, 95.0, 1.0]],
		]),
		HURT: _recipe(timbre, {"attack": 0.025, "rough_depth": 0.35, "peak": 0.7}, [
			[[0.0, 0.7, 210.0, 240.0, 115.0, 1.0]],
		]),
	}


# Carno: rosnado grave e áspero, com pulsação forte.
static func _carnotaurus() -> Dictionary:
	var timbre := {
		"formants": [Vector3(350.0, 180.0, 2.5), Vector3(1100.0, 400.0, 1.8)], "tilt": 0.9,
		"noise": 0.28, "noise_freq": 700.0, "rough_rate": 32.0, "rough_depth": 0.8, "jitter": 0.035,
		"vibrato_rate": 6.0, "vibrato_depth": 0.01, "attack": 0.1, "release": 0.3, "peak": 0.55,
	}
	return {
		IDLE: _recipe(timbre, {}, [
			[[0.0, 1.0, 62.0, 72.0, 56.0, 1.0]],
			[[0.0, 0.45, 70.0, 78.0, 66.0, 0.8], [0.55, 0.75, 66.0, 74.0, 52.0, 1.0]],
			[[0.0, 1.3, 55.0, 68.0, 60.0, 1.0]],
		]),
		AGGRO: _recipe(timbre, {"rough_rate": 42.0, "noise": 0.35, "attack": 0.06, "peak": 0.82}, [
			[[0.0, 1.4, 85.0, 140.0, 70.0, 1.0]],
		]),
		HURT: _recipe(timbre, {"attack": 0.02, "rough_depth": 0.55, "peak": 0.72}, [
			[[0.0, 0.65, 190.0, 160.0, 80.0, 1.0]],
		]),
	}


# Rex: rugido grave e profundo, com muito peito.
static func _tyrannosaurus() -> Dictionary:
	var timbre := {
		"formants": [Vector3(160.0, 90.0, 3.0), Vector3(500.0, 220.0, 2.2), Vector3(1200.0, 450.0, 1.0)],
		"tilt": 0.95, "noise": 0.25, "noise_freq": 500.0, "rough_rate": 23.0, "rough_depth": 0.6,
		"jitter": 0.03, "vibrato_rate": 4.0, "vibrato_depth": 0.015, "attack": 0.2, "release": 0.55,
		"peak": 0.65,
	}
	return {
		IDLE: _recipe(timbre, {}, [
			[[0.0, 1.5, 45.0, 55.0, 40.0, 1.0]],
			[[0.0, 0.6, 50.0, 56.0, 48.0, 0.75], [0.75, 1.1, 46.0, 52.0, 38.0, 1.0]],
		]),
		AGGRO: _recipe(timbre, {"noise": 0.35, "noise_freq": 750.0, "peak": 0.9}, [
			[[0.0, 2.3, 60.0, 115.0, 45.0, 1.0]],
		]),
		HURT: _recipe(timbre, {"attack": 0.04, "release": 0.35, "peak": 0.75}, [
			[[0.0, 1.0, 140.0, 125.0, 58.0, 1.0]],
		]),
	}


# Bronto: chamado muito grave e longo, entre canto de baleia e elefante.
static func _brontosaurus() -> Dictionary:
	var timbre := {
		"formants": [Vector3(130.0, 70.0, 2.5), Vector3(320.0, 120.0, 2.0)], "tilt": 1.1,
		"noise": 0.06, "noise_freq": 300.0, "rough_rate": 18.0, "rough_depth": 0.2, "jitter": 0.006,
		"vibrato_rate": 3.2, "vibrato_depth": 0.025, "attack": 0.35, "release": 0.7, "peak": 0.65,
	}
	return {
		IDLE: _recipe(timbre, {}, [
			[[0.0, 2.4, 42.0, 66.0, 48.0, 1.0]],
			[[0.0, 1.0, 55.0, 62.0, 70.0, 0.8], [1.05, 1.4, 68.0, 52.0, 38.0, 1.0]],
		]),
		AGGRO: _recipe(timbre, {"noise": 0.2, "rough_depth": 0.45, "attack": 0.15, "peak": 0.82}, [
			[[0.0, 0.5, 80.0, 100.0, 90.0, 0.8], [0.6, 1.5, 90.0, 135.0, 60.0, 1.0]],
		]),
		HURT: _recipe(timbre, {"attack": 0.06, "release": 0.4, "peak": 0.72}, [
			[[0.0, 1.2, 145.0, 165.0, 62.0, 1.0]],
		]),
	}
