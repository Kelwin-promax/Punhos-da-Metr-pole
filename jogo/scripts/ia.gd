class_name IA
extends Node
## Cérebro dos rivais. Em paz, só passeiam; desafiados, lutam. Nível alto reage melhor.

var eu: Lutador
var casa := Vector3.ZERO
var _espera := 1.0
var _plano := "aproximar"
var _duracao := 0.0
var _lado := 1.0
var _objeto: Objeto
var _reagiu := false
var _passeio := Vector3.ZERO
var presa: Lutador          # quem a equipe alienígena procura pela cidade
var _ronda := Vector2i(-1, -1)
var _desvio := 0.0


func _physics_process(delta: float) -> void:
	eu.parar_botoes()
	_espera -= delta
	_duracao -= delta
	if eu.pacifico and presa:
		_patrulhar(delta)
		return
	if eu.pacifico:
		_passear()
		return
	var alvo := eu.alvo
	if not alvo or not is_instance_valid(alvo) or not eu.vivo() or not alvo.vivo():
		return
	var habil := clampf(eu.nivel / 12.0, 0.08, 1.0)
	var d := alvo.global_position - eu.global_position
	var alto := d.y
	d.y = 0
	var dist := d.length()
	var dir := d.normalized()

	if eu.estado == "agarrado":
		# na investida forte, só segurando agarrar por 10 s ele se solta (os fracos demoram a reagir)
		if eu.preso_por and eu.preso_por.sem_freio:
			eu.q_agarrar_segura = eu.preso_por._arrasto_tempo > lerpf(4.0, 0.5, habil)
			return
		if randf() < delta * (3.0 + habil * 7.0):
			eu.q_soco = true
		return
	if eu.estado == "agarrando":
		if habil > 0.3 and eu.tempo > 0.3 and randf() < delta * 0.5:
			eu.q_cravar = true
		# segura um tempo (os fortes giram) e solta para arremessar
		eu.q_agarrar_segura = eu.tempo < 0.5 + habil * 0.9
		eu.q_mira = dir
		eu.q_mover = dir
		if habil > 0.3 and _espera <= 0.0:
			_espera = 0.18
			_lado = -_lado
			eu.q_gira = int(_lado)
		return

	# o jogador está em outro nível: rompe a rua para descer, ou salta rompendo o teto para subir
	if alvo.global_position.y < -6.0 and alto < -6.0 and eu.global_position.y > -1.0:
		eu.q_mover = dir if dist > 4.0 else Vector3.ZERO
		if eu.is_on_floor():
			eu.q_pulo = dist < 8.0
		elif eu.velocity.y < 3.0:
			eu.q_pulo_segura = true
			eu.q_soco = true
		return
	if alto > 6.0 and eu.global_position.y < -6.0 and Subsolo.atual:
		eu.q_mover = dir
		if eu.is_on_floor() and eu.estado == "livre" and Subsolo.atual.pode_furar(Subsolo.atual.celula(eu.global_position)):
			Subsolo.atual.furar(eu.global_position, 2.6)
			eu.velocity = Vector3.UP * 25.0
		return

	# o jogador subiu num prédio: quem é rápido corre pela parede atrás dele
	if eu.estado == "parede":
		eu.q_correr = true
		eu.q_mover = -eu._parede_n if alto > -1.0 else dir
		return
	if alto > 5.0 and eu.agil >= Lutador.VEL_PAREDE and eu.global_position.y > -1.0 and not alvo.ragdoll:
		eu.q_mover = dir
		eu.q_correr = true
		eu.q_pulo = eu.is_on_floor() and dist > 3.0 and eu.velocity.length() > 8.0 and randf() < 0.1
		return
	# caiu numa cratera do esgoto: pula para sair
	if _na_cratera() and eu.is_on_wall() and eu.is_on_floor():
		eu.q_mover = dir
		eu.q_pulo = true
		return

	# defesa: reage uma vez a cada ataque do adversário
	if alvo.estado == "ataque" and dist < 2.6:
		if not _reagiu:
			_reagiu = true
			if randf() < 0.12 + habil * 0.6:
				_plano = "defender"
				_duracao = 0.5
			elif randf() < habil * 0.3:
				eu.q_esquiva = true
				eu.q_mover = dir.rotated(Vector3.UP, PI * 0.5 * _lado)
				return
	else:
		_reagiu = false
	if _plano == "defender" and _duracao > 0.0:
		eu.q_bloqueio = true
		return

	# sequência aérea depois de um gancho
	if eu.estado == "ataque" and Lutador.GOLPES[eu.golpe_atual].get("ar", false):
		eu.q_soco_segura = randf() < 0.4 + habil * 0.6
		return
	if alvo.ragdoll and alto > 0.8 and dist < 2.5 and eu.is_on_floor() and randf() < habil * 0.3:
		eu.q_pulo = true
		return
	if not eu.is_on_floor() and alvo.ragdoll and dist < 2.8:
		eu.q_soco = true
		return

	if eu.estado == "erguendo":
		eu.q_mover = dir if dist > 9.0 else Vector3.ZERO
		if dist <= 10.0 and _espera <= 0.0:
			eu.q_soco = true
			_espera = 0.6
		return

	if _duracao <= 0.0:
		_escolher(dist)

	match _plano:
		"pegar":
			if not is_instance_valid(_objeto) or not _objeto.pode_erguer(eu.forca):
				_duracao = 0.0
				return
			var ate := _objeto.global_position - eu.global_position
			ate.y = 0
			if ate.length() - _objeto.raio() < 1.0:
				eu.q_agarrar = dist > 2.1
				_plano = "aproximar"
			else:
				eu.q_mover = ate.normalized()
		"rodear":
			eu.q_mover = (dir.rotated(Vector3.UP, PI * 0.5 * _lado) + dir * 0.25).normalized()
		_:
			if dist > 1.5:
				eu.q_mover = dir
				eu.q_correr = dist > 9.0
	# contorna paredes
	if eu.is_on_wall() and eu.q_mover.length() > 0.1:
		eu.q_mover = eu.get_wall_normal().rotated(Vector3.UP, PI * 0.5 * _lado)

	if eu.estado == "ataque":
		eu.q_soco_segura = eu.golpe_atual.begins_with("soco") and randf() < 0.1 + habil * 0.5
	elif dist < 1.8 and _espera <= 0.0 and eu.estado == "livre":
		var r := randf()
		if alvo.estado == "bloqueio" and r < 0.3 + habil * 0.5:
			eu.q_agarrar = true
		elif r < 0.55:
			eu.q_soco = true
		elif r < 0.55 + habil * 0.2:
			eu.q_pulo = true
			eu.q_soco = true
		elif r < 0.88:
			eu.q_agarrar = true
		else:
			_plano = "rodear"
			_duracao = 0.6
		_espera = lerpf(1.25, 0.28, habil) * randf_range(0.7, 1.3)


func _na_cratera() -> bool:
	return eu.global_position.y < Subsolo.FUNDO - 0.5


## Caminha devagar perto do próprio ponto.
func _passear() -> void:
	if _duracao <= 0.0:
		_duracao = randf_range(2.0, 5.0)
		_passeio = Vector3.ZERO
		if randf() < 0.45:
			_passeio = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
	var longe := casa - eu.global_position
	longe.y = 0
	eu.q_mover = longe.normalized() if longe.length() > 6.0 else _passeio
	if _na_cratera() and eu.is_on_wall() and eu.is_on_floor():
		eu.q_pulo = true


## De cruzamento em cruzamento, quase sempre na direção de quem procuram.
func _patrulhar(delta: float) -> void:
	var p := eu.global_position
	var aqui := Vector2i(roundi((p.x + Cidade.MEIA_X) / Cidade.PASSO), roundi((p.z + Cidade.MEIA_Z) / Cidade.PASSO))
	if _ronda.x < 0:
		_ronda = aqui
	var ate := _cruzamento(_ronda) - p
	ate.y = 0
	if ate.length() < 11.0:
		var melhor := INF
		var sorteio := randf() < 0.3
		var de := _ronda
		for v in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var c: Vector2i = de + v
			if c.x < 1 or c.y < 1 or c.x >= Cidade.COLUNAS or c.y >= Cidade.LINHAS:
				continue
			var nota := randf() * 100.0 if sorteio else _cruzamento(c).distance_to(presa.global_position) + randf() * 20.0
			if nota < melhor:
				melhor = nota
				_ronda = c
		ate = _cruzamento(_ronda) - p
		ate.y = 0
	eu.q_mover = ate.normalized()
	# esbarrou em alguma coisa: contorna por um instante
	_desvio -= delta
	if eu.is_on_wall() and _desvio <= 0.0:
		_desvio = 1.2
		_lado = 1.0 if randf() < 0.5 else -1.0
	if _desvio > 0.0:
		eu.q_mover = eu.q_mover.rotated(Vector3.UP, 1.3 * _lado)
	if _na_cratera() and eu.is_on_wall() and eu.is_on_floor():
		eu.q_pulo = true


func _cruzamento(c: Vector2i) -> Vector3:
	return Vector3(c.x * Cidade.PASSO - Cidade.MEIA_X, 0, c.y * Cidade.PASSO - Cidade.MEIA_Z)


func _escolher(dist: float) -> void:
	_lado = 1.0 if randf() < 0.5 else -1.0
	_duracao = randf_range(0.6, 1.6)
	var r := randf()
	if dist > 5.0 and r < 0.25:
		_objeto = _procurar_objeto()
		if _objeto:
			_plano = "pegar"
			_duracao = 3.0
			return
	_plano = "rodear" if r > 0.82 else "aproximar"


func _procurar_objeto() -> Objeto:
	var melhor: Objeto = null
	var menor := 9.0
	for o in get_tree().get_nodes_in_group("objetos"):
		if o.pode_erguer(eu.forca):
			var d: float = o.global_position.distance_to(eu.global_position)
			if d < menor:
				menor = d
				melhor = o
	return melhor
