class_name Captura
extends Cena
## O jogador perdeu para a equipe alienígena: é levado amarrado e desmaiado até uma cela da nave.

const NAVE := Vector3(0, 900, 0)       # o interior fica montado bem acima da cidade
const CELA := Vector3(0, 0, -9.5)      # centro da cela, dentro da nave
const FEIXE := Vector3(0, 0, 9)        # luz que sobe até a nave principal
const ROXO := Color(0.78, 0.38, 1.0)
const METAL := Color(0.20, 0.20, 0.28)
const CLARO := Color(0.34, 0.34, 0.45)

var equipe: Array = []      # quem ainda está de pé, com o carregador em primeiro
var carregador: Lutador
var no_ombro := false
var grades: Node3D
var _nave: Node3D


func rodar() -> void:
	trilha = "captura"
	_cam = jogo.camera
	_cam.set_physics_process(false)
	_cam.fov = 62.0
	_montar_tela()
	_preto.color.a = 1.0
	_quietos(true)
	_preparar()
	await _caido()
	if not pular:
		await _levado()
	if not pular:
		await _cela()
	Engine.time_scale = 1.0
	_legenda.text = ""
	pular = false
	_escurecer(1.0, 1.0)
	await _espera(1.2)
	acabou.emit()


func _process(delta: float) -> void:
	super(delta)
	if not no_ombro or not carregador:
		return
	# atravessado no ombro direito: pernas para a frente, cabeça pendurada atrás
	var c := carregador
	var f := c.frente()
	var j: Lutador = jogo.jogador
	var ombro := c.global_position - c.global_basis.x.normalized() * 0.40 * c.escala + Vector3.UP * 1.58 * c.escala
	var base := Basis((-f).cross(Vector3.DOWN), -f, Vector3.DOWN)
	j.global_transform = Transform3D(base, ombro + f * 0.95)
	# o braço de quem carrega segura as pernas dele
	_girar_osso(c, "braco_R", Basis(Vector3.RIGHT, -2.0))


func _girar_osso(l: Lutador, nome: String, giro: Basis) -> void:
	var osso := l._esqueleto.find_bone(nome)
	if osso < 0:
		return
	var pose := l._esqueleto.get_bone_global_pose(osso)
	pose.basis = giro * l._esqueleto.get_bone_global_rest(osso).basis
	l._esqueleto.set_bone_global_pose(osso, pose)


func _preparar() -> void:
	for d in Dados.ALIENS:
		var l: Lutador = jogo.rivais.get(d.id)
		if l and l.vivo():
			equipe.append(l)
	# o capitão só carrega se tiver sobrado sozinho
	if equipe.size() > 1 and equipe[0].modelo_id == "alien0":
		equipe.append(equipe.pop_front())
	carregador = equipe[0]
	jogo.cidade.subsolo.tapar(Vector3(0, 0, 15), 16.0)
	for l in equipe:
		l.reviver(Vector3(0, 0, 20))
		l._endireitar()
		l._mudar("cena")
		l.set_physics_process(false)
		l._tocar("calmo")
	_amarrar()
	_montar_nave()


## Corpo mole, braços colados ao tronco e tiras de energia em volta.
func _amarrar() -> void:
	var j: Lutador = jogo.jogador
	j.reviver(Vector3(0, 0, 19))
	j._endireitar()
	j._mudar("cena")
	j.set_physics_process(false)
	if j._anim:
		j._anim.stop()
		j._anim.active = false
	j._esqueleto.reset_bone_poses()
	_girar_osso(j, "braco_L", Basis(Vector3.BACK, -0.70))
	_girar_osso(j, "braco_R", Basis(Vector3.BACK, 0.70))
	_girar_osso(j, "cabeca", Basis(Vector3.RIGHT, 0.35) * Basis(Vector3.BACK, 0.22))
	var c: Array = []
	for y in [0.86, 1.04, 1.22]:
		c.append([Transform3D(Basis.from_scale(Vector3(1.14, 0.075, 0.42)), Vector3(0, y, 0)), ROXO, 5.0])
	for y in [0.22, 0.52]:
		c.append([Transform3D(Basis.from_scale(Vector3(0.86, 0.075, 0.36)), Vector3(0, y, 0)), ROXO, 5.0])
	jogo.cidade._multimesh(c, false, j._modelo)


## Deitado de costas, com a cabeça para o lado de "cabeca".
func _deitar(pos: Vector3, cabeca: Vector3) -> void:
	no_ombro = false
	jogo.jogador.global_transform = Transform3D(Basis(cabeca.cross(Vector3.UP), cabeca, Vector3.UP), pos - cabeca * 0.95 + Vector3.UP * 0.17)


func _por(l: Lutador, pos: Vector3, olhar: Vector3) -> void:
	l.global_position = pos
	l.olhar_para(olhar)


func _andar_ate(l: Lutador, pos: Vector3, dur: float) -> void:
	l.olhar_para(pos)
	l._tocar("andar", 1.15)
	create_tween().tween_property(l, "global_position", pos, dur)


# ------------------------------------------------------------------ na praça

func _caido() -> void:
	var p := Vector3(0, 0, 19)
	_deitar(p, Vector3.LEFT)
	var lugares := [Vector3(0.6, 0, -1.7), Vector3(-2.6, 0, -1.2), Vector3(2.7, 0, -0.6), Vector3(-2.9, 0, 1.0), Vector3(3.0, 0, 1.5)]
	for i in equipe.size():
		_por(equipe[i], p + lugares[i], p)
	var luz := _luz(p + Vector3(1, 4, 3), 2.2, 14.0, self)
	_corte(p + Vector3(-1.6, 0.8, 3.4), p + Vector3(0, 0.5, 0))
	_mover(p + Vector3(-2.2, 1.7, 5.4), p + Vector3(0, 1.4, -0.6), 3.4)
	_escurecer(0.0, 0.8)
	_legenda.text = "— Alvo capturado. Levem o humano para a nave. Vivo."
	await _espera(3.8)
	_legenda.text = ""
	_escurecer(1.0, 0.25)
	await _espera(0.35)
	luz.queue_free()


func _levado() -> void:
	# coluna de luz que desce da nave principal
	var coluna := MeshInstance3D.new()
	var caixa := BoxMesh.new()
	caixa.size = Vector3(5.5, 190, 5.5)
	coluna.mesh = caixa
	coluna.material_override = jogo.criar_invasao()._translucido(Color(0.60, 0.32, 0.95, 0.22))
	coluna.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	coluna.position = FEIXE + Vector3.UP * 95.0
	add_child(coluna)
	_luz(FEIXE + Vector3.UP * 3.0, 3.0, 16.0, self)
	# o carregador na frente e os outros de escolta
	no_ombro = true
	var filas := [Vector3(0, 0, 0), Vector3(-2.3, 0, 1.4), Vector3(1.5, 0, 3.4), Vector3(-1.6, 0, 3.9), Vector3(0.2, 0, 5.4)]
	for i in equipe.size():
		_por(equipe[i], FEIXE + Vector3(0, 0, 10.0) + filas[i], FEIXE + Vector3(0, 0, -40))
		_andar_ate(equipe[i], FEIXE + filas[i] * Vector3(0.8, 0, 0.45), 4.6)
	_corte(FEIXE + Vector3(4.4, 2.4, 5.5), FEIXE + Vector3(0.3, 2.1, 9.6))
	_mover(FEIXE + Vector3(5.6, 1.7, -2.2), FEIXE + Vector3(0.2, 2.0, 1.0), 4.4)
	_escurecer(0.0, 0.35)
	await narrar("O mais forte da cidade virou só mais um *prisioneiro*.", 0.7)
	if pular:
		return
	# sobem pela luz
	Fx.tocar("aura", FEIXE, 0.5)
	var sobe := create_tween().set_parallel()
	for l in equipe:
		l._tocar("calmo")
		sobe.tween_property(l, "global_position:y", 70.0, 3.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_mover(FEIXE + Vector3(6.4, 0.7, 6.4), FEIXE + Vector3(0, 40, 0), 3.4)
	await _espera(2.6)
	_escurecer(1.0, 0.8)
	await _espera(1.0)
	sobe.kill()


# ------------------------------------------------------------------ dentro da nave

func _luz(pos: Vector3, energia: float, alcance: float, pai: Node) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = Color(0.88, 0.74, 1.0)
	l.light_energy = energia
	l.omni_range = alcance
	l.position = pos
	pai.add_child(l)
	return l


## Corredor com celas dos dois lados e, no fundo, a que espera por ele.
func _montar_nave() -> void:
	_nave = Node3D.new()
	add_child(_nave)
	_nave.global_position = NAVE
	var c: Array = []
	var peca := func(pos: Vector3, tam: Vector3, cor: Color, tipo := 8.0):
		c.append([Transform3D(Basis.from_scale(tam), pos), cor, tipo])
	peca.call(Vector3(0, -0.25, 0), Vector3(16, 0.5, 30), METAL)
	peca.call(Vector3(0, 5.75, 0), Vector3(16, 0.5, 30), METAL)
	peca.call(Vector3(0, 2.75, 14.5), Vector3(16, 6, 0.6), METAL)
	peca.call(Vector3(0, 2.75, -13.0), Vector3(16, 6, 0.6), METAL)
	for s in [-1.0, 1.0]:
		peca.call(Vector3(s * 7.0, 2.75, 0), Vector3(0.6, 6, 30), METAL)
		peca.call(Vector3(s * 5.1, 2.75, -9.9), Vector3(3.6, 6, 6.2), CLARO)    # paredes da cela do fundo
		peca.call(Vector3(s * 3.1, 0.03, 3.5), Vector3(0.16, 0.06, 19), ROXO, 5.0) # guias de luz no piso
		peca.call(Vector3(s * 3.2, 5.45, 0), Vector3(0.3, 0.12, 28), ROXO, 5.0)
		for k in 4: # pilares e celas laterais, já fechadas
			var z := -5.6 + k * 5.2
			peca.call(Vector3(s * 5.6, 2.75, z), Vector3(2.6, 6, 0.9), CLARO)
			if k == 3:
				continue
			peca.call(Vector3(s * 4.7, 0.2, z + 2.6), Vector3(0.5, 0.4, 4.4), METAL)
			for b in 7:
				peca.call(Vector3(s * 4.7, 2.7, z + 0.85 + b * 0.58), Vector3(0.10, 5.2, 0.10), ROXO.darkened(0.25), 5.0)
	# cama de metal, moldura da porta e painel
	peca.call(CELA + Vector3(0, 0.25, -1.6), Vector3(4.2, 0.5, 1.5), CLARO)
	peca.call(CELA + Vector3(0, 5.2, 2.9), Vector3(6.8, 0.7, 0.7), CLARO)
	peca.call(CELA + Vector3(0, 4.2, -3.1), Vector3(3.0, 0.16, 0.16), ROXO, 5.0)
	peca.call(CELA + Vector3(4.0, 1.7, 2.95), Vector3(0.7, 1.0, 0.2), Color(1.0, 0.30, 0.35), 5.0)
	jogo.cidade._multimesh(c, true, _nave)
	# grades de energia: descem do teto quando ele já está dentro
	grades = Node3D.new()
	_nave.add_child(grades)
	var g: Array = []
	for k in 9:
		g.append([Transform3D(Basis.from_scale(Vector3(0.11, 5.0, 0.11)), CELA + Vector3(-2.8 + k * 0.7, 2.5, 2.9)), ROXO, 5.0])
	for y in [1.2, 3.4]:
		g.append([Transform3D(Basis.from_scale(Vector3(6.4, 0.10, 0.10)), CELA + Vector3(0, y, 2.9)), ROXO, 5.0])
	jogo.cidade._multimesh(g, false, grades)
	grades.position.y = 5.2
	_luz(Vector3(0, 4.6, 7), 2.0, 14.0, _nave)
	_luz(Vector3(0, 4.6, -2), 2.0, 13.0, _nave)
	_luz(CELA + Vector3(0, 4.4, 0.4), 2.4, 8.0, _nave)


func _cela() -> void:
	var j: Lutador = jogo.jogador
	var cama := NAVE + CELA + Vector3(0, 0.5, -1.6)
	# corredor
	no_ombro = true
	var filas := [Vector3(0, 0, 0), Vector3(-1.9, 0, 2.0), Vector3(1.4, 0, 3.6), Vector3(-1.5, 0, 4.6), Vector3(0.3, 0, 5.6)]
	for i in equipe.size():
		var de: Vector3 = NAVE + Vector3(0, 0, 6.0) + filas[i]
		_por(equipe[i], de, de + Vector3.FORWARD)
		_andar_ate(equipe[i], de + Vector3(0, 0, -8.5), 4.4)
	_corte(NAVE + Vector3(3.4, 2.5, 0.8), NAVE + Vector3(0.3, 2.1, 5.4))
	_mover(NAVE + Vector3(3.2, 2.2, -6.4), NAVE + Vector3(0.2, 2.1, -1.8), 4.2)
	_escurecer(0.0, 0.5)
	await _espera(4.1)
	_escurecer(1.0, 0.25)
	await _espera(0.35)
	if pular:
		return
	# largado na cama, e a grade desce
	_deitar(cama, Vector3.RIGHT)
	var fora := [Vector3(0.3, 0, 4.4), Vector3(-1.9, 0, 4.7), Vector3(2.1, 0, 4.9), Vector3(-3.2, 0, 6.0), Vector3(3.3, 0, 6.2)]
	for i in equipe.size():
		_por(equipe[i], NAVE + CELA + fora[i], cama)
		equipe[i]._tocar("calmo")
	_corte(NAVE + CELA + Vector3(-2.4, 1.6, -0.2), cama + Vector3(0.1, 0.2, 0))
	_mover(NAVE + CELA + Vector3(-2.7, 2.1, 0.5), cama + Vector3(0.1, 0.2, 0), 2.2)
	_escurecer(0.0, 0.4)
	Fx.tocar("forte", j.global_position, 0.7)
	await _espera(2.3)
	# de dentro, olhando para quem o prendeu
	_corte(NAVE + CELA + Vector3(-1.9, 1.5, -2.6), NAVE + CELA + Vector3(0.4, 1.7, 4.0))
	await _espera(0.4)
	create_tween().tween_property(grades, "position:y", 0.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await _espera(0.35)
	if pular:
		return
	Fx.tocar("quebra", _cam.global_position, 0.5)
	Fx.tocar("aura", _cam.global_position, 0.6)
	_legenda.text = "— Durma, humano. A viagem é longa."
	await _espera(2.8)
	_legenda.text = ""
	# vão embora e ele fica sozinho atrás da grade
	for i in equipe.size():
		_andar_ate(equipe[i], NAVE + CELA + fora[i] + Vector3(0, 0, 14), 6.0)
	_corte(NAVE + CELA + Vector3(-1.0, 1.9, 4.6), cama + Vector3(0, 0.5, 0))
	_mover(NAVE + CELA + Vector3(0, 2.3, 9.5), cama + Vector3(0, 0.9, 0), 5.4)
	await narrar("Porque lá em cima, ele era *nível 1* de novo.", 1.2)
