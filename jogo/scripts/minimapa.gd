class_name Minimapa
extends Control
## Mapa quadrado em volta do jogador; gira com a câmera, então "para cima" é sempre para a frente.
## Verde = loja, azul = rampa do esgoto, amarelo = NPC, vermelho = rival, laranja = chefe, roxo = alienígena, cinza = derrotado.

const LADO := 180.0
const ALCANCE := 105.0       # metros do centro até a borda

var jogador: Lutador
var rival: Lutador
var mais_perto: Lutador      # para quem a setinha aponta
var _quadro := 0


func _init() -> void:
	size = Vector2.ONE * LADO
	custom_minimum_size = size
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Em luta, o rival; fora dela, o NPC de pé mais próximo.
func procurar() -> Lutador:
	if is_instance_valid(rival) and rival.vivo():
		return rival
	var melhor: Lutador = null
	var menor := INF
	for l in get_tree().get_nodes_in_group("lutadores"):
		if l == jogador or not l.vivo():
			continue
		var d: float = l.global_position.distance_squared_to(jogador.global_position)
		if d < menor:
			menor = d
			melhor = l
	return melhor


func _process(_delta: float) -> void:
	_quadro += 1
	if _quadro % 3 == 0: # 1 em cada 3 quadros basta e pesa menos
		queue_redraw()


func _draw() -> void:
	var cidade := get_tree().get_first_node_in_group("cidade") as Cidade
	if not cidade or not is_instance_valid(jogador) or not jogador.is_inside_tree(): # a cidade pode estar sendo trocada
		return
	var embaixo := jogador.global_position.y < -Subsolo.LAJE - 1.0
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.15, 0.11, 0.92) if embaixo else Color(0.15, 0.15, 0.18, 0.92))
	var cam := get_viewport().get_camera_3d() as CameraLuta
	var giro := cam.giro if cam else 0.0
	var escala := LADO * 0.5 / ALCANCE
	var eu := Vector2(jogador.global_position.x, jogador.global_position.z)
	# do mundo (x, z) para o mapa
	var mapa := Transform2D(giro, size * 0.5) * Transform2D(0.0, Vector2.ONE * escala, 0.0, Vector2.ZERO) * Transform2D(0.0, -eu)
	draw_set_transform_matrix(mapa)
	var perto := ALCANCE * 1.5 + 20.0
	if embaixo:
		for a in cidade.subsolo.alicerces:
			_quadrado(Vector2(a.centro.x, a.centro.z), a.lado, Color(0.42, 0.32, 0.25), eu, perto)
	else:
		_quadrado(Vector2.ZERO, 108.0, Color(0.36, 0.36, 0.38), eu, 999.0)
		for p in cidade.predios:
			if p.raiz:
				continue
			var c := Vector2(p.pos.x, p.pos.z)
			_quadrado(c, Cidade.CALCADA, Color(0.27, 0.27, 0.30), eu, perto)
			# prédio que já desabou fica só com o contorno escuro
			_quadrado(c, Cidade.BLOCO * 2.0, Color(0.62, 0.60, 0.66) if p.andares > 2 else Color(0.20, 0.17, 0.17), eu, perto)
		draw_rect(Rect2(Cidade.LOJA.x - 6.0, Cidade.LOJA.z - 4.5, 12, 9), Color(0.40, 0.95, 0.35) if cidade.loja_de_pe else Color(0.25, 0.35, 0.22))
	if cidade.pilar:
		draw_rect(Rect2(Cidade.PILAR.x - 3.5, Cidade.PILAR.z - 3.5, 7, 7), Color(0.85, 0.45, 1.0))
	for r in cidade.subsolo.rampas:
		draw_rect(Rect2(r.x - Subsolo.RAMPA.x * 0.5, r.z, Subsolo.RAMPA.x, Subsolo.RAMPA.z), Color(0.30, 0.70, 1.0))
	draw_set_transform_matrix(Transform2D.IDENTITY)

	var borda := Rect2(Vector2.ZERO, size).grow(-6.0)
	for l in get_tree().get_nodes_in_group("lutadores"):
		if l == jogador:
			continue
		var p: Vector2 = mapa * Vector2(l.global_position.x, l.global_position.z)
		var importante: bool = l == rival or (l.modelo_id == "dono" and l.vivo())
		if not borda.has_point(p):
			if not importante:
				continue
			p = p.clamp(borda.position, borda.end) # rival e chefe longe aparecem na beirada
		var cor := Color(1.0, 0.85, 0.25)
		if not l.vivo():
			cor = Color(0.5, 0.5, 0.52)
		elif l == rival:
			cor = Color(1.0, 0.22, 0.20)
		elif l.modelo_id == "dono":
			cor = Color(1.0, 0.52, 0.10)
		elif l.modelo_id.begins_with("alien"):
			cor = Color(0.80, 0.40, 1.0)
		if absf(l.global_position.y - jogador.global_position.y) > 6.0:
			cor.a = 0.4 # está em outro nível: rua, esgoto ou telhado
		var t := 9.0 if importante else 6.0
		draw_rect(Rect2(p - Vector2.ONE * (t * 0.5 + 1.0), Vector2.ONE * (t + 2.0)), Color(0, 0, 0, cor.a * 0.8))
		draw_rect(Rect2(p - Vector2.ONE * t * 0.5, Vector2.ONE * t), cor)
	# setinha vermelha em volta do jogador: direção e distância do inimigo mais próximo
	mais_perto = procurar()
	if mais_perto:
		var ate := mais_perto.global_position - jogador.global_position
		var rumo := Vector2(ate.x, ate.z).rotated(giro).normalized()
		if rumo != Vector2.ZERO:
			var base := size * 0.5 + rumo * 20.0
			for k in [[3.0, Color.BLACK], [0.0, Color(1.0, 0.25, 0.2)]]:
				var g: float = k[0]
				draw_colored_polygon(PackedVector2Array([base + rumo * (14.0 + g), base - rumo * g * 0.7 + rumo.orthogonal() * (7.0 + g), base - rumo * g * 0.7 - rumo.orthogonal() * (7.0 + g)]), k[1])
		var nivel_dele := "" if absf(ate.y) < 6.0 else (" acima" if ate.y > 0.0 else " abaixo")
		var texto := "%d m%s" % [int(ate.length()), nivel_dele]
		var fonte := ThemeDB.fallback_font
		draw_string_outline(fonte, Vector2(8, LADO - 10.0), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, Color.BLACK)
		draw_string(fonte, Vector2(8, LADO - 10.0), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1.0, 0.6, 0.55))
	# o jogador é a seta
	var f := jogador.frente()
	var d := Vector2(f.x, f.z).rotated(giro).normalized()
	var meio := size * 0.5
	var ponta := func(t: float) -> PackedVector2Array:
		return PackedVector2Array([meio + d * t, meio - d * t * 0.8 + d.orthogonal() * t * 0.75, meio - d * t * 0.8 - d.orthogonal() * t * 0.75])
	draw_colored_polygon(ponta.call(11.0), Color.BLACK)
	draw_colored_polygon(ponta.call(8.0), Color.WHITE)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.07, 0.03, 0.12), false, 5.0)


func _quadrado(c: Vector2, lado: float, cor: Color, eu: Vector2, perto: float) -> void:
	if c.distance_to(eu) < perto:
		draw_rect(Rect2(c - Vector2.ONE * lado * 0.5, Vector2.ONE * lado), cor)
