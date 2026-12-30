class_name CameraLuta
extends Camera3D
## Câmera em 3ª pessoa. Com a mira travada, gira sozinha para enquadrar o rival.

var seguir: Lutador
var giro := 0.0
var inclina := 0.32
var travada := true
var _mexeu := 0.0
var _parede := 0.0   # correndo na parede, a câmera desce e olha para cima


func _ready() -> void:
	fov = 68
	current = true


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		giro -= e.relative.x * 0.004
		inclina = clampf(inclina + e.relative.y * 0.003, 0.05, 0.9)
		_mexeu = 1.2
	elif e.is_action_pressed("travar"):
		travada = not travada


func _physics_process(delta: float) -> void:
	if not seguir or not is_instance_valid(seguir):
		return
	var jx := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
	var jy := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
	if absf(jx) > 0.2:
		giro -= jx * delta * 2.8
		_mexeu = 1.2
	if absf(jy) > 0.2:
		inclina = clampf(inclina + jy * delta * 1.6, 0.05, 0.9)
	_mexeu -= delta
	var foco := seguir.global_position + Vector3.UP * 1.5
	var dist := 4.6
	fov = lerpf(fov, clampf(82.0 + (seguir.velocidade_corrida() - 10.0) * 0.5, 82.0, 98.0) if seguir.correndo else 68.0, delta * 6.0)
	var alvo := seguir.alvo
	if travada and not seguir.preso and alvo and is_instance_valid(alvo) and alvo.vivo():
		var d := alvo.global_position - seguir.global_position
		var plano := Vector2(d.x, d.z).length()
		if _mexeu <= 0.0 and plano > 1.6:
			giro = lerp_angle(giro, atan2(-d.x, -d.z), delta * 2.2)
		foco += d * 0.22
		dist += clampf(plano * 0.22, 0.0, 3.5)
	_parede = move_toward(_parede, 1.0 if seguir.estado == "parede" else 0.0, delta * 2.5)
	var inc := lerpf(inclina, -0.45, _parede)
	dist += _parede * 2.0
	var atras := Vector3(sin(giro) * cos(inc), sin(inc), cos(giro) * cos(inc))
	var destino := foco + atras * dist
	# não atravessa prédios
	var consulta := PhysicsRayQueryParameters3D.create(foco, destino, 1 | 2)
	var batida := get_world_3d().direct_space_state.intersect_ray(consulta)
	if batida:
		destino = batida.position.lerp(foco, 0.08)
	global_position = global_position.lerp(destino, minf(delta * 12.0, 1.0))
	look_at(foco)
