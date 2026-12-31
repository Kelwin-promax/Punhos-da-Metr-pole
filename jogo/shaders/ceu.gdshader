shader_type sky;

// Céu com nuvens em blocos e sol quadrado. Nada se mexe: assim o reflexo só é calculado uma vez.
uniform vec3 topo : source_color = vec3(0.12, 0.34, 0.68);
uniform vec3 horizonte : source_color = vec3(0.80, 0.83, 0.84);
uniform vec3 chao : source_color = vec3(0.42, 0.44, 0.47);
uniform vec3 nuvem : source_color = vec3(1.0, 0.98, 0.95);
uniform vec3 sol : source_color = vec3(1.0, 0.90, 0.68);
uniform float quantas = 1.0;

float acaso(vec2 p) {
	return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.55);
}

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(acaso(i), acaso(i + vec2(1.0, 0.0)), f.x), mix(acaso(i + vec2(0.0, 1.0)), acaso(i + vec2(1.0)), f.x), f.y);
}

float tem_nuvem(vec2 celula) {
	return step(0.62, ruido(celula * 0.16) * 0.72 + ruido(celula * 0.43 + 7.0) * 0.28);
}

void sky() {
	float alto = EYEDIR.y;
	vec3 c = mix(horizonte, topo, pow(clamp(alto, 0.0, 1.0), 0.48));
	c = mix(c, chao, smoothstep(0.0, -0.10, alto));
	if (!AT_CUBEMAP_PASS && alto > 0.0) {
		if (LIGHT0_ENABLED) {
			vec3 lado = normalize(cross(vec3(0.0, 1.0, 0.0), LIGHT0_DIRECTION));
			vec3 acima = cross(LIGHT0_DIRECTION, lado);
			float d = max(abs(dot(EYEDIR, lado)), abs(dot(EYEDIR, acima)));
			if (dot(EYEDIR, LIGHT0_DIRECTION) > 0.0) {
				c += sol * (0.30 * smoothstep(0.45, 0.0, d));
				c = mix(c, sol * 1.6, step(d, 0.045));
			}
		}
		// duas camadas do mesmo desenho: a de baixo faz a sombra da barriga da nuvem
		vec2 p = EYEDIR.xz / (alto + 0.10) * 13.0;
		float visivel = smoothstep(0.05, 0.22, alto) * quantas;
		float baixo = tem_nuvem(floor(p));
		float cima = tem_nuvem(floor(p * 0.955));
		c = mix(c, mix(nuvem, horizonte, 0.7) * 0.94, cima * visivel * 0.8);
		c = mix(c, nuvem * 1.12, baixo * visivel * 0.92);
	}
	COLOR = c;
}
