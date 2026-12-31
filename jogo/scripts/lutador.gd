class_name Lutador
extends CharacterBody3D
## Um lutador (jogador ou rival). Quem controla preenche os campos q_* a cada quadro.

signal golpe_dado(dano: float)
signal nocauteado(quem: Lutador)
signal treinou(forca: float, veloc: float)
signal provocado(quem: Lutador)
signal derrubou_correndo(quem: Lutador)

# acerta: momento do impacto; dura: duração total
const GOLPES := {
	"soco1": {"acerta": 0.12, "dura": 0.33, "dano": 6.0, "alcance": 1.6, "segue": "soco2"},
	"soco2": {"acerta": 0.13, "dura": 0.35, "dano": 6.5, "alcance": 1.6, "segue": "soco3"},
	"soco3": {"acerta": 0.15, "dura": 0.38, "dano": 7.5, "alcance": 1.6, "segue": "soco4"},
	"soco4": {"acerta": 0.23, "dura": 0.56, "dano": 12.0, "alcance": 1.9, "segue": "", "derruba": true, "final": true},
	"gancho": {"acerta": 0.20, "dura": 0.46, "dano": 9.0, "alcance": 1.8, "segue": "", "lanca": true},
	# soco no fim de uma corrida: lança longe conforme o nível
	"corrida": {"acerta": 0.0, "dura": 0.0, "dano": 14.0, "alcance": 3.0, "segue": "", "derruba": true, "final": true, "corrida": true, "anim": "soco4"},
	"ar1": {"acerta": 0.09, "dura": 0.25, "dano": 5.0, "alcance": 1.9, "segue": "ar2", "ar": true},
	"ar2": {"acerta": 0.09, "dura": 0.25, "dano": 5.5, "alcance": 1.9, "segue": "ar3", "ar": true},
	"ar3": {"acerta": 0.13, "dura": 0.31, "dano": 6.5, "alcance": 2.0, "segue": "ar4", "ar": true},
	"ar4": {"acerta": 0.22, "dura": 0.48, "dano": 13.0, "alcance": 2.2, "segue": "", "ar": true, "crava": true, "final": true},
}

var nome := "Lutador"
var modelo_id := "heroi"
var aparencia := "heroi"     # vários NPCs usam o mesmo modelo
var nivel := 1
var forca := 1
var agil := 1
var resist := 1

var vida := 100.0
var vida_max := 100.0
var escala := 1.0
var correndo := false
var alvo: Lutador
var pacifico := false # rival que ainda não foi desafiado
var treinando := false
var equipe := ""       # quem é da mesma equipe não se machuca
var apagado := false  # derrotado de vez: fica no chão

var q_mover := Vector3.ZERO
var q_soco := false       # clicou agora
var q_soco_segura := false
var q_bloqueio := false
var q_agarrar := false
var q_pulo := false       # apertou agora
var q_pulo_segura := false
var q_esquiva := false
var q_emote := false
var q_cravar := false     # C: body slam em quem está agarrado
var q_usar := false
var q_correr := false
var q_agarrar_segura := false
var q_gira := 0          # -1 = apertou A, 1 = apertou D
var q_mira := Vector3.FORWARD

var estado := "livre"
var tempo := 0.0
var golpe_atual := ""
var ja_acertou := false
var pediu_soco := false
var usou_combo_aereo := false
var preso: Lutador
var preso_por: Lutador
var socos_no_preso := 0
var escape := 0.0
var carregado: Objeto
var invencivel := 0.0
var ragdoll: Ragdoll

var _pulo_pendente := 0.0
var _forma: CollisionShape3D
var _modelo: Node3D
var _esqueleto: Skeleton3D
var _dedo: Node3D
var _anim: AnimationPlayer
var _malhas: Array = []
var _sombra: MeshInstance3D
var _plaqueta: Label3D
var _anim_atual := ""
var _impacto_voo := 0.0
var _lancado_por: Lutador     # quem arremessou: a força dele decide o estrago
var _paredes_restantes := 0   # quantas batidas o corpo ainda atravessa neste voo
var _pausa_impacto := 0.0
var _giro := 0.0
var _embalo := 0.0            # giro acumulado no arremesso de um objeto
var _ultima_gira := 0
var _recarga_esquiva := 0.0
var _provocacoes := 0
var _provocacao_ha := 0.0
var _queda := 0.0
var _rastro := 0.0
var _giro_anterior := 0.0
var arrastando := false   # correndo com o oponente pelo pescoço
var _arrasto_tempo := 0.0
var _arrasto_pausa := 0.0
var _atropelados: Array = []
const TEMPO_SOLTAR := 10.0   # segundos segurando agarrar para escapar da investida de quem quebra paredes
var sem_freio := false       # investida forte: nem prédio para
var soltando := 0.0          # há quanto tempo o oponente segura agarrar para escapar
var _arrasto_treino := 0.0
const VEL_PAREDE := 4        # velocidade mínima para correr na parede
var _parede_n := Vector3.BACK # para onde a parede olha
var _sem_parede := 0.0
var _correu_ha := 9.0        # há quanto tempo vinha embalado
var _rapidez_antes := 0.0    # velocidade horizontal antes de encostar
var _salto_arrasto := false  # pulou durante a investida, com alguém pelo pescoço
var _pico := 0.0             # ponto mais alto do body slam
var _de_cima := false        # body slam saltando de uma parede
var _aviso_parede := 0.0
var _golpe_parede := 0.0     # tempo do soco dado enquanto corre na parede
const GRAVIDADE := 22.0
const ALTURA_POR_VEL := 0.35 # metros de pulo por ponto de velocidade
const PULO_CURTO := 19.0     # subida que resta quando se solta o espaço no meio de um pulo enorme

var _pulando := false
var _vao := 0.0              # segue correndo por cima do buraco que acabou de abrir
var _pe_na_parede := Vector3.ZERO
var _rapidez_investida := 0.0


func configurar(dados: Dictionary) -> Lutador:
	nome = dados.nome
	modelo_id = dados.id
	aparencia = dados.get("modelo", dados.id)
	escala = dados.get("escala", 1.0)
	atualizar_atributos(dados)
	return self


func atualizar_atributos(dados: Dictionary) -> void:
	nivel = dados.nivel
	forca = dados.forca
	agil = dados.vel
	resist = dados.res
	vida_max = 100.0 + resist * 16.0 + nivel * 4.0
	vida = vida_max


func _ready() -> void:
	add_to_group("lutadores")
	collision_layer = 8
	collision_mask = 1 | 2 | 4 | 8
	_forma = CollisionShape3D.new()
	var capsula := CapsuleShape3D.new()
	capsula.radius = 0.34 * escala
	capsula.height = 1.85 * escala
	_forma.shape = capsula
	_forma.position.y = 0.925 * escala
	add_child(_forma)

	_modelo = load("res://modelos/lutador_%s.glb" % aparencia).instantiate()
	add_child(_modelo)
	_modelo.scale = Vector3.ONE * escala
	Fx.estilizar(_modelo)
	_malhas = _modelo.find_children("*", "MeshInstance3D", true, false)
	_dedo = _modelo.find_child("Dedo*", true, false)
	if _dedo:
		_dedo.visible = false
	var ossadas := _modelo.find_children("*", "Skeleton3D", true, false)
	if not ossadas.is_empty():
		_esqueleto = ossadas[0]
	var tocadores := _modelo.find_children("*", "AnimationPlayer", true, false)
	if not tocadores.is_empty():
		_anim = tocadores[0]
		for a in ["parado", "calmo", "andar", "correr", "arrastar", "gingado", "cabisbaixo", "ajoelhado", "cruzados", "carregar"]:
			if _anim.has_animation(a):
				_anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR

	_sombra = MeshInstance3D.new()
	var placa := BoxMesh.new()
	placa.size = Vector3(0.75, 0.01, 0.5) * escala
	_sombra.mesh = placa
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0, 0, 0, 0.35)
	_sombra.material_override = m
	_sombra.top_level = true
	_sombra.visible = false # o sol já projeta a sombra de verdade
	add_child(_sombra)

	if pacifico:
		_plaqueta = Label3D.new()
		_plaqueta.text = "%s\nNv %d · Força %d" % [nome, nivel, forca]
		_plaqueta.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_plaqueta.font_size = 56
		_plaqueta.outline_size = 16
		_plaqueta.pixel_size = 0.004
		_plaqueta.position.y = 2.0 * escala + 0.3
		_plaqueta.visibility_range_end = 40.0
		add_child(_plaqueta)
	_tocar(_anim_parado())


func centro() -> Vector3:
	return global_position + Vector3.UP * (1.0 * escala)


## Força faz pular mais alto, e cada ponto de velocidade soma a mesma altura, sem limite.
func impulso_pulo() -> float:
	var pela_forca := minf(8.0 + forca * 0.45, PULO_CURTO)
	return sqrt(pela_forca * pela_forca + 2.0 * GRAVIDADE * ALTURA_POR_VEL * agil)


func ritmo() -> float:
	return 1.0 + minf(agil * 0.04, 0.9)


## Correndo: 9 m/s no nível 1, 12,5 no 10, 28 no 50; o teto evita atravessar a cidade num piscar.
func velocidade_corrida() -> float:
	return minf(8.35 + nivel * 0.4 + minf(agil * 0.25, 4.0), 45.0)


func frente() -> Vector3:
	return Vector3(sin(rotation.y), 0, cos(rotation.y))


## Derrotado: não levanta nunca mais.
func apagar() -> void:
	apagado = true
	vida = 0.0
	pacifico = false
	alvo = null
	_interromper()
	parar()
	if _plaqueta:
		_plaqueta.visible = false


## Larga o corpo já deitado de costas neste ponto (o chefe em cima das ruínas).
func deitar(pos: Vector3) -> void:
	if ragdoll:
		_fim_ragdoll()
	apagado = true
	visible = true
	if _anim:
		_anim.active = true
	_endireitar()
	global_position = pos
	lancar_ragdoll(Vector3.ZERO, 0.0)
	# o corpo comprido fica ao longo da fachada, de barriga para cima
	ragdoll.queue_free()
	ragdoll = Ragdoll.new()
	get_parent().add_child(ragdoll)
	var deitado := Basis(Vector3.BACK, Vector3.RIGHT, Vector3.UP)
	ragdoll.iniciar(_esqueleto, Transform3D(deitado, pos - Vector3.RIGHT * 0.95 * escala), Vector3.ZERO, escala)
	for c in ragdoll.corpos.values():
		c.angular_velocity = Vector3.ZERO
	set_physics_process(true) # pode estar desligado desde o nocaute


## Coberto de poeira e queimado: acabado.
func virar_bagaco() -> void:
	for m in _malhas:
		for i in m.mesh.get_surface_count():
			var mat: ShaderMaterial = m.get_surface_override_material(i).duplicate()
			var cor: Color = mat.get_shader_parameter("cor")
			mat.set_shader_parameter("cor", cor.lerp(Color(0.24, 0.21, 0.19), 0.55).darkened(0.12))
			m.set_surface_override_material(i, mat)


## Mostra ou esconde quem está apagado; o corpo só é calculado até assentar no chão.
func mostrar_apagado(perto: bool) -> void:
	if not perto:
		if not ragdoll or ragdoll.congelado:
			visible = false
			set_physics_process(false)
		return
	visible = true
	if not ragdoll:
		set_physics_process(true)
		lancar_ragdoll(-frente() * 2.0 + Vector3.UP * 1.5, 0.0)


## Longe do jogador, o lutador para de gastar processamento.
func dormir(sim: bool) -> void:
	if visible != sim:
		return
	visible = not sim
	set_physics_process(not sim)
	if _anim:
		_anim.active = not sim


func vivo() -> bool:
	return vida > 0.0


func _anim_parado() -> String:
	return "calmo" if pacifico or not (alvo or treinando) else "parado"


func _tocar(a: String, vel := 1.0, reiniciar := false) -> void:
	if not _anim or ragdoll or not _anim.has_animation(a) or (a == _anim_atual and not reiniciar):
		return
	_anim_atual = a
	_anim.speed_scale = 1.0
	# transição mais longa entre movimentos parados, curta nos golpes
	_anim.play(a, 0.07 if reiniciar else 0.18, vel)
	if reiniciar:
		_anim.seek(0.0, true)


func _mudar(novo: String) -> void:
	if estado == "emote" and _dedo:
		_dedo.visible = false
	if estado == "parede" and novo != "parede":
		_endireitar()
		if preso and is_instance_valid(preso):
			preso._endireitar()
	estado = novo
	tempo = 0.0


## O modelo volta a ficar em pé sobre o corpo.
func _endireitar() -> void:
	_modelo.transform = Transform3D(Basis.from_scale(Vector3.ONE * escala), Vector3.ZERO)


func _virar(dir: Vector3, delta: float, rapidez := 14.0) -> void:
	dir.y = 0
	if dir.length() > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), minf(delta * rapidez, 1.0))


func olhar_para(ponto: Vector3) -> void:
	var d := ponto - global_position
	if Vector2(d.x, d.z).length() > 0.05:
		rotation.y = atan2(d.x, d.z)


func _alvo_valido(dist: float) -> bool:
	return alvo != null and is_instance_valid(alvo) and alvo.vivo() and global_position.distance_to(alvo.global_position) < dist


func _physics_process(delta: float) -> void:
	tempo += delta
	invencivel = maxf(invencivel - delta, 0.0)
	_recarga_esquiva -= delta
	_provocacao_ha += delta
	_aviso_parede -= delta
	var estava_no_ar := not is_on_floor()
	_queda = velocity.y
	if q_soco:
		pediu_soco = true

	if ragdoll:
		_no_ragdoll(delta)
	elif estado != "agarrado":
		if is_on_floor():
			usou_combo_aereo = false
		else:
			velocity.y -= GRAVIDADE * delta
		match estado:
			"livre": _livre(delta)
			"ataque": _ataque(delta)
			"bloqueio": _bloqueio(delta)
			"agarrando": _agarrando(delta)
			"erguendo": _erguendo(delta)
			"lancando": _lancando(delta)
			"parede": _na_parede(delta)
			"mergulho": _mergulhando()
			"cravando": _cravando(delta)
			"esquiva": _esquivando()
			"emote": _no_emote(delta)
			"atordoado":
				_frear(delta, 18.0)
				if tempo > 0.34:
					_mudar("livre")
			"levantando":
				_frear(delta, 20.0)
				if tempo > 0.6:
					invencivel = 0.6
					_mudar("livre")
			"cena":
				_frear(delta, 40.0)
			"vitoria":
				_frear(delta, 20.0)
		_rapidez_antes = Vector2(velocity.x, velocity.z).length()
		_correu_ha = 0.0 if _rapidez_antes >= 7.0 else _correu_ha + delta
		move_and_slide()
		# aterrissagem pesada levanta poeira
		if estava_no_ar and is_on_floor() and _queda < -11.0:
			Fx.detritos(global_position, Color(0.75, 0.72, 0.68), 8, 0.09)
			Fx.tremer(0.2)
	_efeitos_de_movimento(delta)
	_sombra.global_position = Vector3(global_position.x, 0.045, global_position.z)
	_sombra.rotation.y = rotation.y

	if carregado and is_instance_valid(carregado):
		var alto := 2.05 if carregado.info.tam.x < 1.5 else 2.2
		var no_giro := estado == "erguendo" and _giro > 2.0
		# girando, o objeto sai de cima da cabeça e roda esticado na frente
		var longe := frente() * (0.7 + carregado.raio()) + Vector3.UP * 0.9
		carregado.global_position = global_position + (longe if no_giro else Vector3.UP * alto)
		carregado.rotation = Vector3(0, rotation.y, 0)


func _frear(delta: float, taxa: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, taxa * delta)
	velocity.z = move_toward(velocity.z, 0.0, taxa * delta)


func _andar(delta: float, fator: float) -> bool:
	var rapidez := velocidade_corrida() if correndo else 4.6 + minf(agil * 0.1, 1.5)
	var arranque := maxf(45.0, rapidez * 4.0) * delta
	var v := q_mover.limit_length(1.0) * rapidez * fator
	velocity.x = move_toward(velocity.x, v.x, arranque)
	velocity.z = move_toward(velocity.z, v.z, arranque)
	return q_mover.length() > 0.15


# ------------------------------------------------------------------ chão e ar

func _livre(delta: float) -> void:
	correndo = q_correr and not pacifico
	var andando := _andar(delta, (0.33 if equipe == "" else 0.6) if pacifico else 1.0)
	var no_ar := not is_on_floor()
	if no_ar and correndo and _tentar_parede(q_mover):
		return
	if _alvo_valido(3.5):
		_virar(alvo.global_position - global_position, delta)
	elif andando:
		_virar(q_mover, delta)

	# segurar o espaço dá o pulo inteiro; soltar no caminho encurta
	if _pulando and (not no_ar or velocity.y <= PULO_CURTO):
		_pulando = false
	elif _pulando and not q_pulo_segura:
		velocity.y = move_toward(velocity.y, PULO_CURTO, 220.0 * delta)

	if no_ar:
		_tocar("pular" if velocity.y > 1.0 else "cair")
	elif andando:
		if correndo:
			_tocar("correr", 1.3)
			_anim.speed_scale = clampf(velocidade_corrida() / 10.0, 1.0, 2.0)
		elif alvo and not pacifico:
			_tocar("gingado", 1.3) # em luta, anda de guarda alta
		else:
			_tocar("andar", 1.0 if pacifico else 1.7)
	else:
		_tocar(_anim_parado())

	# Pulo com um pequeno atraso: se o soco vier junto, vira o gancho que joga para o alto.
	if q_pulo and is_on_floor():
		_pulo_pendente = 0.1
	if pediu_soco and (_pulo_pendente > 0.0 or (q_pulo_segura and is_on_floor())):
		_pulo_pendente = 0.0
		_atacar("gancho")
		return
	if _pulo_pendente > 0.0:
		_pulo_pendente -= delta
		if _pulo_pendente <= 0.0 and is_on_floor():
			velocity.y = impulso_pulo()
			_pulando = true
			Fx.tocar("ar", global_position)
			if not pacifico:
				Fx.velocidade(0.5, 0.18)

	if q_emote and not no_ar:
		_emote()
	elif q_esquiva and _recarga_esquiva <= 0.0:
		_recarga_esquiva = 0.45
		if modelo_id == "heroi":
			Fx.velocidade(0.8, 0.22)
		var d := q_mover if andando else -frente()
		d.y = 0
		velocity = d.normalized() * 14.0 + Vector3(0, velocity.y, 0)
		invencivel = 0.28
		Fx.tocar("ar", global_position, 1.4)
		_mudar("esquiva")
	elif q_bloqueio and not no_ar:
		_mudar("bloqueio")
	elif q_agarrar and not no_ar:
		_tentar_agarrar()
	elif pediu_soco or (q_soco_segura and not q_pulo_segura):
		if no_ar and q_pulo_segura and pediu_soco:
			_mergulhar()
		elif no_ar:
			if not usou_combo_aereo and not q_pulo_segura:
				usou_combo_aereo = true
				_atacar("ar1")
		elif _pulo_pendente <= 0.0:
			_atacar("corrida" if correndo and _rapidez_antes > 7.0 else "soco1")
	pediu_soco = false


## No ar, espaço + soco: despenca com o punho no chão e abre um buraco na rua.
func _mergulhar() -> void:
	pediu_soco = false
	usou_combo_aereo = true
	velocity = frente() * 2.0 + Vector3.DOWN * 34.0
	_tocar("ar4", 0.8, true)
	Fx.tocar("ar", global_position, 0.5)
	if modelo_id == "heroi":
		Fx.velocidade(0.8, 0.25)
	_mudar("mergulho")


func _mergulhando() -> void:
	velocity.y = minf(velocity.y, -34.0)
	if tempo > 0.05 and is_on_floor():
		_pancada_no_chao(16.0 * (1.0 + forca * 0.13), Cidade.alcance(forca, 1.5, 0.12), null)
		_tocar("levantar", 2.4, true)
		_mudar("atordoado")
	elif tempo > 6.0:
		_mudar("livre")


## Onda de choque no chão em volta; buraco > 0 rompe a rua e dá acesso ao esgoto.
func _pancada_no_chao(dano: float, buraco: float, menos: Lutador, fator := 1.0) -> void:
	var onde := global_position
	var raio := Cidade.alcance(forca, 2.4, 0.22) * (1.0 + (fator - 1.0) * 0.3)
	Fx.impacto_parado(60)
	Fx.tremer(minf(0.5 + forca * 0.03, 1.0))
	Fx.tocar("forte", onde)
	Fx.onda(onde, raio, Color(1, 1, 1, 0.8))
	Fx.faisca(onde + Vector3.UP * 0.5, Color(1.0, 0.6, 0.2), 1.8, "BOOM!")
	Fx.detritos(onde, Color(0.35, 0.34, 0.33), 18, 0.13, Vector3.UP * 4.0, 1.5)
	for l in get_tree().get_nodes_in_group("lutadores"):
		if l == self or l == menos or not l.vivo() or l.pacifico:
			continue
		var d: Vector3 = l.global_position - onde
		if absf(d.y) < 2.0 and Vector2(d.x, d.z).length() < raio:
			l.receber_golpe(dano, self, Vector3(d.x, 0, d.z).normalized() * 6.0 + Vector3.UP * 7.0, true, true)
	_dano_em_area(onde, raio, dano, forca)
	var abriu := 0
	if buraco > 0.0 and Subsolo.atual:
		if absf(onde.y) < 0.6:
			abriu = Subsolo.atual.furar(onde, buraco)
		elif onde.y < Subsolo.FUNDO + 0.6:
			abriu = Subsolo.atual.cavar(onde, buraco)
	if abriu == 0:
		Fx.cratera(onde, raio * 0.6)
	treinou.emit(1.5, 0.5)


## C com alguém agarrado: ergue acima da cabeça, salta e crava as costas dele no chão.
func _cravar() -> void:
	_giro = 0.0
	preso._modelo.rotation.x = 0.0
	velocity = Vector3.UP * 8.0
	_pico = global_position.y
	_de_cima = false
	_tocar("erguer", 1.5, true)
	Fx.tocar("ar", global_position, 0.5)
	_mudar("cravando")


## Salta da parede (ou do alto de um prédio) com o oponente e despenca com ele até o chão.
func _cravar_de_cima(para: Vector3) -> void:
	_giro = 0.0
	_mudar("cravando")
	velocity = para * 9.0 + Vector3.UP * 8.0
	_pico = global_position.y
	_de_cima = true
	_salto_arrasto = false
	collision_mask = 1 | 2 | 8 # cai por cima dos carros sem parar neles
	_tocar("erguer", 1.5, true)
	Fx.tocar("ar", global_position, 0.4)
	if modelo_id == "heroi":
		Fx.velocidade(0.9, 0.3)


func _cravando(delta: float) -> void:
	_pico = maxf(_pico, global_position.y)
	if not _de_cima:
		_frear(delta, 40.0)
	if not preso or not is_instance_valid(preso):
		_mudar("livre")
		return
	if tempo > 0.35:
		velocity.y = minf(velocity.y, -24.0)
	var sobe := minf(tempo / 0.25, 1.0)
	var desce := clampf((tempo - 0.35) / 0.15, 0.0, 1.0)
	preso.global_position = global_position + frente() * lerpf(0.4, 0.9, desce) + Vector3.UP * lerpf(sobe * 1.9, 0.5, desce) * escala
	preso.rotation.y = rotation.y
	preso._modelo.rotation.x = -PI * 0.5 * sobe
	if tempo > 0.4 and (is_on_floor() or tempo > (9.0 if _de_cima else 2.0)):
		var vitima := preso
		# cada 12 m de queda somam mais um golpe inteiro, e o chão sofre junto
		var fator := clampf(1.0 + (_pico - global_position.y - 3.0) / 12.0, 1.0, 6.0)
		_largar()
		collision_mask = 1 | 2 | 4 | 8
		vitima.global_position = global_position + frente() * 0.9 + Vector3.UP * 0.4
		_tocar("arremessar", 1.8, true)
		_mudar("atordoado")
		var dano := 26.0 * (1.0 + forca * 0.13) * fator
		if vitima.receber_golpe(dano, self, Vector3.UP * 5.0 + frente() * 1.5, true, true):
			Fx.impacto_frame(vitima.centro(), true)
		Fx.texto(centro() + Vector3.UP * 1.4, "BODY SLAM!" if fator < 1.2 else "QUEDA LIVRE! x%.1f" % fator, Color(1.0, 0.5, 0.1), minf(1.0 + fator * 0.2, 1.8))
		# quem quebra parede também rompe a rua com o corpo do outro
		var buraco := Cidade.alcance(forca, 1.3 - Cidade.FORCA_PAREDE * 0.12, 0.12) if forca >= Cidade.FORCA_PAREDE else 0.0
		if fator >= 1.5: # do alto, até quem é fraco rompe a rua
			buraco = maxf(buraco, 1.8) * (1.0 + (fator - 1.0) * 0.35)
		_pancada_no_chao(dano * 0.4, buraco, vitima, fator)


# ------------------------------------------------------------------ corrida na parede

## Por quanto tempo aguenta subir; de velocidade 15 em diante, sem limite.
func folego_parede() -> float:
	return INF if agil >= 15 else 1.5 + (agil - VEL_PAREDE) * 0.4


func _ver_parede(altura: float, n: Vector3) -> Dictionary:
	var de := global_position + Vector3.UP * altura
	var q := PhysicsRayQueryParameters3D.create(de, de - n * (0.34 * escala + 0.9), 1 | 2)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	# as barreiras invisíveis no fim do mapa não são parede
	if r and (absf(r.position.x) > Cidade.MEIA_X + 3.0 or absf(r.position.z) > Cidade.MEIA_Z + 3.0):
		return {}
	return r


## Bateu correndo numa parede alta, no meio do pulo: passa a correr nela.
func _tentar_parede(para: Vector3) -> bool:
	if is_on_floor() or not is_on_wall() or estado == "parede":
		return false
	var n := get_wall_normal()
	if absf(n.y) > 0.3 or para.dot(n) > -0.4 or _correu_ha > 0.4:
		return false
	n = Vector3(n.x, 0, n.z).normalized()
	if _ver_parede(1.0 * escala, n).is_empty() or _ver_parede(2.2 * escala, n).is_empty():
		return false
	if agil < VEL_PAREDE:
		if modelo_id == "heroi" and _aviso_parede <= 0.0:
			_aviso_parede = 4.0
			Fx.texto(centro() + Vector3.UP * 1.2, "velocidade %d+ para correr na parede" % VEL_PAREDE, Color(0.85, 0.85, 0.9), 0.6)
		return false
	_parede_n = n
	_sem_parede = 0.0
	_golpe_parede = 0.0
	_vao = 0.0
	pediu_soco = false
	_pulo_pendente = 0.0
	if preso:
		collision_mask = 1 | 2 | 8
	Fx.tocar("ar", global_position, 0.7)
	Fx.detritos(global_position + Vector3.UP * 0.3, Color(0.7, 0.67, 0.62), 6, 0.08)
	_mudar("parede")
	return true


func _na_parede(_delta: float) -> void:
	correndo = true
	usou_combo_aereo = false
	var n := _parede_n
	var lado := Vector3.UP.cross(n)
	var sobe := -q_mover.dot(n)
	var dir := Vector3.UP * maxf(sobe, 0.0) + lado * q_mover.dot(lado)
	var bate := _ver_parede(1.0 * escala, n)
	if bate and absf(bate.normal.y) < 0.3:
		_sem_parede = 0.0
	else:
		_sem_parede += _delta
	if q_pulo and tempo > 0.12: # salta para longe da parede
		_sair_da_parede(n * 9.0 + Vector3.UP * impulso_pulo())
		return
	_golpe_parede -= _delta
	_vao -= _delta
	if (pediu_soco or q_soco_segura) and _golpe_parede <= 0.0 and dir.length() > 0.3:
		_socar_na_parede(dir.normalized())
	pediu_soco = false
	if _sem_parede > 0.05 and _vao <= 0.0:
		if sobe > 0.3: # acabou a parede: passa por cima da beirada
			var com_ele := preso != null
			_mudar("agarrando" if com_ele else "livre")
			_salto_arrasto = com_ele
			# saindo do esgoto por um buraco falta mais altura até a rua
			velocity = Vector3.UP * (13.0 if global_position.y < 0.0 else 8.0) - n * 6.0
		else:
			_sair_da_parede(n * 1.0)
		return
	if not q_correr or dir.length() < 0.3 or sobe < -0.3 or tempo > folego_parede() or is_on_ceiling():
		_sair_da_parede(n * 4.0)
		return
	if is_on_floor() and tempo > 0.25:
		_sair_da_parede(Vector3.ZERO)
		return
	dir = dir.normalized()
	velocity = dir * velocidade_corrida() - n * (3.0 if bate else 0.0)
	rotation.y = atan2(-n.x, -n.z)
	if _golpe_parede <= 0.0:
		_tocar("arrastar" if preso else "correr", 1.5)
	if bate:
		_pe_na_parede = bate.position - global_position
	# pés na parede, corpo para fora (por cima de um buraco, segue na mesma linha)
	var pe: Vector3 = global_position + _pe_na_parede + Vector3.DOWN * 0.1 * escala
	var deitado := Basis(n.cross(dir), n, dir)
	_modelo.global_transform = Transform3D(deitado.scaled_local(Vector3.ONE * escala), pe)
	if preso and is_instance_valid(preso):
		var altura := maxf(1.32 * escala - 1.42 * preso.escala + 0.3, 0.16)
		var onde := pe + dir * 0.55 * escala + n * altura
		preso.global_position = onde
		preso.rotation.y = rotation.y + PI
		preso._modelo.global_transform = Transform3D(Basis(-n.cross(dir), n, -dir).scaled_local(Vector3.ONE * preso.escala), onde)
		preso._tocar("dano", 0.6)


## Soco sem parar de correr: abre o que estiver à frente, na parede ou no teto do esgoto.
func _socar_na_parede(dir: Vector3) -> void:
	_golpe_parede = 0.28
	_tocar("soco4", 1.6, true)
	var dano := 12.0 * (1.0 + forca * 0.13)
	var ponto := centro() + dir * 2.2 - _parede_n * 0.3
	Fx.tocar("ar", ponto, 0.8)
	Fx.faisca(ponto, Color(1, 0.95, 0.7), 1.0)
	var bateu := false
	for c in get_tree().get_nodes_in_group("cidade"):
		bateu = c.atingir(ponto, 0.8, dano * 2.0, forca, dir, self) or bateu
	if bateu and forca >= Cidade.FORCA_PAREDE:
		_vao = 0.25 + Cidade.raio_do_buraco(forca, Cidade.FORCA_PAREDE, dano * 2.0) * 2.0 / velocidade_corrida()
	for c in get_tree().get_nodes_in_group("cidade"):
		if c.no_pilar(ponto):
			treinou.emit(Cidade.TREINO_PILAR, Cidade.TREINO_PILAR)
	# teto: alcança mais longe quem corre mais rápido, para abrir antes de bater a cabeça
	var falta := -Subsolo.LAJE - (global_position.y + 1.85 * escala)
	if Subsolo.atual and dir.y > 0.5 and falta > -0.5 and falta < 3.0 + velocidade_corrida() * 0.3:
		if Subsolo.atual.romper_teto(global_position + _parede_n * 0.6, Cidade.alcance(forca, 1.9, 0.12)):
			bateu = true
	for o in get_tree().get_nodes_in_group("objetos"):
		if o.carregado_por == null and not o.voando and o.centro().distance_to(ponto) < o.raio() + 1.5:
			o.golpear(dano, forca, centro(), self)
			bateu = true
	for l in get_tree().get_nodes_in_group("lutadores"):
		if l != self and l != preso and l.vivo() and l.centro().distance_to(ponto) < 2.0:
			l.receber_golpe(dano, self, dir * (12.0 + nivel * 0.8) + _parede_n * 6.0, true, true)
	if bateu:
		treinou.emit(1.0, 1.0)


## Sem ninguém, só cai ou salta; com alguém, a saída é sempre o body slam lá de cima.
func _sair_da_parede(impulso: Vector3) -> void:
	if preso and is_instance_valid(preso):
		_cravar_de_cima(_parede_n)
		return
	_mudar("livre")
	velocity = impulso
	if impulso.y > 1.0:
		Fx.tocar("ar", global_position)


func _atacar(qual: String) -> void:
	golpe_atual = qual
	ja_acertou = false
	pediu_soco = false
	if _alvo_valido(5.0):
		olhar_para(alvo.global_position)
	correndo = false
	_rapidez_investida = _rapidez_antes
	_tocar(GOLPES[qual].get("anim", qual), ritmo(), true)
	_mudar("ataque")


func _ataque(delta: float) -> void:
	var g: Dictionary = GOLPES[golpe_atual]
	var r := ritmo()
	if g.get("corrida", false):
		_soco_correndo(delta, g)
		return
	var aereo: bool = g.get("ar", false)
	_frear(delta, 30.0)
	if aereo:
		# quase sem gravidade durante a sequência aérea, perseguindo o adversário
		velocity.y = maxf(velocity.y, 0.0) * 0.8
		if _alvo_valido(7.0):
			velocity = (alvo.centro() - frente() * 1.0 - centro()) * 9.0
	if tempo * r < g.acerta:
		if not aereo and _alvo_valido(3.0) and global_position.distance_to(alvo.global_position) > 1.1:
			velocity.x = frente().x * 4.0
			velocity.z = frente().z * 4.0
	elif not ja_acertou:
		ja_acertou = true
		_acertar(g)
	var quer := pediu_soco or q_soco_segura
	if ja_acertou and g.segue != "" and quer and tempo * r > g.acerta + 0.05:
		_atacar(g.segue)
		return
	if tempo * r >= g.dura:
		_mudar("livre")


## Mantém o embalo até encostar em alguém (ou numa parede) e descarrega tudo no soco.
func _soco_correndo(delta: float, g: Dictionary) -> void:
	if ja_acertou:
		_frear(delta, 60.0)
		if tempo > 1.28:
			_mudar("livre")
		return
	velocity.x = frente().x * _rapidez_investida
	velocity.z = frente().z * _rapidez_investida
	var chegou := tempo > 0.35 or (is_on_wall() and tempo > 0.03)
	for l in get_tree().get_nodes_in_group("lutadores"):
		if l == self or not l.vivo():
			continue
		var d: Vector3 = l.centro() - centro()
		var plano := Vector3(d.x, 0, d.z)
		if absf(d.y) < 2.2 and plano.length() < 1.9 + _rapidez_investida * 0.02 and frente().dot(plano.normalized()) > 0.3:
			chegou = true
	if chegou:
		ja_acertou = true
		_acertar(g)
		tempo = 1.0


func _acertar(g: Dictionary) -> void:
	var final: bool = g.get("final", false)
	var dano: float = g.dano * (1.0 + forca * 0.13)
	var ponto := centro() + frente() * 1.0
	Fx.tocar("ar", ponto, 0.8 if final else 1.2)
	var empurrao := frente() * 2.5
	var derruba: bool = g.get("derruba", false)
	if g.get("lanca", false):
		empurrao = frente() * 0.8 + Vector3.UP * impulso_pulo() * 0.95
		derruba = true
		# no esgoto, o uppercut rompe o teto e quem apanhou sai voando pela rua
		if Subsolo.atual and global_position.y < -6.0 and Subsolo.atual.romper_teto(global_position + frente(), Cidade.alcance(forca, 1.9, 0.12)):
			empurrao = frente() * 0.4 + Vector3.UP * maxf(empurrao.y, 29.0)
			treinou.emit(1.0, 0.5)
	elif g.get("crava", false):
		empurrao = frente() * (6.0 + forca * 0.6) + Vector3.DOWN * 14.0
		derruba = true
	elif g.get("ar", false):
		empurrao = frente() * 1.0 + Vector3.UP * 3.2
	elif g.get("corrida", false):
		empurrao = frente() * (14.0 + nivel * 1.2) + Vector3.UP * (5.0 + minf(nivel * 0.15, 9.0))
	elif derruba:
		empurrao = frente() * (10.0 + forca * 0.8) + Vector3.UP * 5.0

	var alcance: float = g.alcance * (0.6 + 0.4 * escala)
	var treino := false
	var vezes := 1.0
	for l in get_tree().get_nodes_in_group("lutadores"):
		if l == self or not l.vivo():
			continue
		var d: Vector3 = l.centro() - centro()
		if absf(d.y) < 2.2 and Vector2(d.x, d.z).length() <= alcance + 0.3 * (l.escala - 1.0) and frente().dot(Vector3(d.x, 0, d.z).normalized()) > 0.25:
			if g.get("corrida", false) and l.pacifico:
				derrubou_correndo.emit(l) # quem estava em paz passa a querer briga
				if l.pacifico: # já há outra luta: voa agora e cobra depois
					Fx.faisca(l.centro(), Color(1.0, 0.45, 0.15), 1.6, "POW!")
					l.lancar_ragdoll(empurrao.limit_length(70.0), 0.0, self)
					continue
			if l.receber_golpe(dano, self, empurrao, derruba, final) and (final or derruba):
				Fx.impacto_frame(l.centro(), true)
	for o in get_tree().get_nodes_in_group("objetos"):
		if o.carregado_por == null and not o.voando:
			var d: Vector3 = o.global_position - global_position
			d.y = 0
			if d.length() <= alcance + o.raio() and (d.length() < o.raio() or frente().dot(d.normalized()) > 0.3):
				treino = true
				if o.golpear(dano, forca, centro(), self):
					Fx.faisca(ponto, Color(1, 0.95, 0.7), 0.7)
	for c in get_tree().get_nodes_in_group("cidade"):
		if c.atingir(ponto, 0.6 + minf(forca * 0.03, 0.5), dano * (2.0 if final else 1.0), forca, frente(), self):
			treino = true
		if c.na_loja(ponto):
			treino = true
			Fx.faisca(ponto, Color(0.6, 0.85, 1.0), 0.8, "")
		if c.no_pilar(ponto):
			treino = true
			vezes = Cidade.TREINO_PILAR
			Fx.faisca(ponto, Color(0.85, 0.45, 1.0), 1.4 if final else 0.9, "")
	if treino:
		treinou.emit(vezes, vezes)
	# o último golpe de um combo abre onda de choque em quem é forte
	if final and forca >= 4 and is_on_floor():
		var raio := Cidade.alcance(forca, 1.5, 0.28)
		Fx.onda(global_position + frente() * 1.2, raio, Color(1, 1, 1, 0.8))
		Fx.tremer(0.25 + forca * 0.03)
		if forca >= 9:
			Fx.cratera(global_position + frente() * 1.4, raio * 0.6)
		_dano_em_area(global_position + frente() * 1.2, raio, dano * 0.4, forca)


func _dano_em_area(pos: Vector3, raio: float, dano: float, f: int) -> void:
	for o in get_tree().get_nodes_in_group("objetos"):
		if o.carregado_por == null and not o.voando and o.global_position.distance_to(pos) < raio + o.raio():
			o.golpear(dano, f, pos, self)
	for c in get_tree().get_nodes_in_group("cidade"):
		c.atingir(pos + Vector3.UP, raio, dano, f, Vector3.UP, self)


## Devolve true se o golpe entrou (false se errou ou foi bloqueado).
func receber_golpe(dano: float, de: Node3D, empurrao: Vector3, derruba: bool, quebra_guarda: bool) -> bool:
	if not vivo() or invencivel > 0.0 or estado == "levantando":
		return false
	if equipe != "" and de is Lutador and de.equipe == equipe:
		return false
	if pacifico:
		_provocar(de)
		return false
	# já caído no chão não apanha; no ar, sim (é o que permite as sequências aéreas)
	if ragdoll and ragdoll.posicao().y < Subsolo.piso(ragdoll.posicao()) + 0.7:
		return false
	empurrao = empurrao.limit_length(70.0)
	var origem: Vector3 = de.global_position if de and is_instance_valid(de) else global_position - empurrao
	if estado == "bloqueio" and frente().dot((origem - global_position).normalized()) > 0.2:
		Fx.faisca(centro() + frente() * 0.4, Color(0.6, 0.85, 1.0), 0.8)
		Fx.tocar("bloqueio", global_position)
		velocity = Vector3(empurrao.x, 0, empurrao.z) * 0.35
		_ferir(dano * (0.3 if quebra_guarda else 0.12), de)
		return false
	_interromper()
	var grande := derruba or dano >= 25.0
	Fx.faisca(centro(), Color(1.0, 0.45, 0.15) if grande else Color(1, 0.9, 0.3), 1.6 if grande else 0.9,
		["POW!", "CRASH!", "BAM!"].pick_random() if grande else "")
	Fx.tocar("forte" if grande else "soco", global_position)
	Fx.tremer(0.4 if grande else 0.12)
	if grande:
		Fx.impacto_parado(60)
	_piscar()
	if not grande:
		Fx.impacto_parado(35)
	_ferir(dano, de)
	if ragdoll:
		ragdoll.impulsionar(empurrao)
		_impacto_voo = dano
		_marcar_lancador(de)
		tempo = 0.0
	elif derruba or not vivo() or not is_on_floor():
		lancar_ragdoll(empurrao if derruba else empurrao + Vector3.UP * 3.0, dano, de)
	else:
		velocity = empurrao
		_tocar("dano", 1.0, true)
		_mudar("atordoado")
	return true


func _ferir(dano: float, de: Node3D) -> void:
	if treinando:
		return
	var real := dano * (1.0 - minf(resist * 0.022, 0.4))
	var estava_vivo := vivo()
	vida = maxf(vida - real, 0.0)
	if de is Lutador:
		de.golpe_dado.emit(real)
	if estava_vivo and vida <= 0.0:
		nocauteado.emit(self)


func _piscar() -> void:
	var branco := StandardMaterial3D.new()
	branco.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for m in _malhas:
		m.material_override = branco
	get_tree().create_timer(0.07, true, false, true).timeout.connect(func():
		for m in _malhas:
			if is_instance_valid(m):
				m.material_override = null)


func _interromper() -> void:
	if preso:
		_largar()
	if preso_por and is_instance_valid(preso_por):
		preso_por._largar()
	soltar_objeto()


# ------------------------------------------------------------------ ragdoll

## Guarda quem jogou o corpo; com força de sobra ele atravessa mais de uma parede.
func _marcar_lancador(de: Node3D) -> void:
	_lancado_por = de as Lutador
	_paredes_restantes = 1
	if _lancado_por:
		_paredes_restantes += mini(floori(maxi(_lancado_por.forca - Cidade.FORCA_PAREDE, 0) / 5.0), 8)
	_pausa_impacto = 0.0


func lancar_ragdoll(impulso: Vector3, dano: float, de: Node3D = null) -> void:
	_marcar_lancador(de)
	if not _esqueleto or ragdoll:
		return
	_anim.stop()
	_anim_atual = ""
	if _dedo:
		_dedo.visible = false
	ragdoll = Ragdoll.new()
	get_parent().add_child(ragdoll)
	var base := Transform3D(Basis(Vector3.UP, rotation.y), global_position + Vector3.UP * 0.05)
	ragdoll.iniciar(_esqueleto, base, impulso, escala)
	_forma.set_deferred("disabled", true)
	velocity = Vector3.ZERO
	_impacto_voo = dano
	_mudar("voando")


func _no_ragdoll(delta: float) -> void:
	var p := ragdoll.posicao()
	var v := ragdoll.velocidade()
	var rapidez := v.length()
	global_position = Vector3(p.x, maxf(p.y - 1.0 * escala, Subsolo.piso(p)), p.z)
	ragdoll.aplicar()

	# corpo arremessado quebra o que encontra pela frente
	_pausa_impacto -= delta
	if rapidez > 7.0 and _impacto_voo > 0.0 and _pausa_impacto <= 0.0:
		var dir := v.normalized()
		# a força de quem jogou manda; um voo lento perde parte dela
		var f := clampi(int(rapidez / 2.2), 1, 12)
		if _lancado_por and is_instance_valid(_lancado_por):
			f = maxi(roundi(_lancado_por.forca * clampf(rapidez / 14.0, 0.5, 1.0)), 1)
		var adiante := p + dir * (0.6 + rapidez * delta)
		var bateu := false
		for c in get_tree().get_nodes_in_group("cidade"):
			bateu = c.atingir(adiante, 0.5, rapidez * 6.0, f, dir, alvo) or bateu
		for o in get_tree().get_nodes_in_group("objetos"):
			if o.carregado_por == null and not o.voando and o.centro().distance_to(p) < o.raio() + 1.0:
				o.golpear(rapidez * 4.0, f, p - dir, alvo)
				bateu = true
		if bateu:
			Fx.faisca(p + dir * 0.5, Color(1, 0.6, 0.2), 1.8, "CRASH!")
			Fx.tremer(minf(0.3 + f * 0.03, 1.0))
			if f >= 9:
				Fx.onda(p, minf(1.5 + f * 0.2, 7.0), Color(1, 1, 1, 0.7))
			_ferir(_impacto_voo * 0.3 * (1.0 + minf(f * 0.03, 1.0)), alvo)
			_paredes_restantes -= 1
			_pausa_impacto = 0.08
			if _paredes_restantes <= 0:
				_impacto_voo = 0.0
			else: # jogado com força de sobra: atravessa e continua voando
				_impacto_voo *= 0.6
				ragdoll.impulsionar(v * 0.85)

	if apagado and tempo > 4.0 and rapidez < 1.5 or apagado and tempo > 9.0:
		ragdoll.congelar()
		set_physics_process(false)
		return
	if vivo() and ((tempo > 1.1 and rapidez < 1.2) or tempo > 4.0):
		levantar()


func levantar() -> void:
	if not ragdoll:
		return
	var p := ragdoll.posicao()
	_fim_ragdoll()
	global_position = Vector3(p.x, maxf(p.y - 0.9, Subsolo.piso(p)), p.z)
	_tocar("levantar", 1.0, true)
	invencivel = 0.8
	_mudar("levantando")


func _fim_ragdoll() -> void:
	if ragdoll:
		ragdoll.queue_free()
		ragdoll = null
	_esqueleto.reset_bone_poses()
	_forma.set_deferred("disabled", false)
	velocity = Vector3.ZERO
	_anim_atual = ""


## Deixa o lutador novo em folha (depois de uma luta).
func reviver(pos: Vector3) -> void:
	_interromper()
	if ragdoll:
		_fim_ragdoll()
	vida = vida_max
	invencivel = 0.0
	alvo = null
	velocity = Vector3.ZERO
	global_position = pos
	parar()
	_mudar("livre")
	_tocar(_anim_parado(), 1.0, true)


func virar_rival(oponente: Lutador) -> void:
	pacifico = false
	alvo = oponente
	if _plaqueta:
		_plaqueta.visible = false


func virar_pacifico() -> void:
	pacifico = true
	alvo = null
	if _plaqueta:
		_plaqueta.visible = true


# ------------------------------------------------------------------ emote

func _emote() -> void:
	velocity = Vector3.ZERO
	_tocar("emote", 1.0, true)
	_mudar("emote")
	if _dedo:
		_dedo.visible = true


func _no_emote(delta: float) -> void:
	_frear(delta, 40.0)
	if tempo > 1.45:
		_mudar("livre")


# ------------------------------------------------ defesa, agarrão e objetos

func _bloqueio(delta: float) -> void:
	_frear(delta, 30.0)
	_andar(delta, 0.3)
	if _alvo_valido(8.0):
		olhar_para(alvo.global_position)
	_tocar("bloqueio")
	if not q_bloqueio:
		_mudar("livre")


## Um rival em paz desvia dos três primeiros socos; no terceiro, resolve brigar.
func _provocar(de: Node3D) -> void:
	if not (de is Lutador) or de.modelo_id != "heroi":
		return
	if _provocacao_ha > 8.0:
		_provocacoes = 0
	_provocacao_ha = 0.0
	_provocacoes += 1
	olhar_para(de.global_position)
	_tocar("desvio", 1.3, true)
	_mudar("atordoado")
	Fx.fantasma(_esqueleto)
	Fx.tocar("ar", global_position, 1.5)
	Fx.texto(centro() + Vector3.UP * 1.1, "DESVIOU!" if _provocacoes < 3 else "AGORA CHEGA!", Color(0.7, 0.95, 1.0), 0.8)
	if _provocacoes >= 3:
		_provocacoes = 0
		provocado.emit(self)


func _efeitos_de_movimento(delta: float) -> void:
	# o corpo se inclina para dentro das curvas e para a frente na arrancada
	if not preso_por and not ragdoll and estado != "parede":
		var curva := angle_difference(_giro_anterior, rotation.y) / maxf(delta, 0.001)
		var embalo := Vector2(velocity.x, velocity.z).length()
		var livre := estado == "livre" and is_on_floor()
		var lado := clampf(-curva * embalo * 0.006, -0.28, 0.28) if livre else 0.0
		var frente_ := clampf(embalo * 0.012, 0.0, 0.16) if livre and correndo else 0.0
		_modelo.rotation.z = lerpf(_modelo.rotation.z, lado, minf(delta * 8.0, 1.0))
		_modelo.rotation.x = lerpf(_modelo.rotation.x, frente_, minf(delta * 8.0, 1.0))
	_giro_anterior = rotation.y
	_rastro -= delta
	var rapido: bool = (correndo and Vector2(velocity.x, velocity.z).length() > 6.0) or estado in ["esquiva", "parede"] \
			or (estado == "ataque" and (GOLPES[golpe_atual].get("ar", false) or GOLPES[golpe_atual].get("corrida", false)))
	if rapido and not ragdoll and _rastro <= 0.0:
		_rastro = 0.09
		Fx.fantasma(_esqueleto)
		if correndo and modelo_id == "heroi":
			Fx.velocidade(0.35, 0.12)


func _esquivando() -> void:
	_tocar("correr", 2.0)
	if tempo > 0.22:
		velocity.x *= 0.3
		velocity.z *= 0.3
		_mudar("livre")


func _tentar_agarrar() -> void:
	pediu_soco = false
	_tocar("agarrar", 1.3, true)
	if _alvo_valido(2.0) and not alvo.pacifico and alvo.invencivel <= 0.0 and not alvo.ragdoll \
			and alvo.estado != "agarrado" and absf(alvo.global_position.y - global_position.y) < 0.8:
		olhar_para(alvo.global_position)
		alvo._interromper()
		preso = alvo
		preso.preso_por = self
		preso.escape = 0.0
		preso.velocity = Vector3.ZERO
		preso._mudar("agarrado")
		preso._tocar("dano", 0.4, true)
		socos_no_preso = 0
		_giro = 0.0
		_ultima_gira = 0
		correndo = false
		arrastando = false
		add_collision_exception_with(preso)
		Fx.texto(centro() + Vector3.UP, "PEGUEI!", Color(1, 0.8, 0.2), 0.8)
		_mudar("agarrando")
		return
	var melhor: Objeto = null
	var menor := 99.0
	var pesado: Objeto = null
	for o in get_tree().get_nodes_in_group("objetos"):
		var d: float = Vector2(o.global_position.x - global_position.x, o.global_position.z - global_position.z).length() - o.raio()
		if d < 1.3 and d < menor:
			if o.pode_erguer(forca):
				melhor = o
				menor = d
			else:
				pesado = o
	if melhor:
		carregado = melhor
		carregado.erguer(self)
		_giro = 0.0
		_ultima_gira = 0
		_embalo = 0.0
		add_collision_exception_with(carregado)
		Fx.tocar("ar", global_position, 0.6)
		_mudar("erguendo")
		return
	if pesado and pesado.info.forca_erguer < 99:
		Fx.texto(pesado.centro() + Vector3.UP, "força %d+ para erguer" % pesado.info.forca_erguer, Color(0.85, 0.85, 0.9), 0.6)
	golpe_atual = "soco1"
	ja_acertou = true
	_mudar("ataque")


func _agarrando(delta: float) -> void:
	velocity.x = 0
	velocity.z = 0
	if not preso or not is_instance_valid(preso):
		_mudar("livre")
		return
	# um clique no agarrar de quem está preso cancela o agarrão
	if preso.q_agarrar and tempo > 0.1 and not (arrastando and sem_freio):
		_escapou()
		return
	# W duas vezes: sai correndo com ele pelo pescoço
	if not arrastando and q_correr and tempo >= 0.08 and _giro < 2.0 and is_on_floor():
		arrastando = true
		correndo = true
		_salto_arrasto = false
		_arrasto_tempo = 0.0
		_arrasto_pausa = 0.0
		_atropelados = []
		_arrasto_treino = 0.0
		soltando = 0.0
		sem_freio = forca >= Cidade.FORCA_PAREDE
		if sem_freio:
			collision_mask = 1 | 8 # prédios e objetos não seguram mais o corpo: são destruídos na passagem
		Fx.tocar("ar", global_position, 0.45)
		Fx.texto(centro() + Vector3.UP * 1.3, "INVESTIDA!", Color(1.0, 0.45, 0.1), 1.0)
	if arrastando:
		_arrastar(delta)
		return
	if q_cravar and tempo > 0.1 and is_on_floor():
		_cravar()
		return
	# A, D, A, D... faz girar cada vez mais rápido
	var girando := _embalar(delta)
	if girando:
		# segura pelas pernas, com o corpo esticado para fora
		preso.global_position = global_position + frente() * 0.5 * escala + Vector3.UP * 0.95 * escala
		preso.rotation.y = rotation.y
		preso._modelo.rotation.x = PI * 0.5
		_rastro -= delta
		if _rastro <= 0.0:
			_rastro = 0.1
			Fx.fantasma(preso._esqueleto)
			if _giro > 10.0:
				Fx.onda(global_position, 2.2, Color(1, 1, 1, 0.5))
	else:
		preso.global_position = global_position + frente() * 0.75 * escala
		preso.rotation.y = rotation.y + PI
		preso._modelo.rotation.x = 0.0
	_tocar("segurar")
	preso.escape += delta * (0.14 + preso.forca * 0.02) / maxf(1.0 + forca * 0.08, 1.0) * (1.0 - _giro / 28.0)
	if preso.q_soco:
		preso.escape += (0.07 + preso.forca * 0.008) * (1.0 - _giro / 28.0)
	if preso.escape >= 1.0:
		_escapou()
		return
	if tempo < 0.25:
		return
	if not q_agarrar_segura:
		_arremessar_preso()
	elif q_soco and not girando:
		pediu_soco = false
		socos_no_preso += 1
		tempo = 0.25
		_tocar("soco2" if socos_no_preso % 2 == 0 else "soco1", 1.6, true)
		Fx.tocar("soco", global_position)
		var apanhou := preso
		Fx.faisca(apanhou.centro(), Color(1, 0.9, 0.3), 0.9)
		apanhou._piscar()
		apanhou._ferir(5.0 * (1.0 + forca * 0.13), self)
		if preso and (socos_no_preso >= 3 or not preso.vivo()):
			_largar()
			apanhou.receber_golpe(2.0, self, frente() * 7.0 + Vector3.UP * 4.0, true, true)
			_mudar("livre")


## A e D alternados aceleram o giro; devolve true enquanto roda (serve para gente e para objetos).
func _embalar(delta: float) -> bool:
	if q_gira != 0 and q_gira != _ultima_gira:
		_ultima_gira = q_gira
		_giro = minf(_giro + 3.2, 22.0)
		Fx.tocar("ar", global_position, 0.6 + _giro * 0.04)
	_giro = maxf(_giro - delta * 3.0, 0.0)
	rotation.y += _giro * delta
	return _giro > 2.0


## O preso se soltou: quem segurava é empurrado para trás.
func _escapou() -> void:
	var solto := preso
	_largar()
	solto.invencivel = 0.4
	solto.q_agarrar = false # o clique que soltou não vira um agarrão no mesmo instante
	Fx.texto(centro() + Vector3.UP, "ESCAPOU!", Color(0.5, 1, 0.6), 0.8)
	Fx.tocar("bloqueio", global_position)
	velocity = -frente() * 6.0
	_tocar("dano", 1.0, true)
	_mudar("atordoado")


## Investida: o corpo do oponente vai na frente e atropela o que houver no caminho.
func _arrastar(delta: float) -> void:
	_arrasto_tempo += delta
	_arrasto_pausa -= delta
	_arrasto_treino -= delta
	var dir := q_mover if q_mover.length() > 0.2 else frente()
	dir.y = 0
	_virar(dir.normalized(), delta, 6.0)
	var rapidez := maxf(10.0 + minf(forca * 0.3, 6.0), minf(velocidade_corrida(), 30.0))
	velocity.x = frente().x * rapidez
	velocity.z = frente().z * rapidez
	_tocar("arrastar", 1.35)
	# seguro pelo pescoço: pés fora do chão e corpo jogado para trás
	var altura := maxf(1.32 * escala - 1.42 * preso.escala + 0.3, 0.16) # pés no ar
	preso.global_position = global_position + frente() * 0.55 * escala + Vector3.UP * altura
	preso.rotation.y = rotation.y + PI
	preso._modelo.rotation.x = -0.42
	preso._tocar("dano", 0.6)
	Fx.velocidade(0.45, 0.1)
	# pular durante a investida: no ar não atropela nada, e encostando numa parede corre nela com ele
	if is_on_floor() and velocity.y <= 0.0:
		_salto_arrasto = false
		if q_pulo and _arrasto_tempo > 0.1:
			_salto_arrasto = true
			velocity.y = impulso_pulo()
			Fx.tocar("ar", global_position)
	elif q_pulo or q_cravar:
		_cravar_de_cima(frente() * 0.4)
		return
	var alto := _salto_arrasto or global_position.y > Subsolo.piso(global_position) + 1.0
	if sem_freio:
		collision_mask = 1 | 2 | 8 if alto else 1 | 8
	if alto:
		if not _tentar_parede(frente()) and sem_freio and not q_agarrar_segura:
			_fim_da_investida(false)
		return
	_atropelar()
	if not preso:
		return
	if sem_freio:
		soltando = soltando + delta if preso.q_agarrar_segura else 0.0
		if soltando >= TEMPO_SOLTAR:
			_abrir_espaco()
			_escapou()
		elif not q_agarrar_segura:
			_abrir_espaco()
			_fim_da_investida(false)
		return
	var parede := false
	for i in get_slide_collision_count():
		var n := get_slide_collision(i).get_normal()
		if absf(n.y) < 0.3 and n.dot(frente()) < -0.6:
			parede = true
	if parede and _arrasto_tempo > 0.15:
		_fim_da_investida(true)
	elif not preso.vivo() or not q_correr or _arrasto_tempo > 3.5:
		_fim_da_investida(false)
	else:
		preso.escape += delta * 0.05
		if preso.escape >= 1.0:
			_fim_da_investida(false)


## Limpa a parede em volta de quem para a investida dentro de um prédio.
func _abrir_espaco() -> void:
	for c in get_tree().get_nodes_in_group("cidade"):
		c.atingir(global_position + Vector3.UP * 1.1, 2.4, 50.0, forca, frente(), self, 2.4)


func _atropelar() -> void:
	var dano := 14.0 * (1.0 + forca * 0.13)
	var largura := maxf(0.7, Cidade.alcance(forca, 0.7 - Cidade.FORCA_PAREDE * 0.12, 0.12)) # quem é forte varre uma faixa maior
	var ponta: Vector3 = preso.global_position + frente() * 0.6
	var bateu := false
	for o in get_tree().get_nodes_in_group("objetos"):
		if o.carregado_por or o.voando or o in _atropelados:
			continue
		var d: Vector3 = o.global_position - ponta
		if absf(d.y) < 2.5 and Vector2(d.x, d.z).length() < o.raio() + largura:
			_atropelados.append(o)
			o.golpear(dano * (20.0 if sem_freio else 4.0), forca + 1, global_position, self)
			bateu = true
	for l in get_tree().get_nodes_in_group("lutadores"):
		if l == self or l == preso or l in _atropelados or not l.vivo():
			continue
		if l.centro().distance_to(ponta + Vector3.UP) < 0.7 + largura:
			_atropelados.append(l)
			if l.receber_golpe(dano, self, frente() * 11.0 + Vector3.UP * 6.0, true, true):
				bateu = true
	# paredes: abre passagem na altura das pernas e da cabeça
	if _arrasto_pausa <= 0.0:
		for c in get_tree().get_nodes_in_group("cidade"):
			if sem_freio:
				var tunel := Cidade.alcance(forca, 2.1 - Cidade.FORCA_PAREDE * 0.12, 0.12)
				if c.atingir(ponta + frente() * 0.8 + Vector3.UP * 1.0, tunel, dano * 4.0, forca, frente(), self, tunel):
					bateu = true
					_arrasto_pausa = 0.1
				continue
			for y in [0.5, 1.7]:
				if c.atingir(ponta + Vector3.UP * y, 0.5, dano * 4.0, forca, frente(), self):
					bateu = true
					_arrasto_pausa = 0.12
	if bateu:
		Fx.faisca(ponta + Vector3.UP * 1.2, Color(1.0, 0.5, 0.15), 1.5, "CRASH!")
		Fx.tremer(0.35)
		Fx.tocar("forte", ponta)
		if _arrasto_treino <= 0.0:
			_arrasto_treino = 0.4
			treinou.emit(1.0, 1.0)
			preso._piscar()
			# quem leva as pancadas é o escudo humano; na investida forte ele só cai no arremesso final
			preso._ferir(minf(dano * 0.35, preso.vida - 1.0) if sem_freio else dano * 0.35, self)


## Contra uma parede que não cede, esmaga; senão, solta o corpo lançado para a frente.
func _fim_da_investida(esmagou: bool) -> void:
	var vitima := preso
	_largar()
	var dano := (22.0 if esmagou else 10.0) * (1.0 + forca * 0.13)
	vitima.global_position = global_position + frente() * (0.3 if esmagou else 1.0) + Vector3.UP * 0.4
	vitima._piscar()
	vitima._ferir(dano, self)
	var impulso := -frente() * 4.0 + Vector3.UP * 4.0 if esmagou else frente() * minf(16.0 + forca, 30.0) + Vector3.UP * 5.0
	vitima.lancar_ragdoll(impulso, dano, self)
	Fx.impacto_frame(vitima.centro(), true)
	if esmagou:
		Fx.texto(vitima.centro() + Vector3.UP, "ESMAGOU!", Color(1.0, 0.3, 0.1), 1.3)
		Fx.tremer(0.8)
	_tocar("arremessar", 1.8, true)
	golpe_atual = "soco4"
	ja_acertou = true
	_mudar("ataque")


func _arremessar_preso() -> void:
	var vitima := preso
	var embalo := _giro
	_largar()
	var dir := q_mover if q_mover.length() > 0.2 else frente()
	if embalo > 3.0:
		dir = q_mira
	dir.y = 0
	dir = dir.normalized()
	rotation.y = atan2(dir.x, dir.z)
	_tocar("arremessar", 1.8, true)
	Fx.tocar("ar", global_position, 0.5)
	vitima.global_position = global_position + dir * 1.2 * escala + Vector3.UP * 0.6
	var forca_total := minf(14.0 + forca * 1.4, 34.0) + embalo * 1.1
	if vitima.receber_golpe(10.0 * (1.0 + forca * 0.13) * (1.0 + embalo / 16.0), self,
			dir * forca_total + Vector3.UP * (5.0 + embalo * 0.15), true, true):
		Fx.impacto_frame(vitima.centro(), true)
		if embalo > 8.0:
			Fx.texto(centro() + Vector3.UP * 1.4, "GIRO MORTAL!", Color(1.0, 0.5, 0.1), 1.2)
	golpe_atual = "soco4"
	ja_acertou = true
	_mudar("ataque")


func _largar() -> void:
	if preso and is_instance_valid(preso):
		remove_collision_exception_with(preso)
		preso.preso_por = null
		preso._endireitar()
		preso.global_position.y = maxf(global_position.y, Subsolo.piso(global_position))
		if preso.estado == "agarrado":
			preso._mudar("livre")
	preso = null
	_giro = 0.0
	arrastando = false
	correndo = false
	sem_freio = false
	_salto_arrasto = false
	collision_mask = 1 | 2 | 4 | 8
	if estado == "agarrando":
		_mudar("livre")


func soltar_objeto() -> void:
	if carregado and is_instance_valid(carregado):
		var o := carregado
		carregado = null
		o.soltar()
		o.global_position = global_position + frente() * 1.3
		o.global_position.y = global_position.y
	carregado = null


func _erguendo(delta: float) -> void:
	if not carregado or not is_instance_valid(carregado):
		carregado = null
		_mudar("livre")
		return
	# segurando o botão de agarrar, A e D alternados giram o objeto; soltar arremessa
	if _giro > 0.0 or (q_agarrar_segura and q_gira != 0):
		var girando := _embalar(delta) if q_agarrar_segura else _giro > 2.0
		if girando:
			_frear(delta, 40.0)
			_tocar("segurar")
			_rastro -= delta
			if _rastro <= 0.0:
				_rastro = 0.12
				Fx.fantasma(_esqueleto)
				if _giro > 10.0:
					Fx.onda(global_position, 2.2 + carregado.raio(), Color(1, 1, 1, 0.5))
			if not q_agarrar_segura or q_soco:
				_embalo = _giro
				_giro = 0.0
				pediu_soco = false
				var mira := Vector3(q_mira.x, 0, q_mira.z)
				if mira.length() > 0.1:
					rotation.y = atan2(mira.x, mira.z)
				_tocar("arremessar", 1.8, true)
				_mudar("lancando")
			return
		if not q_agarrar_segura:
			_giro = 0.0
	var peso: float = clampf(1.0 - (carregado.info.forca_erguer - 1) * 0.06 + (forca - carregado.info.forca_erguer) * 0.05, 0.45, 1.0)
	var andando := _andar(delta, peso * 0.85)
	if andando:
		_virar(q_mover, delta)
	_tocar("erguer")
	if tempo > 0.25 and (q_soco or q_agarrar):
		if _alvo_valido(30.0):
			var d := alvo.global_position - global_position
			d.y = 0
			if frente().dot(d.normalized()) > 0.2 or q_mover.length() < 0.2:
				rotation.y = atan2(d.x, d.z)
		pediu_soco = false
		_tocar("arremessar", 1.6, true)
		_mudar("lancando")


func _lancando(delta: float) -> void:
	_frear(delta, 30.0)
	if carregado and is_instance_valid(carregado) and tempo > 0.2:
		var o := carregado
		carregado = null
		var rapidez := minf(15.0 + forca * 1.2, 70.0) + _embalo * 1.1
		var vel := frente() * rapidez + Vector3.UP * (1.5 + _embalo * 0.12)
		if _alvo_valido(40.0):
			var dist := Vector2(alvo.global_position.x - global_position.x, alvo.global_position.z - global_position.z).length()
			var t := maxf(dist / rapidez, 0.1)
			if frente().dot((alvo.global_position - global_position).normalized()) > 0.9:
				vel.y = clampf((1.0 - 2.1) / t + 6.0 * t, -6.0, 9.0)
		o.lancar(self, vel, forca, _embalo)
		if _embalo > 8.0:
			Fx.texto(centro() + Vector3.UP * 1.4, "GIRO MORTAL!", Color(1.0, 0.5, 0.1), 1.2)
		_embalo = 0.0
		remove_collision_exception_with(o)
		Fx.tocar("ar", global_position, 0.5)
	if tempo > 0.45:
		_mudar("livre")


## Solta só os botões (a IA decide de novo a cada quadro).
func parar_botoes() -> void:
	q_mover = Vector3.ZERO
	for c in ["q_soco", "q_soco_segura", "q_bloqueio", "q_agarrar", "q_agarrar_segura", "q_pulo", "q_pulo_segura",
			"q_esquiva", "q_emote", "q_cravar", "q_usar", "q_correr"]:
		set(c, false)
	q_gira = 0


## Solta os comandos e esquece o que estava pendente.
func parar() -> void:
	parar_botoes()
	pediu_soco = false
	_pulo_pendente = 0.0


func comemorar() -> void:
	_interromper()
	_tocar("vitoria", 1.0, true)
	_mudar("vitoria")
