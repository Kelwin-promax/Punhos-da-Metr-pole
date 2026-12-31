class_name Servidao
extends Node3D
## "Os mais fortes dominam e os mais fracos servem": cada um dos fortes tem gente nível 1 a seus pés.
## Quando ele cai, essa gente fica livre.

const NIVEL_FORTE := 6      # daqui para cima, a pessoa manda
const LONGE := 70.0
const LUGARES := [Vector3(-3.2, 0, 2.6), Vector3(3.4, 0, 2.2)]

var jogo: Node
var grupos: Array = []      # {mestre, casa, gente, livre}
var _ronda := 0.0
var _guardados: Array = []  # mantém os modelos na memória, para ninguém surgir com engasgo


func _ready() -> void:
	for m in ["servo", "serva"]:
		_guardados.append(load("res://modelos/lutador_%s.glb" % m))
	for d in Dados.npcs:
		if d.nivel >= NIVEL_FORTE:
			grupos.append({"mestre": jogo.rivais[d.id], "casa": jogo.cerebros[d.id].casa, "gente": [], "livre": d.id in Dados.derrotados})


func _reunir(g: Dictionary) -> void:
	var k: int = grupos.find(g)
	for i in 3:
		var f := Figurante.new().montar("servo" if (i + k) % 2 == 0 else "serva", 1, 0.90 + 0.03 * ((i + k) % 3))
		f._numero.pixel_size *= 0.6
		f._numero.visibility_range_end = 40.0
		add_child(f)
		f.global_position = g.casa + (LUGARES[i] if i < 2 else Vector3(0, 0, -2.6))
		g.gente.append(f)
	if g.livre:
		_libertar(g, false)


func _libertar(g: Dictionary, festa: bool) -> void:
	g.livre = true
	for f in g.gente:
		f.largar()
		f.tocar("vitoria" if festa else "calmo")
	if festa and not g.gente.is_empty():
		Fx.texto(g.gente[0].global_position + Vector3.UP * 2.8, "LIVRES!", Color(0.45, 1.0, 0.55), 1.4)
		Fx.tocar("nivel", g.gente[0].global_position)


func _process(delta: float) -> void:
	_ronda -= delta
	var conferir := _ronda <= 0.0
	if conferir:
		_ronda = 0.25
	var eu: Vector3 = jogo.jogador.global_position
	for g in grupos:
		if conferir:
			var perto: bool = Vector2(g.casa.x - eu.x, g.casa.z - eu.z).length() < LONGE and absf(g.casa.y - eu.y) < 7.0
			if perto and g.gente.is_empty():
				_reunir(g)
			for f in g.gente:
				f.dormir(not perto)
			if not g.livre and g.mestre.apagado:
				_libertar(g, perto)
		if not g.gente.is_empty() and g.gente[0].visible and not g.livre:
			_servir(g, delta)


func _servir(g: Dictionary, delta: float) -> void:
	var m: Lutador = g.mestre
	var briga := not m.pacifico
	for i in g.gente.size():
		var f: Figurante = g.gente[i]
		var alvo: Vector3 = g.casa + LUGARES[mini(i, 1)]
		if briga: # abrem espaço e assistem de cabeça baixa
			alvo = g.casa + (Vector3(-11, 0, 3) if i == 0 else (Vector3(11, 0, 2) if i == 1 else Vector3(-10, 0, -4)))
		elif i == 2: # o terceiro anda atrás dele com a carga
			alvo = m.global_position - m.frente() * 2.5
		var d := alvo - f.global_position
		d.y = 0.0
		if d.length() > (0.9 if i == 2 or briga else 0.25):
			f.olhar(alvo)
			f.global_position += d.normalized() * minf(delta * (6.5 if briga else 2.4), d.length())
			f.tocar("correr" if briga else ("carregar" if i == 2 else "andar"))
		else:
			f.olhar(m.global_position)
			f.tocar("cabisbaixo" if i == 2 or briga else "ajoelhado")
		if i == 2:
			if f.atual == "carregar":
				f.carregar_caixa()
			else:
				f.largar()
		f.global_position.y = Subsolo.piso(f.global_position)
