shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Desenha cubos em lote. INSTANCE_CUSTOM.x: 0 = liso, 1 = andar com janelas, 2 = vitrine
// 3 = água do esgoto, 4 = parede de tijolo, 5 = lâmpada, 6 = faixa tracejada, 8 = metal alienígena
// (+10 = pedaço de um bloco quebrado).
varying vec2 face;
varying float tipo;
varying float lateral;
varying float interno;
varying vec3 mundo;
varying vec3 extra;
uniform mat4 para_local = mat4(1.0); // prédio caído: textura presa à parede

float acaso(vec2 p) {
	return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.55);
}

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(acaso(i), acaso(i + vec2(1.0, 0.0)), f.x), mix(acaso(i + vec2(0.0, 1.0)), acaso(i + vec2(1.0)), f.x), f.y);
}

void vertex() {
	tipo = INSTANCE_CUSTOM.x;
	lateral = 1.0 - step(0.5, abs(NORMAL.y));
	face = vec2(abs(NORMAL.x) > 0.5 ? VERTEX.z : VERTEX.x, VERTEX.y) + 0.5;
	mundo = (para_local * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	interno = 0.0;
	extra = INSTANCE_CUSTOM.yzw;
	// pedaço de um bloco quebrado: continua o desenho das janelas do bloco inteiro
	if (tipo > 9.0) {
		tipo -= 10.0;
		float coluna = mod(INSTANCE_CUSTOM.y, 8.0);
		float fundo = floor(INSTANCE_CUSTOM.y / 8.0);
		face = (face + vec2(abs(NORMAL.x) > 0.5 ? fundo : coluna, INSTANCE_CUSTOM.z)) * vec2(1.0 / 8.0, 1.0 / 6.0);
		int mascara = int(INSTANCE_CUSTOM.w + 0.5);
		int lado = NORMAL.x < -0.5 ? 1 : NORMAL.x > 0.5 ? 2 : NORMAL.z < -0.5 ? 4 : 8;
		if (lateral < 0.5 || (mascara & lado) == 0) {
			interno = 1.0;
		}
	}
}

void fragment() {
	// horizontal ao longo da parede, em metros
	vec2 plano = lateral > 0.5 ? vec2(mundo.x + mundo.z, mundo.y) : mundo.xz;
	vec3 base = COLOR.rgb;
	float aspereza = 0.92;
	float metal = 0.0;
	// manchas e granulado: asfalto, concreto, reboco
	base *= 0.84 + 0.22 * ruido(plano * 0.6) + 0.10 * (ruido(plano * 9.0) - 0.5);
	if (interno > 0.5) {
		base = vec3(0.34, 0.32, 0.30) * (0.7 + 0.6 * ruido(plano * 5.0));
	} else if (tipo > 7.5 && tipo < 8.5) {
		vec2 borda = min(face, 1.0 - face);
		base = COLOR.rgb * (min(borda.x, borda.y) < 0.03 ? 0.55 : 1.0);
		aspereza = 0.5;
		metal = 0.3;
	} else if (tipo > 4.5 && tipo < 5.5) {
		base = COLOR.rgb;
		EMISSION = COLOR.rgb * 1.6;
	} else if (tipo > 2.5 && tipo < 3.5) {
		base = COLOR.rgb * (0.7 + 0.8 * ruido(plano * 0.8 + vec2(TIME * 0.5, TIME * 0.3)));
		aspereza = 0.8;
	} else if (tipo > 3.5 && tipo < 4.5) {
		float fiada = floor(mundo.y * 2.5);
		float junta = step(0.9, fract(mundo.y * 2.5)) + step(0.95, fract(plano.x * 1.2 + mod(fiada, 2.0) * 0.5));
		base = mix(base, vec3(0.16, 0.15, 0.13), min(junta, 1.0) * 0.8);
	} else if (tipo > 0.5 && tipo < 2.5 && lateral > 0.5) {
		bool vidro = false;
		if (tipo < 1.5) {
			// tijolos, com argamassa
			float fiada = floor(mundo.y * 9.0);
			float junta = step(0.86, fract(mundo.y * 9.0)) + step(0.94, fract(plano.x * 3.5 + mod(fiada, 2.0) * 0.5));
			base = mix(base, vec3(0.55, 0.52, 0.48), min(junta, 1.0) * 0.35);
			float col = fract(face.x * 4.0);
			if (col > 0.2 && col < 0.8 && face.y > 0.24 && face.y < 0.82) {
				vidro = true;
				// caixilho
				if (col < 0.23 || col > 0.77 || abs(col - 0.5) < 0.015 || face.y > 0.80 || face.y < 0.26) {
					base = vec3(0.16, 0.16, 0.17);
					vidro = false;
				}
			} else if (col > 0.14 && col < 0.86 && face.y > 0.17 && face.y <= 0.24) {
				base = mix(base, vec3(0.78, 0.76, 0.72), 0.7);
			}
		} else if (face.x > 0.07 && face.x < 0.93 && face.y < 0.72) {
			// travessa na altura de uma porta (2,4 m): dá a escala de uma pessoa
			vidro = fract(face.x * 4.0) > 0.03 && face.y < 0.70 && abs(face.y - 0.44) > 0.008;
			if (!vidro) {
				base = vec3(0.14, 0.14, 0.15);
			}
		} else if (face.y > 0.78 && face.y < 0.92) {
			base *= 0.5;
		}
		if (vidro) {
			float sala = acaso(floor(vec2(plano.x / 2.4, mundo.y / 5.6)));
			base = mix(vec3(0.07, 0.10, 0.13), vec3(0.26, 0.33, 0.40), ruido(plano * 0.35));
			aspereza = 0.12;
			metal = 0.65;
			if (sala > 0.86) {
				EMISSION = vec3(0.45, 0.34, 0.18); // luz acesa lá dentro
				metal = 0.0;
			}
		}
		if (face.y > 0.95) {
			base *= 0.7;
		}
	}
	ALBEDO = base;
	ROUGHNESS = aspereza;
	METALLIC = metal;
}
