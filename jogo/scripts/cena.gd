class_name Cena
extends Node
## Cutscene final: o dono é arremessado contra a própria loja, o céu escurece e a invasão chega.

signal acabou

var jogo: Node
var chefe: Lutador
var pular := false
var _cam: CameraLuta
var _olho := Vector3.ZERO    # ponto que a câmera enquadra
var _cabeca := 0.0           # quanto o jogador olha para cima
var _faixas: CanvasLayer
var _preto: ColorRect
var _legenda: Label
var _fala: RichTextLabel      # legenda grande do narrador, no estilo dos vídeos curtos
var _plano: Tween             # movimento de câmera em andamento
var trilha := "final"         # faixa pedida à Musica
var ditas: Array = []         # tudo o que o narrador já contou nesta cena


func rodar() -> void:
	_cam = jogo.camera
	_cam.set_physics_process(false)
	_montar_tela()
	_quietos(true)
	await _arremesso()
	if not pular:
		await _ceu()
	if not pular:
		await _invasao()
	await _fechar()
	acabou.emit()


## Durante a cena ninguém passeia e os nomes somem.
func _quietos(sim: bool) -> void:
	for id in jogo.rivais:
		var l: Lutador = jogo.rivais[id]
		if l.apagado:
			continue
		l.parar()
		if l._plaqueta:
			l._plaqueta.visible = not sim
		if is_instance_valid(jogo.cerebros[id]):
			jogo.cerebros[id].process_mode = Node.PROCESS_MODE_DISABLED if sim else Node.PROCESS_MODE_INHERIT


func _montar_tela() -> void:
	_faixas = CanvasLayer.new()
	_faixas.layer = 8
	add_child(_faixas)
	for topo in [true, false]:
		var f := ColorRect.new()
		f.color = Color.BLACK
		f.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE if topo else Control.PRESET_BOTTOM_WIDE)
		if topo:
			f.offset_bottom = 78
		else:
			f.offset_top = -78
		_faixas.add_child(f)
	_legenda = jogo.ui._rotulo("", 24)
	_legenda.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_legenda.offset_top = -62
	_legenda.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_faixas.add_child(_legenda)
	_fala = RichTextLabel.new()
	_fala.bbcode_enabled = true
	_fala.scroll_active = false
	_fala.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fala.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_fala.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_fala.offset_top = -236
	_fala.offset_bottom = -96
	_fala.add_theme_font_size_override("normal_font_size", 50)
	_fala.add_theme_color_override("font_outline_color", Color.BLACK)
	_fala.add_theme_constant_override("outline_size", 18)
	_faixas.add_child(_fala)
	_preto = ColorRect.new()
	_preto.color = Color(0, 0, 0, 0)
	_preto.set_anchors_preset(Control.PRESET_FULL_RECT)
	_faixas.add_child(_preto)


func _process(_delta: float) -> void:
	if not _cam or not is_instance_valid(_cam):
		return
	if _cam.global_position.distance_to(_olho) > 0.1:
		var reto := absf((_olho - _cam.global_position).normalized().y) > 0.99
		_cam.look_at(_olho, Vector3.FORWARD if reto else Vector3.UP)
	# cabeça do jogador inclinada para o céu
	var j: Lutador = jogo.jogador
	if _cabeca > 0.0 and j._esqueleto:
		var osso := j._esqueleto.find_bone("cabeca")
		var pose := j._esqueleto.get_bone_global_pose(osso)
		var repouso := j._esqueleto.get_bone_global_rest(osso)
		pose.basis = Basis(Vector3.RIGHT, -_cabeca) * repouso.basis
		j._esqueleto.set_bone_global_pose(osso, pose)


func _espera(seg: float) -> void:
	var fim := seg
	while fim > 0.0 and not pular:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		fim -= get_process_delta_time()


## Conta uma frase: a legenda entra palavra por palavra, em blocos curtos; *asteriscos* marcam o destaque.
func narrar(texto: String, depois := 0.25) -> void:
	if pular:
		return
	var limpo := texto.replace("*", "")
	ditas.append(limpo)
	var com_voz := Narrador.falar(limpo)
	var bloco: Array = []
	var forte := false
	var palavras := texto.split(" ")
	for i in palavras.size():
		var p := palavras[i]
		var abre := p.begins_with("*")
		forte = forte or abre
		var nua := p.replace("*", "")
		bloco.append([nua, forte])
		if p.trim_prefix("*").contains("*"):
			forte = false
		if bloco.size() == 5 or i == palavras.size() - 1 or (bloco.size() >= 2 and nua.right(1) in [".", ",", ":", "?", "!"]):
			await _mostrar_bloco(bloco)
			bloco = []
	var limite := 4.0
	while com_voz and limite > 0.0 and not pular and Narrador.falando():
		limite -= get_process_delta_time()
		await get_tree().process_frame
	await _espera(depois)
	_fala.text = ""
	if pular:
		Narrador.calar()


func _mostrar_bloco(bloco: Array) -> void:
	var t := ""
	for par in bloco:
		var maiuscula: String = par[0].to_upper()
		t += ("[color=#ffd91f]%s[/color] " if par[1] else "%s ") % maiuscula
	_fala.text = "[center]%s[/center]" % t.strip_edges()
	_fala.pivot_offset = _fala.size * 0.5
	_fala.scale = Vector2.ONE * 1.14
	create_tween().tween_property(_fala, "scale", Vector2.ONE, 0.14)
	var mostradas := 0
	for par in bloco:
		mostradas += par[0].length() + 1
		_fala.visible_characters = mostradas
		await _espera(0.10 + par[0].length() * 0.050)


func _corte(pos: Vector3, olho: Vector3) -> void:
	if _plano:
		_plano.kill()
	_cam.global_position = pos
	_olho = olho


func _mover(pos: Vector3, olho: Vector3, dur: float) -> void:
	if _plano:
		_plano.kill()
	var t := create_tween().set_parallel()
	_plano = t
	t.tween_property(_cam, "global_position", pos, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(self, "_olho", olho, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _escurecer(ate: float, dur: float) -> void:
	create_tween().tween_property(_preto, "color:a", ate, dur)


func _arremesso() -> void:
	var j: Lutador = jogo.jogador
	var loja := Cidade.LOJA
	_escurecer(1.0, 0.25)
	await _espera(0.35)
	# leva os dois para a frente da loja, com o chão inteiro
	jogo.cidade.subsolo.tapar(loja + Vector3(0, 0, 14), 18.0)
	j._interromper()
	j.reviver(loja + Vector3(0, 0, 17))
	j.rotation.y = PI
	j._mudar("cena")
	chefe.dormir(false)
	chefe._interromper()
	if chefe.ragdoll:
		chefe._fim_ragdoll()
	chefe.global_position = loja + Vector3(0, 0.3, 14.6)
	chefe.rotation.y = 0.0
	chefe.set_physics_process(true) # o corpo do nocaute pode ter sido desligado
	chefe._mudar("cena")
	chefe._tocar("dano", 0.3, true)
	_corte(loja + Vector3(11, 2.2, 21), loja + Vector3(0, 2.4, 11))
	j._tocar("segurar", 1.0, true)
	await _espera(0.3)
	_escurecer(0.0, 0.3)
	_mover(loja + Vector3(8, 1.6, 20), loja + Vector3(0, 2.4, 13), 1.3)
	await _espera(1.3)
	# o arremesso
	j._tocar("arremessar", 1.1, true)
	await _espera(0.18)
	Fx.impacto_frame(chefe.centro(), true)
	Fx.tremer(0.8)
	Fx.tocar("forte", j.global_position, 0.6)
	chefe.lancar_ragdoll(Vector3(0, 6.5, -44), 0.0, j)
	chefe._impacto_voo = 0.0
	_corte(loja + Vector3(15, 3.4, 6), loja + Vector3(0, 2.6, 6))
	_mover(loja + Vector3(14, 3.0, 9), loja + Vector3(0, 2.2, 0), 0.5)
	for i in 90:
		await get_tree().physics_frame
		if pular or not chefe.ragdoll or chefe.ragdoll.posicao().z < loja.z + 4.2:
			break
	# a loja vem abaixo com ele
	jogo.cidade.arruinar_loja(true)
	Fx.impacto_frame(loja + Vector3.UP * 2, true)
	jogo.deitar_dono(2.6) # some na explosão e despenca sobre o entulho
	Engine.time_scale = 0.35
	await _espera(0.55)
	Engine.time_scale = 1.0
	await _espera(1.4)
	_mover(loja + Vector3(3.2, 4.6, 8.0), loja + Vector3(0.2, 1.0, 0.7), 2.2) # por cima da placa: o dono estirado
	await narrar("E a loja que vendia força virou *ruína*.", 0.6)


func _ceu() -> void:
	var j: Lutador = jogo.jogador
	j._tocar("calmo", 1.0, true)
	var p := j.global_position
	_corte(p + Vector3(0.5, 1.5, -2.4), p + Vector3(0, 1.6, 0))
	await narrar("Nessa cidade, não tinha mais ninguém *acima* dele.")
	create_tween().tween_property(self, "_cabeca", 0.62, 0.9).set_trans(Tween.TRANS_SINE)
	await _espera(0.7)
	# escurece do nada, no rosto dele
	Fx.tocar("quebra", p, 0.3)
	create_tween().tween_method(jogo.escurecer_ceu, 0.0, 1.0, 1.3)
	await narrar("Nessa *cidade*...", 0.6)


func _invasao() -> void:
	var j: Lutador = jogo.jogador
	var p := j.global_position
	var inv: Invasao = jogo.criar_invasao()
	# por cima do ombro, olhando para o alto da praça
	j.rotation.y = 0.0
	_corte(p + Vector3(1.6, 1.0, -4.5), p + Vector3(0, 24, 18))
	var t := create_tween()
	t.tween_property(inv, "chegada", 1.0, 4.2)
	_mover(p + Vector3(1.2, 0.8, -4.0), p + Vector3(0, 60, 40), 4.0)
	Fx.tremer(0.8)
	Fx.tocar("forte", p, 0.35)
	await _espera(4.4)
	# a cidade inteira tomada
	_corte(Vector3(-150, 120, 210), Vector3(40, 120, -20))
	_mover(Vector3(-120, 135, 225), Vector3(60, 125, -20), 3.4)
	create_tween().tween_property(inv, "descida", 1.0, 5.2)
	await narrar("Só que o número dele ficou tão alto... que deu pra ver *do espaço*.")
	# robôs descendo e procurando
	_corte(Vector3(-Cidade.PASSO - 16, 3, 44), Vector3(-Cidade.PASSO, 30, 92))
	_mover(Vector3(-Cidade.PASSO - 14, 3, 40), Vector3(-Cidade.PASSO, 20, 90), 4.6)
	await _espera(5.2)
	if pular:
		return
	# nas ruínas: o dono acabado e o pilar que cai do céu
	var loja := Cidade.LOJA
	_corte(loja + Vector3(5.0, 4.4, 6.4), loja + Vector3(0.6, 1.0, 0.7))
	_mover(loja + Vector3(3.2, 4.0, 5.8), loja + Vector3(0.8, 1.0, 0.7), 1.6)
	await _espera(1.7)
	jogo.cidade.criar_pilar(true)
	_mover(loja + Vector3(6.5, 4.2, 11.5), loja + Vector3(0, 4.2, -2.0), 0.6)
	await _espera(2.6)
	# a equipe pousa na praça
	var equipe: Array = jogo.criar_aliens(26.0)
	_quietos(true)
	var luz := OmniLight3D.new()
	luz.light_color = Color(0.92, 0.88, 1.0)
	luz.light_energy = 3.0
	luz.omni_range = 22.0
	luz.position = Vector3(2, 6, 14)
	add_child(luz)
	_corte(Vector3(3.5, 1.2, 12), Vector3(0, 9, 24))
	_mover(Vector3(-1.5, 1.3, 13.5), Vector3(0, 2.2, 24), 2.0)
	for i in 180:
		await get_tree().physics_frame
		if pular or equipe.all(func(a): return a.is_on_floor()):
			break
	for a in equipe:
		Fx.detritos(a.global_position, Color(0.42, 0.40, 0.37), 5, 0.12, Vector3.UP * 3.0, 1.0)
	Fx.onda(equipe[0].global_position, 9.0, Color(0.8, 0.5, 1.0, 0.8))
	Fx.tremer(1.0)
	Fx.tocar("forte", equipe[0].global_position, 0.45)
	await _espera(1.0)
	_legenda.text = "— O sinal veio daqui. Encontrem o humano."
	_mover(Vector3(-0.8, 1.7, 18.2), Vector3(0, 2.0, 24), 3.0)
	equipe[0]._tocar("bloqueio", 0.6)
	await _espera(3.6)
	_legenda.text = ""


func _fechar() -> void:
	Engine.time_scale = 1.0
	_legenda.text = ""
	_fala.text = ""
	# garante o estado final mesmo quando a cena foi pulada
	jogo.cidade.arruinar_loja(false)
	jogo.cidade.criar_pilar()
	jogo.deitar_dono(0.4)
	jogo.escurecer_ceu(1.0)
	jogo.criar_invasao().pronta()
	for a in jogo.criar_aliens(0.0): # pulando a cena no meio da descida, eles ficariam no ar
		if not a.is_on_floor():
			a.global_position.y = 0.0
			a.velocity = Vector3.ZERO
	_quietos(false)
	pular = false
	_escurecer(1.0, 0.8)
	await _espera(0.9)
	_cabeca = 0.0


func _exit_tree() -> void:
	Narrador.calar()
	Engine.time_scale = 1.0
