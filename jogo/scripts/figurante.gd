class_name Figurante
extends Node3D
## Personagem que só atua: aparece nas cenas da história e serve os fortes pela cidade. Não luta nem colide.

const CICLOS := ["parado", "calmo", "andar", "correr", "cabisbaixo", "ajoelhado", "cruzados", "carregar"]
const COR_FRACO := Color(0.86, 0.86, 0.84)
const COR_FORTE := Color(1.0, 0.26, 0.18)
const COR_HEROI := Color(1.0, 0.86, 0.16)

var escala := 1.0
var nivel := 1
var atual := ""
var _modelo: Node3D
var _anim: AnimationPlayer
var _numero: Label3D
var _caixa: Node3D
var _andando: Tween


func montar(quem: String, nivel_: int, escala_ := 1.0, com_numero := true) -> Figurante:
	escala = escala_
	_modelo = load("res://modelos/lutador_%s.glb" % quem).instantiate()
	add_child(_modelo)
	_modelo.scale = Vector3.ONE * escala
	Fx.estilizar(_modelo)
	var dedo := _modelo.find_child("Dedo*", true, false)
	if dedo:
		dedo.visible = false
	_anim = _modelo.find_children("*", "AnimationPlayer", true, false)[0]
	for a in CICLOS:
		if _anim.has_animation(a):
			_anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	if com_numero:
		_numero = Label3D.new()
		_numero.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_numero.font_size = 120
		_numero.outline_size = 34
		_numero.pixel_size = 0.0036 * lerpf(1.0, escala, 0.6)
		_numero.position.y = 2.12 * escala + 0.22
		add_child(_numero)
	numerar(nivel_)
	tocar("calmo")
	return self


func numerar(n: int, cor := Color.TRANSPARENT) -> void:
	nivel = n
	if not _numero:
		return
	_numero.text = "Nv %d" % n if n > 0 else "Nv ?"
	_numero.modulate = cor if cor.a > 0.0 else (COR_FRACO if n > 0 and n < 6 else COR_FORTE)


## O número troca com um pulo, para ninguém deixar de ver.
func subir(n: int) -> void:
	numerar(n, COR_HEROI)
	_numero.scale = Vector3.ONE * 2.4
	create_tween().tween_property(_numero, "scale", Vector3.ONE * 1.25, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func tocar(a: String, vel := 1.0, reiniciar := false) -> void:
	if a == atual and not reiniciar:
		return
	atual = a
	_anim.speed_scale = 1.0
	_anim.play(a, 0.0 if reiniciar else 0.2, vel)
	if reiniciar:
		_anim.seek(0.0, true)


## Estirado de costas no chão.
func cair() -> void:
	tocar("levantar", 1.0, true)
	_anim.speed_scale = 0.0
	if _numero:
		_numero.position.y = 0.9 * escala


func olhar(p: Vector3) -> void:
	var d := p - global_position
	if Vector2(d.x, d.z).length() > 0.05:
		rotation.y = atan2(d.x, d.z)


func ir(p: Vector3, dur: float, anim := "andar", vel := 1.0) -> void:
	olhar(p)
	tocar(anim, vel)
	if _andando:
		_andando.kill()
	_andando = create_tween()
	_andando.tween_property(self, "global_position", p, dur)


## Caixa nos braços; larga() tira.
func carregar_caixa() -> void:
	if _caixa:
		return
	_caixa = Node3D.new()
	var tampa := Color(0.36, 0.24, 0.13)
	for peca in [[Vector3.ZERO, Vector3(0.56, 0.44, 0.46), Color(0.52, 0.36, 0.20)], [Vector3(0, 0.2, 0), Vector3(0.6, 0.07, 0.5), tampa],
			[Vector3(0, -0.2, 0), Vector3(0.6, 0.07, 0.5), tampa]]:
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = peca[1]
		m.mesh = b
		m.material_override = Fx.material(peca[2])
		m.position = peca[0]
		_caixa.add_child(m)
	_caixa.position = Vector3(0, 1.16, 0.56) * escala
	add_child(_caixa)


func largar() -> void:
	if _caixa:
		_caixa.queue_free()
		_caixa = null


## Longe da câmera não custa nada.
func dormir(sim: bool) -> void:
	visible = not sim
	_anim.active = not sim
