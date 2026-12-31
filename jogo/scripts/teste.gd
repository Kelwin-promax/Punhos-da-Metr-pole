extends Node
## Testes automáticos:  godot --headless --path jogo --fixed-fps 60 -- --teste
## Em partes, para rodar ao mesmo tempo:  --teste=golpes  --teste=lutas1  --teste=lutas2  --teste=novidades  --teste=final  --teste=paredes  --teste=corrida  --teste=captura  --teste=historia
## Capturas de tela:    godot --path jogo -- --fotos=<pasta>

var jogo: Node
var falhas := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--teste"):
			var parte := a.get_slice("=", 1) if "=" in a else ""
			if parte in ["", "golpes"]:
				await _testar()
				await _testar_estragos()
			if parte in ["", "lutas1"]:
				await _testar_lutas(Dados.RIVAIS.slice(0, 3))
			if parte in ["", "lutas2"]:
				await _testar_lutas(Dados.RIVAIS.slice(3))
			if parte in ["", "novidades"]:
				await _testar_novidades()
				await _testar_esgoto()
			if parte in ["", "final"]:
				await _testar_final()
			if parte in ["", "paredes"]:
				await _testar_paredes()
			if parte in ["", "captura"]:
				await _testar_captura()
			if parte in ["", "historia"]:
				await _testar_historia()
			if parte in ["", "corrida"]:
				await _testar_corrida()
		elif a.begins_with("--fotos="):
			await _fotografar(a.get_slice("=", 1))
	if FileAccess.file_exists(Dados.ARQUIVO):
		DirAccess.remove_absolute(Dados.ARQUIVO)
	print("FIM: %d falha(s)" % falhas)
	get_tree().quit(1 if falhas > 0 else 0)


func _ok(cond: bool, nome: String) -> void:
	print(("ok    " if cond else "FALHA ") + nome)
	if not cond:
		falhas += 1


func _quadros(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _toque(l: Lutador, campo: String) -> void:
	l.set(campo, true)
	await _quadros(1)
	l.set(campo, false)


## Entra na cidade, tira a IA e coloca o primeiro rival na frente do jogador, já em luta.
func _preparar(forca := 1) -> void:
	Dados.apagar()
	Dados.forca = forca
	jogo.iniciar_cidade()
	for n in jogo.mundo.get_children():
		if n is IA:
			n.set_physics_process(false)
			n.queue_free()
	await _quadros(5)
	var j: Lutador = jogo.jogador
	var r: Lutador = jogo.rivais["tico"]
	j.global_position = Vector3(0, 0, 14)
	r.global_position = Vector3(0, 0, 12.8)
	r.parar()
	j.rotation.y = PI
	await _quadros(3)


func _lutar() -> void:
	jogo.desafiar(jogo.rivais["tico"])
	await _quadros(70)
	jogo.jogador.global_position = Vector3(0, 0, 14)
	jogo.rivais["tico"].global_position = Vector3(0, 0, 12.8)
	await _quadros(3)


func _testar() -> void:
	await _preparar()
	var j: Lutador = jogo.jogador
	var r: Lutador = jogo.rivais["tico"]
	_ok(jogo.cidade.predios.size() == 80, "a cidade tem exatamente 80 prédios (%d)" % jogo.cidade.predios.size())
	for a in ["calmo", "andar", "parado", "correr", "soco1", "soco4", "gancho", "ar1", "ar4", "bloqueio", "erguer", "levantar", "emote"]:
		_ok(j._anim != null and j._anim.has_animation(a), "animação " + a)
	_ok(j._dedo != null and not j._dedo.visible, "dedo escondido fora do emote")
	_ok(j._esqueleto != null and j._esqueleto.find_bone("braco_L") >= 0, "esqueleto R6")

	var antes := r.vida
	await _toque(j, "q_soco")
	await _quadros(30)
	_ok(r.vida == antes and r.pacifico, "rival em paz não apanha nem reage")

	await _toque(j, "q_emote")
	_ok(j._dedo.visible, "emote mostra o dedo")
	await _quadros(100)
	_ok(jogo.rival == r and not r.pacifico and r.alvo == j, "o emote chama o rival para a briga")
	_ok(not j._dedo.visible, "dedo some depois do emote")

	await _lutar_reset(j, r)
	j.q_soco_segura = true
	var golpes := {}
	for i in 120:
		await _quadros(1)
		if j.estado == "ataque":
			golpes[j.golpe_atual] = true
		if golpes.has("soco4") and j.golpe_atual == "soco4" and j.ja_acertou:
			break
	j.q_soco_segura = false
	_ok(golpes.has("soco1") and golpes.has("soco2") and golpes.has("soco3") and golpes.has("soco4"), "combo no chão de 4 golpes %s" % str(golpes.keys()))
	await _quadros(3)
	_ok(r.ragdoll != null, "o fim do combo derruba em ragdoll")
	if r.ragdoll:
		var p0: Vector3 = r.ragdoll.posicao()
		await _quadros(30)
		_ok(r.ragdoll != null and r.ragdoll.posicao().distance_to(p0) > 0.8, "o corpo em ragdoll voa")
	await _quadros(260)
	_ok(r.ragdoll == null and r.estado == "livre", "levanta depois do ragdoll (estado %s)" % r.estado)

	await _lutar_reset(j, r)
	j.q_pulo_segura = true
	await _toque(j, "q_pulo")
	await _toque(j, "q_soco")
	j.q_pulo_segura = false
	var maior := 0.0
	for i in 25:
		await _quadros(1)
		if r.ragdoll:
			maior = maxf(maior, r.ragdoll.posicao().y)
	_ok(maior > 1.8, "espaço + clique joga o rival para o alto (%.1f m)" % maior)

	# pulo seguido de cliques: sequência aérea
	await _quadros(8)
	antes = r.vida
	await _toque(j, "q_pulo")
	await _quadros(14)
	var aereos := {}
	j.q_soco_segura = true
	for i in 70:
		await _quadros(1)
		if j.estado == "ataque":
			aereos[j.golpe_atual] = true
	j.q_soco_segura = false
	_ok(aereos.has("ar1") and aereos.has("ar2") and aereos.has("ar4"), "cadeia de golpes no ar %s" % str(aereos.keys()))
	_ok(r.vida < antes, "os golpes aéreos acertam (%d de dano)" % int(antes - r.vida))

	await _lutar_reset(j, r)
	r.q_bloqueio = true
	await _quadros(3)
	antes = r.vida
	await _toque(j, "q_soco")
	await _quadros(30)
	_ok(antes - r.vida < 2.0, "defesa reduz o dano")
	j.global_position = Vector3(0, 0, 14)
	r.global_position = Vector3(0, 0, 12.8)
	await _quadros(3)
	j.q_agarrar_segura = true
	await _toque(j, "q_agarrar")
	await _quadros(24)
	_ok(j.estado == "agarrando" and r.estado == "agarrado", "segurar o agarrão vence a defesa")
	r.q_bloqueio = false
	j.q_agarrar_segura = false
	await _quadros(4)
	_ok(r.ragdoll != null, "soltar o botão arremessa em ragdoll")

	# quem está preso se solta com um clique em agarrar
	for correndo in [false, true]:
		await _lutar_reset(j, r)
		j.q_agarrar_segura = true
		await _toque(j, "q_agarrar")
		await _quadros(20)
		j.q_correr = correndo
		await _quadros(10)
		await _toque(r, "q_agarrar")
		await _quadros(3)
		_ok(j.preso == null and r.estado == "livre" and not j.arrastando, "clicar agarrar cancela o agarrão%s" % (" na investida" if correndo else ""))
		j.q_correr = false
		j.q_agarrar_segura = false
		await _quadros(40)

	# investida: correndo com o oponente, atropela o que está na frente
	await _lutar_reset(j, r)
	j.global_position = Vector3(8, 0, 16)
	r.global_position = Vector3(8, 0, 14.8)
	var no_caminho: Objeto = jogo.cidade.criar("caixote", Vector3(8, 0, 9))
	j.q_agarrar_segura = true
	await _toque(j, "q_agarrar")
	await _quadros(20)
	var z0: float = j.global_position.z
	antes = r.vida
	j.q_correr = true
	j.q_mover = Vector3.FORWARD
	await _quadros(45)
	_ok(j.arrastando and r.estado == "agarrado" and z0 - j.global_position.z > 5.0, "investida corre segurando o oponente (%.1f m)" % (z0 - j.global_position.z))
	_ok(not is_instance_valid(no_caminho) and r.vida < antes, "atropela o caixote usando o corpo do outro")
	j.q_correr = false
	j.q_mover = Vector3.ZERO
	j.q_agarrar_segura = false
	await _quadros(4)
	_ok(not j.arrastando and r.ragdoll != null, "ao parar, lança o corpo em ragdoll")

	# quem quebra parede atravessa um prédio inteiro; só 10 s segurando agarrar param a investida
	await _lutar_reset(j, r)
	var ia_r := r.find_children("*", "IA", true, false)
	for ia in ia_r:
		ia.set_physics_process(false)
	var forca_antes: int = j.forca
	j.forca = 12
	var predio: Vector3 = Cidade.centro_quadra(5, 1)
	var inteiro: int = jogo.cidade.total_celulas()
	j.global_position = predio + Vector3(4.8, 0, 13.4)
	r.global_position = predio + Vector3(4.8, 0, 12.2)
	j.rotation.y = PI
	await _quadros(2)
	j.q_agarrar_segura = true
	await _toque(j, "q_agarrar")
	await _quadros(15)
	j.q_correr = true
	j.q_mover = Vector3.FORWARD
	await _quadros(6)
	j.q_correr = false
	await _toque(r, "q_agarrar")
	await _quadros(135)
	_ok(j.arrastando and j.global_position.z < predio.z - 9.6, "investida forte atravessa o prédio (saiu %.1f m depois do centro)" % (predio.z - j.global_position.z))
	_ok(jogo.cidade.total_celulas() < inteiro - 30, "abre um túnel (%d pedaços)" % (inteiro - jogo.cidade.total_celulas()))
	r.q_agarrar_segura = true
	j.q_mover = Vector3.RIGHT
	for i in 9:
		j.q_mover = -j.q_mover
		await _quadros(60)
	_ok(j.arrastando and r.vivo(), "aos 9 s o oponente ainda está preso")
	await _quadros(75)
	_ok(j.preso == null and r.estado != "agarrado", "segurar agarrar por 10 s para a investida")
	_ok(j.collision_mask == 15, "depois da investida os prédios voltam a ser sólidos")
	r.q_agarrar_segura = false
	j.q_agarrar_segura = false
	j.q_mover = Vector3.ZERO
	j.forca = forca_antes
	for ia in ia_r:
		ia.set_physics_process(true)
	await _quadros(60)

	# A, D, A, D... gira antes de arremessar
	await _lutar_reset(j, r)
	j.q_agarrar_segura = true
	await _toque(j, "q_agarrar")
	await _quadros(20)
	var angulo := j.rotation.y
	var voltas := 0.0
	for i in 60:
		if i % 7 == 0:
			j.q_gira = -1 if int(i / 7.0) % 2 == 0 else 1
		await _quadros(1)
		j.q_gira = 0
		voltas += absf(angle_difference(angulo, j.rotation.y))
		angulo = j.rotation.y
	_ok(j.estado == "agarrando" and voltas > TAU, "alternar A e D gira o oponente (%.1f voltas)" % (voltas / TAU))
	j.q_mira = Vector3.RIGHT
	j.q_agarrar_segura = false
	await _quadros(4)
	_ok(r.ragdoll != null and r.ragdoll.velocidade().x > 15.0, "solta girando e o rival voa para onde a câmera olha")

	await _lutar_reset(j, r)
	r.global_position = Vector3(0, 0, 6)
	var caixa: Objeto = jogo.cidade.criar("caixote", Vector3(0, 0, 12.6))
	await _quadros(3)
	await _toque(j, "q_agarrar")
	await _quadros(20)
	_ok(j.carregado == caixa, "pega o caixote")
	antes = r.vida
	await _toque(j, "q_soco")
	await _quadros(100)
	_ok(r.vida < antes, "objeto arremessado acerta o rival")

	var carro: Objeto = jogo.cidade.criar("carro", Vector3(20, 0, 3))
	await _quadros(2)
	_ok(not carro.golpear(500, 2, Vector3.ZERO), "força 2 não quebra carro")
	_ok(carro.pode_erguer(6) and not carro.pode_erguer(5), "só força 6+ ergue carro")
	var n: int = jogo.cidade.total_celulas()
	var alvo_pos: Vector3 = jogo.cidade.predios[0].pos + Vector3(4.8, 8.4, 9.6)
	jogo.cidade.atingir(alvo_pos, 0.4, 500, 6, Vector3.BACK)
	_ok(jogo.cidade.total_celulas() == n, "força 6 não quebra parede")
	jogo.cidade.atingir(alvo_pos, 0.4, 500, 9, Vector3.BACK)
	await _quadros(120)
	var fraco: int = n - jogo.cidade.total_celulas()
	_ok(fraco > 0 and fraco < 60, "força 9 abre só um buraco onde bateu, sem desabar (%d pedaços)" % fraco)
	n = jogo.cidade.total_celulas()
	jogo.cidade.atingir(alvo_pos + Vector3(-9.0, 14.0, 0), 0.4, 500, 20, Vector3.BACK)
	await _quadros(10)
	_ok(n - jogo.cidade.total_celulas() > fraco, "com mais força o buraco é maior (%d pedaços)" % (n - jogo.cidade.total_celulas()))

	# corpo arremessado na parede: o estrago depende da força de quem jogou
	var estragos: Array = []
	var forca_j: int = j.forca
	for caso in [[3, 2], [5, 3], [9, 8], [20, 10]]:
		var alvo_predio: Vector3 = Cidade.centro_quadra(caso[1], 4)
		await _lutar_reset(j, r)
		j.forca = caso[0]
		r.global_position = alvo_predio + Vector3(4.8, 1.0, 12.5)
		n = jogo.cidade.total_celulas()
		r.lancar_ragdoll(Vector3(0, 5, -20), 10, j)
		await _quadros(50)
		estragos.append(n - jogo.cidade.total_celulas())
	j.forca = forca_j
	_ok(estragos[0] == 0 and estragos[1] > 0 and estragos[2] > estragos[1] and estragos[3] > estragos[2] * 3, "corpo jogado na parede: estrago com força 3, 5, 9 e 20 = %s" % str(estragos))
	await _lutar_reset(j, r)

	# prédio sem base tomba e bate no vizinho; com um buraco só, continua de pé
	var torre: Dictionary = {}
	for p in jogo.cidade.predios:
		if p.pos == Cidade.centro_quadra(11, 2):
			torre = p
	var andares_antes: int = torre.andares
	jogo.cidade.atingir(torre.pos + Vector3(9.6, 2, 4), 0.5, 50, 12, Vector3.LEFT)
	_ok(torre.andares == andares_antes, "um buraco na base não derruba o prédio")
	for z in [-8.0, 0.0, 8.0]:
		for x in [9.0, 3.0]:
			jogo.cidade.atingir(torre.pos + Vector3(x, 2.5, z), 1.0, 50, 25, Vector3.LEFT)
	_ok(torre.andares < andares_antes, "sem metade da base o prédio desaba")
	var queda: Desabamento = null
	for d in Desabamento.todos:
		if d.predio.origem == torre.pos:
			queda = d
	var bateu := 0
	var fundo := 0.0 # quanto o prédio que cai entrou num prédio de pé
	var pedacos := 0
	if queda:
		for b in queda.predio.blocos.values():
			pedacos += Cidade.PEDACOS if b.cels == null else b.cels.size()
	for i in 600:
		if not queda or queda.parado:
			break
		for u in range(0, 41):
			for k in 9:
				var v: Vector3 = queda.global_transform * Vector3((k % 3 - 1) * 9.6, queda.altura * u / 40.0, (floori(k / 3.0) - 1) * 9.6)
				for p in jogo.cidade.predios:
					if not p.raiz and p != torre and absf(v.x - p.pos.x) < Cidade.BLOCO and absf(v.z - p.pos.z) < Cidade.BLOCO and v.y < p.andares * Cidade.ANDAR:
						fundo = maxf(fundo, minf(minf(Cidade.BLOCO - absf(v.x - p.pos.x), Cidade.BLOCO - absf(v.z - p.pos.z)), p.andares * Cidade.ANDAR - v.y))
		await _quadros(3)
	if queda:
		bateu = queda.batidas
		for b in queda.predio.blocos.values():
			pedacos -= Cidade.PEDACOS if b.cels == null else b.cels.size()
		print("queda: ângulo %.0f graus, batidas %d" % [rad_to_deg(queda._angulo), bateu])
	_ok(bateu > 0 and queda.parado, "a queda encosta no vizinho e para")
	_ok(bateu > 0 and fundo < 0.05, "o prédio que cai não atravessa os outros (entrou %.2f m)" % fundo)
	_ok(bateu > 0 and pedacos == 0, "o prédio cai inteiro, sem perder pedaços")
	if queda:
		n = jogo.cidade.total_celulas()
		jogo.cidade.atingir(queda.global_transform * Vector3(4.8, 20.0, 9.6), 0.5, 50, 12, Vector3.LEFT)
		await _quadros(3)
		_ok(n > jogo.cidade.total_celulas(), "o prédio caído também se quebra a golpes (%d pedaços)" % (n - jogo.cidade.total_celulas()))


## Lutas completas, IA contra IA.
func _testar_lutas(lista: Array) -> void:
	for dados in lista:
		Dados.apagar()
		Dados.forca = dados.forca
		Dados.vel = dados.vel
		Dados.res = dados.res
		Dados.nivel = dados.nivel
		jogo.iniciar_cidade()
		var alvo: Lutador = jogo.rivais[dados.id]
		jogo.jogador.global_position = alvo.global_position + Vector3(0, 0, 4)
		jogo.desafiar(alvo)
		await _quadros(70)
		var ia := IA.new()
		ia.eu = jogo.jogador
		jogo.mundo.add_child(ia)
		var quadros := 0
		var caiu := false
		var fim := false
		while quadros < 60 * 150 and not fim:
			await _quadros(1)
			quadros += 1
			fim = jogo.acabou
			if jogo.jogador.global_position.y < -20 or alvo.global_position.y < -20:
				caiu = true
				break
		print("      %s: %.0f s, vida %d x %d" % [dados.nome, quadros / 60.0, int(jogo.jogador.vida), int(alvo.vida)])
		if not fim:
			for x in [jogo.jogador, alvo]:
				print("      TRAVOU ", x.nome, " pos=", x.global_position, " estado=", x.estado, " ragdoll=", x.ragdoll != null, " preso=", x.preso != null, " pacifico=", x.pacifico, " rival=", jogo.rival != null)
		_ok(fim and not caiu, "luta contra %s termina em nocaute" % dados.nome)
		ia.set_physics_process(false)
		ia.queue_free()
		await _quadros(260)
		if alvo.apagado:
			_ok(jogo.rival == null and not alvo.vivo() and alvo.ragdoll != null and dados.id in Dados.derrotados, "derrotado, %s fica apagado no chão" % dados.nome)
		else:
			_ok(jogo.rival == null and alvo.pacifico and alvo.vida == alvo.vida_max, "quem vence, %s, volta à paz" % dados.nome)


## O chefe tem de estar deitado sobre as ruínas, com o modelo acompanhando o corpo.
func _dono_acabado(quando: String) -> void:
	jogo.jogador.reviver(Vector3(0, 0, -16))
	await _quadros(330)
	var d: Lutador = jogo.rivais.get("dono")
	if not d or not d.ragdoll:
		_ok(false, "%s o dono está caído (sem corpo)" % quando)
		return
	var peito := d.ragdoll.posicao() - Cidade.LOJA
	var cabeca: Vector3 = d.ragdoll.corpos["cabeca"].global_position
	var osso: Vector3 = d._esqueleto.global_transform * d._esqueleto.get_bone_global_pose(d._esqueleto.find_bone("cabeca")).origin
	_ok(d.apagado and d.visible and absf(peito.x) < 3.5 and absf(peito.z) < 2.6 and peito.y > 0.6 and peito.y < 2.2 and absf(cabeca.y - peito.y - Cidade.LOJA.y) < 1.0,
		"%s o dono está estirado sobre as ruínas %s" % [quando, peito])
	_ok(osso.distance_to(cabeca) < 1.2, "e o modelo acompanha o corpo (%.1f m)" % osso.distance_to(cabeca))


func _testar_pilar() -> void:
	var j: Lutador = jogo.jogador
	var pilar: Node3D = jogo.cidade.pilar
	_ok(pilar != null and pilar.position.is_equal_approx(Cidade.PILAR), "o pilar alienígena está cravado na ruína")
	jogo.cidade.atingir(Cidade.PILAR + Vector3.UP * 2, 8.0, 99999, 999, Vector3.FORWARD, j)
	j.reviver(Cidade.PILAR + Vector3(0, 0, -2.0))
	j.rotation.y = 0.0
	j.alvo = null
	await _quadros(5)
	Dados.treino_forca = 0.0
	Dados.mult_infinito = 0.01 # para o ganho não virar nível no meio da conta
	await _toque(j, "q_soco")
	await _quadros(30)
	_ok(is_equal_approx(Dados.treino_forca, 0.03), "bater no pilar treina 3x (%.3f)" % Dados.treino_forca)
	Dados.mult_infinito = 100.0
	var raio := PhysicsRayQueryParameters3D.create(Cidade.PILAR + Vector3(0, 1.5, -9), Cidade.PILAR + Vector3(0, 1.5, 0), 3)
	_ok(not j.get_world_3d().direct_space_state.intersect_ray(raio).is_empty(), "e nenhum golpe o quebra")


## A destruição acompanha a força, sem parar de crescer nas forças altas.
func _testar_estragos() -> void:
	jogo.iniciar_cidade()
	await _quadros(5)
	var j: Lutador = jogo.jogador
	j.invencivel = 9999.0
	var forca_j: int = j.forca
	var soco: Array = []
	var rua: Array = []
	var tempos: Array = []
	var vazio := false
	var k := 0
	for f in [7, 15, 27, 100, 300, 1000]:
		# soco de verdade, encostado na parede de um prédio inteiro
		var predio: Vector3 = Cidade.centro_quadra(k * 2, 4)
		j.forca = f
		j.velocity = Vector3.ZERO
		j.global_position = predio + Vector3(4.8, 0.1, Cidade.BLOCO + 0.8)
		j.rotation.y = PI
		await _quadros(5)
		var n: int = jogo.cidade.total_celulas()
		var t := Time.get_ticks_usec()
		jogo.cidade.atingir(j.centro() + j.frente() * 1.2, 0.8, 50.0, f, j.frente(), j)
		tempos.append(roundi((Time.get_ticks_usec() - t) / 1000.0))
		# a parte de cima que desaba inteira não conta como destruída
		var caiu := 0
		for d in Desabamento.todos:
			if d.predio.origem == predio:
				vazio = vazio or not d.predio.blocos.keys().any(func(c): return c.x == 0)
				for b in d.predio.blocos.values():
					caiu += Cidade.PEDACOS if b.cels == null else b.cels.size()
		soco.append(n - jogo.cidade.total_celulas() - caiu)
		# pancada no chão no meio do cruzamento
		var antes: int = jogo.cidade.subsolo.furos.size()
		j.global_position = predio + Vector3(Cidade.PASSO * 0.5, 0.05, -Cidade.PASSO * 0.5)
		j._pancada_no_chao(1.0, Cidade.alcance(f, 1.5, 0.12), null)
		rua.append(jogo.cidade.subsolo.furos.size() - antes)
		k += 1
	print("   soco no prédio %s pedaços, em %s ms; rua %s" % [soco, tempos, rua])
	var cresce := true
	for i in range(1, soco.size()):
		cresce = cresce and soco[i] > soco[i - 1] * 1.3 and rua[i] > rua[i - 1]
	_ok(not vazio, "o topo que cai começa num andar de verdade, sem flutuar")
	_ok(cresce, "a destruição cresce com a força de 7 até 1000")
	_ok(soco[5] > soco[2] * 6, "força 1000 quebra muito mais que força 27 (%d contra %d)" % [soco[5], soco[2]])
	j.forca = forca_j


func _testar_final() -> void:
	jogo.caca_ligada = false # a caçada tem o teste dela
	Dados.apagar()
	Dados.forca = 40
	for d in Dados.npcs:
		if d.id != "tico":
			Dados.derrotados.append(d.id)
	jogo.iniciar_cidade()
	await _quadros(20)
	var j: Lutador = jogo.jogador
	var nara: Lutador = jogo.rivais["nara"]
	_ok(nara.apagado and not nara.vivo(), "quem já foi derrotado começa apagado")
	_ok(not jogo.rivais.has("dono"), "o dono só aparece quando todos caem")
	var r: Lutador = jogo.rivais["tico"]
	j.global_position = Vector3(20, 0, 30)
	r.global_position = Vector3(20, 0, 28.8)
	jogo.desafiar(r)
	await _quadros(70)
	r.receber_golpe(9999, j, Vector3(0, 5, -8), true, true)
	await _quadros(300)
	_ok(r.apagado and r.estado == "voando" and not r.vivo(), "o derrotado não levanta mais")
	await _quadros(400)
	_ok(r.ragdoll != null and r.ragdoll.congelado, "o corpo assenta e para de gastar física")
	_ok(nara.ragdoll != null, "os outros derrotados aparecem caídos")
	_ok(jogo.rivais.has("dono"), "com todos derrotados, o dono da loja aparece")
	var dono: Lutador = jogo.rivais["dono"]
	var mais_forte := true
	for d in Dados.npcs:
		mais_forte = mais_forte and d.nivel < dono.nivel and d.forca < dono.forca
	_ok(mais_forte and dono.escala >= 2.0, "o dono é enorme e o mais forte (nível %d, força %d)" % [dono.nivel, dono.forca])
	_ok(dono.is_on_floor() and dono.global_position.y > -0.1, "o dono está de pé na praça")
	j.reviver(dono.global_position + Vector3(0, 0, 8))
	await _quadros(120)
	_ok(jogo.rival == dono, "o chefe parte para cima sozinho")
	dono.invencivel = 0.0
	j.invencivel = 9999.0
	while dono.vivo():
		dono.invencivel = 0.0
		if dono.estado == "levantando":
			dono._mudar("livre")
		dono.receber_golpe(400, j, Vector3(0, 2, 3), false, true)
		await _quadros(5)
	_ok(Dados.mult_infinito == 100.0 and "dono" in Dados.derrotados, "vencer o dono libera o treino infinito x%d" % int(Dados.mult_infinito))
	var espera := 0
	while not jogo.em_cena and espera < 600:
		await _quadros(1)
		espera += 1
	_ok(jogo.em_cena, "a cutscene começa")
	espera = 0
	while jogo.em_cena and espera < 60 * 110:
		await _quadros(1)
		espera += 1
	print("      cutscene: %.0f s" % (espera / 60.0))
	_ok(not jogo.em_cena and jogo.ui._menu != null, "a cutscene termina no fim da demo")
	_ok(not jogo.cidade.loja_de_pe, "a loja virou ruína")
	_ok(jogo.invasao.naves.size() == 11 and jogo.invasao.robos.size() >= 5, "naves (%d) e robôs (%d) na cidade" % [jogo.invasao.naves.size(), jogo.invasao.robos.size()])
	var equipe := 0
	for d in Dados.ALIENS:
		if jogo.rivais.has(d.id) and jogo.rivais[d.id].is_on_floor():
			equipe += 1
	_ok(equipe == 5, "os cinco alienígenas pousaram (%d)" % equipe)
	jogo._continuar()
	await _dono_acabado("depois da cutscene")
	await _testar_pilar()
	jogo.jogador.atualizar_atributos(jogo._dados_jogador())
	Dados.treino_forca = 0.0
	var antes: int = Dados.forca
	Dados.treinar(1.0, 1.0)
	_ok(Dados.treino_forca + (Dados.forca - antes) * 100.0 >= 100.0, "um soco treina 100 vezes mais")
	Dados.vencer("alien1")
	_ok(Dados.mult_infinito == 200.0, "cada novo derrotado dobra o treino (x%d)" % int(Dados.mult_infinito))
	jogo.iniciar_cidade()
	await _quadros(30)
	_ok(not jogo.cidade.loja_de_pe and jogo.invasao != null and jogo.rivais["alien1"].apagado and jogo.rivais["alien2"].vivo(), "ao reabrir, a cidade continua invadida")
	await _dono_acabado("ao reabrir")
	_ok(jogo.cidade.pilar != null, "ao reabrir, o pilar continua lá")
	# pular a cena leva ao mesmo fim, mesmo com o corpo já desligado pelo nocaute
	Dados.derrotados.erase("dono")
	jogo.iniciar_cidade()
	await _quadros(10)
	jogo.jogador.reviver(Vector3(0, 0, 0))
	jogo.rivais["dono"].apagar()
	jogo.rivais["dono"].lancar_ragdoll(Vector3(0, 3, 4), 0.0)
	await _quadros(600)
	_ok(not jogo.rivais["dono"].is_physics_processing(), "o corpo do chefe nocauteado se desliga")
	jogo._cutscene(jogo.rivais["dono"])
	await _quadros(90)
	jogo.cena.pular = true
	await _quadros(240)
	_ok(not jogo.em_cena and not jogo.cidade.loja_de_pe and jogo.rivais.has("alien0"), "pular a cutscene chega ao mesmo final")
	jogo._continuar()
	await _dono_acabado("pulando a cutscene")
	_ok(jogo.cidade.pilar != null, "e o pilar também")


## Corre para o prédio ao norte de "rua" e pula perto dele; devolve a maior altura.
func _subir(j: Lutador, quadros: int) -> float:
	j.q_mover = Vector3.FORWARD
	j.q_correr = true
	var perto := j.global_position.z - 7.0
	while j.global_position.z > perto:
		await _quadros(1)
	await _toque(j, "q_pulo")
	var maior := 0.0
	for k in quadros:
		await _quadros(1)
		maior = maxf(maior, j.global_position.y)
	return maior


func _cidade_invadida() -> void:
	Dados.apagar()
	for d in Dados.npcs:
		Dados.derrotados.append(d.id)
	Dados.vencer("dono")
	jogo.iniciar_cidade()
	await _quadros(5)
	for d in Dados.ALIENS: # longe, até o teste precisar deles
		jogo.rivais[d.id].reviver(Vector3(200, 0, 73.2))
		jogo.cerebros[d.id].set_physics_process(false)
		jogo.rivais[d.id].parar()


## Espera a cena narrada acabar (ou pula no meio) e devolve o que foi contado.
func _assistir(pular := false) -> Array:
	var cena: Cena = jogo.cena
	if pular:
		await _quadros(60)
		cena.pular = true
	var ditas: Array = []
	var espera := 0
	while jogo.em_cena and espera < 60 * 100:
		ditas = cena.ditas
		await _quadros(1)
		espera += 1
	print("      cena: %.0f s, %d frases" % [espera / 60.0, ditas.size()])
	_ok(not jogo.em_cena, "a cena termina")
	return ditas


func _testar_historia() -> void:
	Dados.apagar()
	jogo.historia_ligada = true
	jogo.iniciar_cidade()
	await _quadros(5)
	_ok(jogo.em_cena and jogo.cena is Historia and jogo.cena.nome == "abertura", "jogo novo começa pela abertura")
	_ok(jogo._faixa() == "abertura" and not jogo.jogador.visible, "com a trilha da abertura e só os atores à vista")
	var ditas: Array = await _assistir()
	_ok(ditas.size() == 12 and ditas[0].begins_with("Nessa cidade, todo mundo"), "a narração inteira foi contada")
	_ok(Dados.nivel == 2 and jogo.jogador.nivel == 2 and "abertura" in Dados.historia, "e o jogador sai dela no nível 2")
	_ok(jogo.jogador.visible and jogo.rivais["tico"].visible and jogo.ui._info != null and jogo.camera.is_physics_processing(), "o jogo volta como estava")
	var p: Vector3 = jogo.jogador.global_position
	jogo.jogador.q_mover = Vector3.BACK
	await _quadros(30)
	jogo.jogador.parar()
	_ok(jogo.jogador.global_position.distance_to(p) > 0.8, "e o jogador anda")

	# quem manda e quem serve
	var g: Dictionary
	for x in jogo.servidao.grupos:
		if x.mestre == jogo.rivais["brutus"]:
			g = x
	jogo.cerebros["brutus"].set_physics_process(false)
	await _quadros(120)
	_ok(g.gente.size() == 3 and g.gente[0].atual == "ajoelhado" and g.gente[0].visible, "há gente ajoelhada diante do Brutus")
	_ok(jogo.servidao.grupos.all(func(x): return x.mestre.nivel >= 6), "só os fortes são servidos (%d)" % jogo.servidao.grupos.size())
	var b: Lutador = jogo.rivais["brutus"]
	jogo.jogador.reviver(b.global_position + Vector3(0, 0, 3))
	jogo.desafiar(b, true)
	await _quadros(120)
	_ok(g.gente[0].global_position.distance_to(g.casa) > 8.0, "na briga eles abrem espaço")
	_ok(jogo._faixa() == "luta", "e a trilha vira a de luta")
	b.invencivel = 0.0
	b.receber_golpe(99999, jogo.jogador, Vector3(0, 4, 6), true, true)
	await _quadros(60)
	_ok(g.livre and g.gente[0].atual == "vitoria", "com o Brutus no chão, eles ficam livres")
	var espera := 0
	while not jogo.em_cena and espera < 400:
		await _quadros(1)
		espera += 1
	_ok(jogo.em_cena and jogo.cena.nome == "primeiro", "a primeira vitória abre um capítulo")
	await _assistir()
	_ok(jogo._capitulo() == "", "cada capítulo é contado uma vez só")

	# capítulos seguintes
	for par in [[10, "dez"], [20, "vinte"], [30, "dono"]]:
		for d in Dados.npcs:
			if Dados.npcs_vencidos() < par[0] and not d.id in Dados.derrotados:
				Dados.derrotados.append(d.id)
		_ok(jogo._capitulo() == par[1], "com %d derrotados vem o capítulo %s" % par)
		jogo.contar(par[1])
		ditas = await _assistir()
		_ok(ditas.size() == 3, "contado inteiro")
	# pular
	Dados.apagar()
	jogo.iniciar_cidade()
	await _assistir(true)
	_ok(Dados.nivel == 2 and "abertura" in Dados.historia and jogo.jogador.visible, "pular a abertura leva ao mesmo ponto")
	jogo.iniciar_cidade()
	await _quadros(5)
	_ok(not jogo.em_cena, "a abertura não se repete sozinha")
	Dados.forca = 9
	jogo.iniciar_cidade(true)
	await _quadros(5)
	_ok(jogo.em_cena, "mas dá para rever")
	await _assistir(true)
	_ok(Dados.forca == 9, "sem mexer no progresso")
	jogo.ir_menu()
	await _quadros(3)
	_ok(jogo._faixa() == "menu", "no menu, a trilha do menu")
	jogo.historia_ligada = false


func _testar_captura() -> void:
	jogo.caca_ligada = true
	await _cidade_invadida()
	var j: Lutador = jogo.jogador
	var a: Lutador = jogo.rivais["alien1"]
	var b: Lutador = jogo.rivais["alien2"]
	j.reviver(Vector3(0, 0, 14))
	a.reviver(Vector3(0, 0, 34))
	a.rotation.y = PI
	await _quadros(60)
	_ok(not jogo.rival, "logo ao entrar há uma trégua")
	a.rotation.y = 0.0
	jogo._tregua = 0.0
	await _quadros(40)
	_ok(not jogo.rival and not jogo._desafiado, "de costas, o alienígena não vê o jogador")
	# atrás de um prédio
	a.reviver(Cidade.centro_quadra(4, 1) + Vector3(5, 0, 17))
	j.reviver(Cidade.centro_quadra(4, 1) + Vector3(5, 0, -17))
	a.rotation.y = PI
	await _quadros(40)
	_ok(not jogo._enxerga(a) and not jogo.rival, "um prédio no meio esconde o jogador")
	j.reviver(Vector3(0, 0, 14))
	a.reviver(Vector3(0, 0, 40))
	a.rotation.y = PI
	jogo.cerebros["alien1"].set_physics_process(true)
	await _quadros(90)
	_ok(jogo.rival == a and a in jogo.cacadores and not a.pacifico, "ao ver o jogador, ele parte para cima sozinho")
	var antes := a.global_position.distance_to(j.global_position)
	j.invencivel = 9999.0
	await _quadros(60)
	_ok(a.global_position.distance_to(j.global_position) < maxf(antes - 3.0, 6.0), "e corre até ele (%.0f → %.0f m)" % [antes, a.global_position.distance_to(j.global_position)])
	jogo.cerebros["alien1"].set_physics_process(false)
	a.parar()
	a.reviver(Vector3(8, 0, 20))
	a.virar_rival(j)
	b.reviver(Vector3(0, 0, 30))
	b.rotation.y = PI
	await _quadros(30)
	_ok(b in jogo.cacadores and not b.pacifico, "o segundo entra na luta em andamento")
	var vida := b.vida
	b.receber_golpe(50, a, Vector3.ZERO, false, false)
	_ok(b.vida == vida, "eles não se machucam entre si")
	b.reviver(Vector3(0, 0, 16))
	b.virar_rival(j)
	await _quadros(30)
	_ok(jogo.rival == b and j.alvo == b and jogo.ui.rival == b, "o foco passa para o mais próximo")
	b.receber_golpe(99999, j, Vector3(0, 3, 5), true, true)
	await _quadros(5)
	_ok(b.apagado and jogo.rival == a and not jogo.acabou and Dados.mult_infinito == 200.0, "derrubar um passa a luta para o outro, com prêmio")
	# despistar
	j.reviver(Vector3(0, 0, -60))
	a.reviver(Cidade.centro_quadra(4, 1))
	a.global_position += Vector3(5, 0, 17)
	a.virar_rival(j)
	await _quadros(60 * 13)
	_ok(not jogo.rival and a.pacifico and jogo.cacadores.is_empty(), "12 s fora de vista e ele perde o rastro")
	# patrulha
	j.reviver(Vector3(-200, 0, 0))
	a.reviver(Vector3(73.2, 0, 73.2))
	jogo.cerebros["alien1"].set_physics_process(true)
	var de := a.global_position
	await _quadros(60 * 12)
	_ok(a.global_position.distance_to(de) > 20.0, "em patrulha, percorre a cidade (%.0f m em 12 s)" % a.global_position.distance_to(de))
	jogo.cerebros["alien1"].set_physics_process(false)
	a.parar()
	# derrota
	j.reviver(Vector3(0, 0, 14))
	a.reviver(Vector3(0, 0, 18))
	a.rotation.y = PI
	await _quadros(90)
	j.invencivel = 0.0
	j.receber_golpe(99999, a, Vector3(0, 4, -6), true, true)
	await _quadros(60 * 4)
	_ok(jogo.em_cena and jogo.cena is Captura, "perder para eles começa a cutscene da captura")
	_ok(jogo.cena.equipe.size() == 4 and not jogo.cena.carregador.modelo_id == "alien0", "só aparece quem ainda está de pé, e o capitão não carrega")
	var ombro := false
	var preso := false
	var espera := 0
	while not jogo.ui._menu and espera < 60 * 60:
		await _quadros(1)
		espera += 1
		if jogo.cena.no_ombro and j.global_position.distance_to(jogo.cena.carregador.global_position) < 4.0:
			ombro = true
		if jogo.cena.grades.position.y < 0.05 and j.global_position.distance_to(Captura.NAVE + Captura.CELA) < 3.5:
			preso = true
	print("      captura: %.0f s" % (espera / 60.0))
	_ok(ombro and preso, "ele é levado no ombro e termina atrás da grade")
	var titulo: Label = jogo.ui._menu.get_child(0).get_child(0).get_child(0)
	_ok(titulo.text == "CONTINUA NA PARTE DOIS" and not jogo.cena._faixas.visible, "a tela final diz: %s" % titulo.text)
	jogo.ui._menu.get_child(0).get_child(0).get_child(2).pressed.emit()
	await _quadros(20)
	_ok(not jogo.em_cena and jogo.jogador.vivo() and jogo.jogador.is_physics_processing() and jogo.cidade.pilar != null and not jogo.ui._menu, "dá para voltar à cidade e tentar de novo")
	# pular
	jogo._tregua = 0.0
	j = jogo.jogador
	jogo.desafiar(jogo.rivais["alien0"], true)
	await _quadros(5)
	j.receber_golpe(99999, jogo.rivais["alien0"], Vector3(0, 4, -6), true, true)
	await _quadros(60 * 5)
	jogo.cena.pular = true
	await _quadros(150)
	_ok(jogo.ui._menu != null, "Esc pula direto para a tela final")
	jogo.ir_menu()


func _testar_corrida() -> void:
	# velocidade conforme o nível
	await _preparar()
	var j: Lutador = jogo.jogador
	var r: Lutador = jogo.rivais["tico"]
	var rapidez: Array = []
	for n in [1, 10, 50]:
		j.reviver(Vector3(-109.8 + 36.6, 0, 60))
		j.nivel = n
		j.rotation.y = 0.0
		j.q_mover = Vector3.RIGHT
		j.q_correr = true
		await _quadros(60)
		rapidez.append(Vector2(j.velocity.x, j.velocity.z).length())
		j.parar()
	_ok(rapidez[0] < 9.5 and rapidez[1] > rapidez[0] * 1.25 and rapidez[2] > rapidez[1] * 2.0, "a corrida acelera com o nível: %.0f, %.0f e %.0f m/s nos níveis 1, 10 e 50" % rapidez)

	# setinha
	j.reviver(Vector3(0, 0, 14))
	r.reviver(Vector3(3, 0, 14))
	await _quadros(3)
	_ok(jogo.ui.mapa.procurar() == r, "a setinha aponta o NPC mais próximo")

	# soco em corrida contra quem está em paz
	var longe: Array = []
	for n in [1, 30]:
		await _preparar()
		j = jogo.jogador
		r = jogo.rivais["tico"]
		j.nivel = n
		j.reviver(Vector3(0, 0, 40))
		r.vida_max = 900.0
		r.reviver(Vector3(0, 0, 26))
		j.rotation.y = PI
		j.q_mover = Vector3.FORWARD
		j.q_correr = true
		var espera := 0
		while j.global_position.z > 26.0 + 2.5 + j.velocidade_corrida() * 0.12 and espera < 200:
			await _quadros(1)
			espera += 1
		await _toque(j, "q_soco")
		j.parar()
		await _quadros(1)
		_ok(j.golpe_atual == "corrida", "atacar correndo vira o soco de corrida")
		var de := r.global_position
		var maior := 0.0
		for k in 60:
			await _quadros(1)
			maior = maxf(maior, Vector2(r.global_position.x - de.x, r.global_position.z - de.z).length())
		longe.append(maior)
		_ok(jogo.rival == r and not r.pacifico and r.vida < r.vida_max, "nível %d: o NPC voa %.0f m e compra a briga" % [n, maior])
	_ok(longe[1] > longe[0] * 1.6, "quanto maior o nível, mais longe (%.0f → %.0f m)" % longe)
	# outro NPC, no meio da luta: voa e espera a vez
	var b: Lutador = jogo.rivais["nara"]
	r.reviver(Vector3(40, 0, 40))
	r.virar_rival(j)
	j.reviver(Vector3(0, 0, 40))
	b.reviver(Vector3(0, 0, 34))
	j.nivel = 5
	j.rotation.y = PI
	j.q_mover = Vector3.FORWARD
	j.q_correr = true
	await _quadros(22)
	await _toque(j, "q_soco")
	j.parar()
	await _quadros(25)
	_ok(b.ragdoll != null and b.pacifico and b in jogo._na_fila and jogo.rival == r, "derrubado no meio de outra luta, o NPC entra na fila")
	r.invencivel = 0.0
	r.receber_golpe(99999, j, Vector3(0, 5, 8), true, true)
	await _quadros(60 * 8)
	_ok(jogo.rival == b and not b.pacifico, "e parte para cima quando ela acaba")

	# parede: socar enquanto sobe
	await _preparar()
	j = jogo.jogador
	var quadra := Cidade.centro_quadra(4, 1)
	for f in [3, 12]:
		var de_pe: int = jogo.cidade.total_celulas()
		j.reviver(quadra + Vector3(3, 0, Cidade.BLOCO + 13.0))
		j.forca = f
		j.agil = 20
		j.nivel = 8
		j.rotation.y = PI
		await _subir(j, 40)
		var y0 := j.global_position.y
		j.q_soco_segura = true
		await _quadros(60)
		j.q_soco_segura = false
		_ok(j.estado == "parede" and j.global_position.y > y0 + 8.0, "soca sem parar de subir (%s, +%.0f m)" % [j.estado, j.global_position.y - y0])
		_ok((jogo.cidade.total_celulas() < de_pe) == (f >= 7), "força %d %s a parede à frente" % [f, "quebra" if f >= 7 else "não quebra"])
		j.parar()
	# teto do esgoto pela parede
	for n in [10, 40, 90]:
		quadra = Cidade.centro_quadra({10: 4, 40: 3, 90: 2}[n], 1) # um prédio inteiro para cada caso
		j.reviver(quadra + Vector3(6.0, Subsolo.FUNDO, Subsolo.ALICERCE * 0.5 + 9.0))
		# no progresso, porque cada soco treina e recalcula os atributos
		Dados.vel = 20
		Dados.forca = maxi(n * 2 - 19, 1)
		jogo._atualizar_jogador()
		j.rotation.y = PI
		await _subir(j, 1)
		var espera := 0
		while j.estado != "parede" and espera < 60:
			await _quadros(1)
			espera += 1
		j.q_soco_segura = true
		var maior := -99.0
		for k in 200:
			await _quadros(1)
			maior = maxf(maior, j.global_position.y)
			if j.global_position.y > -0.1 and j.is_on_floor():
				break
		j.parar()
		# quem é muito forte derruba o prédio e pode cair depois na própria cratera
		_ok(maior > 0.5 or (maior > -0.2 and j.global_position.y > -0.3), "nível %d: sobe a parede do esgoto, rompe o teto e sai na rua (até %.1f m)" % [Dados.nivel, maior])


func _testar_paredes() -> void:
	await _preparar()
	var j: Lutador = jogo.jogador
	var r: Lutador = jogo.rivais["tico"]
	var sub: Subsolo = jogo.cidade.subsolo
	jogo.acabou = true
	r.virar_rival(j)
	var mapa: Minimapa = jogo.ui.mapa
	_ok(mapa != null and mapa.is_visible_in_tree() and mapa.position.x < 40.0 and mapa.position.y < 40.0, "minimapa no canto superior esquerdo")
	_ok(not mapa.get_global_rect().intersects(jogo.ui._status.get_global_rect()), "a vida não fica por baixo do minimapa")
	var quadra := Cidade.centro_quadra(4, 1)
	var rua := quadra + Vector3(3, 0, Cidade.BLOCO + 13.0)
	r.reviver(Vector3(60, 0, 20))

	# corrida na parede
	var alturas: Array = []
	for vel in [1, 5, 20]:
		j.reviver(rua)
		j.rotation.y = PI
		j.agil = vel
		alturas.append(await _subir(j, 200))
		if vel == 20:
			_ok(j.estado == "parede", "corre na parede (%s)" % j.estado)
			await _toque(j, "q_pulo")
			_ok(j.estado == "livre" and j.velocity.z > 5.0 and is_zero_approx(j._modelo.rotation.x), "espaço salta para longe da parede")
		j.parar()
		await _quadros(5)
	_ok(alturas[0] < 4.0 and alturas[1] > 8.0 and alturas[2] > alturas[1] + 8.0, "velocidade 1, 5 e 20 sobem %.0f, %.0f e %.0f m" % alturas)
	var predio := {}
	for p in jogo.cidade.predios:
		if p.pos.distance_to(quadra) < 1.0:
			predio = p
	j.reviver(quadra + Vector3(3, Cidade.ANDAR * predio.andares - 12.0, Cidade.BLOCO + 0.5))
	j.q_mover = Vector3.FORWARD
	j.q_correr = true
	j._parede_n = Vector3.BACK
	j._mudar("parede")
	await _quadros(120)
	j.parar()
	await _quadros(60)
	_ok(j.is_on_floor() and absf(j.global_position.y - Cidade.ANDAR * predio.andares) < 3.5, "chega ao telhado (%.0f m)" % j.global_position.y)

	# com alguém: quanto mais alto, mais dano e mais chão quebrado
	var danos: Array = []
	var buracos: Array = []
	for sobe in [0, 25, 110]:
		var onde := rua + Vector3(0, 0, 0 if sobe > 0 else 6)
		sub.tapar(rua, 30.0)
		j.reviver(onde)
		r.resist = 1
		r.vida_max = 5000.0
		r.reviver(onde + Vector3(0, 0, -1.2))
		j.alvo = r
		r.alvo = j
		j.forca = 12
		j.agil = 20
		j.rotation.y = PI
		await _quadros(5)
		j.q_agarrar_segura = true
		await _toque(j, "q_agarrar")
		await _quadros(12)
		if sobe == 0:
			await _toque(j, "q_cravar")
		else:
			j.q_mover = Vector3.FORWARD
			j.q_correr = true
			await _quadros(8)
			await _toque(j, "q_pulo")
			var espera := 0
			while j.estado != "parede" and espera < 90:
				await _quadros(1)
				espera += 1
			_ok(j.estado == "parede" and j.preso == r, "na investida, pular na parede sobe com ele (%s)" % j.estado)
			await _quadros(sobe)
			await _toque(j, "q_pulo")
			_ok(j.estado == "cravando", "espaço salta da parede com ele (%.0f m de altura)" % j.global_position.y)
		var antes: int = sub.furos.size()
		var vida := r.vida
		var espera2 := 0
		while j.preso and espera2 < 500:
			await _quadros(1)
			espera2 += 1
		await _quadros(3)
		danos.append(vida - r.vida)
		buracos.append(sub.furos.size() - antes)
		j.parar()
		_ok(j.collision_mask == 15 and j.preso == null, "depois da queda tudo volta ao normal")
	_ok(danos[1] > danos[0] * 1.5 and danos[2] > danos[1] * 1.4, "dano cresce com a altura (%d, %d, %d)" % danos)
	_ok(buracos[1] > buracos[0] and buracos[2] > buracos[1], "o buraco na rua também (%d, %d, %d pedaços)" % buracos)

	# paredes do esgoto
	r.reviver(Vector3(60, 0, 20))
	r.vida_max = 100.0
	var parede := quadra + Vector3(0, Subsolo.FUNDO, Subsolo.ALICERCE * 0.5 + 0.9)
	var a := {}
	for x in sub.alicerces:
		if Vector2(x.centro.x - quadra.x, x.centro.z - quadra.z).length() < 1.0:
			a = x
	for f in [3, 12]:
		j.reviver(parede)
		j.rotation.y = PI
		j.alvo = null
		j.forca = f
		await _quadros(5)
		await _toque(j, "q_soco")
		await _quadros(30)
		_ok(a.cheio.is_empty() == (f < 7), "força %d %s a parede do esgoto" % [f, "não quebra" if f < 7 else "quebra"])
	j.q_mover = Vector3.FORWARD
	await _quadros(60)
	j.parar()
	_ok(j.global_position.z < parede.z - 1.2, "dá para entrar no buraco da parede (%.1f m)" % (parede.z - j.global_position.z))
	var quedas: int = Desabamento.ativos
	for k in 5:
		jogo.cidade.atingir(quadra + Vector3(0, Subsolo.FUNDO + 4.0, 8.0 - k * 4.0), 1.0, 50.0, 40, Vector3.FORWARD, j, 8.5)
	_ok(Desabamento.ativos == quedas + 1, "sem alicerce, o prédio desaba")

	# piso do esgoto
	var meio := Vector3(36.6 * 3.0, Subsolo.FUNDO, 0)
	j.reviver(meio)
	j.forca = 14
	await _quadros(5)
	await _toque(j, "q_pulo")
	await _quadros(18)
	j.q_pulo_segura = true
	await _toque(j, "q_soco")
	j.q_pulo_segura = false
	await _quadros(60)
	_ok(not sub.fossos.is_empty() and j.global_position.y < Subsolo.FUNDO - 1.0 and j.is_on_floor(), "o golpe para baixo cava o piso do esgoto (y %.1f)" % j.global_position.y)
	j.forca = 1
	j.agil = 1
	j.q_mover = Vector3.RIGHT
	for k in 8:
		await _toque(j, "q_pulo")
		await _quadros(45)
	j.parar()
	_ok(j.global_position.y > Subsolo.FUNDO - 0.1, "até o mais fraco sai da cratera (y %.1f)" % j.global_position.y)

	# uppercut no teto
	var baixo := Vector3(73.2 * 2.0, Subsolo.FUNDO, -8)
	j.reviver(baixo)
	r.reviver(baixo + Vector3(0, 0, -1.2))
	j.rotation.y = PI
	j.alvo = r
	j.forca = 5
	await _quadros(5)
	_ok(not sub.furos.has(sub.celula(baixo)), "o teto está inteiro")
	j.q_pulo_segura = true
	await _toque(j, "q_soco")
	j.q_pulo_segura = false
	var alto := -99.0
	for k in 150:
		await _quadros(1)
		alto = maxf(alto, r.global_position.y)
	_ok(sub.furos.has(sub.celula(baixo + Vector3(0, 0, -1))), "o uppercut no esgoto rompe o teto")
	_ok(alto > 0.0, "e o oponente sai voando pela rua (%.1f m)" % alto)


func _testar_esgoto() -> void:
	await _preparar()
	var j: Lutador = jogo.jogador
	var r: Lutador = jogo.rivais["tico"]
	var sub: Subsolo = jogo.cidade.subsolo
	_ok(jogo.rivais.size() == 30, "30 NPCs no mapa, 5x mais (%d)" % jogo.rivais.size())
	var embaixo := 0
	var presos := 0
	var maior := 0.0
	await _quadros(30)
	for l in jogo.rivais.values():
		if l.global_position.y < -11.0:
			embaixo += 1
		maior = maxf(maior, absf(l.global_position.x))
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = l._forma.shape
		q.transform = Transform3D(Basis(), l.global_position + Vector3.UP * 1.1)
		q.collision_mask = 1 | 2
		if not l.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			presos += 1
	_ok(embaixo == 8 and maior > 300.0, "8 NPCs vivem no esgoto e os outros se espalham (até %.0f m do centro)" % maior)
	_ok(presos == 0, "nenhum NPC nasce dentro de parede (%d)" % presos)
	_ok(is_equal_approx(Cidade.PASSO - Cidade.BLOCO * 2.0, 54.0), "ruas 5x mais largas (54 m entre os prédios)")
	_ok(InputMap.action_get_events("emote")[0].physical_keycode == KEY_F and InputMap.action_get_events("usar")[0].physical_keycode == KEY_G, "desafio no F e loja no G")

	# golpe para baixo abre a rua e dá no esgoto
	j.reviver(Vector3(20, 0, 14))
	await _quadros(5)
	await _toque(j, "q_pulo")
	await _quadros(18)
	j.q_pulo_segura = true
	await _toque(j, "q_soco")
	_ok(j.estado == "mergulho", "no ar, espaço + soco despenca (%s)" % j.estado)
	j.q_pulo_segura = false
	await _quadros(120)
	_ok(sub.furos.has(sub.celula(Vector3(20, 0, 14))) and j.global_position.y < -11.5 and j.is_on_floor(), "o golpe rompe a rua e o jogador cai no esgoto (y %.1f)" % j.global_position.y)
	var x0 := j.global_position.x
	j.q_mover = Vector3.RIGHT
	await _quadros(60)
	_ok(j.global_position.x > x0 + 3.0 and j.is_on_floor(), "anda normalmente no esgoto (%.1f m)" % (j.global_position.x - x0))
	j.parar()

	# rampa: sobe do esgoto até a rua andando
	var topo: Vector3 = sub.rampas[0]
	j.reviver(topo + Vector3(0, Subsolo.FUNDO + 0.1, Subsolo.RAMPA.z + 3.0))
	await _quadros(5)
	j.q_mover = Vector3.FORWARD
	await _quadros(480)
	_ok(j.global_position.y > -0.1 and j.global_position.z < topo.z, "sobe a rampa e sai na rua (y %.1f)" % j.global_position.y)
	j.parar()

	# embaixo de prédio o chão é maciço
	_ok(sub.furar(Cidade.centro_quadra(5, 1), 4.0) == 0, "não abre buraco debaixo de prédio")

	# body slam
	r.virar_rival(j)
	for f in [3, 12]:
		await _lutar_reset(j, r)
		j.forca = f
		j.global_position = Vector3(-20, 0, 20 + f)
		r.global_position = Vector3(-20, 0, 18.8 + f)
		await _quadros(5)
		var vida := r.vida
		j.q_agarrar_segura = true
		await _toque(j, "q_agarrar")
		await _quadros(20)
		await _toque(j, "q_cravar")
		_ok(j.estado == "cravando", "C com alguém agarrado faz body slam")
		await _quadros(60)
		j.q_agarrar_segura = false
		_ok(vida - r.vida > 20.0 and j.preso == null, "o body slam machuca (%d de dano)" % int(vida - r.vida))
		_ok(sub.furos.has(sub.celula(Vector3(-20, 0, 20 + f))) == (f >= 7), "força %d %s a rua" % [f, "rompe" if f >= 7 else "não rompe"])
		await _quadros(60)

	# objeto: segurar, girar e soltar
	var distancias: Array = []
	for gira in [false, true]:
		await _lutar_reset(j, r)
		j.alvo = null
		j.forca = 5
		r.global_position = Vector3(-30, 0, -20)
		j.global_position = Vector3(26, 0, 30)
		j.rotation.y = PI
		for perto in get_tree().get_nodes_in_group("objetos"): # floreiras da praça ficam bem aqui
			if perto.global_position.distance_to(Vector3(26, 0, 29)) < 6.0:
				perto.queue_free()
		var o: Objeto = jogo.cidade.criar("caixote", Vector3(26, 0, 28.9))
		await _quadros(4)
		j.q_agarrar_segura = true
		await _toque(j, "q_agarrar")
		await _quadros(25)
		_ok(j.carregado == o, "pega o caixote para arremessar")
		if gira:
			for k in 60:
				if k % 7 == 0:
					j.q_gira = -1 if int(k / 7.0) % 2 == 0 else 1
				await _quadros(1)
				j.q_gira = 0
			_ok(j._giro > 10.0 and j.carregado == o, "A e D giram o objeto (%.0f)" % j._giro)
			j.q_mira = Vector3.FORWARD
			j.q_agarrar_segura = false
		else:
			j.q_agarrar_segura = false
			await _quadros(5)
			_ok(j.carregado == o, "sem girar, soltar o botão não derruba o objeto")
			await _toque(j, "q_soco")
		var longe := 0.0
		for k in 90:
			await _quadros(1)
			if not is_instance_valid(o):
				break
			longe = maxf(longe, o.velocidade.length())
		distancias.append(longe)
	_ok(distancias[1] > distancias[0] * 1.4, "com giro o objeto sai mais rápido (%.0f → %.0f m/s)" % distancias)


func _testar_novidades() -> void:
	await _preparar()
	var j: Lutador = jogo.jogador
	var r: Lutador = jogo.rivais["tico"]

	# três socos: desvia sempre e no terceiro aceita a briga
	for i in 3:
		j.reviver(Vector3(0, 0, 14))
		r.global_position = Vector3(0, 0, 12.8)
		j.rotation.y = PI
		await _quadros(5)
		await _toque(j, "q_soco")
		await _quadros(45)
		if i < 2:
			_ok(jogo.rival == null and r.vida == r.vida_max, "soco %d: o rival desvia e continua em paz" % (i + 1))
	await _quadros(60)
	_ok(jogo.rival == r and not r.pacifico, "no terceiro soco o rival parte para a briga")

	# treino batendo em objeto, sem esteroide e com esteroide
	await _preparar()
	j = jogo.jogador
	jogo.rivais["tico"].global_position = Vector3(20, 0, 20)
	var arvore: Objeto = jogo.cidade.criar("arvore", Vector3(0, 0, 12.2))
	await _quadros(3)
	await _toque(j, "q_soco")
	await _quadros(30)
	_ok(is_equal_approx(Dados.treino_forca, 1.0) and is_equal_approx(Dados.treino_vel, 1.0), "soco na árvore treina força e velocidade")
	Dados.dinheiro = 100
	_ok(Dados.comprar(0) and Dados.dinheiro == 20 and Dados.boost_mult == 2.0, "compra o esteroide")
	_ok(not Dados.comprar(2), "sem dinheiro não compra")
	await _toque(j, "q_soco")
	await _quadros(30)
	_ok(is_equal_approx(Dados.treino_forca, 3.0), "esteroide dobra o ganho (%.1f)" % Dados.treino_forca)
	Dados.dinheiro = 900
	Dados.boost_tempo = 50.0
	_ok(Dados.comprar(1) and Dados.comprar(0) and Dados.comprar(2), "compra várias doses seguidas")
	_ok(Dados.boost_mult == 12.0 and is_equal_approx(Dados.boost_tempo, 50.0 + 120.0 + 90.0 + 120.0), "as doses se somam (x%d por %d s)" % [int(Dados.boost_mult), int(Dados.boost_tempo)])
	Dados.boost_tempo = 0.01
	await _quadros(5)
	Dados.dinheiro = 100
	_ok(Dados.boost_mult == 1.0 and Dados.comprar(0) and Dados.boost_mult == 2.0, "acabado o efeito, a soma recomeça")
	var antes := Dados.forca
	j.q_soco_segura = true
	await _quadros(400)
	j.q_soco_segura = false
	_ok(Dados.forca > antes and j.forca == Dados.forca, "a força sobe sozinha treinando (%d)" % Dados.forca)
	arvore.queue_free()

	# loja indestrutível
	j.reviver(Cidade.LOJA + Vector3(0, 0, 3.4))
	j.rotation.y = PI
	j.forca = 40
	var treino_antes := Dados.treino_forca + Dados.forca * 1000.0
	await _quadros(5)
	await _toque(j, "q_soco")
	await _quadros(30)
	jogo.cidade.atingir(Cidade.LOJA + Vector3(0, 1.5, 0), 6.0, 99999, 99, Vector3.FORWARD)
	await _quadros(10)
	_ok(jogo.cidade.na_loja(Cidade.LOJA + Vector3(0, 1.5, 2.6)) and Dados.treino_forca + Dados.forca * 1000.0 > treino_antes,
		"a loja aguenta qualquer golpe e serve de treino")
	var space := j.get_world_3d().direct_space_state
	var raio := PhysicsRayQueryParameters3D.create(Cidade.LOJA + Vector3(0, 1.5, 9), Cidade.LOJA + Vector3(0, 1.5, 0), 3)
	_ok(not space.intersect_ray(raio).is_empty(), "a loja continua de pé")

	# correr e altura de pulo e gancho pela força
	await _preparar()
	j = jogo.jogador
	j.reviver(Vector3(14, 0, 14))
	j.q_mover = Vector3.FORWARD
	await _quadros(30)
	var andando := Vector2(j.velocity.x, j.velocity.z).length()
	j.q_correr = true
	await _quadros(30)
	_ok(Vector2(j.velocity.x, j.velocity.z).length() > andando * 1.5, "modo correr é bem mais rápido")
	j.parar()
	var alturas := []
	for f in [1, 20]:
		j.reviver(Vector3(14, 0, 14))
		j.forca = f
		await _quadros(10)
		await _toque(j, "q_pulo")
		j.q_pulo_segura = true
		var topo := 0.0
		for i in 80:
			await _quadros(1)
			topo = maxf(topo, j.global_position.y)
		j.q_pulo_segura = false
		alturas.append(topo)
	_ok(alturas[1] > alturas[0] * 2.0, "força aumenta o pulo (%.1f m → %.1f m)" % alturas)
	alturas = []
	for caso in [[1, true], [50, true], [200, true], [200, false]]: # velocidade, segurando o espaço
		j.reviver(Vector3(14, 0, 14))
		j.forca = 1
		j.agil = caso[0]
		await _quadros(10)
		j.q_pulo_segura = true
		await _toque(j, "q_pulo")
		var topo := 0.0
		for i in 240:
			j.q_pulo_segura = caso[1] or i < 8
			await _quadros(1)
			topo = maxf(topo, j.global_position.y)
			if i > 20 and j.velocity.y <= 0.0:
				break
		j.q_pulo_segura = false
		alturas.append(topo)
	_ok(alturas[1] > alturas[0] + 15.0 and alturas[2] > alturas[1] * 3.0, "velocidade 1, 50 e 200 pulam %.1f, %.1f e %.1f m" % alturas.slice(0, 3))
	_ok(alturas[3] < alturas[2] * 0.6, "soltar o espaço encurta o pulo (%.1f m)" % alturas[3])

	# vitória paga
	await _preparar(30)
	j = jogo.jogador
	r = jogo.rivais["tico"]
	await _lutar()
	r.vida = 1.0
	await _lutar_reset(j, r)
	jogo.acabou = false
	r.vida = 1.0
	await _toque(j, "q_soco")
	await _quadros(40)
	_ok(Dados.dinheiro == 70, "derrotar o rival dá dinheiro (R$ %d)" % Dados.dinheiro)


## Recomeça a luta do zero, com os dois frente a frente.
func _lutar_reset(j: Lutador, r: Lutador) -> void:
	jogo.acabou = true # um nocaute no meio dos golpes não pode encerrar a luta e reiniciar tudo
	j.reviver(Vector3(0, 0, 14))
	r.reviver(Vector3(0, 0, 12.8))
	j.alvo = r
	r.alvo = j
	j.rotation.y = PI
	r.rotation.y = 0.0
	await _quadros(5)


func _foto(pasta: String, nome: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(pasta.path_join(nome + ".png"))
	print("foto ", nome, " fps=", Engine.get_frames_per_second(), " draws=",
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))


func _fotografar(pasta: String) -> void:
	Dados.apagar()
	Dados.forca = 9
	Dados.nivel = 9
	jogo.ir_menu()
	await _quadros(120)
	await _foto(pasta, "1_menu")
	await _preparar(9)
	await _quadros(120)
	var j: Lutador = jogo.jogador
	var r: Lutador = jogo.rivais["tico"]
	await _foto(pasta, "2_cidade")
	await _toque(j, "q_emote")
	await _quadros(20)
	jogo.camera.set_physics_process(false)
	jogo.camera.global_position = Vector3(-1.6, 2.2, 10.2)
	jogo.camera.look_at(j.global_position + Vector3.UP * 1.5)
	await _quadros(4)
	await _foto(pasta, "3_emote")
	jogo.camera.set_physics_process(true)
	await _quadros(100)
	await _lutar_reset(j, r)
	j.q_pulo_segura = true
	await _toque(j, "q_pulo")
	await _toque(j, "q_soco")
	j.q_pulo_segura = false
	await _quadros(30)
	await _foto(pasta, "4_alto")
	await _lutar_reset(j, r)
	r.lancar_ragdoll(Vector3(2, 5, -9), 10)
	await _quadros(35)
	await _foto(pasta, "5_ragdoll")
	jogo.camera.set_physics_process(false)
	jogo.camera.global_position = Vector3(-55, 55, 80)
	jogo.camera.look_at(Vector3.ZERO)
	await _quadros(10)
	await _foto(pasta, "6_mapa")
	jogo.camera.global_position = Vector3(-30, 3, 40)
	jogo.camera.look_at(Vector3(-30, 6, 0))
	await _quadros(60)
	await _foto(pasta, "7_avenida")
	jogo.camera.set_physics_process(true)
	await _preparar(9)
	j = jogo.jogador
	var i := 0
	for id in ["tico", "nara", "brutus", "zeca", "vulcano", "mestre"]:
		var l: Lutador = jogo.rivais[id]
		l.global_position = Vector3(-6.6 + i * 2.2, 0, 8)
		l.rotation.y = 0.0
		i += 1
	j.global_position = Vector3(0, 0, 10.5)
	j.rotation.y = 0.0
	jogo.camera.set_physics_process(false)
	jogo.camera.global_position = Vector3(0, 2.6, 17.5)
	jogo.camera.look_at(Vector3(0, 1.2, 8))
	await _quadros(20)
	await _foto(pasta, "8_elenco")
	jogo.camera.global_position = Vector3(5, 4, -10)
	jogo.camera.look_at(Cidade.LOJA + Vector3.UP * 2.5)
	await _quadros(20)
	await _foto(pasta, "9_loja")
	jogo.ir_loja()
	await _quadros(5)
	await _foto(pasta, "10_menu_loja")
	jogo._continuar()
	jogo.camera.set_physics_process(true)
	var r2: Lutador = jogo.rivais["tico"]
	j.global_position = Vector3(8, 0, 14)
	j.rotation.y = PI
	r2.global_position = Vector3(8, 0, 12.8)
	r2.virar_rival(j)
	j.alvo = r2
	await _quadros(20)
	j.q_agarrar_segura = true
	await _toque(j, "q_agarrar")
	await _quadros(20)
	for k in 50:
		if k % 7 == 0:
			j.q_gira = -1 if int(k / 7.0) % 2 == 0 else 1
		await _quadros(1)
		j.q_gira = 0
	await _foto(pasta, "11_giro")
	j.q_agarrar_segura = false
	await _quadros(1)
	await _foto(pasta, "12_impacto")
	await _extras(pasta)


func _extras(pasta: String) -> void:
	await _preparar(12)
	var j: Lutador = jogo.jogador
	var cam: Camera3D = jogo.camera
	cam.set_physics_process(false)
	var i := 0
	for id in ["tico", "nara", "brutus", "zeca", "vulcano", "mestre"]:
		var l: Lutador = jogo.rivais[id]
		l.global_position = Vector3(-4.2 + i * 1.3, 0, 8)
		l.rotation.y = 0.0
		i += 1
		if i == 3:
			i += 1
	j.global_position = Vector3(-0.3, 0, 8)
	j.rotation.y = 0.0
	cam.global_position = Vector3(0, 1.7, 14.5)
	cam.look_at(Vector3(0, 1.0, 8))
	await _quadros(30)
	await _foto(pasta, "13_elenco")
	cam.global_position = Vector3(0.6, 1.6, 10.3)
	cam.look_at(Vector3(-0.3, 1.2, 8))
	await _quadros(10)
	await _foto(pasta, "14_perto")
	# guarda, soco e chute
	for l in jogo.rivais.values():
		l.global_position = Vector3(20, 0, 20)
	j.pacifico = false
	var r: Lutador = jogo.rivais["brutus"]
	j.global_position = Vector3(8, 0, 14)
	r.global_position = Vector3(8, 0, 12.7)
	r.virar_rival(j)
	j.alvo = r
	r.alvo = j
	j.rotation.y = PI
	r.rotation.y = 0.0
	cam.global_position = Vector3(11.5, 1.6, 13.4)
	cam.look_at(Vector3(8, 1.1, 13.4))
	await _quadros(20)
	await _foto(pasta, "15_guarda")
	j._tocar("soco4", 0.01, true)
	j._anim.seek(7.0 / 30.0, true)
	r._tocar("soco2", 0.01, true)
	r._anim.seek(4.0 / 30.0, true)
	await _quadros(3)
	await _foto(pasta, "16_golpes")
	# buraco no prédio
	var alvo_pos: Vector3 = jogo.cidade.predios[0].pos + Vector3(3.0, 7.0, 9.0)
	jogo.cidade.atingir(alvo_pos, 0.5, 100, 14, Vector3.FORWARD)
	j.global_position = alvo_pos + Vector3(-1.5, -7.0, 2.4)
	j.reviver(j.global_position)
	cam.global_position = alvo_pos + Vector3(3.0, 0.5, 9.0)
	cam.look_at(alvo_pos)
	await _quadros(60)
	await _foto(pasta, "17_buraco")
