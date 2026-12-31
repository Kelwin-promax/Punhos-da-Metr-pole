extends Node
## Efeitos visuais, sons sintetizados e materiais anime.

const TOON := preload("res://shaders/toon.gdshader")
const CONTORNO := preload("res://shaders/contorno.gdshader")

var mundo: Node3D
var camera: Camera3D
var tremor := 0.0
var sons := {}
var _materiais := {}
var _contorno: ShaderMaterial
var _cubo := BoxMesh.new()
var _detritos: Array = []
var _parada := 0
var _tela: ColorRect
var _mat_tela: ShaderMaterial
var _frame_fim := 0
var _frame_dur := 1
var _linhas_fim := 0
var _linhas_forca := 0.0
var _mat_fantasma: StandardMaterial3D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var camada := CanvasLayer.new()
	camada.layer = 3
	add_child(camada)
	_tela = ColorRect.new()
	_tela.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tela.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat_tela = ShaderMaterial.new()
	_mat_tela.shader = preload("res://shaders/impacto.gdshader")
	_tela.material = _mat_tela
	_tela.visible = false
	camada.add_child(_tela)
	_mat_fantasma = _plano(Color(0.55, 0.85, 1.0, 0.28))
	_contorno = ShaderMaterial.new()
	_contorno.shader = CONTORNO
	sons = {
		"soco": _som(0.10, 180.0, 60.0, 0.7), "forte": _som(0.28, 110.0, 30.0, 0.8),
		"quebra": _som(0.45, 90.0, 40.0, 1.0), "bloqueio": _som(0.07, 700.0, 500.0, 0.3),
		"ar": _som(0.16, 300.0, 120.0, 0.95), "aura": _som(0.5, 90.0, 260.0, 0.35),
		"explosao": _som(0.9, 80.0, 25.0, 0.75), "nivel": _som(0.6, 440.0, 990.0, 0.0),
	}


func material(cor: Color, textura: Texture2D = null, contraste := 1.0) -> ShaderMaterial:
	var chave := cor.to_html() + str(contraste) + (str(textura.get_instance_id()) if textura else "")
	if not _materiais.has(chave):
		var m := ShaderMaterial.new()
		m.shader = TOON
		m.set_shader_parameter("cor", cor)
		m.set_shader_parameter("contraste", contraste)
		if textura:
			m.set_shader_parameter("textura", textura)
		_materiais[chave] = m
	return _materiais[chave]


## Troca os materiais de um modelo importado pelo estilo anime.
func estilizar(no: Node, contorno := true) -> void:
	if no is MeshInstance3D and no.mesh:
		for i in no.mesh.get_surface_count():
			var orig: Material = no.get_active_material(i)
			var cor := Color.WHITE
			var tex: Texture2D = null
			if orig is BaseMaterial3D:
				cor = orig.albedo_color
				tex = orig.albedo_texture
			no.set_surface_override_material(i, material(cor, tex, 1.0 if contorno else 1.6))
		if contorno:
			no.material_overlay = _contorno
	for filho in no.get_children():
		estilizar(filho, contorno)


func _process(delta: float) -> void:
	if camera and is_instance_valid(camera):
		tremor = move_toward(tremor, 0.0, delta * 1.6)
		camera.h_offset = randf_range(-1, 1) * tremor * 0.35
		camera.v_offset = randf_range(-1, 1) * tremor * 0.35
	if _parada > 0 and Time.get_ticks_msec() >= _parada:
		_parada = 0
		Engine.time_scale = 1.0
	_atualizar_tela()
	if get_tree().paused:
		return
	for i in range(_detritos.size() - 1, -1, -1):
		var d: Dictionary = _detritos[i]
		var n: MeshInstance3D = d.no
		if not is_instance_valid(n):
			_detritos.remove_at(i)
			continue
		d.vida -= delta
		d.vel.y -= 18.0 * delta
		n.position += d.vel * delta
		n.rotation += d.giro * delta
		if n.position.y < d.piso + d.meio:
			n.position.y = d.piso + d.meio
			d.vel = Vector3(d.vel.x * 0.5, -d.vel.y * 0.3, d.vel.z * 0.5)
			d.giro *= 0.5
		if d.vida < 1.0:
			n.scale = Vector3.ONE * maxf(d.vida * d.meio * 2.0, 0.01) # encolhe até sumir
		if d.vida <= 0.0:
			n.queue_free()
			_detritos.remove_at(i)


## Impact frame de anime: clarão em preto e branco com linhas saindo do golpe.
func impacto_frame(pos: Vector3, forte := true) -> void:
	if not camera or not is_instance_valid(camera) or DisplayServer.get_name() == "headless":
		return
	if camera.global_position.distance_to(pos) > 40.0:
		return
	if forte:
		impacto_parado(90)
		if Dados.impact_frames:
			var tela := get_viewport().get_visible_rect().size
			var p := tela * 0.5 if camera.is_position_behind(pos) else camera.unproject_position(pos)
			_mat_tela.set_shader_parameter("centro", p / tela)
			_frame_dur = 130
			_frame_fim = Time.get_ticks_msec() + _frame_dur


## Linhas de velocidade nas bordas da tela.
func velocidade(forca: float, dur: float) -> void:
	if Dados.impact_frames:
		_linhas_forca = forca
		_linhas_fim = Time.get_ticks_msec() + int(dur * 1000.0)


func _atualizar_tela() -> void:
	var agora := Time.get_ticks_msec()
	var quadro := 0.0
	if agora < _frame_fim:
		# primeira metade em negativo, depois preto no branco
		quadro = 2.0 if _frame_fim - agora > _frame_dur / 2 else 1.0
	var linhas := _linhas_forca if agora < _linhas_fim else 0.0
	_tela.visible = quadro > 0.0 or linhas > 0.0
	if _tela.visible:
		_mat_tela.set_shader_parameter("quadro", quadro)
		_mat_tela.set_shader_parameter("linhas", 1.0 if quadro > 0.0 else linhas)


## Rastro: cópia translúcida da pose atual, que some em seguida.
func fantasma(esqueleto: Skeleton3D) -> void:
	if not mundo or not esqueleto or DisplayServer.get_name() == "headless":
		return
	var copia: Skeleton3D = esqueleto.duplicate()
	mundo.add_child(copia)
	copia.global_transform = esqueleto.global_transform
	for i in esqueleto.get_bone_count():
		copia.set_bone_pose_position(i, esqueleto.get_bone_pose_position(i))
		copia.set_bone_pose_rotation(i, esqueleto.get_bone_pose_rotation(i))
	for m in copia.find_children("*", "MeshInstance3D", true, false):
		m.material_override = _mat_fantasma
		m.material_overlay = null
	get_tree().create_timer(0.16, false).timeout.connect(func():
		if is_instance_valid(copia):
			copia.queue_free())


func limpar() -> void:
	_frame_fim = 0
	_linhas_fim = 0
	_detritos.clear()
	tremor = 0.0
	_parada = 0
	Engine.time_scale = 1.0


func tremer(forca: float) -> void:
	tremor = minf(maxf(tremor, forca), 1.0)


## Pausa curtíssima no impacto, como nos animes.
func impacto_parado(ms: int) -> void:
	if DisplayServer.get_name() == "headless":
		return
	Engine.time_scale = 0.05
	_parada = Time.get_ticks_msec() + ms


func detritos(pos: Vector3, cor: Color, quantos: int, tam: float, impulso := Vector3.ZERO, espalha := 0.5) -> void:
	if not mundo:
		return
	quantos = mini(quantos, 160 - _detritos.size())
	for i in quantos:
		var n := MeshInstance3D.new()
		n.mesh = _cubo
		n.material_override = material(cor.darkened(randf() * 0.3))
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var t := tam * randf_range(0.4, 1.0)
		mundo.add_child(n)
		n.position = pos + Vector3(randf_range(-1, 1), randf_range(-0.8, 1), randf_range(-1, 1)) * espalha
		n.scale = Vector3.ONE * t
		var v := Vector3(randf_range(-4, 4), randf_range(1, 7), randf_range(-4, 4)) + impulso
		_detritos.append({"no": n, "vel": v, "giro": Vector3(randf(), randf(), randf()) * 8.0,
			"vida": randf_range(2.0, 3.5), "meio": t * 0.5, "piso": Subsolo.piso(pos)})


## Nuvem de poeira quadrada que cresce e some.
var _poeiras := 0


func poeira(pos: Vector3, tam: float) -> void:
	if not mundo or _poeiras >= 24:
		return
	_poeiras += 1
	var n := MeshInstance3D.new()
	n.mesh = _cubo
	var mat := _plano(Color(0.62, 0.59, 0.55, 0.45))
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mundo.add_child(n)
	n.global_position = pos
	n.rotation = Vector3(randf(), randf(), randf()) * TAU
	n.scale = Vector3.ONE * tam * 0.3
	n.tree_exited.connect(func(): _poeiras -= 1)
	var t := n.create_tween().set_parallel()
	t.tween_property(n, "scale", Vector3.ONE * tam, 1.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(n, "position:y", pos.y + tam * 0.4, 1.3)
	t.tween_property(mat, "albedo_color:a", 0.0, 1.3)
	t.chain().tween_callback(n.queue_free)


func _plano(cor: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = cor
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## Estrela de impacto + palavra.
func faisca(pos: Vector3, cor := Color(1, 0.9, 0.3), tam := 1.0, palavra := "") -> void:
	if not mundo:
		return
	var raiz := Node3D.new()
	mundo.add_child(raiz)
	raiz.position = pos
	var mat := _plano(cor)
	for i in 7:
		var raio := MeshInstance3D.new()
		var prisma := PrismMesh.new()
		prisma.size = Vector3(0.12, randf_range(0.5, 0.9), 0.02) * tam
		raio.mesh = prisma
		raio.material_override = mat
		var ang := i * TAU / 7.0 + randf() * 0.4
		var eixo := Basis(Vector3.FORWARD, ang)
		if camera and is_instance_valid(camera):
			eixo = camera.global_basis * eixo
		raiz.add_child(raio)
		raio.basis = eixo
		raio.position = eixo.y * 0.35 * tam
	var t := raiz.create_tween()
	t.tween_property(raiz, "scale", Vector3.ONE * 1.7, 0.12)
	t.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.18)
	t.tween_callback(raiz.queue_free)
	if palavra != "":
		texto(pos + Vector3.UP * 0.6, palavra, cor, 1.0 + tam * 0.3)


func texto(pos: Vector3, frase: String, cor: Color, tam := 1.0) -> void:
	if not mundo:
		return
	var l := Label3D.new()
	l.text = frase
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = int(96 * tam)
	l.outline_size = 28
	l.modulate = cor
	l.outline_modulate = Color(0.08, 0.02, 0.12)
	l.pixel_size = 0.004
	mundo.add_child(l)
	l.position = pos + Vector3(randf_range(-0.3, 0.3), 0, 0)
	var t := l.create_tween()
	t.tween_property(l, "position:y", l.position.y + 0.8, 0.55)
	t.tween_callback(l.queue_free)


func onda(pos: Vector3, raio: float, cor: Color) -> void:
	if not mundo:
		return
	var n := MeshInstance3D.new()
	var toro := TorusMesh.new()
	toro.inner_radius = 0.82
	toro.outer_radius = 1.0
	toro.rings = 4 # quadrada
	toro.ring_segments = 4
	n.mesh = toro
	var mat := _plano(cor)
	n.material_override = mat
	mundo.add_child(n)
	n.position = Vector3(pos.x, maxf(pos.y, 0.15), pos.z)
	n.scale = Vector3(0.3, 0.6, 0.3)
	var t := n.create_tween()
	t.tween_property(n, "scale", Vector3(raio, 1.0, raio), 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.4)
	t.tween_callback(n.queue_free)


func cratera(pos: Vector3, raio: float) -> void:
	if not mundo:
		return
	var n := MeshInstance3D.new()
	var placa := BoxMesh.new()
	placa.size = Vector3(raio * 1.7, 0.02, raio * 1.7)
	n.mesh = placa
	n.material_override = material(Color(0.12, 0.10, 0.12))
	mundo.add_child(n)
	n.position = Vector3(pos.x, 0.03 + randf() * 0.01, pos.z)
	n.rotation.y = randf() * TAU
	detritos(n.position + Vector3.UP * 0.4, Color(0.35, 0.33, 0.36), 10, 0.35)


func tocar(nome: String, pos := Vector3.INF, tom := 1.0) -> void:
	if not sons.has(nome) or DisplayServer.get_name() == "headless":
		return
	var p := AudioStreamPlayer.new()
	p.stream = sons[nome]
	p.pitch_scale = tom * randf_range(0.9, 1.1)
	if pos != Vector3.INF and camera and is_instance_valid(camera):
		p.volume_db = -clampf(camera.global_position.distance_to(pos) - 8.0, 0.0, 30.0) * 0.6
	p.finished.connect(p.queue_free)
	add_child(p)
	p.play()


func _som(dur: float, f_ini: float, f_fim: float, ruido: float) -> AudioStreamWAV:
	var taxa := 22050
	var n := int(dur * taxa)
	var dados := PackedByteArray()
	dados.resize(n * 2)
	var fase := 0.0
	var filtrado := 0.0
	for i in n:
		var t := float(i) / n
		fase += TAU * lerpf(f_ini, f_fim, t) / taxa
		filtrado = lerpf(filtrado, randf_range(-1.0, 1.0), 0.25)
		var v := (sin(fase) * (1.0 - ruido) + filtrado * ruido * 1.8) * pow(1.0 - t, 2.0)
		dados.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 14000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = taxa
	s.data = dados
	return s
