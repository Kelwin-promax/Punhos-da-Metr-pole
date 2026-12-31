extends Node3D
## Fluxo do jogo: menu, cidade livre (treino, desafios, lutas), loja e ficha.

# onde cada rival fica esperando
const PONTOS := {
	"tico": Vector3(-9, 0, 9), "nara": Vector3(15, 0, 12), "brutus": Vector3(-14, 0, -8),
	"zeca": Vector3(14, 0, -18), "vulcano": Vector3(6, 0, -66), "mestre": Vector3(66, 0, 6),
}
const VISAO := 38.0          # até onde um alienígena enxerga o jogador
const TREGUA := 6.0          # segundos para se situar antes de a caçada começar
# quantos fortes precisam cair para cada capítulo da história
const CAPITULOS := [[20, "vinte"], [10, "dez"], [1, "primeiro"]]
const INICIO := Vector3(0, 0, 14)

var ui: Interface
var mundo: Node3D
var cidade: Cidade
var camera: CameraLuta
var jogador: Lutador
var rival: Lutador
var rivais := {}
var cerebros := {}
var modo := "menu"
var acabou := false
var _desafiado: Lutador
var _na_fila: Array = [] # derrubados durante outra luta: cobram depois
var _toque_w := 0
var _correndo := false
var _embaixo := false
var _escuro := 0.0
var em_cena := false
var cena: Cena
var invasao: Invasao
var cacadores: Array = []   # alienígenas que já viram o jogador e estão atrás dele
var caca_ligada := true
var _sumiu := {}            # há quanto tempo cada caçador perdeu o jogador de vista
var _tregua := 0.0
var _ceu: ShaderMaterial
var _env: Environment
var _sol: DirectionalLight3D
var _lanterna: OmniLight3D
var _ronda := 0.0
var musica: Musica
var servidao: Servidao
var historia_ligada := OS.get_cmdline_user_args().is_empty() # os testes ligam quando precisam


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var ambiente := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var ceu := Sky.new()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/ceu.gdshader")
	ceu.sky_material = mat
	env.sky = ceu
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 4.0
	env.fog_enabled = true
	env.fog_sky_affect = 0.0
	ambiente.environment = env
	add_child(ambiente)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-42, -38, 0)
	sol.shadow_enabled = true
	sol.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sol.directional_shadow_max_distance = 40.0
	add_child(sol)
	_env = env
	_ceu = mat
	_sol = sol
	_lanterna = OmniLight3D.new()
	_lanterna.light_color = Color(1.0, 0.88, 0.65)
	_lanterna.light_energy = 3.0
	_lanterna.omni_range = 26.0
	_lanterna.visible = false
	add_child(_lanterna)
	ui = Interface.new()
	add_child(ui)
	musica = Musica.new()
	add_child(musica)
	Narrador.voz()
	ir_menu()
	if not OS.get_cmdline_user_args().is_empty():
		var teste: Node = load("res://scripts/teste.gd").new()
		teste.jogo = self
		add_child(teste)


func _novo_mundo() -> void:
	get_tree().paused = false
	Fx.limpar()
	if mundo:
		remove_child(mundo)
		mundo.queue_free()
	mundo = Node3D.new()
	mundo.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(mundo)
	Fx.mundo = mundo
	cidade = Cidade.new()
	mundo.add_child(cidade)
	camera = CameraLuta.new()
	camera.far = 560.0
	mundo.add_child(camera)
	Fx.camera = camera
	jogador = null
	rival = null
	rivais = {}
	cerebros = {}
	_desafiado = null
	_na_fila = []
	acabou = false
	_correndo = false
	em_cena = false
	cena = null
	invasao = null
	servidao = null
	cacadores = []
	_sumiu = {}
	_tregua = TREGUA
	_escuro = 0.0
	_ambientar(false, true)


func _dados_jogador() -> Dictionary:
	return {"id": "heroi", "nome": "Você", "nivel": Dados.nivel, "forca": Dados.forca, "vel": Dados.vel,
		"res": Dados.res, "escala": 1.0}


func _criar_lutador(dados: Dictionary, pos: Vector3, olhar: float, pacifico := false) -> Lutador:
	var l := Lutador.new().configurar(dados)
	l.pacifico = pacifico
	mundo.add_child(l)
	l.global_position = pos
	l.rotation.y = olhar
	return l


# ------------------------------------------------------------------ menus

func _item_impacto(voltar: Callable) -> Array:
	return ["Impact frames (clarões): %s" % ("LIGADO" if Dados.impact_frames else "DESLIGADO"), func():
		Dados.impact_frames = not Dados.impact_frames
		Dados.salvar()
		voltar.call()]


func _item_narracao(voltar: Callable) -> Array:
	return ["Voz do narrador: %s" % ("LIGADA" if Dados.narracao else "DESLIGADA"), func():
		Dados.narracao = not Dados.narracao
		Dados.salvar()
		voltar.call()]


func ir_menu() -> void:
	modo = "menu"
	Dados.salvar()
	_novo_mundo()
	ui.limpar()
	camera.position = Vector3(1.0, 2.4, 20.0)
	camera.look_at(Vector3(0, 2.2, 0))
	_criar_lutador(_dados_jogador(), Vector3(4.2, 0, 14.0), 0.0)
	ui.menu("PUNHOS DA METRÓPOLE",
		"Nível %d · %s · R$ %d · Rivais vencidos %d/%d" % [Dados.nivel, Dados.titulo(Dados.nivel), Dados.dinheiro,
			Dados.npcs_vencidos(), Dados.npcs.size()], [
		["JOGAR", iniciar_cidade],
		["REVER A HISTÓRIA", iniciar_cidade.bind(true)],
		["FICHA DO LUTADOR", ir_ficha.bind(ir_menu)],
		["COMO JOGAR", ir_ajuda],
		_item_impacto(ir_menu),
		_item_narracao(ir_menu),
		["Apagar progresso", confirmar_apagar],
	], 0.35)


func ir_ajuda() -> void:
	ui.menu("COMO JOGAR",
		"Bata em objetos, árvores e paredes: força e velocidade de soco sobem sozinhas.\n"
		+ "Vença rivais para ganhar dinheiro e compre esteroides na loja da praça (G).\n"
		+ "Desafie com F, ou provoque: 3 socos (eles desviam) e a briga começa.\n\n"
		+ "Mover: WASD      Correr: W duas vezes      Câmera: mouse      Esquiva: Shift\n"
		+ "Botão esquerdo: combo      E: defender      Espaço: pular\n"
		+ "Espaço + botão esquerdo: joga para o alto      No ar: clique sem parar\n"
		+ "Segurar botão direito: agarrar; alterne A e D para girar; solte para arremessar\n"
		+ "No ar, espaço + botão esquerdo: golpe no chão, que abre buraco até o esgoto\n"
		+ "Agarrando, C: body slam. Girar e arremessar também vale para objetos\n"
		+ "Agarrando, aperte W duas vezes: corre com ele pelo pescoço, atropelando tudo\n"
		+ "Correndo, botão esquerdo: soco que lança longe conforme o seu nível (e arruma briga)\n"
		+ "Correndo, pule contra uma parede alta: corre nela (velocidade 4+). Espaço salta, soco quebra o que está à frente\n"
		+ "Na investida, pule contra a parede e aperte espaço lá em cima: body slam da altura\n"
		+ "Agarraram você? Um clique no botão direito solta",
		[["Voltar", ir_menu]], 0.85)


func confirmar_apagar() -> void:
	ui.menu("APAGAR PROGRESSO?", "Força, velocidade, dinheiro e rivais vencidos voltam ao começo. Não dá para desfazer.", [
		["Não, voltar", ir_menu],
		["Sim, apagar tudo", func():
			Dados.apagar()
			ir_menu()],
	], 0.85)


func ir_ficha(voltar: Callable) -> void:
	var poderes := ""
	for p in Dados.PODERES:
		poderes += "%s Força %d: %s\n" % ["✔" if Dados.forca >= p[0] else "✖", p[0], p[1]]
	ui.menu("FICHA DO LUTADOR",
		"Nível %d · %s\nForça %d (%d%% para a próxima) · Velocidade %d (%d%%) · Resistência %d\n\n%s" % [
			Dados.nivel, Dados.titulo(Dados.nivel), Dados.forca, int(100.0 * Dados.treino_forca / Dados.custo_forca()),
			Dados.vel, int(100.0 * Dados.treino_vel / Dados.custo_vel()), Dados.res, poderes], [["Voltar", voltar]], 0.85)


func ir_loja() -> void:
	get_tree().paused = true
	var itens := []
	for i in Dados.ESTEROIDES.size():
		var e: Dictionary = Dados.ESTEROIDES[i]
		itens.append(["%s — treino x%d por %d s — R$ %d" % [e.nome, int(e.mult), int(e.tempo), e.preco], func():
			if Dados.comprar(i):
				Fx.tocar("nivel")
				ui.mensagem("%s: treino x%d!" % [e.nome, int(Dados.boost_mult)], 3.0)
				ir_loja() # continua na loja, para comprar mais doses
			, Dados.dinheiro >= e.preco])
	itens.append(["Sair da loja", _continuar])
	ui.menu("LOJA DE ESTEROIDES", "Seu dinheiro: R$ %d\nDerrote rivais para ganhar mais. As doses se somam: multiplicador e tempo.\nAgora: %s" % [Dados.dinheiro,
		"treino x%d por %d s" % [int(Dados.boost_mult), ceili(Dados.boost_tempo)] if Dados.boost_tempo > 0.0 else "nenhum efeito"],
		itens, 0.7)


# ------------------------------------------------------------------ cidade

func _capturar_mouse() -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func iniciar_cidade(rever := false) -> void:
	modo = "cidade"
	_novo_mundo()
	jogador = _criar_lutador(_dados_jogador(), INICIO, PI)
	jogador.nocauteado.connect(_fim_de_luta)
	jogador.treinou.connect(_treinar)
	jogador.derrubou_correndo.connect(_derrubado)
	camera.seguir = jogador
	camera.position = INICIO + Vector3(0, 3, 7)
	var pontos := _espalhar(Dados.npcs.size() - PONTOS.size())
	for dados in Dados.npcs:
		_criar_npc(dados, PONTOS[dados.id] if PONTOS.has(dados.id) else pontos.pop_back())
	if "dono" in Dados.derrotados: # depois do fim da demo a cidade continua invadida
		cidade.arruinar_loja(false)
		cidade.criar_pilar()
		_criar_npc(Dados.DONO, Cidade.LOJA)
		deitar_dono(0.4)
		escurecer_ceu(1.0)
		criar_invasao().pronta()
		criar_aliens(0.0)
	elif Dados.venceu_todos():
		_surgir_dono()
	servidao = Servidao.new()
	servidao.jogo = self
	mundo.add_child(servidao)
	ui.montar_hud(jogador, null)
	ui.mensagem("Bata nas coisas para ficar forte. F ou 3 socos para arrumar briga.", 4.0, Color.WHITE)
	_capturar_mouse()
	if rever or (historia_ligada and not "abertura" in Dados.historia):
		contar("abertura")


func _criar_npc(dados: Dictionary, pos: Vector3) -> Lutador:
	var l := _criar_lutador(dados, pos, atan2(-pos.x, -pos.z), true)
	l.nocauteado.connect(_fim_de_luta)
	l.provocado.connect(desafiar)
	var cerebro := IA.new()
	cerebro.eu = l
	cerebro.casa = pos
	mundo.add_child(cerebro)
	rivais[dados.id] = l
	cerebros[dados.id] = cerebro
	if dados.id in Dados.derrotados: # quem já caiu continua apagado no chão
		l.apagar()
		l.visible = false
		l.set_physics_process(false)
		cerebro.process_mode = Node.PROCESS_MODE_DISABLED
	return l


# ------------------------------------------------------------------ a história

## O capítulo que a última vitória abriu, se houver.
func _capitulo() -> String:
	if not historia_ligada or "dono" in Dados.derrotados:
		return ""
	if Dados.venceu_todos():
		return "" if "dono" in Dados.historia else "dono"
	for c in CAPITULOS:
		if Dados.npcs_vencidos() >= c[0]:
			return "" if c[1] in Dados.historia else c[1]
	return ""


## Interrompe o jogo para uma cena narrada e devolve tudo como estava.
func contar(nome: String) -> void:
	em_cena = true
	jogador.parar()
	ui.limpar()
	var h := Historia.new()
	h.jogo = self
	h.nome = nome
	h.trilha = nome
	cena = h
	mundo.add_child(cena)
	var meu_mundo := mundo
	cena.acabou.connect(func():
		if mundo != meu_mundo:
			return
		em_cena = false
		cena.queue_free()
		cena = null
		if not nome in Dados.historia:
			Dados.historia.append(nome)
		if nome == "abertura" and Dados.forca == 1 and Dados.vel == 1: # o número mudou de verdade
			Dados.forca = 2
			Dados.vel = 2
			_atualizar_jogador()
		Dados.salvar()
		camera.set_physics_process(true)
		ui.montar_hud(jogador, null)
		if nome == "dono":
			_avisar_dono()
		elif nome == "abertura":
			ui.mensagem("Derrube os fortes, um por um. Bata nas coisas para subir de nível; F ou 3 socos para arrumar briga.", 6.0, Color.WHITE))
	cena.rodar()


func _avisar_dono() -> void:
	ui.mensagem("Não sobrou ninguém de pé. %s, o dono da loja de esteroides, saiu para a praça!" % Dados.DONO.nome, 7.0, Color(1, 0.4, 0.2))


func _faixa() -> String:
	if modo == "menu":
		return "menu"
	if em_cena and cena:
		return cena.trilha
	if rival:
		return "chefe" if rival.equipe != "" or rival.modelo_id == "dono" else "luta"
	return "invasao" if invasao else "cidade"


## Todos os NPCs caíram: o dono da loja sai para resolver pessoalmente.
func _surgir_dono() -> void:
	if rivais.has("dono"):
		return
	var l := _criar_npc(Dados.DONO, Cidade.PORTA_LOJA + Vector3(0, 0, 3))
	l.rotation.y = 0.0
	Fx.tremer(0.8)
	_avisar_dono.call_deferred()


## O dono termina estirado em cima do que sobrou da loja.
func deitar_dono(altura: float) -> void:
	var dono: Lutador = rivais.get("dono")
	if not dono:
		return
	var alvo := Cidade.LOJA + Vector3(0, 1.0, 0.9)
	if dono.ragdoll and dono.apagado and dono.ragdoll.posicao().distance_to(alvo) < 1.6 and dono.has_meta("bagaco"):
		return # já está lá
	if not dono.has_meta("bagaco"):
		dono.set_meta("bagaco", true)
		dono.virar_bagaco()
	dono.deitar(alvo + Vector3.UP * altura)


func criar_invasao() -> Invasao:
	if not invasao or not is_instance_valid(invasao):
		invasao = Invasao.new()
		mundo.add_child(invasao)
		invasao.montar(cidade)
	return invasao


## Os cinco pousam em cunha na praça; altura > 0 faz a equipe cair do céu.
func criar_aliens(altura: float) -> Array:
	var equipe: Array = []
	for i in Dados.ALIENS.size():
		var dados: Dictionary = Dados.ALIENS[i]
		if not rivais.has(dados.id):
			var lado := 0.0 if i == 0 else (1.0 if i % 2 == 0 else -1.0) * ceilf(i / 2.0)
			var pos := Vector3(lado * 3.4, 0, 24.0 + absf(lado) * 2.6)
			var l := _criar_npc(dados, pos)
			l.global_position.y = altura + (i * 1.5 if altura > 0.0 else 0.0)
			l.rotation.y = PI
			l.equipe = "alien"
			cerebros[dados.id].presa = jogador
		equipe.append(rivais[dados.id])
	return equipe


## 0 = dia, 1 = céu tomado pela invasão.
func escurecer_ceu(q: float) -> void:
	_escuro = q
	_ambientar(_embaixo, true)


## Vencido o dono: cutscene e fim da demo.
func _cutscene(chefe: Lutador) -> void:
	em_cena = true
	jogador.parar()
	jogador.alvo = null
	rival = null
	ui.limpar()
	cena = Cena.new()
	cena.jogo = self
	cena.chefe = chefe
	mundo.add_child(cena)
	var meu_mundo := mundo
	cena.acabou.connect(func():
		if mundo != meu_mundo:
			return
		em_cena = false
		acabou = false
		_tregua = TREGUA
		jogador._mudar("livre")
		jogador.rotation.y = 0.0
		camera.set_physics_process(true)
		camera.giro = PI
		cena.queue_free()
		get_tree().paused = true
		ui.menu("FIM DA DEMO", "Eles procuram alguém. E o mais forte da cidade é você.\n\n"
			+ "Treino infinito x%d liberado · dobra a cada novo derrotado" % int(Dados.mult_infinito), [
			["Continuar na cidade invadida", func():
				ui.montar_hud(jogador, null)
				_continuar()],
			["Voltar ao menu", ir_menu]], 0.97))
	cena.rodar()


## Cruzamentos sorteados pelo mapa inteiro; um terço dos NPCs mora no esgoto.
func _espalhar(n: int) -> Array:
	var sorte := RandomNumberGenerator.new()
	sorte.seed = 7
	var livres: Array = []
	for i in range(1, Cidade.COLUNAS):
		for j in range(1, Cidade.LINHAS):
			if not (i == Cidade.PRACA_COL[1] and j == Cidade.PRACA_LIN[1]):
				livres.append(Vector3(i * Cidade.PASSO - Cidade.MEIA_X, 0, j * Cidade.PASSO - Cidade.MEIA_Z))
	var pontos: Array = []
	for k in n:
		# espalha em fatias da cidade para ninguém ficar amontoado
		var a := int(float(k) * livres.size() / n)
		var b := int(float(k + 1) * livres.size() / n)
		var p: Vector3 = livres[sorte.randi_range(a, maxi(a, b - 1))]
		p += Vector3(sorte.randf_range(-13, 13), 0, sorte.randf_range(-13, 13))
		if k % 3 == 0:
			p.y = Subsolo.FUNDO
		pontos.append(p)
	return pontos


## Quem está longe (ou em outro nível) dorme: o jogo só calcula os NPCs por perto.
func _cuidar_dos_npcs() -> void:
	for id in rivais:
		var l: Lutador = rivais[id]
		var d := l.global_position - jogador.global_position
		if l.apagado:
			l.mostrar_apagado(Vector2(d.x, d.z).length() < 90.0 and absf(d.y) < 7.0)
			continue
		var longe := Vector2(d.x, d.z).length() > (110.0 if absf(d.y) < 7.0 else 30.0)
		var dorme: bool = longe and l.pacifico and not l.ragdoll and l != _desafiado and l.equipe == ""
		l.dormir(dorme)
		if is_instance_valid(cerebros[id]):
			cerebros[id].process_mode = Node.PROCESS_MODE_DISABLED if dorme else Node.PROCESS_MODE_INHERIT


## Debaixo da rua: sem sol, luz esverdeada e neblina escura.
func _ambientar(embaixo: bool, forcar := false) -> void:
	if embaixo == _embaixo and not forcar:
		return
	_embaixo = embaixo
	_sol.visible = not embaixo
	_lanterna.visible = embaixo
	if embaixo:
		_env.background_mode = Environment.BG_COLOR
		_env.background_color = Color(0.03, 0.05, 0.04)
		_env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
		_env.ambient_light_color = Color(0.55, 0.66, 0.54)
		_env.ambient_light_energy = 1.7
		_env.fog_light_color = Color(0.05, 0.09, 0.07)
		_env.fog_density = 0.009
		return
	var q := _escuro
	_env.background_mode = Environment.BG_SKY
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_env.ambient_light_color = Color(0.50, 0.60, 0.80).lerp(Color(0.44, 0.36, 0.62), q)
	_env.ambient_light_energy = lerpf(0.72, 0.85, q)
	_env.fog_light_color = Color(0.72, 0.77, 0.82).lerp(Color(0.13, 0.07, 0.18), q)
	_env.fog_density = lerpf(0.0023, 0.0022, q)
	for par in [["topo", Color(0.13, 0.36, 0.72), Color(0.03, 0.01, 0.07)], ["horizonte", Color(0.78, 0.84, 0.88), Color(0.24, 0.07, 0.28)],
			["chao", Color(0.60, 0.65, 0.69), Color(0.10, 0.04, 0.12)], ["nuvem", Color(1.0, 0.98, 0.94), Color(0.30, 0.10, 0.36)],
			["sol", Color(1.0, 0.88, 0.62), Color(0.45, 0.20, 0.70)]]:
		_ceu.set_shader_parameter(par[0], par[1].lerp(par[2], q))
	_ceu.set_shader_parameter("quantas", 1.0 - q * 0.5)
	_sol.light_energy = lerpf(1.55, 0.45, q)
	_sol.light_color = Color(1.0, 0.90, 0.74).lerp(Color(0.70, 0.45, 1.0), q)


func _process(_delta: float) -> void:
	musica.pedir(_faixa())
	if camera and is_instance_valid(camera):
		_ambientar(camera.global_position.y < -1.0)
		if _embaixo:
			_lanterna.global_position = camera.global_position + camera.global_basis.z * -4.0 + Vector3.UP


## Cada soco que encosta em algo sólido treina o jogador.
func _treinar(forca: float, veloc: float) -> void:
	var subiu := Dados.treinar(forca, veloc)
	if subiu.is_empty():
		return
	subiu = subiu.slice(-2) # com treino de 100x sobem muitos de uma vez
	for i in subiu.size():
		Fx.texto(jogador.centro() + Vector3.UP * (1.2 + i * 0.5), subiu[i], Color(0.4, 1.0, 0.5), 1.1)
	Fx.tocar("nivel")
	_atualizar_jogador()


## Aplica os atributos novos sem curar a vida de graça.
func _atualizar_jogador() -> void:
	var fracao := jogador.vida / jogador.vida_max
	jogador.atualizar_atributos(_dados_jogador())
	jogador.vida = jogador.vida_max * fracao


func _rival_perto(distancia: float) -> Lutador:
	var melhor: Lutador = null
	var menor := distancia
	for l in rivais.values():
		var d: float = l.global_position.distance_to(jogador.global_position)
		if l.pacifico and l.vivo() and d < menor:
			menor = d
			melhor = l
	return melhor


## Atropelado por um soco em corrida, o NPC compra a briga na hora.
func _derrubado(l: Lutador) -> void:
	if l.equipe != "":
		_avistado(l)
	elif rival or _desafiado:
		if not l in _na_fila:
			_na_fila.append(l)
	else:
		desafiar(l, true)


func desafiar(alvo: Lutador, na_hora := false) -> void:
	if alvo.equipe != "" and (rival or _desafiado):
		_avistado(alvo)
		return
	if rival or _desafiado or not alvo.pacifico:
		return
	_desafiado = alvo
	alvo.olhar_para(jogador.global_position)
	Fx.texto(alvo.centro() + Vector3.UP * 1.4, "!", Color(1, 0.25, 0.2), 2.0)
	var meu_mundo := mundo
	if not na_hora:
		await get_tree().create_timer(0.9, false).timeout
	if mundo != meu_mundo:
		return
	_desafiado = null
	rival = alvo
	acabou = false
	if rival.equipe != "" and not rival in cacadores:
		cacadores.append(rival)
		_sumiu[rival] = 0.0
	rival.virar_rival(jogador)
	jogador.alvo = rival
	ui.montar_hud(jogador, rival)
	var dados: Dictionary = _dados_rival(rival)
	ui.mensagem("%s: \"%s\"" % [dados.nome, dados.fala], 3.0, Color.WHITE)


# ------------------------------------------------------------------ a caçada

## O alienígena enxerga o jogador? Em patrulha só vê o que está à frente; já caçando, em toda volta.
func _enxerga(l: Lutador) -> bool:
	var olhos := l.global_position + Vector3.UP * 1.65 * l.escala
	var eu: Vector3 = jogador.ragdoll.posicao() if jogador.ragdoll else jogador.centro() + Vector3.UP * 0.5
	var d := eu - olhos
	var cacando := l in cacadores
	if d.length() > VISAO * (1.7 if cacando else 1.0):
		return false
	var plano := Vector3(d.x, 0, d.z)
	if not cacando and plano.length() > 6.0 and l.frente().dot(plano.normalized()) < 0.35:
		return false
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(olhos, eu, 1 | 2)).is_empty()


func _cacada(delta: float) -> void:
	if not caca_ligada or acabou or not jogador.vivo():
		return
	for d in Dados.ALIENS:
		var l: Lutador = rivais.get(d.id)
		if not l or not l.vivo() or l == _desafiado:
			continue
		if l in cacadores:
			_sumiu[l] = 0.0 if _enxerga(l) else _sumiu.get(l, 0.0) + delta
			var longe := l.global_position.distance_to(jogador.global_position)
			if not l.ragdoll and not l.preso and not l.preso_por and (longe > 130.0 or (_sumiu[l] > 12.0 and longe > 20.0)):
				_despistar(l)
		elif _tregua <= 0.0 and l.pacifico and not l.ragdoll and _enxerga(l):
			_avistado(l)
	# o adversário em foco é sempre o caçador mais próximo
	if cacadores.size() > 1 and rival and rival.equipe != "" and not jogador.preso and not jogador.preso_por:
		var perto := _cacador_perto()
		if perto != rival and perto.global_position.distance_to(jogador.global_position) < rival.global_position.distance_to(jogador.global_position) * 0.7:
			_focar(perto)


func _cacador_perto() -> Lutador:
	var melhor: Lutador = null
	for l in cacadores:
		if l.vivo() and (not melhor or l.global_position.distance_to(jogador.global_position) < melhor.global_position.distance_to(jogador.global_position)):
			melhor = l
	return melhor


func _focar(l: Lutador) -> void:
	rival = l
	jogador.alvo = l
	ui.trocar_rival(l)


## Viu o jogador: parte para cima, mesmo que ele já esteja lutando com outro.
func _avistado(l: Lutador) -> void:
	if acabou or em_cena or not l.vivo() or l in cacadores or l == _desafiado:
		return
	if not rival and not _desafiado:
		Fx.tocar("aura", l.global_position, 1.6)
		desafiar(l)
		return
	cacadores.append(l)
	_sumiu[l] = 0.0
	l.virar_rival(jogador)
	Fx.texto(l.centro() + Vector3.UP * 1.4, "!", Color(1, 0.25, 0.2), 2.0)
	ui.mensagem("%s também viu você!" % l.nome, 2.0, Color(0.9, 0.6, 1.0))


func _despistar(l: Lutador) -> void:
	cacadores.erase(l)
	l.virar_pacifico()
	if l != rival:
		return
	var outro := _cacador_perto()
	if outro:
		_focar(outro)
		return
	jogador.alvo = null
	rival = null
	ui.montar_hud(jogador, null)
	ui.mensagem("Você despistou os alienígenas... por enquanto.", 3.0, Color(0.8, 0.7, 1.0))


## Perdeu para a equipe: fim da linha nesta parte da história.
func _capturado() -> void:
	acabou = true
	Dados.salvar()
	ui.mensagem("VOCÊ FOI CAPTURADO", 3.0, Color(0.85, 0.45, 1.0))
	var meu_mundo := mundo
	await get_tree().create_timer(2.8, false).timeout
	if mundo != meu_mundo:
		return
	em_cena = true
	jogador.alvo = null
	rival = null
	cacadores = []
	ui.limpar()
	cena = Captura.new()
	cena.jogo = self
	mundo.add_child(cena)
	cena.acabou.connect(func():
		if mundo != meu_mundo:
			return
		cena._faixas.visible = false # o preto da cena cobriria o menu
		get_tree().paused = true
		ui.menu("CONTINUA NA PARTE DOIS", "O mais forte da cidade agora é prisioneiro deles.\n", [
			["Voltar para a cidade e tentar de novo", iniciar_cidade],
			["Voltar ao menu", ir_menu]], 1.0))
	cena.rodar()


func _dados_rival(l: Lutador) -> Dictionary:
	for d in Dados.npcs + [Dados.DONO] + Dados.ALIENS:
		if d.id == l.modelo_id:
			return d
	return {}


func _fim_de_luta(caiu: Lutador) -> void:
	if em_cena:
		return
	if caiu == jogador and not cacadores.is_empty():
		if not acabou:
			_capturado()
		return
	# caiu um dos caçadores, mas ainda há outros: a luta continua sem pausa
	if caiu in cacadores or caiu == rival:
		cacadores.erase(caiu)
		if not cacadores.is_empty() and not acabou:
			var frase_ := _premiar(caiu)
			Dados.salvar()
			ui.mensagem(frase_, 2.5, Color(1, 0.3, 0.2))
			if caiu == rival:
				_focar(_cacador_perto())
			return
	if not rival or acabou:
		return
	acabou = true
	var venceu := caiu == rival
	var oponente := rival
	var dados := _dados_rival(oponente)
	var frase := "VOCÊ CAIU..."
	if venceu:
		frase = _premiar(oponente)
	Dados.salvar()
	ui.mensagem(frase, 5.0, Color(1, 0.3, 0.2))
	jogador.alvo = null
	(jogador if venceu else oponente).comemorar()
	var meu_mundo := mundo
	await get_tree().create_timer(4.0, false).timeout
	if mundo != meu_mundo:
		return
	if venceu and dados.id == "dono":
		_cutscene(oponente)
		return
	if not venceu:
		_na_fila = []
		oponente.virar_pacifico()
		oponente.reviver(cerebros[dados.id].casa)
	jogador.atualizar_atributos(_dados_jogador())
	jogador.reviver(jogador.global_position if venceu else INICIO)
	rival = null
	acabou = false
	ui.montar_hud(jogador, null)
	if Dados.venceu_todos() and not "dono" in Dados.derrotados:
		_surgir_dono()
	var capitulo := _capitulo() if venceu else ""
	if capitulo != "":
		contar(capitulo)


## Dinheiro, registro da vitória e o corpo no chão; devolve o texto do nocaute.
func _premiar(oponente: Lutador) -> String:
	var dados := _dados_rival(oponente)
	var premio: int = 40 + dados.nivel * 30
	Dados.dinheiro += premio
	Dados.vencer(dados.id)
	oponente.apagar()
	if not oponente.ragdoll:
		oponente.lancar_ragdoll(-oponente.frente() * 4.0 + Vector3.UP * 3.0, 0.0)
	if is_instance_valid(cerebros[dados.id]):
		cerebros[dados.id].process_mode = Node.PROCESS_MODE_DISABLED
	var frase := "NOCAUTE!  +R$ %d" % premio
	if Dados.mult_infinito > 1.0:
		frase += "\nTREINO INFINITO x%d" % int(Dados.mult_infinito)
	elif dados.id != "dono":
		frase += "\nFaltam %d" % (Dados.npcs.size() - Dados.npcs_vencidos()) if not Dados.venceu_todos() else ""
	Fx.impacto_frame(oponente.centro(), true)
	return frase


## O rival desiste se o jogador fugir para muito longe.
func _desistir() -> void:
	rival.virar_pacifico()
	rival.reviver(cerebros[rival.modelo_id].casa)
	jogador.alvo = null
	rival = null
	ui.montar_hud(jogador, null)
	ui.mensagem("Você fugiu da briga.", 2.0, Color.WHITE)


func _pausar() -> void:
	get_tree().paused = true
	Dados.salvar()
	ui.menu("PAUSA", "", [["Continuar", _continuar], ["Ficha do lutador", ir_ficha.bind(_pausar)],
		_item_impacto(_pausar), _item_narracao(_pausar), ["Sair para o menu", ir_menu]])


func _continuar() -> void:
	get_tree().paused = false
	ui.fechar_menu()
	_capturar_mouse()


func _unhandled_input(e: InputEvent) -> void:
	if modo == "menu":
		return
	if em_cena:
		if cena and (e.is_action_pressed("pausa") or (e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ENTER)):
			cena.pular = true
		return
	if e.is_action_pressed("pausa"):
		if get_tree().paused:
			_continuar()
		else:
			_pausar()
	elif e is InputEventMouseButton and e.pressed and not get_tree().paused:
		_capturar_mouse()


func _physics_process(delta: float) -> void:
	if not jogador or not is_instance_valid(jogador) or modo == "menu" or get_tree().paused:
		return
	if em_cena:
		jogador.parar()
		return
	if OS.get_cmdline_user_args().is_empty():
		if acabou:
			jogador.parar()
		else:
			_ler_controles()
	_ronda -= delta
	_tregua -= delta
	if _ronda <= 0.0:
		_ronda = 0.25
		_cuidar_dos_npcs()
		_cacada(0.25)
	if jogador.global_position.y < -40.0: # nunca deve acontecer: caiu para fora do mapa
		jogador.global_position = INICIO
	_cidade_livre()


func _cidade_livre() -> void:
	if rival:
		ui.dica = ""
		if not acabou and rival.equipe == "" and not rival.ragdoll and Vector2(rival.global_position.x - jogador.global_position.x, rival.global_position.z - jogador.global_position.z).length() > 160.0:
			_desistir()
		return
	# o chefe não espera desafio
	if rivais.has("dono") and rivais.dono.vivo() and not _desafiado and rivais.dono.global_position.distance_to(jogador.global_position) < 15.0:
		desafiar(rivais.dono)
		return
	while not _na_fila.is_empty() and not _desafiado:
		var l: Lutador = _na_fila.pop_front()
		if is_instance_valid(l) and l.vivo() and l.pacifico and not l.ragdoll and l.global_position.distance_to(jogador.global_position) < 150.0:
			desafiar(l)
	var perto := _rival_perto(7.0)
	var na_loja := cidade.loja_de_pe and jogador.global_position.distance_to(Cidade.PORTA_LOJA) < 3.5
	if na_loja:
		ui.dica = "G: entrar na loja de esteroides"
		if jogador.q_usar:
			jogador.q_usar = false
			jogador.parar()
			ir_loja()
	elif cidade.pilar and jogador.global_position.distance_to(Cidade.PILAR) < 6.0:
		ui.dica = "Pilar alienígena: nada o quebra. Bata nele para treinar %dx mais" % int(Cidade.TREINO_PILAR)
	elif perto and not _desafiado:
		ui.dica = "F: desafiar %s (Nv %d)" % [perto.nome, perto.nivel]
	elif _embaixo:
		var saida := cidade.subsolo.rampa_perto(jogador.global_position)
		ui.dica = "Esgoto · rampa de saída (luz verde) a %d m" % int(jogador.global_position.distance_to(saida))
	else:
		ui.dica = ""
	# o emote chama para a briga quem estiver por perto
	if jogador.estado == "emote" and jogador.tempo > 0.35 and perto:
		desafiar(perto)


func _ler_controles() -> void:
	var v := Input.get_vector("esq", "dir", "cima", "baixo")
	# correr: apertar W duas vezes seguidas e manter
	if Input.is_action_just_pressed("cima"):
		var agora := Time.get_ticks_msec()
		if agora - _toque_w < 320:
			_correndo = true
		_toque_w = agora
	if not Input.is_action_pressed("cima"):
		_correndo = false
	jogador.q_correr = _correndo
	jogador.q_mover = Vector3(v.x, 0, v.y).rotated(Vector3.UP, camera.giro)
	jogador.q_mira = Vector3.FORWARD.rotated(Vector3.UP, camera.giro)
	jogador.q_gira = -1 if Input.is_action_just_pressed("esq") else (1 if Input.is_action_just_pressed("dir") else 0)
	jogador.q_soco = Input.is_action_just_pressed("soco")
	jogador.q_soco_segura = Input.is_action_pressed("soco")
	jogador.q_agarrar = Input.is_action_just_pressed("agarrar")
	jogador.q_agarrar_segura = Input.is_action_pressed("agarrar")
	jogador.q_pulo = Input.is_action_just_pressed("pulo")
	jogador.q_pulo_segura = Input.is_action_pressed("pulo")
	jogador.q_esquiva = Input.is_action_just_pressed("esquiva")
	jogador.q_bloqueio = Input.is_action_pressed("bloqueio")
	jogador.q_emote = Input.is_action_just_pressed("emote")
	jogador.q_cravar = Input.is_action_just_pressed("cravar")
	jogador.q_usar = Input.is_action_just_pressed("usar")
