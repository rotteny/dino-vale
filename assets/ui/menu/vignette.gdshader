shader_type canvas_item;
// Vinheta da arte-chave: bordas escuras, mais um degradê na esquerda (atrás
// dos botões) ou embaixo (tela estreita).

uniform vec4 tint : source_color = vec4(0.039, 0.071, 0.055, 1.0);
uniform float edge_strength : hint_range(0.0, 1.0) = 0.55;
uniform float left_strength : hint_range(0.0, 1.0) = 0.55;
uniform float left_extent : hint_range(0.01, 1.0) = 0.32;
uniform float bottom_strength : hint_range(0.0, 1.0) = 0.0;
uniform float bottom_extent : hint_range(0.01, 1.0) = 0.45;

void fragment() {
	float d = distance(UV, vec2(0.5)) * 1.4142;
	float radial = smoothstep(0.45, 1.0, d) * edge_strength;
	float left = (1.0 - smoothstep(0.0, left_extent, UV.x)) * left_strength;
	float bottom = smoothstep(1.0 - bottom_extent, 1.0, UV.y) * bottom_strength;
	float a = 1.0 - (1.0 - radial) * (1.0 - left) * (1.0 - bottom);
	COLOR = vec4(tint.rgb, a);
}
