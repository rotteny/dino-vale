shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
// Rocha com veios de minério: textura de rocha do pacote + manchas de metal claro por ruído 3D no
// espaço do objeto (as manchas acompanham a pedra se ela for movida ou escalada). Sem textura extra.

uniform sampler2D rock_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform vec3 ore_color : source_color = vec3(0.75, 0.55, 0.45);
// Fração da superfície coberta pelo minério (0 a 1).
uniform float ore_amount : hint_range(0.0, 1.0) = 0.3;
// Tamanho das manchas: maior = manchas menores.
uniform float spot_scale = 3.2;

varying vec3 local_pos;

float hash3(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y);
	float b = mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y);
	return mix(a, b, f.z);
}

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec3 rock = texture(rock_tex, UV).rgb;
	float n = noise3(local_pos * spot_scale) * 0.7 + noise3(local_pos * spot_scale * 2.7 + 5.0) * 0.3;
	float threshold = 1.0 - ore_amount;
	float spot = smoothstep(threshold - 0.04, threshold + 0.04, n);
	ALBEDO = mix(rock, ore_color, spot);
	METALLIC = spot * 0.7;
	ROUGHNESS = mix(1.0, 0.35, spot);
}
