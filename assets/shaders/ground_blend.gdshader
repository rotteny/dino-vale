shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// Chão do mundo: mistura grama, terra e cascalho (texturas CC0 do ambientCG, já estilizadas por
// tools/natureza/build_solo.gd). A terra e o cascalho aparecem em manchas de ruído, em volta das
// árvores e das rochas (mapa de pintura `splat_map`, preenchido por scripts/ground_splat.gd) e em declive.
// Sem repetição visível: cada textura é lida em duas escalas e a escala grande ganha com a distância.

uniform sampler2D grass_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D dirt_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D gravel_tex : source_color, repeat_enable, filter_linear_mipmap;
// R = terra, G = cascalho, em coordenadas do mundo (retângulo em `splat_rect`: x, z, largura, profundidade).
uniform sampler2D splat_map : repeat_disable, filter_linear;
uniform vec4 splat_rect = vec4(-40.0, -40.0, 80.0, 80.0);
// Metros que a textura cobre antes de repetir: a escala pequena mostra detalhe, a grande quebra o padrão.
uniform float near_tile_m = 3.0;
uniform float far_tile_m = 17.0;
uniform float blend_start_m = 6.0;
uniform float blend_end_m = 40.0;
// Quantas manchas de terra e de cascalho o ruído solta pelo chão (0 = nenhuma).
uniform float dirt_noise_amount : hint_range(0.0, 1.0) = 0.35;
uniform float gravel_noise_amount : hint_range(0.0, 1.0) = 0.18;
// Rocha das encostas e do alto das montanhas, e a terra queimada do vulcão (x, z, raio da base; raio 0 = sem vulcão).
uniform sampler2D rock_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform vec3 volcano = vec3(0.0);
uniform float rock_tile_m = 9.0;

varying vec3 world_pos;
varying vec3 world_normal;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

vec3 two_scales(sampler2D tex, vec2 xz, float far_weight) {
	vec3 near_color = texture(tex, xz / near_tile_m).rgb;
	vec3 far_color = texture(tex, xz / far_tile_m + vec2(0.37, 0.61)).rgb;
	return mix(near_color, far_color, far_weight);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_NORMAL_MATRIX * NORMAL));
}

void fragment() {
	vec2 xz = world_pos.xz;
	float dist = length(VERTEX);
	// Perto: tudo na escala pequena (detalhe); longe: puxa para a grande, que não repete aos olhos.
	float far_weight = 0.3 + 0.7 * smoothstep(blend_start_m, blend_end_m, dist);
	vec2 map_uv = (xz - splat_rect.xy) / splat_rect.zw;
	vec2 painted = texture(splat_map, map_uv).rg;
	float patches = value_noise(xz * 0.11) * 0.65 + value_noise(xz * 0.37) * 0.35;
	float dirt = clamp(painted.r + smoothstep(0.62, 0.78, patches) * dirt_noise_amount * 2.5, 0.0, 1.0);
	float slope = smoothstep(0.9, 0.6, world_normal.y);
	float gravel = clamp(painted.g + slope + smoothstep(0.7, 0.85, value_noise(xz * 0.17 + 9.0)) * gravel_noise_amount * 3.0, 0.0, 1.0);
	// Bordas macias, mas não um gradiente borrado: a mancha tem contorno.
	dirt = smoothstep(0.25, 0.65, dirt);
	gravel = smoothstep(0.3, 0.7, gravel);
	vec3 color = two_scales(grass_tex, xz, far_weight);
	color = mix(color, two_scales(dirt_tex, xz, far_weight), dirt);
	color = mix(color, two_scales(gravel_tex, xz, far_weight), gravel);
	// Rocha: encosta acima de ~35 graus e o alto das montanhas. Projeção pelos três eixos, para o
	// paredão não esticar a textura.
	float rock = 1.0 - smoothstep(0.72, 0.84, world_normal.y);
	rock = max(rock, smoothstep(22.0, 40.0, world_pos.y + patches * 10.0));
	float burnt = volcano.z > 0.0 ? 1.0 - smoothstep(volcano.z * 0.7, volcano.z * 1.1, distance(xz, volcano.xy) + patches * 14.0) : 0.0;
	// Fora do vulcão e do alto, só a encosta pede a textura de rocha.
	if (rock > 0.0 || burnt > 0.0) {
		vec3 weight = abs(world_normal);
		weight /= weight.x + weight.y + weight.z;
		vec3 p = world_pos / rock_tile_m;
		vec3 stone = texture(rock_tex, p.xz).rgb * weight.y + texture(rock_tex, p.xy).rgb * weight.z + texture(rock_tex, p.zy).rgb * weight.x;
		// A textura de pedra do pacote é esverdeada (musgo): aqui vira cinza de rocha nua.
		stone = vec3(dot(stone, vec3(0.3, 0.55, 0.15))) * vec3(1.05, 0.98, 0.9);
		// Terra escura onde é plano, rocha quase preta na encosta.
		vec3 soil = two_scales(dirt_tex, xz, far_weight) * vec3(0.3, 0.25, 0.23);
		color = mix(color, soil, burnt);
		color = mix(color, stone * mix(vec3(1.0), vec3(0.24, 0.2, 0.19), burnt), max(rock, burnt * 0.55));
	}
	ALBEDO = color;
	ROUGHNESS = 1.0;
}
