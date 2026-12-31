class_name Historia
extends Cena
## Capítulos narrados no estilo dos vídeos "nessa cidade, todo mundo...": uma regra estranha, quem vive
## debaixo dela e quem a quebra. Cada plano é curto e tem uma frase só.

const P := Vector3(0, 0, 33)          # o palco: trecho livre ao sul da praça
const CARREGADORES := 4

var nome := "abertura"
var heroi: Figurante
var _escondidos: Array = []


func rodar() -> void:
	_cam = jogo.camera
	_cam.set_physics_process(false)
	_cam.fov = 52.0
	_montar_tela()
	for f in _faixas.get_children(): # sem tarjas: a tela é toda da imagem, como nos vídeos
		if f is ColorRect and f != _preto:
			f.visible = false
	var dica: Label = jogo.ui._rotulo("Esc: pular", 16, Color(1, 1, 1, 0.75))
	dica.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	_faixas.add_child(dica)
	_preto.color.a = 1.0
	_quietos(true)
	_esconder()
	jogo.cidade.subsolo.tapar(P, 20.0)
	var planos: Array = {"abertura": _abertura(), "primeiro": _primeiro(), "dez": _dez(), "vinte": _vinte(), "dono": _dono()}[nome]
	_escurecer(0.0, 0.4)
	for plano in planos:
		if pular:
			break
		await plano.call()
	Narrador.calar()
	_fala.text = ""
	pular = false
	_escurecer(1.0, 0.35)
	await _espera(0.45)
	_devolver()
	acabou.emit()


## Só os atores da cena ficam à vista.
func _esconder() -> void:
	for l in jogo.rivais.values() + [jogo.jogador]:
		if l.visible:
			_escondidos.append(l)
			l.visible = false
	if jogo.servidao:
		jogo.servidao.visible = false
		jogo.servidao.process_mode = Node.PROCESS_MODE_DISABLED


func _devolver() -> void:
	for l in _escondidos:
		l.visible = true
	if jogo.servidao:
		jogo.servidao.visible = true
		jogo.servidao.process_mode = Node.PROCESS_MODE_INHERIT
	_quietos(false)


## x para a direita da câmera, z para perto dela; todos começam olhando para a câmera.
func _ator(quem: String, nivel: int, x: float, z: float, pose := "calmo", tam := 1.0) -> Figurante:
	var f := Figurante.new().montar(quem, nivel, tam)
	add_child(f)
	f.global_position = P + Vector3(x, 0, z)
	f.tocar(pose)
	return f


func _sair(gente: Array) -> void:
	for f in gente:
		f.queue_free()


func _plano_fixo(de: Vector3, olho: Vector3, ate: Vector3, dur := 4.0) -> void:
	_corte(P + de, P + olho)
	_mover(P + ate, P + olho, dur)


func _pancada(onde: Vector3) -> void:
	Fx.impacto_frame(onde, true)
	Fx.tremer(0.7)
	Fx.tocar("forte", onde)


# ------------------------------------------------------------------ abertura

func _abertura() -> Array:
	return [_a_cidade, _a_numeros, _a_fortes, _a_fracos, _a_carga, _a_heroi, _a_caixa, _a_licao, _a_soco, _a_mudou, _a_decisao, _a_titulo]


func _a_cidade() -> void:
	_corte(Vector3(-40, 9, 50), Vector3(6, 17, -20))
	_mover(Vector3(-22, 24, 50), Vector3(4, 15, -20), 4.5)
	await narrar("Nessa cidade, todo mundo nasce com um *número* em cima da cabeça.")


func _a_numeros() -> void:
	var gente: Array = []
	var quem := ["servo", "zeca", "serva", "nara", "servo", "vulcano", "serva"]
	var num := [1, 9, 1, 3, 1, 12, 1]
	for i in quem.size():
		var vai := 1.0 if i % 2 == 0 else -1.0
		var f := _ator(quem[i], num[i], -vai * (3.4 - i * 0.55), -i * 1.1, "andar", 1.0 if num[i] > 1 else 0.92)
		f.ir(f.global_position + Vector3(vai * 5.0, 0, 0), 4.2)
		gente.append(f)
	_plano_fixo(Vector3(0.6, 1.9, 6.4), Vector3(0, 1.7, -1), Vector3(-0.4, 1.9, 5.4))
	await narrar("O número diz o quanto você é *forte*.")
	_sair(gente)


func _a_fortes() -> void:
	var gente := [_ator("mestre", 16, 0, 0.5, "cruzados"), _ator("vulcano", 12, -1.7, -0.4, "cruzados", 1.1),
		_ator("brutus", 6, 1.8, -0.4, "cruzados", 1.15)]
	_plano_fixo(Vector3(-0.5, 0.35, 4.6), Vector3(0, 1.75, 0), Vector3(0.4, 0.35, 3.9))
	await narrar("Quem tem número *alto*... manda.")
	_sair(gente)


func _a_fracos() -> void:
	var gente := [_ator("mestre", 16, 0, -1.4, "cruzados")]
	for i in 6:
		var f := _ator("servo" if i % 2 == 0 else "serva", 1, -2.6 + (i % 3) * 2.6, 1.2 + (i / 3) * 1.7, "ajoelhado", 0.92)
		f.olhar(P + Vector3(0, 0, -1.4))
		gente.append(f)
	_plano_fixo(Vector3(4.6, 3.3, 5.8), Vector3(0, 0.9, 0.4), Vector3(3.2, 2.7, 5.6))
	await narrar("Quem tem número *baixo*... serve.")
	_sair(gente)


func _a_carga() -> void:
	var gente := [_ator("brutus", 6, 2.6, -1.5, "apontar", 1.15)]
	gente[0].olhar(P + Vector3(-2, 0, 0.5))
	for i in CARREGADORES:
		var f := _ator("serva" if i % 2 == 0 else "servo", 1, -1.2 - i * 1.5, 0.6, "carregar", 0.92)
		f.carregar_caixa()
		f.ir(f.global_position + Vector3(6.0, 0, 0), 5.6, "carregar", 0.95)
		gente.append(f)
	_plano_fixo(Vector3(-1.6, 1.5, 5.6), Vector3(0.2, 1.3, 0), Vector3(0.4, 1.5, 5.2), 5.0)
	await narrar("Carrega, limpa, abaixa a cabeça. E *ninguém* nunca mudou de número.")
	_sair(gente)


func _a_heroi() -> void:
	heroi = _ator("heroi", 1, 0, 0, "carregar", 0.96)
	heroi.carregar_caixa()
	heroi.global_position = P + Vector3(0, 0, -2.2)
	heroi.ir(P + Vector3(0, 0, 0.6), 3.6, "carregar", 0.85)
	_corte(P + Vector3(0.9, 1.5, 4.8), P + Vector3(0, 1.55, -1.5))
	_mover(P + Vector3(0.6, 1.6, 4.0), P + Vector3(0, 1.65, 0.6), 3.4)
	await narrar("Esse aqui nasceu *nível 1*.", 0.8)


func _a_caixa() -> void:
	var brutus := _ator("brutus", 6, 2.3, 0.2, "cruzados", 1.15)
	brutus.name = "Brutus"
	brutus.olhar(P)
	heroi.global_position = P
	heroi.rotation.y = PI * 0.5
	heroi.tocar("carregar")
	_plano_fixo(Vector3(0.9, 1.5, 5.4), Vector3(1.0, 1.3, 0), Vector3(1.0, 1.4, 4.6))
	get_tree().create_timer(1.5, false).timeout.connect(_derrubar_caixa)
	await narrar("Um dia, ele deixou cair *uma caixa*.")
	if not pular:
		brutus.tocar("apontar", 1.0, true)
		await _espera(0.7)


func _derrubar_caixa() -> void:
	if not is_instance_valid(heroi) or not heroi._caixa:
		return
	heroi.largar()
	heroi.tocar("cabisbaixo")
	Fx.detritos(P + Vector3(0.7, 0.4, 0), Color(0.52, 0.36, 0.20), 12, 0.16)
	Fx.tocar("quebra", P)


func _a_licao() -> void:
	var brutus: Figurante = get_node("Brutus")
	_derrubar_caixa()
	_corte(P + Vector3(2.9, 1.7, 3.0), P + Vector3(0.7, 1.4, 0))
	brutus.ir(P + Vector3(1.25, 0, 0), 0.5)
	await _espera(0.5)
	brutus.tocar("soco2", 0.8, true)
	await _espera(0.16)
	if pular:
		return
	_pancada(P + Vector3(0.2, 1.5, 0))
	heroi.cair()
	heroi.rotation.y = PI * 0.5
	var voo := create_tween()
	voo.tween_property(heroi, "global_position", P + Vector3(-1.6, 0.8, 0), 0.18)
	voo.tween_property(heroi, "global_position", P + Vector3(-3.0, 0, 0), 0.22)
	_corte(P + Vector3(-4.6, 0.7, 3.4), P + Vector3(-1.2, 1.1, 0))
	_mover(P + Vector3(-4.9, 0.8, 3.0), P + Vector3(-1.6, 1.0, 0), 3.6)
	get_tree().create_timer(0.7, false).timeout.connect(brutus.tocar.bind("cruzados"))
	await narrar("E aprendeu o que acontece com quem é *fraco*.", 0.3)
	_sair([brutus])


func _a_soco() -> void:
	var caixote: Node3D = load("res://modelos/caixote.glb").instantiate()
	Fx.estilizar(caixote, false)
	add_child(caixote)
	caixote.global_position = P + Vector3(1.15, 0, 0)
	heroi.queue_free() # outro ator, já de pé e com o número no lugar
	heroi = _ator("heroi", 1, 0, 0, "cabisbaixo", 0.96)
	heroi.rotation.y = PI * 0.5
	_plano_fixo(Vector3(0.4, 1.5, 5.0), Vector3(0.4, 1.3, 0), Vector3(0.5, 1.4, 3.7), 2.8)
	await narrar("Com raiva, ele socou a primeira coisa que viu.", 0.0)
	if pular:
		return
	heroi.tocar("soco2", 0.7, true)
	await _espera(0.19)
	_pancada(P + Vector3(0.9, 1.1, 0))
	caixote.queue_free()
	Fx.detritos(P + Vector3(1.2, 0.6, 0), Color(0.52, 0.36, 0.20), 18, 0.2, Vector3(3, 2, 0))
	Fx.tocar("quebra", P)
	await _espera(0.7)


func _a_mudou() -> void:
	heroi.rotation.y = 0.0
	heroi.tocar("maos")
	_corte(P + Vector3(0.25, 0.95, 3.7), P + Vector3(0, 1.62, 0))
	_mover(P + Vector3(0.1, 0.95, 3.1), P + Vector3(0, 1.62, 0), 2.6)
	await _espera(0.45)
	heroi.subir(2)
	Fx.onda(P, 3.5, Color(1.0, 0.86, 0.2, 0.8))
	Fx.tocar("nivel")
	await narrar("E o número... *mudou*.", 0.5)
	heroi.olhar(P + Vector3(0.2, 0, 5))
	heroi.tocar("calmo")
	await narrar("Ele era o único que conseguia *subir de nível*.")


func _a_decisao() -> void:
	var gente: Array = []
	var lista := [["mestre", 16, 1.02], ["vulcano", 12, 1.1], ["zeca", 9, 1.03], ["brutus", 6, 1.15], ["nara", 3, 0.95]]
	for i in lista.size():
		var f := _ator(lista[i][0], lista[i][1], [0.0, -2.0, 2.0, 4.0, -4.0][i], -5.0 - absf([0.0, 1.0, 1.0, 2.0, 2.0][i]) * 0.5, "cruzados", lista[i][2])
		gente.append(f)
	heroi.global_position = P + Vector3(0.05, 0, 1.0)
	heroi.rotation.y = PI
	heroi.tocar("parado")
	_plano_fixo(Vector3(0.9, 1.3, 5.6), Vector3(0, 1.7, -3), Vector3(0.6, 1.2, 4.4), 4.5)
	await narrar("Então ele decidiu: os que mandam vão cair. *Um por um*.", 0.4)
	_sair(gente)


func _a_titulo() -> void:
	_preto.color.a = 1.0
	var t: Label = jogo.ui._rotulo("PUNHOS DA METRÓPOLE", 74, Color(1.0, 0.62, 0.12))
	t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_faixas.add_child(t)
	Fx.tocar("explosao")
	await _espera(1.8)
	t.queue_free()


# ------------------------------------------------------------------ capítulos

func _nivel() -> int:
	return Dados.nivel


## Aparência de quem o jogador acabou de derrubar.
func _ultimo() -> Dictionary:
	for i in range(Dados.derrotados.size() - 1, -1, -1):
		for d in Dados.npcs:
			if d.id == Dados.derrotados[i]:
				return d
	return Dados.npcs[0]


func _primeiro() -> Array:
	return [_p_caiu, _p_viram, _p_levantou]


func _p_caiu() -> void:
	var d := _ultimo()
	var caido := _ator(d.get("modelo", d.id), d.nivel, 1.7, 0.3, "calmo", d.escala)
	caido.cair()
	heroi = _ator("heroi", _nivel(), -0.4, 0, "calmo")
	heroi.numerar(_nivel(), Figurante.COR_HEROI)
	_plano_fixo(Vector3(1.4, 0.8, 5.0), Vector3(0.4, 1.3, 0), Vector3(0.6, 0.9, 4.2))
	await narrar("Nessa cidade, quem nasceu nível 1 *nunca* derrubou ninguém.")
	if pular:
		return
	_corte(P + Vector3(-0.2, 1.7, 2.6), P + Vector3(-0.4, 1.8, 0))
	Fx.tremer(0.3)
	await narrar("Até *hoje*.", 0.5)
	caido.queue_free()
	heroi.queue_free()


func _p_viram() -> void:
	for i in 5:
		var f := _ator("serva" if i % 2 == 0 else "servo", 1, -3.0 + i * 1.5, -absf(i - 2) * 0.5, "ajoelhado", 0.92)
		f.add_to_group("plateia")
	_plano_fixo(Vector3(-1.0, 1.2, 5.6), Vector3(0, 0.9, 0), Vector3(0, 1.2, 4.8))
	await narrar("E os que serviam *viram* tudo.")


func _p_levantou() -> void:
	var gente := get_tree().get_nodes_in_group("plateia")
	_corte(P + Vector3(0.3, 1.0, 3.4), P + Vector3(0, 1.1, 0))
	_mover(P + Vector3(0.2, 1.3, 3.6), P + Vector3(0, 1.6, 0), 2.2)
	gente[2].tocar("calmo", 0.7)
	await narrar("Uma pessoa *levantou* a cabeça.", 0.8)
	_sair(gente)


func _dez() -> Array:
	return [_d_caidos, _d_levantam, _d_medo]


func _d_caidos() -> void:
	var gente: Array = []
	var modelos := ["tico", "nara", "brutus", "zeca", "vulcano", "nara", "tico", "zeca"]
	for i in modelos.size():
		var f := _ator(modelos[i], 1, -3.6 + (i % 4) * 2.3, -0.4 - (i / 4) * 2.6)
		f.cair()
		f._numero.visible = false
		gente.append(f)
	heroi = _ator("heroi", _nivel(), -0.1, 1.2)
	heroi.numerar(_nivel(), Figurante.COR_HEROI)
	gente.append(heroi)
	_plano_fixo(Vector3(4.4, 4.2, 6.4), Vector3(0, 0.6, -0.8), Vector3(3.0, 3.4, 6.6))
	await narrar("*Dez* fortes já caíram.", 0.6)
	_sair(gente)


func _d_levantam() -> void:
	var gente: Array = []
	for i in 7:
		gente.append(_ator("servo" if i % 2 == 0 else "serva", 1, -3.9 + i * 1.3, -(i % 2) * 1.2, "ajoelhado", 0.92))
	for i in 7:
		get_tree().create_timer(0.5 + i * 0.28, false).timeout.connect(gente[i].tocar.bind("calmo"))
	_plano_fixo(Vector3(-2.0, 1.1, 6.6), Vector3(0, 1.2, 0), Vector3(0.6, 1.4, 6.0))
	await narrar("E quem vivia de joelhos começou a *ficar de pé*.", 0.5)
	_sair(gente)


func _d_medo() -> void:
	var gente := [_ator("mestre", 16, 0, 0, "parado"), _ator("vulcano", 12, -1.6, -0.7, "parado", 1.1), _ator("brutus", 6, 1.7, -0.7, "parado", 1.15)]
	gente[1].rotation.y = -1.1
	gente[2].rotation.y = 1.1
	_plano_fixo(Vector3(2.8, 4.4, 5.6), Vector3(0, 1.1, -0.3), Vector3(1.6, 3.8, 5.0))
	await narrar("Pela primeira vez, os que mandam sentiram *medo*.", 0.4)
	_sair(gente)


func _vinte() -> Array:
	return [_v_joelhos, _v_lembrou, _v_levanta]


func _v_joelhos() -> void:
	heroi = _ator("heroi", _nivel(), 0, -1.4, "cruzados")
	heroi.numerar(_nivel(), Figurante.COR_HEROI)
	var lista := ["vulcano", "brutus", "zeca", "nara"]
	for i in 4:
		var f := _ator(lista[i], [12, 7, 9, 5][i], -2.7 + i * 1.8, 1.5, "ajoelhado", 1.05)
		f.olhar(heroi.global_position)
		f.add_to_group("rendidos")
	_plano_fixo(Vector3(-4.4, 3.0, 5.6), Vector3(0, 0.9, 0.2), Vector3(-3.0, 2.5, 5.4))
	await narrar("*Vinte*. Agora quem abaixa a cabeça é quem mandava.", 0.3)


func _v_lembrou() -> void:
	heroi.tocar("calmo")
	_corte(heroi.global_position + Vector3(0.5, 1.6, 2.9), heroi.global_position + Vector3(0, 1.75, 0))
	_mover(heroi.global_position + Vector3(0.3, 1.65, 2.3), heroi.global_position + Vector3(0, 1.75, 0), 3.4)
	await narrar("Mas ele lembrou do peso *daquela caixa*.", 0.4)


func _v_levanta() -> void:
	var gente := get_tree().get_nodes_in_group("rendidos")
	_plano_fixo(Vector3(4.2, 1.6, 4.6), Vector3(0, 1.3, 0), Vector3(3.6, 1.7, 5.0))
	for i in gente.size():
		get_tree().create_timer(0.9 + i * 0.2, false).timeout.connect(gente[i].tocar.bind("calmo"))
	await narrar("E mandou todo mundo *levantar*.", 0.9)
	_sair(gente + [heroi])


func _dono() -> Array:
	return [_b_loja, _b_sai, _b_numero]


func _b_loja() -> void:
	var l := Cidade.LOJA
	_corte(l + Vector3(6, 2.2, 14), l + Vector3(0, 2.4, 0))
	_mover(l + Vector3(2.5, 1.8, 11), l + Vector3(0, 2.4, 0), 5.0)
	await narrar("Todos os fortes caíram. Mas *alguém* vendia aquela força.")


func _b_sai() -> void:
	var l := Cidade.PORTA_LOJA
	var chefao := Figurante.new().montar("dono", 0, Dados.DONO.escala)
	chefao.name = "Chefao"
	add_child(chefao)
	chefao.global_position = l + Vector3(0, 0, 0.6)
	chefao.ir(l + Vector3(0, 0, 5.4), 4.4, "andar", 0.7)
	_corte(l + Vector3(2.6, 0.5, 11.0), l + Vector3(0, 3.0, 2))
	_mover(l + Vector3(1.8, 0.4, 13.0), l + Vector3(0, 3.4, 5), 4.4)
	for i in 4:
		get_tree().create_timer(0.5 + i, false).timeout.connect(func(): Fx.tremer(0.45); Fx.tocar("forte", l, 0.5))
	await narrar("Ninguém sabia o número dele, porque ninguém *voltou* pra contar.", 0.2)


func _b_numero() -> void:
	var chefao: Figurante = get_node("Chefao")
	var c := Cidade.PORTA_LOJA + Vector3(0, 0, 5.4)
	chefao.global_position = c
	chefao.rotation.y = 0.0
	chefao.tocar("cruzados")
	_corte(c + Vector3(0.8, 3.4, 8.5), c + Vector3(0, 4.3, 0))
	_mover(c + Vector3(0.4, 3.6, 6.8), c + Vector3(0, 4.6, 0), 2.4)
	await _espera(0.4)
	if pular:
		return
	chefao.subir(Dados.DONO.nivel)
	chefao.numerar(Dados.DONO.nivel, Figurante.COR_FORTE)
	_pancada(c + Vector3.UP * 4.0)
	await narrar("*Nível %d*." % Dados.DONO.nivel, 1.0)
