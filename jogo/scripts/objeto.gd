class_name Objeto
extends StaticBody3D
## Tudo na cidade que pode ser quebrado ou arremessado (menos os blocos dos prédios).

# forca_quebrar: força mínima para danificar. forca_erguer: mínima para pegar (99 = nunca).
const TIPOS := {
	"caixote": {"vida": 20, "forca_quebrar": 1, "forca_erguer": 1, "dano": 16, "tam": Vector3(0.9, 0.9, 0.9), "cor": Color(0.72, 0.50, 0.26)},
	"lixeira": {"vida": 25, "forca_quebrar": 1, "forca_erguer": 1, "dano": 18, "tam": Vector3(0.8, 1.1, 0.8), "cor": Color(0.20, 0.50, 0.30)},
	"barril": {"vida": 30, "forca_quebrar": 1, "forca_erguer": 2, "dano": 22, "tam": Vector3(0.85, 1.05, 0.85), "cor": Color(0.15, 0.35, 0.75)},
	"hidrante": {"vida": 40, "forca_quebrar": 3, "forca_erguer": 3, "dano": 26, "tam": Vector3(0.6, 0.9, 0.6), "cor": Color(0.90, 0.20, 0.10)},
	"banco": {"vida": 45, "forca_quebrar": 3, "forca_erguer": 3, "dano": 28, "tam": Vector3(1.8, 0.9, 0.7), "cor": Color(0.65, 0.40, 0.18)},
	"poste": {"vida": 60, "forca_quebrar": 3, "forca_erguer": 4, "dano": 34, "tam": Vector3(0.7, 6.4, 0.7), "escala": 1.6, "cor": Color(0.25, 0.27, 0.32)},
	"carro": {"vida": 140, "forca_quebrar": 5, "forca_erguer": 6, "dano": 60, "tam": Vector3(3.0, 2.25, 6.0), "escala": 1.5, "cor": Color(0.85, 0.12, 0.10)},
	"pedra": {"vida": 80, "forca_quebrar": 3, "forca_erguer": 5, "dano": 42, "tam": Vector3(1.6, 1.2, 1.4), "cor": Color(0.52, 0.50, 0.55)},
	"boneco": {"vida": 400, "forca_quebrar": 1, "forca_erguer": 99, "dano": 0, "tam": Vector3(0.8, 2.1, 0.8), "cor": Color(0.85, 0.70, 0.45)},
	"arvore": {"vida": 90, "forca_quebrar": 4, "forca_erguer": 8, "dano": 48, "tam": Vector3(2.0, 7.2, 2.0), "escala": 1.5, "cor": Color(0.32, 0.62, 0.30)},
	"chafariz": {"vida": 260, "forca_quebrar": 6, "forca_erguer": 99, "dano": 0, "tam": Vector3(6.4, 1.4, 6.4), "cor": Color(0.82, 0.80, 0.76)},
}

signal quebrado(objeto: Objeto, por: Node)
signal golpeado(objeto: Objeto, dano: float, por: Node)

var tipo := "caixote"
var info: Dictionary
var vida := 1.0
var carregado_por: Node3D
var voando := false
var velocidade := Vector3.ZERO
var lancador: Node3D
var forca_lance := 1
var tempo_voo := 0.0
var dano_giro := 1.0 # arremesso com giro machuca mais
var _visual: Node3D
var _forma: CollisionShape3D


func configurar(t: String) -> Objeto:
	tipo = t
	info = TIPOS[t]
	vida = info.vida
	return self


func _ready() -> void:
	collision_layer = 4
	collision_mask = 0
	add_to_group("objetos")
	if tipo == "arvore" or tipo == "chafariz":
		_visual = _montar_blocos()
		add_child(_visual)
	else:
		_visual = load("res://modelos/%s.glb" % tipo).instantiate()
		add_child(_visual)
		Fx.estilizar(_visual, false)
	var tamanho: float = info.get("escala", 1.0)
	_visual.scale = Vector3.ONE * tamanho
	for m in _visual.find_children("*", "MeshInstance3D", true, false):
		m.visibility_range_end = 75.0 * tamanho
	_forma = CollisionShape3D.new()
	var c := BoxShape3D.new()
	c.size = info.tam
	_forma.shape = c
	_forma.position.y = info.tam.y * 0.5
	add_child(_forma)


## Árvore e chafariz são montados com blocos.
func _montar_blocos() -> Node3D:
	var pecas: Array
	if tipo == "arvore":
		pecas = [[Vector3(0, 0.25, 0), Vector3(2.2, 0.5, 2.2), Color(0.55, 0.45, 0.38)],
			[Vector3(0, 1.6, 0), Vector3(0.36, 2.8, 0.36), Color(0.24, 0.17, 0.11)]]
	else:
		var pedra := Color(0.82, 0.80, 0.76)
		pecas = [[Vector3(-3, 0.35, 0), Vector3(0.5, 0.7, 6.5), pedra], [Vector3(3, 0.35, 0), Vector3(0.5, 0.7, 6.5), pedra],
			[Vector3(0, 0.35, -3), Vector3(5.5, 0.7, 0.5), pedra], [Vector3(0, 0.35, 3), Vector3(5.5, 0.7, 0.5), pedra],
			[Vector3(0, 0.2, 0), Vector3(5.6, 0.4, 5.6), Color(0.30, 0.66, 0.90)],
			[Vector3(0, 1.4, 0), Vector3(0.9, 2.4, 0.9), pedra], [Vector3(0, 2.8, 0), Vector3(2.0, 0.35, 2.0), pedra]]
	var raiz := Node3D.new()
	for p in pecas:
		var m := MeshInstance3D.new()
		var caixa := BoxMesh.new()
		caixa.size = p[1]
		m.mesh = caixa
		m.position = p[0]
		m.material_override = Fx.material(p[2])
		raiz.add_child(m)
	if tipo == "arvore":
		for i in 2:
			var copa := MeshInstance3D.new()
			copa.mesh = _folhagem(i)
			copa.material_override = Fx.material([Color(0.16, 0.27, 0.11), Color(0.25, 0.38, 0.15)][i])
			raiz.add_child(copa)
	return raiz


static var _copas := {}


## Centenas de folhas soltas numa malha só (a mesma para todas as árvores).
static func _folhagem(camada: int) -> Mesh:
	if not _copas.has(camada):
		var sorte := RandomNumberGenerator.new()
		sorte.seed = 31 + camada
		var folha := BoxMesh.new()
		folha.size = Vector3(0.26, 0.015, 0.17)
		var st := SurfaceTool.new()
		for i in 420:
			var d := Vector3(sorte.randfn(), sorte.randfn(), sorte.randfn()).normalized() * pow(sorte.randf(), 0.3)
			var p := Vector3(0, 3.6 + camada * 0.25, 0) + d * Vector3(1.6, 1.3, 1.6)
			var giro := Basis.from_euler(Vector3(sorte.randf() * TAU, sorte.randf() * TAU, sorte.randf() * TAU))
			st.append_from(folha, 0, Transform3D(giro, p))
		_copas[camada] = st.commit()
	return _copas[camada]


func centro() -> Vector3:
	return global_position + Vector3.UP * (info.tam.y * 0.5)


func raio() -> float:
	return maxf(info.tam.x, info.tam.z) * 0.5


func pode_erguer(forca: int) -> bool:
	return forca >= info.forca_erguer and not voando and carregado_por == null


func golpear(dano: float, forca: int, de: Vector3, por: Node = null) -> bool:
	golpeado.emit(self, dano, por)
	if tipo == "boneco":
		var t := create_tween()
		t.tween_property(_visual, "rotation:x", 0.35, 0.07)
		t.tween_property(_visual, "rotation:x", -0.2, 0.1)
		t.tween_property(_visual, "rotation:x", 0.0, 0.15)
		vida -= dano * forca * 0.5
		if vida <= 0.0:
			quebrar((centro() - de).normalized(), por)
		return true
	if forca < info.forca_quebrar:
		Fx.texto(centro() + Vector3.UP, "força %d+" % info.forca_quebrar, Color(0.8, 0.8, 0.85), 0.55)
		return false
	vida -= dano * (1.0 + maxi(forca - info.forca_quebrar, 0) * 0.35)
	var dir := (centro() - de).normalized()
	if vida <= 0.0:
		quebrar(dir, por)
	else:
		Fx.detritos(centro(), info.cor, 5, 0.10, dir * 2.0)
		var t := create_tween()
		t.tween_property(_visual, "scale", Vector3(1.12, 0.86, 1.12) * info.get("escala", 1.0), 0.05)
		t.tween_property(_visual, "scale", Vector3.ONE * info.get("escala", 1.0), 0.12)
	return true


func quebrar(dir: Vector3, por: Node = null) -> void:
	var grande: bool = info.tam.x * info.tam.z > 2.0
	Fx.detritos(centro(), info.cor, 30 if grande else 14, 0.20 if grande else 0.13, dir * 5.0)
	Fx.tocar("quebra", centro())
	if tipo == "carro":
		Fx.onda(global_position, 4.5, Color(1.0, 0.55, 0.1, 0.9))
		Fx.faisca(centro(), Color(1.0, 0.5, 0.1), 2.5, "BOOM!")
		Fx.tremer(0.7)
	if carregado_por and carregado_por.has_method("soltar_objeto"):
		carregado_por.soltar_objeto()
	quebrado.emit(self, por)
	queue_free()


func erguer(por: Node3D) -> void:
	carregado_por = por
	_forma.set_deferred("disabled", true)


func soltar() -> void:
	carregado_por = null
	_forma.set_deferred("disabled", false)
	rotation = Vector3(0, rotation.y, 0)


func lancar(por: Node3D, vel: Vector3, forca: int, embalo := 0.0) -> void:
	carregado_por = null
	lancador = por
	velocidade = vel
	forca_lance = forca + int(embalo / 4.0)
	dano_giro = 1.0 + embalo / 16.0
	voando = true
	tempo_voo = 0.0


func _physics_process(delta: float) -> void:
	if not voando:
		return
	tempo_voo += delta
	velocidade.y -= 12.0 * delta
	global_position += velocidade * delta
	rotation.x += 7.0 * delta
	var c := global_position + Vector3.UP * 0.5
	var alcance := raio() + 0.55

	for l in get_tree().get_nodes_in_group("lutadores"):
		if l != lancador and l.centro().distance_to(c) < alcance + 0.3:
			l.receber_golpe(info.dano * dano_giro * (1.0 + forca_lance * 0.10), lancador, velocidade.normalized() * 9.0, true, false)
			quebrar(velocidade.normalized(), lancador)
			return
	for o in get_tree().get_nodes_in_group("objetos"):
		if o != self and o.carregado_por == null and not o.voando and o.centro().distance_to(c) < alcance + o.raio():
			o.golpear(info.dano * dano_giro * 1.5, forca_lance + 1, c, lancador)
			quebrar(velocidade.normalized(), lancador)
			return
	for b in get_tree().get_nodes_in_group("cidade"):
		if b.atingir(c, alcance, info.dano * 1.5, forca_lance + (2 if info.dano >= 40 else 0), velocidade.normalized()):
			quebrar(velocidade.normalized(), lancador)
			return
	var chao := Subsolo.piso(global_position)
	if global_position.y <= chao or tempo_voo > 4.0 or absf(global_position.x) > Cidade.MEIA_X + 3.0 or absf(global_position.z) > Cidade.MEIA_Z + 3.0:
		global_position.y = maxf(global_position.y, chao)
		quebrar(Vector3.UP, lancador)
