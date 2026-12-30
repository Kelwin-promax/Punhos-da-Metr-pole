shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;

uniform float largura = 0.0018;
uniform vec4 cor : source_color = vec4(0.08, 0.06, 0.06, 1.0);

void vertex() {
	VERTEX += NORMAL * largura;
}

void fragment() {
	ALBEDO = cor.rgb;
}
