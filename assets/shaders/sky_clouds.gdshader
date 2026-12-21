shader_type sky;
// Céu com nuvens que andam devagar. Degradê de dia + sol + uma camada de nuvens projetada num
// plano alto (ruído em 4 camadas, sem textura). Leve para o renderizador Mobile: as nuvens só
// são desenhadas no céu visível (não no cubo de reflexo/luz ambiente, que é estático).

uniform vec3 sky_top_color : source_color = vec3(0.38, 0.55, 0.82);
uniform vec3 sky_horizon_color : source_color = vec3(0.7, 0.8, 0.9);
uniform vec3 ground_color : source_color = vec3(0.45, 0.5, 0.42);
uniform vec3 cloud_light_color : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 cloud_shadow_color : source_color = vec3(0.62, 0.68, 0.78);
// Quanto do céu fica coberto: 0 = limpo, 1 = fechado.
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.5;
uniform float cloud_softness : hint_range(0.02, 0.6) = 0.22;
// Tamanho das nuvens: maior = nuvens menores e mais numerosas.
uniform float cloud_scale = 1.6;
// Velocidade e direção do vento (no plano das nuvens, em unidades por segundo).
uniform vec2 wind = vec2(0.006, 0.002);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float sum = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		sum += amp * value_noise(p);
		p = p * 2.03 + vec2(17.0, 9.0);
		amp *= 0.5;
	}
	return sum;
}

void sky() {
	vec3 dir = EYEDIR;
	float up = clamp(dir.y, 0.0, 1.0);
	vec3 color = mix(sky_horizon_color, sky_top_color, pow(up, 0.55));
	if (dir.y < 0.0) {
		color = mix(sky_horizon_color, ground_color, smoothstep(0.0, 0.12, -dir.y));
	}
	// Sol: disco e brilho em volta, só do primeiro Directional Light.
	if (LIGHT0_ENABLED) {
		float sun = max(dot(dir, LIGHT0_DIRECTION), 0.0);
		color += LIGHT0_COLOR * LIGHT0_ENERGY * (pow(sun, 600.0) * 3.0 + pow(sun, 8.0) * 0.12);
	}
	// Nuvens só no céu visível e acima do horizonte.
	if (!AT_CUBEMAP_PASS && dir.y > 0.01) {
		vec2 plane = dir.xz / (dir.y + 0.12) * cloud_scale * 0.5 + wind * TIME;
		float density = fbm(plane);
		float threshold = 1.0 - cloud_cover;
		float cloud = smoothstep(threshold - cloud_softness, threshold + cloud_softness, density);
		// O lado de baixo é mais escuro: compara a densidade um pouco adiante, na direção do sol.
		float shade = clamp((density - fbm(plane + vec2(0.06, 0.04))) * 6.0 + 0.5, 0.0, 1.0);
		vec3 cloud_color = mix(cloud_shadow_color, cloud_light_color, shade);
		// Some perto do horizonte para não achatar a vista.
		cloud *= smoothstep(0.01, 0.22, dir.y);
		color = mix(color, cloud_color, cloud * 0.92);
	}
	COLOR = color;
}
