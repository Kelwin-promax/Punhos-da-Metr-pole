shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Material realista (o nome do arquivo ficou da época do visual de desenho).
uniform vec4 cor : source_color = vec4(1.0);
uniform sampler2D textura : source_color, hint_default_white;
uniform float flash = 0.0;

varying vec3 ponto;

float grao(vec3 p) {
	return fract(sin(dot(floor(p), vec3(12.99, 78.23, 37.72))) * 43758.55);
}

void vertex() {
	ponto = VERTEX;
}

void fragment() {
	vec3 base = cor.rgb * texture(textura, UV).rgb * COLOR.rgb; // COLOR: sombra dos vincos (branco se não houver)
	base *= 0.98 + 0.04 * grao(ponto * 140.0); // poros da pele, trama do tecido
	ALBEDO = mix(base, vec3(1.0), flash);
	EMISSION = vec3(flash);
	ROUGHNESS = 0.68;
	SPECULAR = 0.35;
}
