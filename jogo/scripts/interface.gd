class_name Interface
extends CanvasLayer
## HUD da luta e telas de menu.

var _hud: Control
var _barras := {}
var _menu: Control
var _msg: Label
var _painel_r: Control
var _info: Label
var _msg_tempo := 0.0
var jogador: Lutador
var rival: Lutador
var dica := ""
var _status: Label
var _bolso: Label
var mapa: Minimapa


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	_hud = Control.new()
	_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud)
	_msg = _rotulo("", 40, Color(1, 0.85, 0.2))
	_msg.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_msg.anchor_left = 0.0
	_msg.anchor_right = 1.0
	_msg.offset_left = 210
	_msg.offset_right = -210
	_msg.offset_top = 130
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_msg)


func _rotulo(texto: String, tam: int, cor := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = texto
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", cor)
	l.add_theme_color_override("font_outline_color", Color(0.07, 0.03, 0.12))
	l.add_theme_constant_override("outline_size", maxi(tam / 4, 5))
	return l


func _barra(cor: Color, alt: int, larg: int) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(larg, alt)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fundo := StyleBoxFlat.new()
	fundo.bg_color = Color(0.08, 0.05, 0.12, 0.85)
	fundo.set_corner_radius_all(3)
	var cheio := StyleBoxFlat.new()
	cheio.bg_color = cor
	cheio.set_corner_radius_all(3)
	b.add_theme_stylebox_override("background", fundo)
	b.add_theme_stylebox_override("fill", cheio)
	return b


func mensagem(texto: String, dur := 2.0, cor := Color(1, 0.85, 0.2)) -> void:
	_msg.text = texto
	_msg.add_theme_color_override("font_color", cor)
	_msg_tempo = dur


func montar_hud(j: Lutador, r: Lutador) -> void:
	limpar()
	jogador = j
	rival = r
	mapa = Minimapa.new()
	mapa.position = Vector2(20, 14)
	mapa.jogador = j
	mapa.rival = r
	_hud.add_child(mapa)
	_hud.add_child(_painel(j, "j", false))
	if r:
		_painel_r = _painel(r, "r", true)
		_hud.add_child(_painel_r)
	_info = _rotulo("", 18)
	_info.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_info.offset_left = 20
	_info.offset_top = -88
	_hud.add_child(_info)


## Muda só o adversário mostrado (contra vários ao mesmo tempo).
func trocar_rival(r: Lutador) -> void:
	if not mapa:
		return
	if _painel_r and is_instance_valid(_painel_r):
		_painel_r.queue_free()
	rival = r
	mapa.rival = r
	_painel_r = _painel(r, "r", true)
	_hud.add_child(_painel_r)


func _painel(l: Lutador, chave: String, direita: bool) -> Control:
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 3)
	if direita:
		v.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		v.offset_left = -440
		v.offset_right = -20
	else:
		v.offset_left = 20 + Minimapa.LADO + 14 # ao lado do minimapa
	v.offset_top = 14
	var titulo := _rotulo("%s   Nv %d · %s · Força %d" % [l.nome, l.nivel, Dados.titulo(l.nivel), l.forca], 20)
	v.add_child(titulo)
	if not direita:
		_status = titulo
	_barras[chave + "vida"] = _barra(Color(0.95, 0.25, 0.25), 22, 420)
	v.add_child(_barras[chave + "vida"])
	if not direita:
		# treino: quanto falta para o próximo ponto de força e de velocidade
		_barras["treino_f"] = _barra(Color(1.0, 0.58, 0.15), 7, 260)
		_barras["treino_v"] = _barra(Color(0.3, 0.75, 1.0), 7, 260)
		for k in ["treino_f", "treino_v"]:
			_barras[k].size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			v.add_child(_barras[k])
		_bolso = _rotulo("", 18, Color(0.6, 1.0, 0.55))
		v.add_child(_bolso)
	return v


func _process(delta: float) -> void:
	if _msg_tempo > 0.0:
		_msg_tempo -= delta
		if _msg_tempo <= 0.0:
			_msg.text = ""
	if not jogador or not is_instance_valid(jogador) or _barras.is_empty():
		return
	for par in [["j", jogador], ["r", rival]]:
		var l: Lutador = par[1]
		if l and is_instance_valid(l) and _barras.has(par[0] + "vida"):
			_barras[par[0] + "vida"].value = 100.0 * l.vida / l.vida_max
	if _barras.has("treino_f") and _status:
		_status.text = "Você   Nv %d · %s · Força %d · Vel %d" % [Dados.nivel, Dados.titulo(Dados.nivel), Dados.forca, Dados.vel]
		_barras["treino_f"].value = 100.0 * Dados.treino_forca / Dados.custo_forca()
		_barras["treino_v"].value = 100.0 * Dados.treino_vel / Dados.custo_vel()
		var efeito := "   ·   ESTEROIDE x%d (%d s)" % [int(Dados.boost_mult), ceili(Dados.boost_tempo)] if Dados.boost_tempo > 0.0 else ""
		var infinito := "   ·   TREINO INFINITO x%d" % int(Dados.mult_infinito) if Dados.mult_infinito > 1.0 else ""
		var caidos := "   ·   Derrotados %d/%d" % [Dados.npcs_vencidos(), Dados.npcs.size()]
		_bolso.text = "R$ %d%s%s%s" % [Dados.dinheiro, caidos, infinito, efeito]
	if _info:
		var t := "Botão esq.: combo · Segurar dir.: agarrar · E: defender · Espaço: pular · W W: correr\nEspaço + esq.: jogar para o alto · No ar: clique sem parar, ou espaço + esq.: golpe no chão · F: desafiar · Esc: pausa"
		if jogador.estado == "parede":
			t = "CORRENDO NA PAREDE!  W: subir · " + ("Espaço: despencar com ele até o chão (quanto mais alto, pior)" if jogador.preso else "Espaço: saltar · esq.: quebrar o que está à frente")
		elif jogador.sem_freio:
			t = "INVESTIDA SEM FREIO!  A, D: virar · solte o botão direito: arremessar"
			if jogador.soltando > 0.0:
				t += "\n%s está se soltando: %d de %d s" % [jogador.preso.nome if jogador.preso else "Ele", int(jogador.soltando), int(Lutador.TEMPO_SOLTAR)]
		elif jogador.estado == "agarrado" and jogador.preso_por and jogador.preso_por.sem_freio:
			t = "INVESTIDA!  Segure o botão direito para se soltar: %d de %d s" % [int(jogador.preso_por.soltando), int(Lutador.TEMPO_SOLTAR)]
		elif jogador.estado == "agarrando":
			t = "SEGURANDO!  W W: investida · C: body slam · A, D: girar · solte o botão direito: arremessar · esq.: socar"
		elif jogador.estado == "agarrado":
			t = "AGARRADO!  Clique no botão direito para se soltar"
		elif jogador.estado == "erguendo":
			t = "Clique para arremessar · Segure o botão direito e alterne A, D para girar; solte para arremessar"
		elif dica != "":
			t = dica + "\n" + t
		_info.text = t


func limpar() -> void:
	for f in _hud.get_children():
		f.queue_free()
	_barras.clear()
	_info = null
	_status = null
	_bolso = null
	mapa = null
	jogador = null
	rival = null
	fechar_menu()
	_msg.text = ""


func fechar_menu() -> void:
	if _menu:
		_menu.queue_free()
		_menu = null


## itens: [[texto, Callable, habilitado]]
func menu(titulo: String, texto: String, itens: Array, fundo := 0.62) -> void:
	fechar_menu()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_menu = ColorRect.new()
	_menu.color = Color(0.06, 0.03, 0.13, fundo)
	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_menu)
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(c)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	c.add_child(v)
	var t := _rotulo(titulo, 52, Color(1.0, 0.62, 0.12))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	if texto != "":
		var corpo := _rotulo(texto, 19)
		corpo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(corpo)
	var primeiro: Button = null
	for item in itens:
		var b := Button.new()
		b.text = item[0]
		b.custom_minimum_size = Vector2(440, 40)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.add_theme_font_size_override("font_size", 21)
		b.disabled = item.size() > 2 and not item[2]
		b.pressed.connect(item[1])
		v.add_child(b)
		if primeiro == null and not b.disabled:
			primeiro = b
	if primeiro:
		primeiro.grab_focus.call_deferred()
