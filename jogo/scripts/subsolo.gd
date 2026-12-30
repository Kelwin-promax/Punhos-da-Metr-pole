class_name Subsolo
extends Node3D
## Chão que se quebra e o esgoto debaixo da cidade inteira.
## O chão é uma laje dividida em trechos de 24 m; cada buraco tira células de 1,2 m.

const CEL := 1.2
const LADO := 20                 # células por trecho
const TRECHO := CEL * LADO
const AGUA := Color(0.10, 0.24, 0.17)
const AGUA_LARGA := 12.0
const TIJOLO := Color(0.36, 0.27, 0.22)
const NADA := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)
const LAJE := 1.6                # espessura da rua
const FUNDO := -12.0             # piso do esgoto
const ALICERCE := 24.0           # bloco de concreto embaixo de cada prédio
const RAMPA := Vector3(7.2, 12.0, 24.0) # largura, descida e comprimento

const CAMADAS := 2               # quantas camadas de 1,2 m dá para cavar no piso do esgoto
const ALTO := -LAJE - FUNDO      # do piso ao teto do esgoto
const FATIAS := 8                # um alicerce tem 8 pedaços na altura
const COLUNA := 5                # pedaços por coluna de alicerce (só a coluna atingida é refeita)

static var atual: Subsolo

var furos := {}                  # Vector2i -> true
var rampas: Array = []           # topo de cada rampa
var _nx := int(ceilf((Cidade.MEIA_X * 2.0 + 8.0) / TRECHO))
var _nz := int(ceilf((Cidade.MEIA_Z * 2.0 + 8.0) / TRECHO))
var _canto := Vector2(_nx, _nz) * TRECHO * -0.5
var _imagem: Image
var _mascara: ImageTexture
var _corpos := {}                # trecho -> StaticBody3D
var _bordas := {}                # trecho -> MultiMeshInstance3D
var _cidade: Cidade
var _shader: Shader
var fossos := {}                 # Vector2i -> camadas cavadas no piso do esgoto
var alicerces: Array = []        # paredes do esgoto, uma por quarteirão
var _imagem_fundo: Image
var _mascara_fundo: ImageTexture
var _pisos := {}                 # trecho -> StaticBody3D
var _pocos := {}                 # trecho -> MultiMeshInstance3D
var _galeria: MultiMesh          # paredes, canos e lâmpadas


func _enter_tree() -> void:
	atual = self


func _exit_tree() -> void:
	if atual == self:
		atual = null


## Altura do piso embaixo deste ponto (rua ou esgoto).
static func piso(p: Vector3) -> float:
	if not atual:
		return 0.0
	if p.y < -LAJE or atual.furos.has(atual.celula(p)):
		return FUNDO - CEL * atual.fossos.get(atual.celula(p), 0)
	return 0.0


func tamanho() -> Vector2:
	return Vector2(_nx, _nz) * TRECHO


func celula(p: Vector3) -> Vector2i:
	return Vector2i(((Vector2(p.x, p.z) - _canto) / CEL).floor())


func _centro(c: Vector2i) -> Vector3:
	return Vector3(_canto.x + (c.x + 0.5) * CEL, 0, _canto.y + (c.y + 0.5) * CEL)


func montar(cidade: Cidade) -> void:
	_cidade = cidade
	_imagem = Image.create(_nx * LADO, _nz * LADO, false, Image.FORMAT_L8)
	_mascara = ImageTexture.create_from_image(_imagem)
	_imagem_fundo = Image.create(_nx * LADO, _nz * LADO, false, Image.FORMAT_L8)
	_mascara_fundo = ImageTexture.create_from_image(_imagem_fundo)
	# o mesmo desenho da cidade, com recorte onde há buraco e faixas tracejadas
	_shader = Shader.new()
	_shader.code = preload("res://shaders/toon_cidade.gdshader").code.replace("void fragment() {", """uniform sampler2D buracos : filter_nearest, repeat_disable;
uniform vec4 area;
void fragment() {
	if (texture(buracos, (mundo.xz - area.xy) / area.zw).r > 0.5) {
		discard;
	}
	if (tipo > 5.5 && tipo < 6.5 && fract((extra.z > 0.5 ? mundo.z : mundo.x) / extra.x) > extra.y) {
		discard;
	}
""")
	_rampas()
	for x in _nx:
		for z in _nz:
			_colisao(Vector2i(x, z))
			_piso_do_esgoto(Vector2i(x, z))
	_mascara.update(_imagem)
	_esgoto()


func material_do_chao(mascara: Texture2D = _mascara) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("buracos", mascara)
	m.set_shader_parameter("area", Vector4(_canto.x, _canto.y, tamanho().x, tamanho().y))
	return m


# ------------------------------------------------------------------ buracos

## Debaixo de prédio, loja e chafariz o chão é maciço.
func pode_furar(c: Vector2i) -> bool:
	var p := _centro(c)
	if absf(p.x) > Cidade.MEIA_X or absf(p.z) > Cidade.MEIA_Z:
		return false
	var l := p - Cidade.LOJA
	if (absf(l.x) < 6.0 and absf(l.z) < 5.0) or (absf(p.x) < 4.5 and absf(p.z) < 4.5):
		return false
	var col := int((p.x + Cidade.MEIA_X) / Cidade.PASSO)
	var lin := int((p.z + Cidade.MEIA_Z) / Cidade.PASSO)
	if Cidade.na_praca(col, lin):
		return true
	var d := p - Cidade.centro_quadra(col, lin)
	# até a beirada do alicerce, para quem sobe pela parede do esgoto caber no buraco
	return maxf(absf(d.x), absf(d.z)) > ALICERCE * 0.5 - CEL * 0.5


## Abre um buraco na rua; devolve quantas células saíram.
func furar(pos: Vector3, raio: float) -> int:
	var meio := celula(pos)
	var n := ceili(raio / CEL)
	var novas: Array = []
	for x in range(-n, n + 1):
		for z in range(-n, n + 1):
			var c := meio + Vector2i(x, z)
			var p := _centro(c)
			if Vector2(p.x - pos.x, p.z - pos.z).length() <= raio and not furos.has(c) and pode_furar(c):
				novas.append(c)
	if novas.is_empty():
		return 0
	var sujos := {}
	for c in novas:
		_tirar(c)
		for v in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			sujos[_trecho(c + v)] = true
	for t in sujos:
		_colisao(t)
	_mascara.update(_imagem)
	for o in get_tree().get_nodes_in_group("objetos"):
		if o.carregado_por == null and not o.voando and absf(o.global_position.y) < 0.5 and furos.has(celula(o.global_position)):
			o.quebrar(Vector3.UP)
	return novas.size()


## Refaz o chão em volta de um ponto (a cutscene precisa de um piso inteiro).
func tapar(pos: Vector3, raio: float) -> void:
	var meio := celula(pos)
	var n := ceili(raio / CEL)
	var sujos := {}
	for x in range(-n, n + 1):
		for z in range(-n, n + 1):
			var c := meio + Vector2i(x, z)
			if furos.has(c):
				furos.erase(c)
				_imagem.set_pixel(c.x, c.y, Color.BLACK)
				for v in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					sujos[_trecho(c + v)] = true
	for t in sujos:
		_colisao(t)
	_mascara.update(_imagem)


func _tirar(c: Vector2i) -> void:
	furos[c] = true
	_imagem.set_pixel(c.x, c.y, Color.WHITE)


func _trecho(c: Vector2i) -> Vector2i:
	return Vector2i(floori(float(c.x) / LADO), floori(float(c.y) / LADO))


## Refaz a colisão e as bordas de um trecho: células vizinhas viram uma caixa só.
func _colisao(t: Vector2i) -> void:
	if t.x < 0 or t.y < 0 or t.x >= _nx or t.y >= _nz:
		return
	if _corpos.has(t):
		_corpos[t].queue_free()
	if _bordas.has(t):
		_bordas[t].queue_free()
		_bordas.erase(t)
	var corpo := StaticBody3D.new()
	corpo.collision_layer = 1
	corpo.collision_mask = 0
	_corpos[t] = corpo
	var de := t * LADO
	var tem := false
	for x in LADO:
		for z in LADO:
			if furos.has(de + Vector2i(x, z)):
				tem = true
	if not tem:
		_caixa(corpo, Vector3(_canto.x + (t.x + 0.5) * TRECHO, -LAJE * 0.5, _canto.y + (t.y + 0.5) * TRECHO), Vector3(TRECHO, LAJE, TRECHO))
		add_child(corpo)
		return
	var usados := {}
	for x in LADO:
		for z in LADO:
			var c := de + Vector2i(x, z)
			if furos.has(c) or usados.has(c):
				continue
			var comp := 1
			while z + comp < LADO and not furos.has(c + Vector2i(0, comp)) and not usados.has(c + Vector2i(0, comp)):
				comp += 1
			var larg := 1
			while x + larg < LADO:
				var livre := true
				for k in comp:
					var v := c + Vector2i(larg, k)
					if furos.has(v) or usados.has(v):
						livre = false
						break
				if not livre:
					break
				larg += 1
			for i in larg:
				for k in comp:
					usados[c + Vector2i(i, k)] = true
			var a := _centro(c)
			_caixa(corpo, a + Vector3((larg - 1) * CEL * 0.5, -LAJE * 0.5, (comp - 1) * CEL * 0.5), Vector3(larg * CEL, LAJE, comp * CEL))
	add_child(corpo)
	# paredes do buraco: a espessura da rua aparece
	var cubos: Array = []
	for x in LADO:
		for z in LADO:
			var c := de + Vector2i(x, z)
			if not furos.has(c):
				continue
			for v in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if furos.has(c + v):
					continue
				var tam := Vector3(0.1 if v.x != 0 else CEL, LAJE, 0.1 if v.y != 0 else CEL)
				cubos.append([Transform3D(Basis.from_scale(tam), _centro(c) + Vector3(v.x * CEL * 0.5, -LAJE * 0.5 - 0.01, v.y * CEL * 0.5)),
					Color(0.30, 0.28, 0.26), 0.0])
	if not cubos.is_empty():
		_cidade._multimesh(cubos, false, self)
		_bordas[t] = get_child(get_child_count() - 1)


func _caixa(corpo: StaticBody3D, pos: Vector3, tam: Vector3) -> void:
	var f := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = tam
	f.shape = b
	f.position = pos
	corpo.add_child(f)


# ------------------------------------------------------------------ rampas e galerias

## Entradas do esgoto no meio das avenidas.
func _rampas() -> void:
	var cubos: Array = []
	for i in range(1, Cidade.COLUNAS):
		for j in Cidade.LINHAS:
			if (i + j) % 4 != 0 or (i == Cidade.PRACA_COL[1] and j in Cidade.PRACA_LIN):
				continue
			var x := -Cidade.MEIA_X + i * Cidade.PASSO
			var z := _canto.y + roundf((-Cidade.MEIA_Z + (j + 0.5) * Cidade.PASSO - 12.0 - _canto.y) / CEL) * CEL
			var topo := Vector3(x, 0, z)
			rampas.append(topo)
			var c0 := celula(topo + Vector3(-RAMPA.x * 0.5 + 0.1, 0, 0.1))
			for a in roundi(RAMPA.x / CEL):
				for b in 13:
					_tirar(c0 + Vector2i(a, b))
			# plano inclinado
			var corpo := StaticBody3D.new()
			corpo.collision_layer = 1
			corpo.collision_mask = 0
			var ang := atan2(RAMPA.y, RAMPA.z)
			var comp := Vector2(RAMPA.y, RAMPA.z).length()
			var giro := Basis(Vector3.RIGHT, ang)
			var pos := topo + Vector3(0, -RAMPA.y * 0.5, RAMPA.z * 0.5) - giro.y * 0.3
			_caixa(corpo, Vector3.ZERO, Vector3(RAMPA.x, 0.6, comp))
			corpo.transform = Transform3D(giro, pos)
			add_child(corpo)
			cubos.append([Transform3D(giro.scaled_local(Vector3(RAMPA.x, 0.6, comp)), pos), Color(0.45, 0.44, 0.42), 0.0])
			for k in 12: # degraus pintados
				cubos.append([Transform3D(giro.scaled_local(Vector3(RAMPA.x, 0.02, 0.25)), topo + Vector3(0, -(k + 0.5), (k + 0.5) * 2.0) + giro.y * 0.01), Color(0.80, 0.68, 0.20), 0.0])
			# muretas nos três lados
			var mureta := StaticBody3D.new()
			mureta.collision_layer = 1
			mureta.collision_mask = 0
			for m in [[Vector3(-3.8, 0.5, 7.8), Vector3(0.4, 1.0, 16.0)], [Vector3(3.8, 0.5, 7.8), Vector3(0.4, 1.0, 16.0)], [Vector3(0, 0.5, 15.8), Vector3(8.0, 1.0, 0.4)]]:
				_caixa(mureta, topo + m[0], m[1])
				cubos.append([Transform3D(Basis.from_scale(m[1]), topo + m[0]), Color(0.55, 0.53, 0.50), 0.0])
			add_child(mureta)
			for s in [-1.0, 1.0]: # luz verde marca a saída lá embaixo
				cubos.append([Transform3D(Basis.from_scale(Vector3(0.3, 4.0, 0.3)), topo + Vector3(s * 4.2, FUNDO + 2.0, RAMPA.z)), Color(0.3, 1.0, 0.45), 5.0])
			var placa := Label3D.new()
			placa.text = "ESGOTO"
			placa.font_size = 120
			placa.outline_size = 24
			placa.pixel_size = 0.008
			placa.position = topo + Vector3(0, 1.9, 15.8)
			placa.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			placa.visibility_range_end = 120.0
			placa.modulate = Color(0.5, 1.0, 0.6)
			add_child(placa)
	_cidade._multimesh(cubos, false, self)


func _esgoto() -> void:
	var t := tamanho()
	# piso e canais de água embaixo de cada rua (recortados onde alguém cavou)
	var chao: Array = [
		[Transform3D(Basis.from_scale(Vector3(t.x, 0.1, t.y)), Vector3(0, FUNDO - 0.05, 0)), Color(0.27, 0.26, 0.23), 0.0]]
	for i in Cidade.COLUNAS + 1:
		chao.append([Transform3D(Basis.from_scale(Vector3(AGUA_LARGA, 0.02, t.y)), Vector3(-Cidade.MEIA_X + i * Cidade.PASSO, FUNDO + 0.02, 0)), AGUA, 3.0])
	for j in Cidade.LINHAS + 1:
		chao.append([Transform3D(Basis.from_scale(Vector3(t.x, 0.02, AGUA_LARGA)), Vector3(0, FUNDO + 0.03, -Cidade.MEIA_Z + j * Cidade.PASSO)), AGUA, 3.0])
	_cidade._multimesh(chao, false, self)
	(get_child(get_child_count() - 1) as MultiMeshInstance3D).material_override = material_do_chao(_mascara_fundo)
	var cubos: Array = []
	var corpo := StaticBody3D.new()
	corpo.collision_layer = 1
	corpo.collision_mask = 0
	var y := (FUNDO - LAJE) * 0.5
	# paredes de fora: sem elas dava para ver o céu no fim das galerias
	for s in [-1.0, 1.0]:
		for m in [[Vector3(s * t.x * 0.5, y, 0), Vector3(0.6, ALTO, t.y)], [Vector3(0, y, s * t.y * 0.5), Vector3(t.x, ALTO, 0.6)]]:
			_caixa(corpo, m[0], m[1])
			cubos.append([Transform3D(Basis.from_scale(m[1]), m[0]), TIJOLO, 4.0])
	add_child(corpo)
	for col in Cidade.COLUNAS:
		for lin in Cidade.LINHAS:
			var c := Cidade.centro_quadra(col, lin)
			var lado := 8.0 if Cidade.na_praca(col, lin) else ALICERCE # na praça, só pilares
			var n := roundi(lado / CEL)
			var a := {"centro": c + Vector3(0, y, 0), "lado": lado, "n": n, "cel": Vector3(lado / n, ALTO / FATIAS, lado / n),
				"cheio": PackedByteArray(), "colunas": {}, "enfeites": [], "cubos": [cubos.size(), cubos.size() + 1],
				"no": _cidade._parede(c + Vector3(0, y, 0), Vector3(lado, ALTO, lado), 2, self)}
			alicerces.append(a)
			cubos.append([Transform3D(Basis.from_scale(Vector3(lado, ALTO, lado)), a.centro), TIJOLO, 4.0])
			cubos.append([Transform3D(Basis.from_scale(Vector3(lado + 0.5, 0.9, lado + 0.5)), c + Vector3(0, FUNDO + 0.45, 0)), Color(0.20, 0.24, 0.17), 0.0])
			for v in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
				var ao_lado: Vector3 = v.cross(Vector3.UP).abs()
				# canos ao longo das paredes e lâmpadas
				for e in [[Vector3.ONE * 0.7 + ao_lado * (lado + 1.5), c + v * (lado * 0.5 + 0.4) + Vector3.UP * (FUNDO + 7.6), Color(0.42, 0.24, 0.14), 0.0],
						[Vector3.ONE * 0.35 + ao_lado * 2.4, c + v * (lado * 0.5 + 0.1) + Vector3.UP * (FUNDO + 5.2), Color(1.0, 0.80, 0.45), 5.0]]:
					a.enfeites.append([cubos.size(), AABB(e[1] - e[0] * 0.5, e[0])])
					cubos.append([Transform3D(Basis.from_scale(e[0]), e[1]), e[2], e[3]])
	_galeria = _cidade._multimesh(cubos, false, self)


# ------------------------------------------------------------------ destruição do esgoto

## Golpe em área contra as paredes do esgoto; mesmas regras dos prédios. Devolve true se encostou em parede.
func atingir(pos: Vector3, raio: float, dano: float, forca: int, dir: Vector3, por: Node, minimo: float) -> bool:
	for a in alicerces:
		var d: Vector3 = pos - a.centro
		if maxf(absf(d.x), absf(d.z)) > a.lado * 0.5 + raio + 1.0:
			continue
		var contato := _pedaco_perto(a, pos, raio + 0.5)
		if contato == Vector3.INF:
			continue
		if forca < Cidade.FORCA_PAREDE:
			return true
		var buraco := maxf(Cidade.raio_do_buraco(forca, Cidade.FORCA_PAREDE, dano), minimo)
		if minimo > 0.0:
			contato = pos
		var tirados := _escavar(a, contato, buraco)
		if tirados > 0:
			Fx.detritos(contato, TIJOLO, mini(6 + tirados, 26), 0.13, -dir * 3.0 + Vector3.UP, minf(buraco * 0.6, 2.5))
			Fx.tocar("quebra", contato, 0.6)
			Fx.tremer(minf(0.1 + tirados * 0.01, 0.5))
			_cidade.destruiu.emit(1, por)
			_conferir_alicerce(a, dir, por)
		return true
	return false


func _indice(a: Dictionary, c: Vector3i) -> int:
	return c.x + a.n * (c.y + FATIAS * c.z)


func _canto_de(a: Dictionary) -> Vector3:
	return a.centro - Vector3(a.lado, ALTO, a.lado) * 0.5


## Ponto da parede que ainda existe mais perto do golpe (INF se não alcança).
func _pedaco_perto(a: Dictionary, pos: Vector3, limite: float) -> Vector3:
	var meio := Vector3(a.lado, ALTO, a.lado) * 0.5
	var borda: Vector3 = a.centro + (pos - a.centro).clamp(-meio, meio)
	if a.cheio.is_empty():
		return borda if borda.distance_to(pos) <= limite else Vector3.INF
	var melhor := Vector3.INF
	var menor := limite + 0.6 # mede até o centro do pedaço
	for c in _pedacos_em(a, pos, menor):
		var p: Vector3 = _canto_de(a) + (Vector3(c) + Vector3.ONE * 0.5) * a.cel
		var dist := p.distance_to(pos)
		if dist <= menor and a.cheio[_indice(a, c)]:
			menor = dist
			melhor = p
	return melhor


func _pedacos_em(a: Dictionary, pos: Vector3, raio: float) -> Array:
	var ultimo := Vector3i(a.n - 1, FATIAS - 1, a.n - 1)
	var de := Vector3i(((pos - Vector3.ONE * raio - _canto_de(a)) / a.cel).floor()).clamp(Vector3i.ZERO, ultimo)
	var ate := Vector3i(((pos + Vector3.ONE * raio - _canto_de(a)) / a.cel).floor()).clamp(Vector3i.ZERO, ultimo)
	var lista: Array = []
	for x in range(de.x, ate.x + 1):
		for y in range(de.y, ate.y + 1):
			for z in range(de.z, ate.z + 1):
				lista.append(Vector3i(x, y, z))
	return lista


func _escavar(a: Dictionary, contato: Vector3, buraco: float) -> int:
	var sujas := {}
	if a.cheio.is_empty(): # primeira batida: o bloco único vira colunas que se quebram separadas
		a.cheio.resize(a.n * a.n * FATIAS)
		a.cheio.fill(1)
		a.no.queue_free()
		a.no = null
		for i in a.cubos:
			_galeria.set_instance_transform(i, NADA)
		for x in ceili(float(a.n) / COLUNA):
			for z in ceili(float(a.n) / COLUNA):
				sujas[Vector2i(x, z)] = true
	var tirados := 0
	for c in _pedacos_em(a, contato, buraco):
		var i := _indice(a, c)
		var p: Vector3 = _canto_de(a) + (Vector3(c) + Vector3.ONE * 0.5) * a.cel
		if a.cheio[i] and p.distance_to(contato) <= buraco:
			a.cheio[i] = 0
			tirados += 1
			sujas[Vector2i(floori(c.x / float(COLUNA)), floori(c.z / float(COLUNA)))] = true
	for col in sujas:
		_refazer_coluna(a, col)
	for e in a.enfeites.duplicate(): # canos e lâmpadas presos ali caem junto
		var perto: Vector3 = contato.clamp(e[1].position, e[1].end)
		if tirados > 0 and perto.distance_to(contato) < buraco + 0.3:
			_galeria.set_instance_transform(e[0], NADA)
			a.enfeites.erase(e)
	return tirados


func _refazer_coluna(a: Dictionary, col: Vector2i) -> void:
	for no in a.colunas.get(col, []):
		no.queue_free()
	a.colunas[col] = []
	var de := Vector3i(col.x * COLUNA, 0, col.y * COLUNA)
	var ate := Vector3i(mini(de.x + COLUNA, a.n), FATIAS, mini(de.z + COLUNA, a.n))
	var caixas := _juntar(a.cheio, Vector3i(a.n, FATIAS, a.n), de, ate)
	if caixas.is_empty():
		return
	var corpo := StaticBody3D.new()
	corpo.collision_layer = 2
	corpo.collision_mask = 0
	var cubos: Array = []
	for c in caixas:
		var tam: Vector3 = Vector3(c[1]) * a.cel
		var pos: Vector3 = _canto_de(a) + Vector3(c[0]) * a.cel + tam * 0.5
		_caixa(corpo, pos, tam)
		cubos.append([Transform3D(Basis.from_scale(tam), pos), TIJOLO, 4.0])
	add_child(corpo)
	_cidade._multimesh(cubos, false, self)
	a.colunas[col] = [corpo, get_child(get_child_count() - 1)]


## Junta pedaços vizinhos em caixas grandes: menos colisão e menos desenho.
static func _juntar(cheio: PackedByteArray, dim: Vector3i, de: Vector3i, ate: Vector3i) -> Array:
	var resta := cheio.duplicate()
	var caixas: Array = []
	for y in range(de.y, ate.y):
		for x in range(de.x, ate.x):
			for z in range(de.z, ate.z):
				if not resta[x + dim.x * (y + dim.y * z)]:
					continue
				var t := Vector3i.ONE
				while z + t.z < ate.z and _tudo(resta, dim, Vector3i(x, y, z + t.z), Vector3i(1, 1, 1)):
					t.z += 1
				while x + t.x < ate.x and _tudo(resta, dim, Vector3i(x + t.x, y, z), Vector3i(1, 1, t.z)):
					t.x += 1
				while y + t.y < ate.y and _tudo(resta, dim, Vector3i(x, y + t.y, z), Vector3i(t.x, 1, t.z)):
					t.y += 1
				for i in t.x:
					for j in t.y:
						for k in t.z:
							resta[x + i + dim.x * (y + j + dim.y * (z + k))] = 0
				caixas.append([Vector3i(x, y, z), t])
	return caixas


static func _tudo(cheio: PackedByteArray, dim: Vector3i, de: Vector3i, t: Vector3i) -> bool:
	for i in t.x:
		for k in t.z:
			if not cheio[de.x + i + dim.x * (de.y + dim.y * (de.z + k))]:
				return false
	return true


## Prédio sem alicerce (alguma camada com menos de 45%) desaba lá em cima.
func _conferir_alicerce(a: Dictionary, dir: Vector3, por: Node) -> void:
	var fraco := false
	var falta := Vector3.ZERO
	for y in FATIAS:
		var tem := 0
		var lado := Vector3.ZERO
		for x in a.n:
			for z in a.n:
				if a.cheio[_indice(a, Vector3i(x, y, z))]:
					tem += 1
				else:
					lado += Vector3(x - a.n * 0.5 + 0.5, 0, z - a.n * 0.5 + 0.5)
		if tem < a.n * a.n * 0.45:
			fraco = true
			falta = lado
	if not fraco or Desabamento.ativos >= Desabamento.MAXIMO:
		return
	for p in _cidade.predios:
		if not p.raiz and p.andares > 1 and Vector2(p.pos.x - a.centro.x, p.pos.z - a.centro.z).length() < 1.0:
			Fx.tremer(1.0)
			Fx.tocar("forte", a.centro, 0.35)
			_cidade._desabar(p, 0, falta if falta.length() > 0.5 else dir, por)
			return


## No piso do esgoto a cratera tem degraus, para dar para sair dela.
func cavar(pos: Vector3, raio: float) -> int:
	var meio := celula(pos)
	var n := ceili(raio / CEL)
	var sujos := {}
	var tirados := 0
	for x in range(-n, n + 1):
		for z in range(-n, n + 1):
			var c := meio + Vector2i(x, z)
			var p := _centro(c)
			var dist := Vector2(p.x - pos.x, p.z - pos.z).length()
			var fundo := CAMADAS if dist < raio * 0.5 and raio >= 3.0 else 1
			if dist > raio or fossos.get(c, 0) >= fundo or not pode_cavar(c):
				continue
			fossos[c] = fundo
			tirados += 1
			_imagem_fundo.set_pixel(c.x, c.y, Color.WHITE)
			sujos[_trecho(c)] = true
	if tirados == 0:
		return 0
	for t in sujos:
		_piso_do_esgoto(t)
	_mascara_fundo.update(_imagem_fundo)
	return tirados


func pode_cavar(c: Vector2i) -> bool:
	var p := _centro(c)
	if absf(p.x) > Cidade.MEIA_X or absf(p.z) > Cidade.MEIA_Z:
		return false
	for r in rampas:
		if absf(p.x - r.x) < RAMPA.x * 0.5 + 1.0 and p.z > r.z and p.z < r.z + RAMPA.z + 2.0:
			return false
	var col := int((p.x + Cidade.MEIA_X) / Cidade.PASSO)
	var lin := int((p.z + Cidade.MEIA_Z) / Cidade.PASSO)
	var d := p - Cidade.centro_quadra(col, lin)
	return maxf(absf(d.x), absf(d.z)) > (4.0 if Cidade.na_praca(col, lin) else ALICERCE * 0.5) + CEL * 0.5


func _piso_do_esgoto(t: Vector2i) -> void:
	if _pisos.has(t):
		_pisos[t].queue_free()
	if _pocos.has(t):
		_pocos[t].queue_free()
	var corpo := StaticBody3D.new()
	corpo.collision_layer = 1
	corpo.collision_mask = 0
	_pisos[t] = corpo
	var de := t * LADO
	var base := Vector3(_canto.x + t.x * TRECHO, FUNDO - CAMADAS * CEL, _canto.y + t.y * TRECHO)
	var cheio := PackedByteArray()
	cheio.resize(LADO * LADO * CAMADAS)
	cheio.fill(1)
	var cavado := false
	var cubos: Array = []
	for x in LADO if not fossos.is_empty() else 0:
		for z in LADO:
			var c := de + Vector2i(x, z)
			var f: int = fossos.get(c, 0)
			for k in f:
				cavado = true
				cheio[x + LADO * (CAMADAS - 1 - k + CAMADAS * z)] = 0
			if f > 0: # nos canais, a água escorre para dentro da cratera
				var p := _centro(c)
				var ax := absf(fposmod(p.x + Cidade.MEIA_X + Cidade.PASSO * 0.5, Cidade.PASSO) - Cidade.PASSO * 0.5)
				var az := absf(fposmod(p.z + Cidade.MEIA_Z + Cidade.PASSO * 0.5, Cidade.PASSO) - Cidade.PASSO * 0.5)
				if minf(ax, az) < AGUA_LARGA * 0.5:
					cubos.append([Transform3D(Basis.from_scale(Vector3(CEL, 0.02, CEL)), p + Vector3.UP * (FUNDO - f * CEL + 0.02)), AGUA, 3.0])
	var meio := Vector3(TRECHO * 0.5, 0, TRECHO * 0.5)
	if not cavado:
		_caixa(corpo, base + meio + Vector3.UP * (CAMADAS * CEL - 1.0) * 0.5, Vector3(TRECHO, CAMADAS * CEL + 1.0, TRECHO))
		add_child(corpo)
		return
	_caixa(corpo, base + meio + Vector3.DOWN * 0.5, Vector3(TRECHO, 1.0, TRECHO))
	cubos.append([Transform3D(Basis.from_scale(Vector3(TRECHO, 1.0, TRECHO)), base + meio + Vector3.DOWN * 0.515), Color(0.21, 0.17, 0.13), 0.0])
	for c in _juntar(cheio, Vector3i(LADO, CAMADAS, LADO), Vector3i.ZERO, Vector3i(LADO, CAMADAS, LADO)):
		var tam: Vector3 = Vector3(c[1]) * CEL
		var pos: Vector3 = base + Vector3(c[0]) * CEL + tam * 0.5
		_caixa(corpo, pos, tam)
		# um dedo abaixo do piso inteiro, que continua desenhado por cima
		cubos.append([Transform3D(Basis.from_scale(tam), pos + Vector3.DOWN * 0.015), Color(0.31, 0.28, 0.23), 0.0])
	add_child(corpo)
	_cidade._multimesh(cubos, false, self)
	_pocos[t] = get_child(get_child_count() - 1)


## Uppercut lá embaixo: a pressão do soco sobe e rompe o teto. Devolve true se dá para passar por ali.
func romper_teto(pos: Vector3, raio: float) -> bool:
	var n := furar(pos, raio)
	if n > 0:
		var teto := Vector3(pos.x, -LAJE - 0.3, pos.z)
		Fx.detritos(teto, Color(0.35, 0.34, 0.33), mini(14 + n, 30), 0.16, Vector3.DOWN * 2.0, raio * 0.7)
		Fx.poeira(teto, raio * 1.6)
		Fx.onda(Vector3(pos.x, 0.1, pos.z), raio * 1.4, Color(1, 1, 1, 0.8))
		Fx.faisca(teto, Color(1.0, 0.6, 0.2), 2.4, "CRASH!")
		Fx.tocar("quebra", teto, 0.45)
		Fx.tremer(0.8)
	return furos.has(celula(pos))


func rampa_perto(p: Vector3) -> Vector3:
	var melhor := Vector3.INF
	for r in rampas:
		var pe: Vector3 = r + Vector3(0, FUNDO, RAMPA.z)
		if pe.distance_squared_to(p) < melhor.distance_squared_to(p):
			melhor = pe
	return melhor
