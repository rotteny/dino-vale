shader_type spatial;
// Contorno de mira da coleta no golpe: casca por fora da malha, só a borda aparece.
// Usado como material_overlay das árvores e arbustos ao alcance do dino montado.
render_mode unshaded, cull_front;

uniform vec4 outline_color : source_color = vec4(0.25, 1.0, 0.35, 1.0);
uniform float width = 0.07;

void vertex() {
	VERTEX += NORMAL * width;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
