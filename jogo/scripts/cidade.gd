class_name Cidade
extends Node3D
## Cidade em quadriculado no estilo de Nova York: 80 prédios, avenidas, ruas e praça central.

const PASSO := 73.2          # distância entre os centros dos quarteirões
const COLUNAS := 14
const LINHAS := 6
const PRACA_COL := [6, 7]    # quarteirões ocupados pela praça (2 x 2): 14 x 6 - 4 = 80 prédios
const PRACA_LIN := [2, 3]
const CALCADA := 34.8        # quarteirão com calçada; o resto do passo (38,4 m) é pista
const BLOCO := 9.6           # cada andar tem 2 x 2 blocos de 9,6 m
const ANDAR := 5.6           # três vezes a altura de uma pessoa: a cidade é imponente perto do jogador
const GRADE := Vector3i(8, 6, 8) # pedaços em que cada bloco se quebra
const APOIO := 2.0           # quanto a base precisa passar do centro do prédio para ele não tombar
const PEDACOS := GRADE.x * GRADE.y * GRADE.z
const ANDAR_ALTO := 8        # daqui para cima a colisão é uma caixa só, até alguém bater lá
const FORCA_PAREDE := 7
const FORCA_VITRINE := 4
const MEIA_X := PASSO * COLUNAS * 0.5
const MEIA_Z := PASSO * LINHAS * 0.5
const LOJA := Vector3(0, 0, -30)
const PILAR := Vector3(0, 0, -33.6)  # nos fundos da ruína
const PILAR_TAM := Vector3(2.4, 12.0, 2.4)
const TREINO_PILAR := 3.0            # rende mais que qualquer outro alvo
const PORTA_LOJA := Vector3(0, 0, -26.5)

signal destruiu(pontos: int, por: Node)

var predios: Array = []
var subsolo: Subsolo
var _chao_cubos: Array = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group("cidade")
	_rng.seed = 1977 # a cidade é sempre a mesma
	subsolo = Subsolo.new()
	add_child(subsolo)
	subsolo.montar(self)
	_ruas()
	_predios()
	_praca()
	_mobiliario()
	_loja()
	_multimesh(_chao_cubos)
	(get_child(get_child_count() - 1) as MultiMeshInstance3D).material_override = subsolo.material_do_chao()
	_limites()


static func na_praca(col: int, lin: int) -> bool:
	return col >= PRACA_COL[0] and col <= PRACA_COL[1] and lin >= PRACA_LIN[0] and lin <= PRACA_LIN[1]


static func centro_quadra(col: int, lin: int) -> Vector3:
	return Vector3((col - (COLUNAS - 1) * 0.5) * PASSO, 0, (lin - (LINHAS - 1) * 0.5) * PASSO)


## Acrescenta um cubo ao lote do chão (tudo desenhado em uma única chamada).
func _placa(pos: Vector3, tam: Vector3, cor: Color) -> void:
	_chao_cubos.append([Transform3D(Basis.from_scale(tam), pos), cor, 0.0])


# os prédios não projetam sombra: escureceriam a praça inteira e pesariam no vídeo integrado
func _multimesh(cubos: Array, sombra := false, pai: Node = null) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = BoxMesh.new()
	mm.instance_count = cubos.size()
	for i in cubos.size():
		mm.set_instance_transform(i, cubos[i][0])
		mm.set_instance_color(i, cubos[i][1])
		var extra: Vector3 = cubos[i][3] if cubos[i].size() > 3 else Vector3.ZERO
		mm.set_instance_custom_data(i, Color(cubos[i][2], extra.x, extra.y, extra.z))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/toon_cidade.gdshader")
	n.material_override = mat
	if not sombra:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(pai if pai else self).add_child(n)
	if pai is Desabamento:
		pai.pintar(mat)
	return mm


func _parede(pos: Vector3, tam: Vector3, camada: int, pai: Node = null) -> StaticBody3D:
	var s := StaticBody3D.new()
	s.collision_layer = camada
	s.collision_mask = 0
	var f := CollisionShape3D.new()
	var c := BoxShape3D.new()
	c.size = tam
	f.shape = c
	s.add_child(f)
	s.position = pos
	(pai if pai else self).add_child(s)
	return s


# ------------------------------------------------------------------ ruas

func _ruas() -> void:
	var t := subsolo.tamanho()
	# a colisão da rua fica no Subsolo, que sabe abrir buracos
	_placa(Vector3(0, -Subsolo.LAJE * 0.5, 0), Vector3(t.x, Subsolo.LAJE, t.y), Color(0.13, 0.13, 0.14))
	for col in COLUNAS:
		for lin in LINHAS:
			if not na_praca(col, lin):
				_placa(centro_quadra(col, lin) + Vector3(0, 0.005, 0), Vector3(CALCADA, 0.01, CALCADA), Color(0.48, 0.47, 0.45))
	# avenidas (norte-sul): amarela dupla no meio; ruas (leste-oeste): branca dupla; tracejado separa as pistas
	var amarelo := Color(0.95, 0.80, 0.22)
	var branco := Color(0.9, 0.9, 0.88)
	for i in COLUNAS + 1:
		var x := -MEIA_X + i * PASSO
		var corta := i > PRACA_COL[0] and i <= PRACA_COL[1]
		for trecho in _trechos(MEIA_Z, PASSO * 1.0 if corta else 0.0):
			for lado in [-0.2, 0.2]:
				_placa(Vector3(x + lado, 0.012, trecho[0]), Vector3(0.18, 0.01, trecho[1]), amarelo)
			for lado in [-12.8, -6.4, 6.4, 12.8]:
				_tracejado(Vector3(x + lado, 0.012, trecho[0]), Vector3(0.22, 0.01, trecho[1]), branco, 12.0, 0.4)
	for j in LINHAS + 1:
		var z := -MEIA_Z + j * PASSO
		var corta := j > PRACA_LIN[0] and j <= PRACA_LIN[1]
		for trecho in _trechos(MEIA_X, PASSO * 1.0 if corta else 0.0):
			for lado in [-0.2, 0.2]:
				_placa(Vector3(trecho[0], 0.014, z + lado), Vector3(trecho[1], 0.01, 0.18), branco)
			for lado in [-12.8, -6.4, 6.4, 12.8]:
				_tracejado(Vector3(trecho[0], 0.014, z + lado), Vector3(trecho[1], 0.01, 0.22), branco, 12.0, 0.4)
	# faixas de pedestre, bueiros e grelhas em cada cruzamento
	var pista := PASSO - CALCADA
	for i in COLUNAS + 1:
		for j in LINHAS + 1:
			if i > PRACA_COL[0] and i <= PRACA_COL[1] and j > PRACA_LIN[0] and j <= PRACA_LIN[1]:
				continue
			var p := Vector3(-MEIA_X + i * PASSO, 0, -MEIA_Z + j * PASSO)
			for s in [-1.0, 1.0]:
				_tracejado(p + Vector3(0, 0.018, s * (pista * 0.5 + 3.0)), Vector3(pista, 0.01, 4.0), branco, 1.8, 0.5)
				_tracejado(p + Vector3(s * (pista * 0.5 + 3.0), 0.018, 0), Vector3(4.0, 0.01, pista), branco, 1.8, 0.5)
			for s in [-1.0, 1.0]:
				_bueiro(p + Vector3(s * 9.0, 0, 5.0))
			_grelha(p + Vector3(-18.6, 0, -18.0))


## Uma linha inteira, ou duas quando a praça corta o meio: [[centro, comprimento], ...]
func _trechos(meia: float, corte: float) -> Array:
	if corte <= 0.0:
		return [[0.0, meia * 2.0]]
	return [[-(meia + corte) * 0.5, meia - corte], [(meia + corte) * 0.5, meia - corte]]


## Faixa interrompida desenhada pelo shader: uma peça só, por mais comprida que seja.
func _tracejado(pos: Vector3, tam: Vector3, cor: Color, periodo: float, cheio: float) -> void:
	var ao_longo_z := tam.z > tam.x
	_chao_cubos.append([Transform3D(Basis.from_scale(tam), pos), cor, 6.0, Vector3(periodo, cheio, 1.0 if ao_longo_z else 0.0)])


func _bueiro(p: Vector3) -> void:
	_placa(p + Vector3(0, 0.02, 0), Vector3(1.1, 0.012, 1.1), Color(0.40, 0.38, 0.36))
	_placa(p + Vector3(0, 0.026, 0), Vector3(0.9, 0.012, 0.9), Color(0.17, 0.16, 0.17))
	for k in range(-1, 2):
		_placa(p + Vector3(k * 0.26, 0.033, 0), Vector3(0.09, 0.012, 0.72), Color(0.40, 0.38, 0.36))


func _grelha(p: Vector3) -> void:
	_placa(p + Vector3(0, 0.02, 0), Vector3(0.45, 0.012, 1.0), Color(0.10, 0.10, 0.12))
	for k in range(-2, 3):
		_placa(p + Vector3(0, 0.028, k * 0.18), Vector3(0.45, 0.012, 0.05), Color(0.50, 0.50, 0.54))


# ------------------------------------------------------------------ prédios

func _predios() -> void:
	var cores := [Color(0.48, 0.25, 0.19), Color(0.42, 0.45, 0.49), Color(0.66, 0.58, 0.45), Color(0.33, 0.33, 0.35),
		Color(0.56, 0.38, 0.27), Color(0.45, 0.49, 0.46), Color(0.40, 0.30, 0.28), Color(0.70, 0.68, 0.63)]
	for col in COLUNAS:
		for lin in LINHAS:
			if na_praca(col, lin):
				continue
			var andares := _rng.randi_range(14, 28)
			_predio(centro_quadra(col, lin), andares, cores[_rng.randi() % cores.size()])


func _predio(pos: Vector3, andares: int, cor: Color) -> void:
	var cubos: Array = []
	var blocos := {}
	for a in andares:
		for i in 4:
			var local := Vector3((i % 2 - 0.5) * BLOCO, ANDAR * (a + 0.5), (floori(i / 2.0) - 0.5) * BLOCO)
			var corpo: StaticBody3D = _parede(pos + local, Vector3(BLOCO, ANDAR, BLOCO), 2) if a < ANDAR_ALTO else null
			var tom := cor if a % 5 != 4 else cor.lightened(0.18)
			blocos[Vector2i(a, i)] = {"no": corpo, "centro": pos + local, "cor": cor, "tom": tom, "cels": null, "mm": null,
				"tipo": 2.0 if a == 0 else 1.0, "forca": FORCA_VITRINE if a == 0 else FORCA_PAREDE, "cubo": cubos.size()}
			cubos.append([Transform3D(Basis.from_scale(Vector3(BLOCO, ANDAR, BLOCO)), pos + local), tom, 2.0 if a == 0 else 1.0])
	# cobertura: casa de máquinas e antena
	var topo := pos + Vector3(_rng.randf_range(-2, 2), ANDAR * andares, _rng.randf_range(-2, 2))
	var teto := cubos.size()
	cubos.append([Transform3D(Basis.from_scale(Vector3(4.0, 2.6, 4.0)), topo + Vector3.UP * 1.3), cor.darkened(0.3), 0.0])
	cubos.append([Transform3D(Basis.from_scale(Vector3(0.25, 5.0, 0.25)), topo + Vector3.UP * 5.0), Color(0.2, 0.2, 0.24), 0.0])
	predios.append({"pos": pos, "andares": andares, "blocos": blocos, "multi": _multimesh(cubos), "teto": [teto, teto + 1],
		"raiz": null, "corte": ANDAR_ALTO, # raiz: nó do Desabamento, quando é um prédio caído
		"alto": _parede(pos + Vector3.UP * ANDAR * (ANDAR_ALTO + andares) * 0.5, Vector3(BLOCO * 2.0, ANDAR * (andares - ANDAR_ALTO), BLOCO * 2.0), 2)})


## Quantos pedaços de parede continuam de pé (cada bloco inteiro vale PEDACOS).
func total_celulas() -> int:
	var n := 0
	for p in predios:
		for blocob in p.blocos.values():
			n += PEDACOS if blocob.cels == null else blocob.cels.size()
	return n


## Raio do estrago: cresce com a força que sobra além da necessária para quebrar aquela parede.
static func raio_do_buraco(forca: int, precisa: int, dano: float) -> float:
	return clampf((1.2 + (forca - precisa) * 0.28) * (1.3 if dano >= 40.0 else 1.0), 1.2, 8.5)


## Golpe em área contra os prédios. Abre um buraco em volta do ponto atingido; devolve true se encostou em parede.
## minimo: raio garantido (a investida precisa abrir passagem para um corpo inteiro).
func atingir(pos: Vector3, raio: float, dano: float, forca: int, dir: Vector3, por: Node = null, minimo := 0.0) -> bool:
	if pos.y < -Subsolo.LAJE:
		return subsolo.atingir(pos, raio, dano, forca, dir, por, minimo)
	# o pedaço de pé mais próximo do golpe
	var predio := {}
	var bloco := {}
	var contato := Vector3.ZERO
	var menor := INF
	for p in predios:
		var aqui := _no_predio(p, pos)
		for chave in _blocos_perto(p, aqui, raio):
			var b: Dictionary = p.blocos[chave]
			# bloco inteiro: o pedaço mais próximo sai direto da conta, sem percorrer todos
			for cel in ([_cel_perto(b.centro, aqui)] if b.cels == null else b.cels):
				var c := _centro_cel(b.centro, cel)
				var dist := c.distance_squared_to(aqui)
				if dist < menor:
					menor = dist
					contato = c
					predio = p
					bloco = b
	if predio.is_empty() or sqrt(menor) > raio + 1.0:
		return false
	if forca < bloco.forca:
		return true
	var buraco := maxf(raio_do_buraco(forca, bloco.forca, dano), minimo)
	if minimo > 0.0:
		contato = _no_predio(predio, pos)
	var tirados := 0
	var andares := {}
	for chave in _blocos_perto(predio, contato, buraco):
		if forca >= predio.blocos[chave].forca:
			var n := _escavar(predio, chave, contato, buraco)
			tirados += n
			if n > 0:
				andares[chave.x] = true
	if tirados > 0:
		if predio.raiz:
			contato = predio.raiz.global_transform * contato
		Fx.detritos(contato, bloco.cor, mini(6 + tirados, 26), 0.11, -dir * 3.0 + Vector3.UP, minf(buraco * 0.6, 2.5))
		Fx.tocar("quebra", contato, 0.7)
		Fx.tremer(minf(0.1 + tirados * 0.01, 0.5))
		destruiu.emit(1, por)
		if not predio.raiz:
			_conferir_base(predio, andares.keys(), dir, por)
	return true


## Ponto do mundo nas coordenadas do prédio (os caídos estão girados).
func _no_predio(p: Dictionary, pos: Vector3) -> Vector3:
	return p.raiz.global_transform.affine_inverse() * pos if p.raiz else pos


## O andar mais baixo que não aguenta mais o peso derruba tudo o que está acima dele.
func _conferir_base(p: Dictionary, andares: Array, dir: Vector3, por: Node) -> void:
	andares.sort()
	for a in andares:
		if a >= p.andares - 1:
			return
		var falta := _sem_apoio(p, a)
		if falta != Vector3.INF:
			if Desabamento.ativos < Desabamento.MAXIMO:
				_desabar(p, a, falta if falta.length() > 0.5 else dir, por)
			return


## Olha a camada mais fraca do andar. Devolve INF se aguenta; senão, para que lado falta apoio.
func _sem_apoio(p: Dictionary, a: int) -> Vector3:
	var tam := BLOCO / GRADE.x
	var conta := PackedInt32Array()
	conta.resize(GRADE.y)
	var soma := PackedVector2Array()
	soma.resize(GRADE.y)
	var menor: Array = []
	var maior: Array = []
	for y in GRADE.y:
		menor.append(Vector2(INF, INF))
		maior.append(Vector2(-INF, -INF))
	for i in 4:
		var b = p.blocos.get(Vector2i(a, i))
		if b == null:
			continue
		var canto := Vector2((i % 2 - 1) * BLOCO, (floori(i / 2.0) - 1) * BLOCO)
		if b.cels == null:
			for y in GRADE.y:
				conta[y] += GRADE.x * GRADE.z
				soma[y] += (canto + Vector2.ONE * BLOCO * 0.5) * GRADE.x * GRADE.z
				menor[y] = menor[y].min(canto)
				maior[y] = maior[y].max(canto + Vector2.ONE * BLOCO)
			continue
		for cel in b.cels:
			var q := canto + Vector2(cel.x, cel.z) * tam
			conta[cel.y] += 1
			soma[cel.y] += q + Vector2.ONE * tam * 0.5
			menor[cel.y] = menor[cel.y].min(q)
			maior[cel.y] = maior[cel.y].max(q + Vector2.ONE * tam)
	var cheio := 4.0 * GRADE.x * GRADE.z
	for y in GRADE.y:
		if conta[y] == 0:
			return Vector3.ZERO
		var fora: bool = menor[y].x > -APOIO or menor[y].y > -APOIO or maior[y].x < APOIO or maior[y].y < APOIO
		if fora or conta[y] < cheio * 0.45: # o centro do prédio ficou no ar, ou sobrou pouco pilar
			var centro := soma[y] / conta[y]
			return Vector3(-centro.x, 0, -centro.y)
	return Vector3.INF


## Separa os andares de cima do prédio e entrega ao Desabamento. O andar que cedeu é esmagado.
func _desabar(p: Dictionary, a: int, dir: Vector3, por: Node) -> void:
	# cai alinhado às ruas, para o lado em que falta apoio
	var eixo := Vector3(signf(dir.x), 0, 0) if absf(dir.x) > absf(dir.z) else Vector3(0, 0, signf(dir.z))
	if eixo == Vector3.ZERO:
		eixo = Vector3.BACK
	if p.alto:
		if a >= ANDAR_ALTO:
			_separar_alto(p, Vector2i(a, 0))
		else:
			p.alto.queue_free()
			p.alto = null
	var base: Vector3 = p.pos + Vector3.UP * ANDAR * (a + 1)
	var nada := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
	var tam := Vector3(BLOCO, ANDAR, BLOCO)
	var cubos: Array = []
	var blocos := {}
	for chave in p.blocos.keys():
		if chave.x < a:
			continue
		var b: Dictionary = p.blocos[chave]
		if b.cels == null:
			p.multi.set_instance_transform(b.cubo, nada)
		else:
			for cel in b.cels:
				b.mm.set_instance_transform(b.cels[cel], nada)
		if b.no and is_instance_valid(b.no):
			b.no.queue_free()
		p.blocos.erase(chave)
		if chave.x == a:
			continue
		b.no = null
		b.centro -= base
		if b.cels == null:
			b.cubo = cubos.size()
			cubos.append([Transform3D(Basis.from_scale(tam), b.centro), b.tom, b.tipo])
		else:
			for cel in b.cels:
				b.cels[cel] = cubos.size()
				cubos.append(_cubo_cel(b, chave, cel))
		blocos[Vector2i(chave.x - a - 1, chave.y)] = b
	var teto: Array = []
	for i in p.teto:
		var t: Transform3D = p.multi.get_instance_transform(i)
		p.multi.set_instance_transform(i, nada)
		if teto.is_empty(): # a antena se solta; a casa de máquinas cai junto
			t.origin -= base
			teto.append(cubos.size())
			cubos.append([t, Color(0.3, 0.3, 0.3), 0.0])
	p.teto = []
	var q := Desabamento.new()
	var novo := {"pos": Vector3.ZERO, "andares": p.andares - a - 1, "blocos": blocos, "teto": teto, "raiz": q, "corte": 0, "origem": p.pos}
	p.andares = a
	q.cidade = self
	q.predio = novo
	q.eixo = eixo
	q.por = por
	q.chao = ANDAR * a
	q.pe = base + eixo * BLOCO
	q.altura = novo.andares * ANDAR
	q.textura = Transform3D(Basis(), base)
	novo.multi = _multimesh(cubos, false, q)
	for b in blocos.values():
		b.mm = novo.multi
	novo.alto = _parede(Vector3.UP * q.altura * 0.5, Vector3(BLOCO * 2.0, q.altura, BLOCO * 2.0), 2, q)
	novo.alto.get_child(0).disabled = true # só vira obstáculo depois de parar
	for d in Desabamento.todos:
		d.acordar()
	add_child(q)
	destruiu.emit(5, por)


## Chaves dos blocos de um prédio que a esfera toca.
func _blocos_perto(p: Dictionary, pos: Vector3, raio: float) -> Array:
	var achados: Array = []
	var limite := BLOCO + raio
	if absf(pos.x - p.pos.x) > limite or absf(pos.z - p.pos.z) > limite:
		return achados
	var meio := Vector3(BLOCO, ANDAR, BLOCO) * 0.5
	for a in range(maxi(int((pos.y - raio) / ANDAR), 0), mini(int((pos.y + raio) / ANDAR), p.andares - 1) + 1):
		for i in 4:
			var chave := Vector2i(a, i)
			if p.blocos.has(chave) and ((pos - p.blocos[chave].centro).abs() - meio).max(Vector3.ZERO).length() <= raio:
				achados.append(chave)
	return achados


static var _celulas_cheias: Array = []


static func _todas() -> Array:
	if _celulas_cheias.is_empty():
		for x in GRADE.x:
			for y in GRADE.y:
				for z in GRADE.z:
					_celulas_cheias.append(Vector3i(x, y, z))
	return _celulas_cheias


func _centro_cel(centro_bloco: Vector3, cel: Vector3i) -> Vector3:
	var tam := Vector3(BLOCO, ANDAR, BLOCO) / Vector3(GRADE)
	return centro_bloco + (Vector3(cel) - Vector3(GRADE - Vector3i.ONE) * 0.5) * tam


func _cel_perto(centro_bloco: Vector3, pos: Vector3) -> Vector3i:
	var tam := Vector3(BLOCO, ANDAR, BLOCO) / Vector3(GRADE)
	return Vector3i(((pos - centro_bloco) / tam + Vector3(GRADE) * 0.5).floor()).clamp(Vector3i.ZERO, GRADE - Vector3i.ONE)


## Colisão do que sobrou de um bloco: pedaços vizinhos viram uma caixa só (dezenas em vez de centenas).
func _recolidir(p: Dictionary, b: Dictionary) -> void:
	if b.no:
		b.no.queue_free()
	b.no = StaticBody3D.new()
	b.no.collision_layer = 2
	b.no.collision_mask = 0
	b.no.position = b.centro
	var pai: Node = p.raiz if p.raiz else self
	var tam := Vector3(BLOCO, ANDAR, BLOCO) / Vector3(GRADE)
	var usados := {}
	for cel in _todas():
		if not b.cels.has(cel) or usados.has(cel):
			continue
		# cresce a caixa em z, depois em y, depois em x, enquanto houver pedaço livre
		var t := Vector3i.ONE
		for eixo in [2, 1, 0]:
			while cel[eixo] + t[eixo] < GRADE[eixo]:
				var de: Vector3i = cel
				de[eixo] += t[eixo]
				var fatia := t
				fatia[eixo] = 1
				if not _livre(b.cels, usados, de, fatia):
					break
				t[eixo] += 1
		for x in t.x:
			for y in t.y:
				for z in t.z:
					usados[cel + Vector3i(x, y, z)] = true
		var forma := BoxShape3D.new()
		forma.size = Vector3(t) * tam
		var f := CollisionShape3D.new()
		f.shape = forma
		f.position = (Vector3(cel) + Vector3(t) * 0.5 - Vector3(GRADE) * 0.5) * tam
		b.no.add_child(f)
	pai.add_child(b.no)


func _livre(cels: Dictionary, usados: Dictionary, de: Vector3i, t: Vector3i) -> bool:
	for x in t.x:
		for y in t.y:
			for z in t.z:
				var c := de + Vector3i(x, y, z)
				if not cels.has(c) or usados.has(c):
					return false
	return true


## Troca o bloco inteiro por pedaços pequenos (só quando leva o primeiro golpe).
func _fragmentar(p: Dictionary, chave: Vector2i) -> void:
	var b: Dictionary = p.blocos[chave]
	_separar_alto(p, chave)
	p.multi.set_instance_transform(b.cubo, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	var tam := Vector3(BLOCO, ANDAR, BLOCO) / Vector3(GRADE)
	var cubos: Array = []
	b.cels = {}
	for cel in _todas():
		b.cels[cel] = cubos.size()
		cubos.append(_cubo_cel(b, chave, cel))
	b.mm = _multimesh(cubos, false, p.raiz)


## Desenho de um pedaço: continua as janelas do bloco e mostra concreto por dentro.
func _cubo_cel(b: Dictionary, chave: Vector2i, cel: Vector3i) -> Array:
	var fora := 0
	if chave.y % 2 == 0 and cel.x == 0: fora += 1
	if chave.y % 2 == 1 and cel.x == GRADE.x - 1: fora += 2
	if chave.y < 2 and cel.z == 0: fora += 4
	if chave.y >= 2 and cel.z == GRADE.z - 1: fora += 8
	return [Transform3D(Basis.from_scale(Vector3(BLOCO, ANDAR, BLOCO) / Vector3(GRADE)), _centro_cel(b.centro, cel)), b.tom,
		b.tipo + 10.0, Vector3(cel.x + cel.z * GRADE.x, cel.y, fora)]


## Alguém bateu nos andares altos: troca a caixa única de colisão por uma por bloco.
func _separar_alto(p: Dictionary, chave: Vector2i) -> void:
	if chave.x < p.corte or p.alto == null:
		return
	p.alto.queue_free()
	p.alto = null
	for k in p.blocos:
		if k.x >= p.corte:
			if p.blocos[k].cels == null:
				p.blocos[k].no = _parede(p.blocos[k].centro, Vector3(BLOCO, ANDAR, BLOCO), 2, p.raiz)
			else:
				_recolidir(p, p.blocos[k])


## Tira do bloco os pedaços dentro do raio; devolve quantos saíram.
func _escavar(p: Dictionary, chave: Vector2i, contato: Vector3, buraco: float) -> int:
	var b: Dictionary = p.blocos[chave]
	var nada := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
	var tirados := 0
	# bloco engolido por inteiro: some de uma vez, sem o custo de virar pedaços
	var canto: Vector3 = (contato - b.centro).abs() + Vector3(BLOCO, ANDAR, BLOCO) * (Vector3.ONE - Vector3.ONE / Vector3(GRADE)) * 0.5
	if canto.length() <= buraco:
		tirados = PEDACOS if b.cels == null else b.cels.size()
		if b.cels == null:
			_separar_alto(p, chave)
			p.multi.set_instance_transform(b.cubo, nada)
			b.cels = {}
		else:
			for cel in b.cels:
				b.mm.set_instance_transform(b.cels[cel], nada)
			b.cels.clear()
	else:
		var saem: Array = []
		for cel in (_todas() if b.cels == null else b.cels.keys()):
			if _centro_cel(b.centro, cel).distance_to(contato) <= buraco:
				saem.append(cel)
		if saem.is_empty():
			return 0
		if b.cels == null:
			_fragmentar(p, chave)
		else:
			_separar_alto(p, chave)
		for cel in saem:
			b.mm.set_instance_transform(b.cels[cel], nada)
			b.cels.erase(cel)
		tirados = saem.size()
		if not b.cels.is_empty():
			_recolidir(p, b)
	if b.cels.is_empty():
		p.blocos.erase(chave)
		if b.no:
			b.no.queue_free()
		if chave.x == p.andares - 1:
			for i in p.teto:
				p.multi.set_instance_transform(i, nada)
	return tirados


# ------------------------------------------------------------------ praça e objetos

func _praca() -> void:
	_placa(Vector3(0, 0.02, 0), Vector3(108, 0.02, 108), Color(0.42, 0.40, 0.37))
	for k in range(-6, 7):
		_placa(Vector3(k * 8.0, 0.034, 0), Vector3(0.2, 0.008, 108), Color(0.36, 0.34, 0.31))
		_placa(Vector3(0, 0.035, k * 8.0), Vector3(108, 0.008, 0.2), Color(0.36, 0.34, 0.31))
	criar("chafariz", Vector3.ZERO)
	for x in [-45.0, -30.0, -15.0, 15.0, 30.0, 45.0]:
		for z in [-48.0, 48.0]:
			criar("arvore", Vector3(x, 0, z))
	for x in [-48.0, 48.0]:
		for z in [-32.0, -16.0, 0.0, 16.0, 32.0]:
			criar("arvore", Vector3(x, 0, z))


var loja_de_pe := true
var pilar: Node3D
var _loja_no: Node3D


## A loja é a única construção que nenhum golpe destrói.
func _loja() -> void:
	_loja_no = Node3D.new()
	add_child(_loja_no)
	var c: Array = []
	var placa_ := func(pos: Vector3, tam: Vector3, cor: Color): c.append([Transform3D(Basis.from_scale(tam), pos), cor, 0.0])
	var parede := Color(0.16, 0.18, 0.24)
	placa_.call(LOJA + Vector3(0, 1.7, 0), Vector3(8, 3.4, 5), parede)
	placa_.call(LOJA + Vector3(0, 3.55, 0), Vector3(8.6, 0.3, 5.6), Color(0.45, 0.90, 0.35))
	placa_.call(LOJA + Vector3(0, 1.15, 2.52), Vector3(1.6, 2.3, 0.08), Color(0.55, 0.85, 0.95))
	for x in [-2.6, 2.6]:
		placa_.call(LOJA + Vector3(x, 1.5, 2.52), Vector3(2.0, 1.4, 0.08), Color(0.55, 0.85, 0.95))
		for k in 3:
			placa_.call(LOJA + Vector3(x - 0.55 + k * 0.55, 1.15, 2.6), Vector3(0.25, 0.55, 0.1), Color(0.45, 0.90, 0.35))
	placa_.call(LOJA + Vector3(0, 0.05, 3.5), Vector3(3.2, 0.06, 1.8), Color(0.45, 0.90, 0.35))
	placa_.call(LOJA + Vector3(0, 4.45, 2.4), Vector3(7.4, 1.5, 0.3), Color(0.08, 0.08, 0.10))
	_parede(LOJA + Vector3(0, 1.9, 0), Vector3(8, 3.8, 5), 1 | 2, _loja_no)  # também é "chão": nem a investida atravessa
	var placa := Label3D.new()
	placa.text = "ESTEROIDES"
	placa.font_size = 200
	placa.outline_size = 30
	placa.pixel_size = 0.0052
	placa.modulate = Color(0.55, 1.0, 0.4)
	placa.position = LOJA + Vector3(0, 4.45, 2.58)
	_loja_no.add_child(placa)
	_multimesh(c, false, _loja_no)


## Só a cutscene final derruba a loja: sobram tocos de parede, lajes tombadas e a placa quebrada.
func arruinar_loja(efeitos: bool) -> void:
	if not loja_de_pe:
		return
	loja_de_pe = false
	_loja_no.queue_free()
	var parede := Color(0.16, 0.18, 0.24)
	var verde := Color(0.45, 0.90, 0.35)
	var sorte := RandomNumberGenerator.new()
	sorte.seed = 5
	var c: Array = []
	var peca := func(pos: Vector3, tam: Vector3, cor: Color, giro := Vector3.ZERO):
		c.append([Transform3D(Basis.from_euler(giro).scaled_local(tam), LOJA + pos), cor, 0.0])
	peca.call(Vector3(0, 0.04, 0), Vector3(8.4, 0.08, 5.4), Color(0.25, 0.24, 0.24))
	# tocos irregulares no contorno
	for k in 14:
		var u := -3.8 + k * 0.585
		var h := sorte.randf_range(0.3, 1.5) * (1.6 if k < 2 or k > 11 else 0.7)
		peca.call(Vector3(u, h * 0.5, -2.35), Vector3(0.6, h, 0.35), parede)
		if absf(u) > 1.4:
			var g := sorte.randf_range(0.2, 0.9)
			peca.call(Vector3(u, g * 0.5, 2.35), Vector3(0.6, g, 0.35), parede)
	for s in [-1.0, 1.0]:
		for k in 7:
			var h := sorte.randf_range(0.3, 1.6)
			peca.call(Vector3(s * 3.85, h * 0.5, -1.9 + k * 0.62), Vector3(0.35, h, 0.64), parede)
	# telhado partido, letreiro e entulho
	# monte de entulho no meio, onde o dono fica caído
	peca.call(Vector3(0, 0.3, 0.9), Vector3(6.6, 0.6, 2.7), parede.lightened(0.08), Vector3(0, 0.05, 0))
	peca.call(Vector3(0.4, 0.45, 0.8), Vector3(5.0, 0.44, 2.0), Color(0.30, 0.29, 0.30), Vector3(0, -0.12, 0.02))
	_parede(LOJA + Vector3(0, 0.33, 0.9), Vector3(6.8, 0.66, 2.8), 1)
	peca.call(Vector3(-1.8, 0.5, -0.9), Vector3(4.2, 0.3, 2.6), verde, Vector3(0.18, 0.25, 0.28))
	peca.call(Vector3(2.4, 0.5, -1.0), Vector3(3.0, 0.3, 2.4), verde, Vector3(-0.22, -0.4, -0.2))
	peca.call(Vector3(1.6, 0.55, 3.9), Vector3(4.4, 1.3, 0.3), Color(0.08, 0.08, 0.10), Vector3(-1.1, 0.35, 0.1))
	for k in 60:
		var t := sorte.randf_range(0.15, 0.7)
		var p := Vector3(sorte.randfn(0, 3.0), t * 0.3, sorte.randfn(0.6, 2.4))
		peca.call(p, Vector3(t, t * 0.7, t * 0.9), [parede, parede.lightened(0.15), verde.darkened(0.3), Color(0.5, 0.75, 0.85)][k % 4],
			Vector3(sorte.randf(), sorte.randf() * TAU, sorte.randf()))
	_multimesh(c)
	for s in [-1.0, 1.0]:
		_parede(LOJA + Vector3(s * 3.85, 0.6, 0), Vector3(0.4, 1.2, 5), 1)
	_parede(LOJA + Vector3(0, 0.6, -2.35), Vector3(8, 1.2, 0.4), 1)
	var resto := Label3D.new()
	resto.text = "ESTER"
	resto.font_size = 200
	resto.outline_size = 30
	resto.pixel_size = 0.0052
	resto.modulate = Color(0.30, 0.55, 0.25)
	resto.transform = Transform3D(Basis.from_euler(Vector3(-1.1, 0.35, 0.1)), LOJA + Vector3(1.6, 0.55, 3.9))
	resto.translate_object_local(Vector3(0, 0, 0.17))
	add_child(resto)
	if efeitos:
		for k in 5:
			var p := LOJA + Vector3(sorte.randf_range(-3.5, 3.5), sorte.randf_range(0.8, 3.4), sorte.randf_range(-1.5, 2.5))
			Fx.detritos(p, parede if k % 2 == 0 else verde, 22, 0.22, Vector3(0, 6, 2), 1.6)
			Fx.poeira(p, 6.0)
		Fx.onda(LOJA + Vector3(0, 0.2, 2), 14.0, Color(1, 0.9, 0.7, 0.9))
		Fx.faisca(LOJA + Vector3.UP * 2.5, Color(1.0, 0.55, 0.15), 4.0, "CRASH!")
		Fx.tocar("quebra", LOJA, 0.35)
		Fx.tocar("forte", LOJA, 0.4)
		Fx.tremer(1.0)


## O golpe encostou na loja? (ela não sofre nada, mas serve de saco de pancada)
func na_loja(pos: Vector3) -> bool:
	var d := pos - LOJA
	return loja_de_pe and absf(d.x) < 4.5 and absf(d.z) < 3.1 and d.y < 4.0


## Pilar que as naves cravam na ruína: nenhum golpe o arranha, então serve de treino para sempre.
func criar_pilar(caindo := false) -> void:
	if pilar:
		return
	pilar = Node3D.new()
	add_child(pilar)
	pilar.position = PILAR
	_parede(Vector3(0, PILAR_TAM.y * 0.5, 0), PILAR_TAM, 1 | 2, pilar) # 1 | 2: nem a investida atravessa
	var escuro := Color(0.17, 0.16, 0.24)
	var claro := Color(0.32, 0.30, 0.42)
	var luz := Color(0.80, 0.38, 1.0)
	var c: Array = []
	var peca := func(pos: Vector3, tam: Vector3, cor: Color, tipo := 8.0, giro := Vector3.ZERO):
		c.append([Transform3D(Basis.from_euler(giro).scaled_local(tam), pos), cor, tipo])
	peca.call(Vector3(0, 5.6, 0), Vector3(1.9, 11.2, 1.9), escuro)
	for k in 5: # anéis quadrados e runas
		peca.call(Vector3(0, 0.6 + k * 2.6, 0), Vector3(2.4, 0.7, 2.4), claro)
		for v in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			var ao_lado: Vector3 = v.cross(Vector3.UP).abs()
			if k < 4:
				# runa em degraus: três traços deslocados, alternando o lado a cada anel
				var s := 1.0 if k % 2 == 0 else -1.0
				var meio: Vector3 = Vector3(0, 1.9 + k * 2.6, 0) + v * 0.96
				for q in 3:
					peca.call(meio + ao_lado * s * (q - 1) * 0.42 + Vector3.UP * (q - 1) * 0.5, Vector3.ONE * 0.06 + ao_lado * 0.42 + Vector3.UP * 0.16, luz, 5.0)
				peca.call(meio + ao_lado * s * 0.56 - Vector3.UP * 0.28, Vector3.ONE * 0.06 + ao_lado * 0.12 + Vector3.UP * 0.7, luz, 5.0)
				peca.call(meio - ao_lado * s * 0.56 + Vector3.UP * 0.28, Vector3.ONE * 0.06 + ao_lado * 0.12 + Vector3.UP * 0.7, luz, 5.0)
	peca.call(Vector3(0, 12.9, 0), Vector3(1.1, 1.1, 1.1), luz, 5.0, Vector3(0.6, 0.78, 0))
	for k in 8: # chão rachado em volta
		var a := k * PI * 0.25 + 0.2
		peca.call(Vector3(cos(a) * 1.7, 0.18, sin(a) * 1.7), Vector3(0.8, 0.4, 0.6), Color(0.42, 0.40, 0.37), 0.0, Vector3(0.5, -a, 0.3))
	_multimesh(c, false, pilar)
	var brilho := OmniLight3D.new()
	brilho.light_color = Color(0.85, 0.60, 1.0)
	brilho.light_energy = 2.6
	brilho.omni_range = 13.0
	brilho.position = Vector3(0, 4.5, 3.4)
	pilar.add_child(brilho)
	if not caindo:
		return
	pilar.position.y = 150.0
	var t := create_tween()
	t.tween_property(pilar, "position:y", 0.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(func():
		Fx.impacto_frame(PILAR + Vector3.UP * 2, true)
		Fx.detritos(PILAR + Vector3.UP * 0.4, Color(0.42, 0.40, 0.37), 26, 0.2, Vector3.UP * 7.0, 1.8)
		Fx.poeira(PILAR, 7.0)
		Fx.onda(PILAR + Vector3.UP * 0.1, 13.0, Color(0.85, 0.5, 1.0, 0.9))
		Fx.tocar("forte", PILAR, 0.35)
		Fx.tocar("quebra", PILAR, 0.4)
		Fx.tremer(1.0))


## O golpe encostou no pilar alienígena?
func no_pilar(pos: Vector3) -> bool:
	if not pilar:
		return false
	var d := pos - PILAR
	return maxf(absf(d.x), absf(d.z)) < PILAR_TAM.x * 0.5 + 0.9 and d.y > -0.5 and d.y < PILAR_TAM.y + 1.0


func _boneco(pos: Vector3) -> void:
	var b := criar("boneco", pos)
	b.quebrado.connect(func(_o, _p):
		get_tree().create_timer(8.0, false).timeout.connect(func():
			if is_inside_tree():
				_boneco(pos)))


func criar(tipo: String, pos: Vector3, giro := 0.0) -> Objeto:
	var o := Objeto.new().configurar(tipo)
	add_child(o)
	o.position = pos
	o.rotation.y = giro
	o.quebrado.connect(func(obj, por): destruiu.emit(3 if obj.tipo == "carro" else 1, por))
	return o


func _mobiliario() -> void:
	# praça
	for p in [Vector3(-8, 0, -9), Vector3(-9, 0, -8), Vector3(9, 0, 10), Vector3(10, 0, 9)]:
		criar("caixote", p, _rng.randf())
	for p in [Vector3(-15, 0, 4), Vector3(15, 0, -5), Vector3(-5, 0, 18)]:
		criar("lixeira", p)
	for p in [Vector3(12, 0, -13), Vector3(13, 0, -14), Vector3(-13, 0, 13)]:
		criar("barril", p)
	for x in [-16.0, 16.0]:
		for z in [-8.0, 8.0]:
			criar("banco", Vector3(x, 0, z), PI * 0.5 * signf(x))
	for x in [-52.0, -26.0, 26.0, 52.0]:
		for z in [-52.0, -24.0, 24.0, 52.0]:
			criar("poste", Vector3(x, 0, z), PI * 0.5 * signf(x))
	criar("pedra", Vector3(-18, 0, -17), 0.7)
	criar("pedra", Vector3(18, 0, 17), 2.0)
	# bonecos de treino
	for p in [Vector3(-7, 0, -15), Vector3(-10, 0, -17), Vector3(7, 0, -15)]:
		_boneco(p)
	# carros estacionados junto ao meio-fio, nas avenidas e ruas
	for i in COLUNAS + 1:
		for j in LINHAS:
			var s := 1.0 if i == 0 or (i < COLUNAS and (i + j) % 2 == 0) else -1.0
			criar("carro", Vector3(-MEIA_X + i * PASSO + s * 17.0, 0, -MEIA_Z + (j + 0.5) * PASSO + _rng.randf_range(-12, 12)), 0.0 if s > 0 else PI)
	for i in COLUNAS:
		for j in LINHAS + 1:
			if (i + j) % 2 == 0:
				var s := 1.0 if j < LINHAS else -1.0
				criar("carro", Vector3(-MEIA_X + (i + 0.5) * PASSO + _rng.randf_range(-12, 12), 0, -MEIA_Z + j * PASSO + s * 17.0), PI * 0.5 * s)
	# calçadas
	var n := 0
	for col in COLUNAS:
		for lin in LINHAS:
			if na_praca(col, lin):
				continue
			var c := centro_quadra(col, lin)
			for s in [-1.0, 1.0]:
				criar("poste", c + Vector3(s * 16.0, 0, s * 16.0), PI * 0.5 * s)
			match n % 6:
				0: criar("hidrante", c + Vector3(15.5, 0, 3.0))
				1: criar("lixeira", c + Vector3(-13.0, 0, -3.0))
				2: criar("banco", c + Vector3(3.0, 0, 14.5))
				3: criar("caixote", c + Vector3(-1.5, 0, 13.5), _rng.randf())
				4: criar("barril", c + Vector3(13.0, 0, -6.0))
				5: criar("arvore", c + Vector3(-14.6, 0, 6.0))
			n += 1


func _limites() -> void:
	for s in [-1.0, 1.0]:
		_parede(Vector3(s * (MEIA_X + 4.0), 104, 0), Vector3(1, 240, MEIA_Z * 2.0 + 10.0), 1)
		_parede(Vector3(0, 104, s * (MEIA_Z + 4.0)), Vector3(MEIA_X * 2.0 + 10.0, 240, 1), 1)
