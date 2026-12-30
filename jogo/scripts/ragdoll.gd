class_name Ragdoll
extends Node3D
## Boneco de pano: dez corpos físicos (com cotovelos e joelhos) ligados por juntas que movem os ossos do modelo.

# centro e tamanho de cada corpo (no espaço do lutador), massa, ponto da junta e corpo pai
const PARTES := {
	"peito": {"centro": Vector3(0, 1.07, 0), "tam": Vector3(0.56, 0.62, 0.28), "massa": 9.0},
	"cabeca": {"centro": Vector3(0, 1.65, 0), "tam": Vector3(0.38, 0.38, 0.36), "massa": 1.5, "junta": Vector3(0, 1.42, 0), "pai": "peito", "giro": 0.6},
	"braco_L": {"centro": Vector3(0.50, 1.225, 0), "tam": Vector3(0.21, 0.30, 0.21), "massa": 1.6, "junta": Vector3(0.40, 1.32, 0), "pai": "peito", "giro": 1.7},
	"braco_R": {"centro": Vector3(-0.50, 1.225, 0), "tam": Vector3(0.21, 0.30, 0.21), "massa": 1.6, "junta": Vector3(-0.40, 1.32, 0), "pai": "peito", "giro": 1.7},
	"antebraco_L": {"centro": Vector3(0.715, 0.99, 0), "tam": Vector3(0.19, 0.38, 0.19), "massa": 1.0, "junta": Vector3(0.597, 1.133, 0), "pai": "braco_L", "giro": 1.2},
	"antebraco_R": {"centro": Vector3(-0.715, 0.99, 0), "tam": Vector3(0.19, 0.38, 0.19), "massa": 1.0, "junta": Vector3(-0.597, 1.133, 0), "pai": "braco_R", "giro": 1.2},
	"coxa_L": {"centro": Vector3(0.183, 0.628, 0), "tam": Vector3(0.25, 0.36, 0.25), "massa": 3.0, "junta": Vector3(0.15, 0.80, 0), "pai": "peito", "giro": 1.3},
	"coxa_R": {"centro": Vector3(-0.183, 0.628, 0), "tam": Vector3(0.25, 0.36, 0.25), "massa": 3.0, "junta": Vector3(-0.15, 0.80, 0), "pai": "peito", "giro": 1.3},
	"canela_L": {"centro": Vector3(0.26, 0.24, 0), "tam": Vector3(0.23, 0.44, 0.25), "massa": 2.0, "junta": Vector3(0.217, 0.456, 0), "pai": "coxa_L", "giro": 1.1},
	"canela_R": {"centro": Vector3(-0.26, 0.24, 0), "tam": Vector3(0.23, 0.44, 0.25), "massa": 2.0, "junta": Vector3(-0.217, 0.456, 0), "pai": "coxa_R", "giro": 1.1},
}
# osso do modelo -> corpo que o carrega (os que não aparecem seguem o pai sozinhos)
const OSSOS := ["quadril", "tronco", "peito", "cabeca", "braco_L", "braco_R", "antebraco_L", "antebraco_R",
	"coxa_L", "coxa_R", "canela_L", "canela_R"]

var corpos := {}
var _esqueleto: Skeleton3D
var _ajuste := {} # osso -> [corpo, transform do osso em relação ao corpo]


func iniciar(esqueleto: Skeleton3D, base: Transform3D, impulso: Vector3, escala := 1.0) -> void:
	_esqueleto = esqueleto
	for nome in PARTES:
		var p: Dictionary = PARTES[nome]
		var c := RigidBody3D.new()
		c.collision_layer = 16
		c.collision_mask = 1 | 2 | 4
		c.mass = p.massa
		c.gravity_scale = 1.8 # cai no mesmo ritmo do pulo, para dar para perseguir no ar
		c.continuous_cd = true
		c.linear_damp = 0.15
		c.angular_damp = 0.4
		var f := CollisionShape3D.new()
		var caixa := BoxShape3D.new()
		caixa.size = p.tam * escala
		f.shape = caixa
		f.rotation.z = _inclinacao(nome)
		c.add_child(f)
		add_child(c)
		c.global_transform = base * Transform3D(Basis(), p.centro * escala)
		c.linear_velocity = impulso
		corpos[nome] = c
	for nome in PARTES:
		if not PARTES[nome].has("pai"):
			continue
		var j := ConeTwistJoint3D.new()
		add_child(j)
		j.global_transform = base * Transform3D(Basis(Vector3.BACK, PI * 0.5), PARTES[nome].junta * escala)
		j.node_a = corpos[PARTES[nome].pai].get_path()
		j.node_b = corpos[nome].get_path()
		j.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN, PARTES[nome].giro)
		j.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN, 0.5)
	_girar(base.basis.x)
	for osso in OSSOS:
		var i := _esqueleto.find_bone(osso)
		if i < 0:
			continue
		var parte: String = "peito" if osso in ["quadril", "tronco"] else osso
		var repouso := _esqueleto.get_bone_global_rest(i)
		var maior := Transform3D(Basis.from_scale(Vector3.ONE * escala), Vector3.ZERO)
		_ajuste[i] = [corpos[parte], Transform3D(Basis(), -PARTES[parte].centro * escala) * maior * repouso]


## Braços e pernas do modelo nascem afastados do corpo; as caixas acompanham.
func _inclinacao(nome: String) -> float:
	var lado := 1.0 if nome.ends_with("_L") else -1.0
	if "braco" in nome:
		return lado * deg_to_rad(40.0)
	if nome.begins_with("coxa") or nome.begins_with("canela"):
		return lado * deg_to_rad(11.0)
	return 0.0


var congelado := false


## Corpo assentado: para de gastar física e fica na pose em que caiu.
func congelar() -> void:
	congelado = true
	for c in corpos.values():
		c.freeze = true


func posicao() -> Vector3:
	return corpos["peito"].global_position


func velocidade() -> Vector3:
	return corpos["peito"].linear_velocity


## Muda a velocidade do corpo inteiro (usado para segurar o adversário no ar).
func impulsionar(v: Vector3) -> void:
	for c in corpos.values():
		c.linear_velocity = v
	_girar(Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized())


## O tronco cambalhota e cada membro balança por conta própria.
func _girar(eixo: Vector3) -> void:
	for nome in corpos:
		var solto := Vector3(randf_range(-6, 6), randf_range(-3, 3), randf_range(-6, 6))
		corpos[nome].angular_velocity = eixo * -randf_range(5.0, 8.0) if nome == "peito" else solto


## Escreve a posição dos corpos nos ossos do modelo.
func aplicar() -> void:
	var para_esqueleto := _esqueleto.global_transform.affine_inverse()
	for i in _ajuste:
		var corpo: RigidBody3D = _ajuste[i][0]
		_esqueleto.set_bone_global_pose(i, para_esqueleto * corpo.global_transform * _ajuste[i][1])
