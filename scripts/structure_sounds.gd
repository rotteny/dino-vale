class_name StructureSounds
extends RefCounted
## Sons de construção golpeada e desabando, por material, gerados por código com as mesmas
## camadas do HitSounds (ruído, thump, grãos e tom). Sem arquivo de terceiros.
##
## O material é o `Structure.tier` (0 = palha, 1 = madeira, 2 = pedra). Cada som viaja pela rede
## num número só (CODE_BASE em diante, fora da faixa do HitSounds) e quem toca é o HitEffects.
## Impacto: o porte de quem bate muda o tom e o volume, como nos outros golpes.
## Quebra: um som por material, sem porte, mais longo e mais alto.

const MATERIALS: Array[StringName] = [&"straw", &"wood", &"stone"]
const VARIANTS: int = 3
## Primeiro código destes sons. Cada material ocupa SLOTS: um por porte e o da quebra.
const CODE_BASE: int = 100
const SLOTS: int = 4
const BREAK_SLOT: int = 3
const BREAK_PEAK: float = 0.85
## Palha é macia: sai um pouco mais baixa que madeira e pedra.
const STRAW_GAIN: float = 0.8

static var _cache: Dictionary[int, AudioStreamWAV] = {}


## Código do golpe na peça; -1 se o material não tem som.
static func get_hit_code(tier: int, size: StringName) -> int:
	var index := HitSounds.SIZES.find(size)
	if tier < 0 or tier >= MATERIALS.size() or index < 0:
		return -1
	return CODE_BASE + tier * SLOTS + index


## Código do desabamento da peça; -1 se o material não tem som.
static func get_break_code(tier: int) -> int:
	if tier < 0 or tier >= MATERIALS.size():
		return -1
	return CODE_BASE + tier * SLOTS + BREAK_SLOT


static func is_code(code: int) -> bool:
	return code >= CODE_BASE and code < CODE_BASE + MATERIALS.size() * SLOTS


static func is_break_code(code: int) -> bool:
	return is_code(code) and (code - CODE_BASE) % SLOTS == BREAK_SLOT


## O som do código (a variação dá a volta, então vale passar randi()); null se o código não é daqui.
static func get_stream(code: int, variant: int) -> AudioStreamWAV:
	if not is_code(code):
		return null
	var key := code * VARIANTS + posmod(variant, VARIANTS)
	if not _cache.has(key):
		_cache[key] = _build(code, key)
	return _cache[key]


static func _build(code: int, seed_value: int) -> AudioStreamWAV:
	@warning_ignore("integer_division")
	var tier := (code - CODE_BASE) / SLOTS
	var slot := (code - CODE_BASE) % SLOTS
	var breaking := slot == BREAK_SLOT
	var shape := Vector3(1.0, 1.0, BREAK_PEAK)
	if not breaking:
		shape = HitSounds.SIZE_SHAPE[HitSounds.SIZES[slot]]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var pitch := shape.x * rng.randf_range(0.9, 1.1)
	var stretch := shape.y * rng.randf_range(0.92, 1.08)
	var layers := _break_layers(tier, rng) if breaking else _hit_layers(tier, rng)
	var length := 0.0
	for layer: Dictionary in layers:
		length = maxf(length, float(layer["at"]) + float(layer["len"]))
	var samples := PackedFloat32Array()
	samples.resize(int(length * stretch * HitSounds.MIX_RATE))
	for layer: Dictionary in layers:
		HitSounds._add_layer(samples, layer, pitch, stretch, rng)
	HitSounds._finish(samples, shape.z * (STRAW_GAIN if tier == 0 else 1.0))
	return HitSounds._to_stream(samples)


static func _hit_layers(tier: int, rng: RandomNumberGenerator) -> Array[Dictionary]:
	match tier:
		0: # palha: chiado de feixe amassado, quase sem peso
			return [
				HitSounds._noise(0.0, 0.16, 2400.0, 1100.0, 1.2, 0.8, 0.012),
				HitSounds._grains(0.01, 0.16, 3200.0, 1800.0, 0.7, 14),
				HitSounds._thump(0.0, 0.1, 120.0, 65.0, 0.45),
			]
		1: # madeira: batida oca que ressoa
			return [
				HitSounds._noise(0.0, 0.02, 2200.0, 1200.0, 0.8, 0.8),
				HitSounds._tone(0.003, 0.2, rng.randf_range(175.0, 215.0), 0.8),
				HitSounds._tone(0.003, 0.12, rng.randf_range(410.0, 480.0), 0.45),
				HitSounds._thump(0.0, 0.14, 150.0, 70.0, 0.7),
				HitSounds._grains(0.025, 0.1, 1800.0, 900.0, 0.35, 4),
			]
		_: # pedra: estalo seco e duro, com cascalho caindo
			return [
				HitSounds._noise(0.0, 0.018, 3500.0, 2800.0, 0.5, 1.0),
				HitSounds._tone(0.001, 0.035, rng.randf_range(1150.0, 1400.0), 0.35),
				HitSounds._thump(0.0, 0.13, 210.0, 60.0, 0.9),
				HitSounds._grains(0.03, 0.2, 2600.0, 1400.0, 0.4, 8),
			]


static func _break_layers(tier: int, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var layers: Array[Dictionary] = []
	match tier:
		0: # palha: o feixe desaba num farfalhar e assenta fofo
			layers = [
				HitSounds._noise(0.0, 0.45, 1800.0, 700.0, 1.2, 0.9, 0.03),
				HitSounds._noise(0.22, 0.5, 2600.0, 900.0, 1.1, 0.7, 0.05),
				HitSounds._grains(0.0, 0.7, 3200.0, 1200.0, 0.8, 45),
				HitSounds._thump(0.3, 0.3, 100.0, 45.0, 0.6),
			]
		1: # madeira: estalo da tábua partindo, depois as ripas batendo no chão
			layers = [
				HitSounds._noise(0.0, 0.05, 3000.0, 900.0, 0.5, 1.0),
				HitSounds._noise(0.07, 0.04, 2600.0, 800.0, 0.5, 0.8),
				HitSounds._tone(0.0, 0.25, rng.randf_range(150.0, 190.0), 0.6, 22.0),
				HitSounds._grains(0.05, 0.6, 1700.0, 500.0, 0.6, 18),
				HitSounds._thump(0.28, 0.4, 130.0, 40.0, 1.0),
				HitSounds._noise(0.28, 0.6, 700.0, 180.0, 0.9, 0.6),
			]
			for at: float in [0.33, 0.47, 0.62, 0.8]:
				var start := at + rng.randf_range(-0.04, 0.04)
				var gain := 0.75 - at * 0.5
				layers.append(HitSounds._tone(start, 0.16, rng.randf_range(210.0, 520.0), gain))
				layers.append(HitSounds._noise(start, 0.025, 2000.0, 900.0, 0.8, gain))
		_: # pedra: rachadura, ronco grave e blocos caindo um sobre o outro
			layers = [
				HitSounds._noise(0.0, 0.06, 3500.0, 1200.0, 0.5, 0.9),
				HitSounds._noise(0.04, 1.2, 380.0, 90.0, 0.8, 0.9, 0.08),
				HitSounds._grains(0.08, 1.1, 2200.0, 500.0, 0.6, 36),
			]
			for at: float in [0.1, 0.32, 0.5, 0.74, 1.0]:
				var start := at + rng.randf_range(-0.05, 0.05)
				var gain := 1.0 - at * 0.55
				layers.append(HitSounds._thump(start, 0.35, rng.randf_range(110.0, 160.0), 38.0, gain))
				layers.append(HitSounds._noise(start, 0.04, 1900.0, 700.0, 0.7, gain * 0.8))
	return layers
