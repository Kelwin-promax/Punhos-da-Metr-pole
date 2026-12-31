shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Personagens e objetos: a cor de cada peça vem pintada nos vértices.
uniform vec4 cor : source_color = vec4(1.0);
uniform sampler2D textura : source_color, hint_default_white;
uniform float flash = 0.0;
uniform float contraste = 1.0; // objetos usam cores mais fundas que os personagens

varying vec3 ponto;

float grao(vec3 p) {
	return fract(sin(dot(floor(p), vec3(12.99, 78.23, 37.72))) * 43758.55);
}

void vertex() {
	ponto = VERTEX;
	COLOR.rgb = pow(COLOR.rgb, vec3(contraste));
}

void fragment() {
	vec3 base = cor.rgb * texture(textura, UV).rgb * COLOR.rgb;
	base *= 0.97 + 0.06 * grao(ponto * 120.0); // poros da pele, trama do tecido
	// o que olha para baixo recebe menos luz do céu; a beirada pega um fio de luz que separa do fundo
	float cima = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	base *= 0.86 + 0.14 * smoothstep(-0.8, 0.4, cima);
	float beira = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	beira *= beira * beira * smoothstep(-0.4, 0.7, cima);
	ALBEDO = mix(base, vec3(1.0), flash);
	EMISSION = vec3(flash) + (base * 0.7 + 0.03) * beira * 0.55;
	ROUGHNESS = 0.62;
	SPECULAR = 0.4;
}
