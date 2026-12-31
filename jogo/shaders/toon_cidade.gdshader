shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Desenha cubos em lote. INSTANCE_CUSTOM.x: 0 = liso, 1 = andar com janelas, 2 = vitrine
// 3 = água do esgoto, 4 = parede de tijolo, 5 = lâmpada, 6 = faixa tracejada, 7 = piso de placas (y = tamanho),
// 8 = metal alienígena, 9 = asfalto (+10 = pedaço de um bloco quebrado).
// Prédios têm quatro fachadas: 0 = tijolo, 1 = vidro, 2 = concreto com janelas em fita, 3 = clássica.
varying vec2 face;
varying float tipo;
varying float lateral;
varying float interno;
varying vec3 mundo;
varying vec3 extra;
varying float estilo;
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
	estilo = INSTANCE_CUSTOM.y;
	// pedaço de um bloco quebrado: continua o desenho das janelas do bloco inteiro
	if (tipo > 9.0) {
		tipo -= 10.0;
		float coluna = mod(INSTANCE_CUSTOM.y, 8.0);
		float fundo = floor(INSTANCE_CUSTOM.y / 8.0);
		face = (face + vec2(abs(NORMAL.x) > 0.5 ? fundo : coluna, INSTANCE_CUSTOM.z)) * vec2(1.0 / 8.0, 1.0 / 6.0);
		estilo = floor(INSTANCE_CUSTOM.w / 16.0);
		int mascara = int(mod(INSTANCE_CUSTOM.w, 16.0) + 0.5);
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
	} else if (tipo > 6.5 && tipo < 7.5) {
		// placas de piso: cada uma com seu tom, e a junta mais escura
		vec2 g = mundo.xz / extra.x;
		vec2 dentro = fract(g);
		vec2 junta = min(dentro, 1.0 - dentro) * extra.x;
		base *= 0.90 + 0.16 * acaso(floor(g));
		base *= mix(0.62, 1.0, smoothstep(0.015, 0.045, min(junta.x, junta.y)));
		aspereza = 0.85;
	} else if (tipo > 8.5) {
		// asfalto: remendos, desgaste e brita
		float gasto = ruido(plano * 0.09);
		base *= 0.80 + 0.45 * gasto;
		base *= mix(0.80, 1.0, step(0.13, acaso(floor(plano / vec2(5.0, 3.5)) + 3.0)));
		base += (acaso(floor(plano * 14.0)) - 0.5) * 0.012;
		aspereza = mix(0.95, 0.72, gasto);
	} else if (tipo < 0.5 && extra.y > 0.5) {
		// prédio distante: só o desenho das janelas
		if (lateral > 0.5) {
			vec2 j = fract(plano / vec2(4.8, 5.6));
			base *= (j.x > 0.2 && j.x < 0.8 && j.y > 0.25 && j.y < 0.8) ? 0.42 : 1.0;
		}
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
		float funda = 1.0;  // sombra que a parede faz dentro do vão da janela
		float coluna = face.x * 4.0;
		float col = fract(coluna);
		if (tipo < 1.5) {
			if (estilo < 0.5) {
				// tijolos, com argamassa
				float fiada = floor(mundo.y * 9.0);
				float junta = step(0.86, fract(mundo.y * 9.0)) + step(0.94, fract(plano.x * 3.5 + mod(fiada, 2.0) * 0.5));
				base *= 0.88 + 0.24 * acaso(vec2(fiada, floor(plano.x * 3.5 + mod(fiada, 2.0) * 0.5)));
				base = mix(base, vec3(0.52, 0.48, 0.44), min(junta, 1.0) * 0.35);
				if (col > 0.2 && col < 0.8 && face.y > 0.24 && face.y < 0.82) {
					vidro = true;
					funda = smoothstep(0.82, 0.72, face.y) * smoothstep(0.2, 0.27, col);
					if (col < 0.23 || col > 0.77 || abs(col - 0.5) < 0.015 || face.y > 0.80 || face.y < 0.26 || abs(face.y - 0.54) < 0.008) {
						base = vec3(0.70, 0.68, 0.63) * (0.45 + 0.55 * funda);
						vidro = false;
					}
				} else if (col > 0.14 && col < 0.86 && ((face.y > 0.17 && face.y <= 0.24) || (face.y >= 0.82 && face.y < 0.88))) {
					base = mix(base, vec3(0.74, 0.71, 0.65), 0.8);
				} else if (col > 0.16 && col < 0.84 && face.y > 0.11 && face.y < 0.17) {
					base *= 0.72; // sombra do peitoril
				}
			} else if (estilo < 1.5) {
				// cortina de vidro com montantes
				vidro = true;
				if (face.y < 0.20) {
					vidro = false;
					base = COLOR.rgb * (0.55 + 0.25 * face.y / 0.20);
					aspereza = 0.4;
				}
				if (col < 0.035 || col > 0.965 || abs(face.y - 0.20) < 0.012 || abs(face.y - 0.62) < 0.006) {
					vidro = false;
					base = mix(COLOR.rgb, vec3(0.62, 0.64, 0.66), 0.45) * (col < 0.0 ? 0.7 : 1.0);
					aspereza = 0.35;
					metal = 0.4;
				}
				funda = 0.85 + 0.15 * smoothstep(0.035, 0.12, col);
			} else if (estilo < 2.5) {
				// concreto em faixas, janelas corridas
				if (face.y > 0.32 && face.y < 0.78) {
					vidro = true;
					funda = smoothstep(0.78, 0.66, face.y);
					if (abs(fract(coluna * 1.5) - 0.5) < 0.035) {
						vidro = false;
						base = vec3(0.15, 0.16, 0.17);
					}
				} else {
					float forma_ = step(0.97, fract(face.x * 2.0)) + step(0.96, fract(face.y * 1.0 + 0.06));
					base *= 1.0 - 0.28 * min(forma_, 1.0);
					base *= face.y > 0.24 && face.y < 0.32 ? 1.12 : 1.0;
				}
			} else {
				// clássica: pilastras claras, janelas altas e cornija em cada andar
				float pil = min(col, 1.0 - col);
				if (pil < 0.15) {
					base = mix(base, vec3(0.80, 0.76, 0.68), 0.5) * (abs(pil - 0.07) < 0.012 ? 0.80 : 1.0);
				} else if (pil < 0.19) {
					base *= 0.66;
				} else if (face.y > 0.14 && face.y < 0.84) {
					vidro = true;
					funda = smoothstep(0.84, 0.72, face.y) * smoothstep(0.19, 0.27, col);
					if (pil < 0.225 || abs(col - 0.5) < 0.013 || abs(face.y - 0.62) < 0.009 || face.y < 0.16) {
						vidro = false;
						base = vec3(0.20, 0.22, 0.21);
					}
				}
				if (face.y > 0.89) {
					base = mix(base, vec3(0.82, 0.78, 0.70), 0.6) * (face.y > 0.965 ? 1.0 : 0.82);
				} else if (face.y > 0.85) {
					base *= 0.65;
				}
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
			// reflexo de céu mais claro em cima, com faixas inclinadas; metade das salas tem persiana
			float brilho = ruido(vec2(plano.x * 0.25 + mundo.y * 0.18, mundo.y * 0.05));
			base = mix(vec3(0.035, 0.065, 0.095), vec3(0.20, 0.31, 0.42), brilho * 0.75 + face.y * 0.2);
			float persiana = acaso(floor(vec2(plano.x / 2.4, mundo.y / 5.6)) + 11.0);
			if (tipo < 1.5 && persiana > 0.55 && face.y > 0.95 - persiana * 0.5) {
				base = vec3(0.50, 0.47, 0.41) * (0.80 + 0.20 * step(0.35, fract(face.y * 48.0)));
			}
			base *= 0.42 + 0.58 * funda;
			aspereza = 0.12;
			metal = 0.65;
			if (sala > 0.86) {
				EMISSION = (tipo > 1.5 ? vec3(0.42, 0.30, 0.15) : vec3(0.30, 0.21, 0.10)) * funda; // luz acesa lá dentro
				metal = 0.0;
			}
		}
		if (face.y > 0.95 && estilo < 2.5) {
			base *= 0.7;
		}
		base *= 0.62 + 0.38 * smoothstep(0.0, 9.0, mundo.y); // rente à rua chega menos luz
	}
	ALBEDO = base;
	ROUGHNESS = aspereza;
	METALLIC = metal;
}
