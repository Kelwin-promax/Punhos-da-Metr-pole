class_name Desabamento
extends Node3D
## Parte de cima de um prédio que perdeu a base. Cai inteira, como um corpo só: desce sobre o andar
## esmagado, tomba, encosta no vizinho, escorrega a base para trás e fica apoiada. Nunca atravessa
## outro prédio. Depois de parar vira um prédio deitado comum, que se quebra a golpes.
## A origem do nó é o centro da base.

const MAXIMO := 3 # quedas ao mesmo tempo; as outras esperam a próxima pancada
const MEIO := Cidade.BLOCO

static var ativos := 0
static var todos: Array = [] # tudo o que caiu ou está caindo

var cidade: Cidade
var predio: Dictionary       # os blocos desta parte, em coordenadas do nó
var eixo := Vector3.FORWARD  # para onde cai (sempre alinhado às ruas)
var por: Node
var altura := 0.0            # comprimento do prédio que caiu
var pe := Vector3.ZERO       # quina da base em volta da qual ele tomba
var chao := 0.0              # altura do toco que ficou embaixo
var textura := Transform3D() # mantém tijolos e manchas presos à parede durante a queda
var batidas := 0
var parado := false

var _angulo := 0.0
var _giro := 0.0
var _queda := 0.0
var _recuo := 0.0            # velocidade com que a base escorrega
var _recuado := 0.0
var _sem_mover := 0.0
var _pausa := 0.0
var _feridos: Array = []


func _enter_tree() -> void:
	ativos += 1
	todos.append(self)


func _exit_tree() -> void:
	todos.erase(self)
	if not parado:
		ativos -= 1


func _ready() -> void:
	_por_no_lugar()
	Fx.texto(pe + Vector3.UP * 7.0 + eixo * 2.0, "DESABOU!", Color(1.0, 0.45, 0.1), 2.0)
	Fx.tremer(0.8)
	Fx.tocar("quebra", pe, 0.4)
	for k in 6:
		Fx.poeira(pe + Vector3(randf_range(-10, 10), 2, randf_range(-10, 10)), 6.0)


## Algum prédio caiu por perto: quem estava apoiado confere se ainda tem apoio.
func acordar() -> void:
	if not parado:
		return
	parado = false
	ativos += 1
	_sem_mover = 0.0
	_giro = 0.0
	_recuo = 0.0
	if predio.alto:
		predio.alto.get_child(0).disabled = true
	set_physics_process(true)


func _transformada(ang: float, p: Vector3) -> Transform3D:
	var giro := Basis(Vector3.UP.cross(eixo).normalized(), ang)
	return Transform3D(giro, p + giro * (-eixo * MEIO))


func _por_no_lugar() -> void:
	global_transform = _transformada(_angulo, pe)
	for n in get_children():
		if n is MultiMeshInstance3D:
			pintar(n.material_override)


func pintar(mat: ShaderMaterial) -> void:
	if not is_inside_tree():
		return # _ready pinta assim que entrar na cena
	mat.set_shader_parameter("para_local", Projection(textura * global_transform.affine_inverse()))


func _physics_process(delta: float) -> void:
	_pausa -= delta
	var mexeu := false
	# 1. desce até o chão (ou até o toco)
	var piso := chao if _angulo < PI * 0.5 - 0.01 else 0.0
	if pe.y > piso:
		_queda += 14.0 * delta
		var y := maxf(pe.y - _queda * delta, piso)
		if not _obstaculo(_angulo, Vector3(pe.x, y, pe.z)):
			pe.y = y
			mexeu = true
			if y == piso:
				_baque(6)
	else:
		_queda = 0.0
	# 2. tomba cada vez mais rápido
	if _angulo < PI * 0.5 and pe.y <= piso + 0.01:
		_giro += (0.07 + sin(_angulo) * 0.9) * delta
		var livre := _angulo
		var alvo := minf(_angulo + _giro * delta, PI * 0.5)
		var barra = _obstaculo(alvo, pe)
		if not barra:
			livre = alvo
		else:
			var ruim := alvo
			for k in 5: # chega o mais perto possível da fachada, sem entrar
				var meio := (livre + ruim) * 0.5
				if _obstaculo(meio, pe):
					ruim = meio
				else:
					livre = meio
			if _giro > 0.12 or batidas == 0:
				_bater(barra)
			_giro = minf(_giro, 0.03)
			# 3. apoiado no vizinho, a base escorrega para trás e ele deita mais
			_recuo = minf(_recuo + 4.0 * delta, 7.0)
			var passo := _recuo * delta
			var limite := INF if chao <= 0.0 else MEIO * 0.6
			if _recuado + passo < limite and not _obstaculo(livre, pe - eixo * passo):
				pe -= eixo * passo
				_recuado += passo
				mexeu = true
		if livre - _angulo > 0.0002:
			mexeu = true
		_angulo = livre
		if _angulo >= PI * 0.5:
			_baque(24)
	_por_no_lugar()
	if mexeu:
		_sem_mover = 0.0
		if _pausa <= 0.0:
			_pausa = 0.12
			_esmagar()
	else:
		_sem_mover += delta
		if _sem_mover > 0.4:
			_parar()


func _parar() -> void:
	_esmagar()
	parado = true
	ativos -= 1
	set_physics_process(false)
	_feridos.clear()
	if predio.alto:
		predio.alto.get_child(0).disabled = false
	if not predio in cidade.predios:
		cidade.predios.append(predio)
	Fx.tremer(0.5)


## Poeira e tremor ao longo do que tocou o chão.
func _baque(quantas: int) -> void:
	Fx.tremer(1.0)
	Fx.tocar("quebra", pe, 0.35)
	for k in quantas:
		var p := global_transform * (eixo * MEIO + Vector3.UP * altura * float(k) / quantas)
		p.y = 1.5
		Fx.poeira(p + eixo.cross(Vector3.UP) * randf_range(-11, 11), 7.0)


## Pancada na fachada do vizinho: abre um rombo nele; o prédio que cai continua inteiro.
func _bater(outro: Dictionary) -> void:
	batidas += 1
	var alto: float = (_transformada(_angulo, pe) * (eixo * MEIO + Vector3.UP * altura)).y
	var c: Vector3 = outro.centro
	var ponto := Vector3(pe.x, minf(alto, outro.topo) - 1.0, pe.z)
	ponto -= eixo * (ponto - c).dot(eixo) + eixo * MEIO
	cidade.atingir(ponto, 3.0, 50.0, 12, eixo, por, 3.4)
	Fx.tremer(0.9)
	Fx.tocar("quebra", ponto, 0.4)
	for k in 4:
		Fx.poeira(ponto + Vector3(randf_range(-6, 6), randf_range(-3, 3), randf_range(-6, 6)), 6.0)


# ------------------------------------------------------------------ colisão entre prédios

## Caixa girada: {"c": centro, "e": eixos, "m": metades}
func caixa(ang: float, p: Vector3) -> Dictionary:
	var t := _transformada(ang, p)
	return {"c": t * (Vector3.UP * altura * 0.5), "e": t.basis, "m": Vector3(MEIO, altura * 0.5, MEIO)}


## O que esta parte tocaria nesta posição: {"centro", "topo"} ou null.
func _obstaculo(ang: float, p: Vector3) -> Variant:
	var eu := caixa(ang, p)
	var alcance: float = eu.m.length()
	for o in cidade.predios:
		if o.raiz or o.andares <= 0 or (o.pos == predio.origem and ang < PI * 0.5):
			continue # o próprio toco segura por baixo, não de lado
		var topo: float = o.andares * Cidade.ANDAR
		var c: Vector3 = o.pos + Vector3.UP * topo * 0.5
		if Vector2(c.x - eu.c.x, c.z - eu.c.z).length() > alcance + MEIO * 1.5:
			continue
		if _tocam(eu, {"c": c, "e": Basis(), "m": Vector3(MEIO, topo * 0.5, MEIO)}):
			return {"centro": o.pos, "topo": topo}
	for d in todos:
		if d != self and not d.predio.blocos.is_empty() and _tocam(eu, d.caixa(d._angulo, d.pe)):
			return {"centro": d.global_position, "topo": d.altura}
	var loja := {"c": Cidade.LOJA + Vector3.UP * 1.9, "e": Basis(), "m": Vector3(4.3, 1.9, 2.8)}
	if (cidade.loja_de_pe or cidade.pilar) and _tocam(eu, loja):
		return {"centro": Cidade.LOJA, "topo": 3.8}
	return null


## Teste dos eixos separadores entre duas caixas (encostar não conta).
static func _tocam(a: Dictionary, b: Dictionary) -> bool:
	var d: Vector3 = b.c - a.c
	var eixos: Array = [a.e.x, a.e.y, a.e.z, b.e.x, b.e.y, b.e.z]
	for i in 3:
		for j in 3:
			var c: Vector3 = a.e[i].cross(b.e[j])
			if c.length_squared() > 0.001:
				eixos.append(c.normalized())
	for n in eixos:
		var ra: float = a.m.x * absf(n.dot(a.e.x)) + a.m.y * absf(n.dot(a.e.y)) + a.m.z * absf(n.dot(a.e.z))
		var rb: float = b.m.x * absf(n.dot(b.e.x)) + b.m.y * absf(n.dot(b.e.y)) + b.m.z * absf(n.dot(b.e.z))
		if absf(d.dot(n)) >= ra + rb - 0.02:
			return false
	return true


# ------------------------------------------------------------------ quem está embaixo

func _embaixo(p: Vector3, folga: float) -> bool:
	var v := global_transform.affine_inverse() * p
	return absf(v.x) < MEIO + folga and absf(v.z) < MEIO + folga and v.y > -folga and v.y < altura + folga


## Objetos são esmagados; lutadores são jogados para a rua ao lado.
func _esmagar() -> void:
	for o in get_tree().get_nodes_in_group("objetos"):
		if o.carregado_por == null and _embaixo(o.centro(), 0.5):
			o.golpear(4000.0, 60, o.centro() + Vector3.UP, por)
	var lado := eixo.cross(Vector3.UP)
	for l in get_tree().get_nodes_in_group("lutadores"):
		if l.preso or l.estado == "agarrado" or not _embaixo(l.centro(), 0.8):
			continue
		var d: float = (l.global_position - pe).dot(lado)
		var para := lado * (1.0 if d >= 0.0 else -1.0)
		if l.ragdoll:
			l.levantar()
		l.global_position += para * (MEIO + 2.5 - absf(d))
		l.global_position.y = 0.0
		if not l.pacifico and not l in _feridos:
			_feridos.append(l)
			l.receber_golpe(l.vida_max * 0.2, null, para * 4.0 + Vector3.UP * 4.0, true, true)
