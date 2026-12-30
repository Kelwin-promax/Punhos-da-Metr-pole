shader_type canvas_item;

uniform sampler2D tela : hint_screen_texture, filter_linear;
uniform float quadro = 0.0;   // 0 = nada, 1 = preto no branco, 2 = negativo
uniform float linhas = 0.0;
uniform vec2 centro = vec2(0.5);

float sorteio(float n) {
	return fract(sin(n * 91.7) * 43758.5);
}

void fragment() {
	vec3 cor = texture(tela, SCREEN_UV).rgb;
	if (quadro > 0.5) {
		float luz = step(0.42, dot(cor, vec3(0.3, 0.59, 0.11)));
		cor = quadro > 1.5 ? mix(vec3(1.0), vec3(0.08, 0.02, 0.12), luz) : mix(vec3(0.06, 0.02, 0.05), vec3(1.0, 0.96, 0.9), luz);
	}
	if (linhas > 0.0) {
		vec2 d = UV - (quadro > 0.5 ? centro : vec2(0.5));
		float fatia = floor((atan(d.y, d.x) + 3.14159) * 28.0) + floor(TIME * 24.0) * 13.0;
		float risco = step(0.80, sorteio(fatia)) * smoothstep(0.28, 0.65, length(d) + sorteio(fatia + 3.0) * 0.18);
		cor = mix(cor, quadro > 1.5 ? vec3(0.05) : vec3(1.0), risco * min(linhas, 1.0) * 0.85);
	}
	COLOR = vec4(cor, 1.0);
}
