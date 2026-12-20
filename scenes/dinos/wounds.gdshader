shader_type spatial;
// Feridas na pele do dino. Camada desenhada por cima do material dele.
//
// O modelo não tem UV, então o desenho usa a posição de cada ponto do corpo em
// repouso (CUSTOM0, preenchido por wounds.gd). Assim a ferida acompanha a pele.

// Vida perdida: 0.0 inteiro, 1.0 morto.
uniform float damage : hint_range(0.0, 1.0) = 0.0;
// Vida perdida em que os arranhões e os cortes abertos começam a aparecer.
uniform float scratch_start : hint_range(0.0, 1.0) = 0.2;
uniform float gash_start : hint_range(0.0, 1.0) = 0.5;
uniform vec3 scratch_color : source_color = vec3(0.34, 0.06, 0.05);
uniform vec3 gash_color : source_color = vec3(0.2, 0.015, 0.015);
uniform vec3 edge_color : source_color = vec3(0.38, 0.06, 0.05);

varying vec3 rest;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

// Ruído suave, de 0 a 1.
float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x),
			mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
			mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y),
		f.z);
}

void vertex() {
	rest = CUSTOM0.xyz;
}

void fragment() {
	float scratches = smoothstep(scratch_start - 0.15, 0.7, damage);
	float gashes = smoothstep(gash_start - 0.1, 1.0, damage);

	// Arranhões: riscos finos na diagonal, cortados em pedaços.
	float across = dot(rest, vec3(0.5, 0.55, 0.67)) * 4.5 + noise(rest * 1.5) * 0.9;
	float along = dot(rest, vec3(0.2, -0.8, 0.55)) * 2.6;
	float piece = noise(vec3(floor(across) * 7.3, along, floor(across) * 3.1));
	float line = abs(fract(across) - 0.5);
	float width = 0.1 * smoothstep(0.0, 0.1, piece - mix(0.7, 0.45, scratches));
	bool is_scratch = damage > scratch_start && line < width;

	// Cortes abertos: manchas irregulares, com a borda mais clara.
	float spot = noise(rest * 3.0 + 11.0) * 0.7 + noise(rest * 8.0) * 0.3;
	float depth = spot - mix(0.8, 0.58, gashes);
	bool is_gash = damage > gash_start && depth > 0.0;

	if (!is_scratch && !is_gash) {
		discard;
	}
	ALBEDO = is_gash ? (depth > 0.035 ? gash_color : edge_color) : scratch_color;
	ROUGHNESS = is_gash ? 0.35 : 0.8;
}
