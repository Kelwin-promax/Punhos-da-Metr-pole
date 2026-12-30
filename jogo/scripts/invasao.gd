class_name Invasao
extends Node3D
## Naves sobre a cidade, robôs gigantes procurando alguém nas avenidas e a equipe alienígena.

const ALTURA_NAVE := 185.0
const ALTURA_ROBO := 34.0
const METAL := Color(0.20, 0.21, 0.27)
const CLARO := Color(0.36, 0.37, 0.45)
const LUZ := Color(0.75, 0.35, 1.0)

var cidade: Cidade
var naves: Array = []   # {"no", "alvo", "atraso", "feixe"}
var robos: Array = []   # {"no", "partes", "de", "eixo", "fase", "altura", "feixe"}
var chegada := 0.0      # 0 = no céu, 1 = naves no lugar
var descida := 0.0      # 0 = robôs dentro das naves, 1 = no chão
var _tempo := 0.0


func montar(c: Cidade) -> void:
	cidade = c
	_nave(Vector3(0, ALTURA_NAVE + 10.0, 10), 1.7, 0.0)
	var k := 0
	for col in [1, 4, 7, 10, 13]:
		for lin in [1, 5]:
			var p := Vector3(-Cidade.MEIA_X + col * Cidade.PASSO, ALTURA_NAVE + (k * 7 % 4) * 7.0, -Cidade.MEIA_Z + lin * Cidade.PASSO)
			_nave(p, 0.9 + (k % 3) * 0.12, 0.08 + (k * 3 % 7) * 0.05)
			if k % 2 == 0 or absf(p.x) < 100.0:
				_robo(Vector3(p.x, 0, p.z), Vector3.BACK if lin == 1 else Vector3.FORWARD, k * 1.3)
			k += 1
	# dois robôs visíveis da praça
	_robo(Vector3(-Cidade.PASSO, 0, 95), Vector3.FORWARD, 0.4)
	_robo(Vector3(Cidade.PASSO, 0, 120), Vector3.FORWARD, 2.1)
	_posicionar()


## Aparece já instalada (quando o jogo é aberto depois do fim da demo).
func pronta() -> void:
	chegada = 1.0
	descida = 1.0
	_posicionar()


func _cubo(pos: Vector3, tam: Vector3, cor: Color, tipo := 8.0, giro := Vector3.ZERO) -> Array:
	return [Transform3D(Basis.from_euler(giro).scaled_local(tam), pos), cor, tipo]


func _translucido(cor: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = cor
	return m


## Nave em cunha, só com placas retas.
func _nave(alvo: Vector3, escala: float, atraso: float) -> void:
	var no := Node3D.new()
	add_child(no)
	var c: Array = [
		_cubo(Vector3(0, 0, 0), Vector3(46, 5, 34), METAL),
		_cubo(Vector3(0, 4.5, -3), Vector3(30, 5, 22), CLARO),
		_cubo(Vector3(0, 8.5, -6), Vector3(15, 4, 11), METAL),
		_cubo(Vector3(0, -3.6, 0), Vector3(26, 3, 20), CLARO),
		_cubo(Vector3(0, -5.3, 0), Vector3(12, 0.8, 12), LUZ, 5.0),
		_cubo(Vector3(0, 9.0, 0.2), Vector3(11, 1.2, 1.2), Color(1.0, 0.3, 0.35), 5.0)]
	for s in [-1.0, 1.0]:
		c.append(_cubo(Vector3(s * 31, 0.5, 5), Vector3(24, 3, 18), METAL, 8.0, Vector3(0, s * -0.45, s * 0.10)))
		c.append(_cubo(Vector3(s * 41, 1.6, 15), Vector3(5, 6, 30), CLARO, 8.0, Vector3(0, s * -0.12, 0)))
		c.append(_cubo(Vector3(s * 41, -1.6, 15), Vector3(1.6, 0.6, 27), LUZ, 5.0, Vector3(0, s * -0.12, 0)))
		c.append(_cubo(Vector3(s * 11, 0, 23), Vector3(6, 3.4, 18), CLARO))
		c.append(_cubo(Vector3(s * 11, 0, 32.2), Vector3(4, 1.6, 0.5), LUZ, 5.0))
		for k in 4:
			c.append(_cubo(Vector3(s * 23.2, 0.4, -12 + k * 8), Vector3(0.6, 1.2, 4), LUZ, 5.0))
		c.append(_cubo(Vector3(s * 14, 1, -20), Vector3(9, 5, 8), METAL))
		c.append(_cubo(Vector3(s * 14, 1, -24.2), Vector3(7, 3, 0.6), Color(0.4, 0.8, 1.0), 5.0))
	cidade._multimesh(c, false, no)
	no.scale = Vector3.ONE * escala
	var feixe := MeshInstance3D.new()
	var caixa := BoxMesh.new()
	caixa.size = Vector3(15, 1, 15)
	feixe.mesh = caixa
	feixe.material_override = _translucido(Color(0.55, 0.30, 0.90, 0.16))
	feixe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	feixe.position = Vector3(alvo.x, alvo.y * 0.5, alvo.z)
	feixe.scale.y = alvo.y - 8.0
	feixe.visible = false
	add_child(feixe)
	naves.append({"no": no, "alvo": alvo, "atraso": atraso, "feixe": feixe})


func _membro(pai: Node3D, pos: Vector3, cubos: Array) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	pai.add_child(n)
	cidade._multimesh(cubos, false, n)
	return n


## Robô de 34 m; anda para um lado e para o outro da avenida varrendo a rua com o farol.
func _robo(de: Vector3, eixo: Vector3, fase: float) -> void:
	var no := Node3D.new()
	add_child(no)
	no.rotation.y = atan2(eixo.x, eixo.z)
	var visor := Color(1.0, 0.16, 0.14)
	var tronco := _membro(no, Vector3(0, 16, 0), [
		_cubo(Vector3(0, 0, 0), Vector3(7, 3, 4.5), METAL), _cubo(Vector3(0, 3.2, 0), Vector3(5, 3.6, 3.6), CLARO),
		_cubo(Vector3(0, 8, 0), Vector3(12, 7, 6.5), METAL), _cubo(Vector3(0, 8.6, 3.4), Vector3(4, 3, 0.6), LUZ, 5.0),
		_cubo(Vector3(0, 9, -4), Vector3(8, 6, 3), CLARO),
		_cubo(Vector3(7.6, 10.2, 0), Vector3(4.6, 4.2, 5.4), CLARO), _cubo(Vector3(-7.6, 10.2, 0), Vector3(4.6, 4.2, 5.4), CLARO)])
	var cabeca := _membro(tronco, Vector3(0, 11.8, 0), [
		_cubo(Vector3(0, 1.8, 0.3), Vector3(4.2, 3.6, 4.4), METAL), _cubo(Vector3(0, 2.0, 2.6), Vector3(3.4, 0.8, 0.3), visor, 5.0),
		_cubo(Vector3(1.9, 4.6, -0.6), Vector3(0.4, 3.0, 0.4), CLARO), _cubo(Vector3(-1.9, 4.6, -0.6), Vector3(0.4, 3.0, 0.4), CLARO)])
	var farol := MeshInstance3D.new()
	var piramide := CylinderMesh.new() # quatro lados: uma pirâmide de luz
	piramide.radial_segments = 4
	piramide.rings = 1
	piramide.top_radius = 0.5
	piramide.bottom_radius = 9.0
	piramide.height = 44.0
	piramide.cap_top = false
	piramide.cap_bottom = false
	farol.mesh = piramide
	farol.material_override = _translucido(Color(1.0, 0.35, 0.28, 0.13))
	farol.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	farol.rotation.x = -0.88
	farol.position = Vector3(0, 2.0, 2.6) + Basis(Vector3.RIGHT, -0.88) * Vector3(0, -22, 0)
	cabeca.add_child(farol)
	var partes := {"tronco": tronco, "cabeca": cabeca}
	for s in [-1.0, 1.0]:
		var l := "E" if s > 0 else "D"
		var braco := _membro(tronco, Vector3(s * 8.4, 9.6, 0), [_cubo(Vector3(0, -3.6, 0), Vector3(2.6, 6, 2.8), METAL)])
		_membro(braco, Vector3(0, -7, 0), [_cubo(Vector3(0, -2.6, 0.4), Vector3(3.4, 6, 3.6), CLARO), _cubo(Vector3(0, -6.4, 0.8), Vector3(2.8, 2.4, 3), METAL),
			_cubo(Vector3(s * 1.8, -2.6, 0.4), Vector3(0.3, 4, 0.8), LUZ, 5.0)]).rotation.x = -0.35
		var coxa := _membro(no, Vector3(s * 2.6, 15, 0), [_cubo(Vector3(0, -3.4, 0), Vector3(3.0, 7, 3.4), METAL)])
		var canela := _membro(coxa, Vector3(0, -7, 0), [_cubo(Vector3(0, -3.2, 0), Vector3(3.6, 6.4, 3.8), CLARO),
			_cubo(Vector3(0, -7.2, 0.9), Vector3(4.2, 1.6, 6.4), METAL), _cubo(Vector3(0, -0.2, 2.0), Vector3(2.2, 1.8, 0.8), LUZ, 5.0)])
		partes["braco" + l] = braco
		partes["coxa" + l] = coxa
		partes["canela" + l] = canela
	robos.append({"no": no, "partes": partes, "de": de, "eixo": eixo, "fase": fase, "andou": 0.0, "sentido": 1.0, "farol": farol, "passo": 0})


func _posicionar() -> void:
	for n in naves:
		var t := clampf((chegada - n.atraso) / 0.6, 0.0, 1.0)
		t = 1.0 - pow(1.0 - t, 3.0)
		n.no.visible = t > 0.0
		n.no.position = n.alvo + Vector3(0, (1.0 - t) * 260.0, 0)
		n.feixe.visible = descida > 0.0 and descida < 1.0


func _process(delta: float) -> void:
	_tempo += delta
	_posicionar()
	for n in naves:
		n.no.position.y += sin(_tempo * 0.5 + n.atraso * 20.0) * 1.2
	for r in robos:
		var no: Node3D = r.no
		no.visible = descida > 0.0
		if descida <= 0.0:
			continue
		var p: Dictionary = r.partes
		var andando := descida >= 1.0
		if andando:
			r.andou += 7.0 * delta * r.sentido
			if absf(r.andou) > 55.0:
				r.sentido = -signf(r.andou)
		var dir: Vector3 = r.eixo * r.sentido
		no.rotation.y = lerp_angle(no.rotation.y, atan2(dir.x, dir.z), minf(delta * 0.9, 1.0))
		var queda := pow(1.0 - descida, 1.5) * (ALTURA_NAVE - 40.0)
		var ciclo: float = (_tempo + r.fase) * 2.0 if andando else 0.0
		var oscila := sin(ciclo)
		no.position = r.de + r.eixo * r.andou + Vector3(0, queda + absf(cos(ciclo)) * 0.4 * float(andando), 0)
		p.coxaE.rotation.x = -oscila * 0.42
		p.coxaD.rotation.x = oscila * 0.42
		p.canelaE.rotation.x = maxf(cos(ciclo), 0.0) * 0.55 if andando else 0.0
		p.canelaD.rotation.x = maxf(-cos(ciclo), 0.0) * 0.55 if andando else 0.0
		p.bracoE.rotation.x = oscila * 0.30
		p.bracoD.rotation.x = -oscila * 0.30
		# olha em volta, parando de vez em quando, como quem procura
		var olhar := sin((_tempo + r.fase) * 0.7)
		p.cabeca.rotation.y = clampf(olhar * 1.6, -0.95, 0.95)
		p.tronco.rotation.y = olhar * 0.18
		r.farol.visible = andando
		# pisada
		var passo := int(ciclo / PI)
		if andando and passo != r.passo:
			r.passo = passo
			if Fx.camera and is_instance_valid(Fx.camera):
				var d: float = Fx.camera.global_position.distance_to(no.global_position)
				if d < 90.0 and Fx.camera.global_position.y > -1.0:
					Fx.tremer(0.35 * (1.0 - d / 90.0))
