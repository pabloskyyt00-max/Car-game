class_name RiderVisual
extends Node3D
## El piloto: se agarra al manillar y pisa las estriberas de cada moto con sus propias medidas, saca el cuerpo y la rodilla en
## las curvas según el tipo de moto, se tumba tras la cúpula, pone el pie al parar y, si se cae, sale rodando por el suelo.
const UP := 0.285
const LO := 0.262
const TH := 0.430
const SH := 0.415
const PEL := 0.150
const CHE := 0.300
const SHO := 0.185
const BACK := Vector3(0, 0, 1)
var bike: BikeVisual
var spec: VehicleSpec
var skel: Skeleton3D
var body: MeshInstance3D
var helm: MeshInstance3D
var mat: ShaderMaterial
var mat_h: ShaderMaterial
var base := 20.0             ## inclinación del tronco, en grados
var hang := 0.5              ## cuánto se descuelga en las curvas; negativo: se queda erguido y tumba solo la moto
var seat := Vector2(0.8, 0.2)
var grip := Vector3(0.3, 0.95, -0.35)
var peg := Vector3(0.23, 0.4, 0.25)
var side := 0.0
var tuck := 0.0
var foot := 1.0
var head := Transform3D()    ## casco, respecto a la moto
var fallen := false
var _brake := 0.0
var _steer := 0.0
var _bump := 0.0
var _b := {}
var _p := Vector3.ZERO
var _v := Vector3.ZERO
var _r := Basis()
var _w := Vector3.ZERO
var _t := 0.0
var _rest := 0.0
static var _lib: Node


static func close() -> void:      # como el de CarVisual
	if is_instance_valid(_lib): _lib.free()
	_lib = null


static func cloth() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/rider.gdshader")
	return m


## Colores: el mono, los de la ropa de tu personaje; el casco, los de la moto
static func dye(m: ShaderMaterial, look: Dictionary, wear: Dictionary) -> void:
	var p := Look.paint_of(look)
	var c: Color = p[0]
	m.set_shader_parameter("shell", c)
	m.set_shader_parameter("band", Color(0.92, 0.92, 0.90) if c.get_luminance() < 0.42 else Color(0.08, 0.08, 0.09))
	var a: Color = Avatar.TOPS[int(wear.get("top", 3))]
	var b: Color = Avatar.TOPS[int(wear.get("acc", 1))]
	m.set_shader_parameter("suit", a)
	m.set_shader_parameter("trim", b)


func setup(v: BikeVisual) -> void:
	bike = v
	spec = v.body.spec
	var d: Dictionary = spec.vis
	base = d.lean
	seat = Vector2(d.seat[0], d.seat[1])
	grip = Vector3(d.grip[0], d.grip[1], d.grip[2])
	peg = Vector3(d.peg[0], d.peg[1], d.peg[2])
	match String(spec.category):
		"Moto superdeportiva", "Moto de carreras": hang = 1.0
		"Moto naked", "Moto eléctrica": hang = 0.65
		"Moto de campo": hang = -0.55
		"Supermoto": hang = -0.25
		"Scooter", "Moto custom": hang = 0.08
		_: hang = 0.28
	if _lib == null: _lib = (load("res://assets/car/moto/piloto.glb") as PackedScene).instantiate()
	skel = (_lib.find_child("Skeleton3D", true, false) as Skeleton3D).duplicate()
	add_child(skel)
	body = skel.get_child(0)
	body.custom_aabb = AABB(Vector3(-1.2, -1.3, -1.3), Vector3(2.4, 2.8, 2.6))
	mat = cloth()
	mat_h = cloth()
	mat_h.set_shader_parameter("head", Vector4(0, 0, 0, 1e6))      # todo él es casco
	body.material_override = mat
	helm = (_lib.find_child("Casco_" + String(d.get("helmet", "integral")), true, false) as MeshInstance3D).duplicate()
	helm.material_override = mat_h
	add_child(helm)
	for i in skel.get_bone_count(): _b[skel.get_bone_name(i)] = i
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	pose(1.0)


func set_look(look: Dictionary, wear: Dictionary) -> void:
	for m in [mat, mat_h]: dye(m, look, wear)


## Desde sus ojos no se ve el casco
func set_inside(v: bool) -> void:
	helm.visible = not v
	mat.set_shader_parameter("inside", v)


func meshes() -> Array: return [body, helm]


static func tilt(a: float, roll := 0.0) -> Vector3: return Vector3(0, cos(a), -sin(a)).rotated(BACK, roll)


static func frame(y: Vector3, pole: Vector3) -> Basis:
	y = y.normalized()
	var z := (pole - y * pole.dot(y)).normalized()
	return Basis(y.cross(z), y, z)


## Codo o rodilla: dónde queda y hacia dónde apunta
static func ik(a: Vector3, c: Vector3, l1: float, l2: float, pole: Vector3) -> Array:
	var d := c - a
	var l := clampf(d.length(), absf(l1 - l2) + 0.02, (l1 + l2) * 0.999)
	var u := d.normalized()
	var b := (pole - u * pole.dot(u)).normalized()
	var x := (l1 * l1 - l2 * l2 + l * l) / (2.0 * l)
	return [a + u * x + b * sqrt(maxf(l1 * l1 - x * x, 0.0)), b]


func _bone(n: String, p: Vector3, b: Basis) -> void:
	var i: int = _b[n]
	skel.set_bone_pose_position(i, p)
	skel.set_bone_pose_rotation(i, b.get_rotation_quaternion())


func _limb(up: String, low: String, end: String, a: Vector3, c: Vector3, l1: float, l2: float, pole: Vector3, tip: Basis) -> void:
	var q := ik(a, c, l1, l2, pole)
	_bone(up, a, frame(q[0] - a, q[1]))
	var e: Vector3 = q[0]
	var w := e + (c - e).normalized() * l2      # si no llega, la mano se queda donde alcanza el brazo
	_bone(low, e, frame(c - e, q[1]))
	_bone(end, w, tip)


## Coloca el cuerpo entero. dt manda en lo que tarda en cambiar de postura.
func pose(dt: float) -> void:
	if fallen:
		_tumble(dt)
		return
	var b := bike.body
	var v := maxf(b.speed, 0.0)
	var lean := bike.lean
	side = lerpf(side, clampf(lean / 0.80, -1.0, 1.0), 1.0 - exp(-dt * 7.0))
	tuck = move_toward(tuck, 1.0 if v > 30.0 and absf(lean) < 0.22 and b.throttle_eff > 0.5 and bike.pitch < 0.12 and base > 5.0 else 0.0, dt * 2.5)
	foot = move_toward(foot, 1.0 if v < 1.3 and absf(b.speed) < 1.6 and not bike.parked else 0.0, dt * 4.0)
	_brake = lerpf(_brake, clampf(-b.g_long, 0.0, 1.1), 1.0 - exp(-dt * 8.0))
	_steer = lerpf(_steer, bike.steer, 1.0 - exp(-dt * 25.0))
	_bump = lerpf(_bump, bike.squat, 1.0 - exp(-dt * 14.0))
	var in_ := absf(side)
	var s := signf(side) if in_ > 0.001 else 1.0
	var roll := -side * (0.24 * hang + (0.10 if hang > 0.0 else 0.0))
	var pel := Vector3(side * 0.105 * hang, seat.x + 0.098 - in_ * 0.018 * absf(hang) - _bump * 0.35, seat.y - _brake * 0.035 + tuck * (0.055 + 0.05 * clampf((base - 30.0) / 15.0, 0.0, 1.0)))
	var ft := smoothstep(0.0, 1.0, foot)
	# El pie izquierdo al suelo: en las motos altas el cuerpo se va hacia ese lado hasta que llega
	var drop := 0.115
	var gx := -0.335
	var gnd := Vector3(gx, gx * tan(clampf(lean, -0.3, 0.3)) + drop, seat.y - 0.09)
	if ft > 0.0:
		for i in 8:
			var hip := pel + Vector3(-0.092, 0, 0)
			if hip.distance_to(gnd) < (TH + SH) * 0.985: break
			pel += Vector3(-0.014, -0.006, 0) * ft
	var lean_t := deg_to_rad(base + tuck * clampf(72.0 - base, 0.0, 28.0) + in_ * maxf(0.0, hang) * 8.0 - _brake * 4.0 - ft * 5.0)
	var fork := bike.fork_basis(_steer)
	var hx := bike.fork_at
	var hands := [Vector3.ZERO, Vector3.ZERO]
	var tips := [Vector3.ZERO, Vector3.ZERO]
	for i in 2:
		var x := 1.0 if i == 0 else -1.0
		tips[i] = fork * Vector3(-0.10 * x, -0.30, -1.0).normalized()
		hands[i] = hx + fork * (grip * Vector3(x, 1, 1) - hx) - tips[i] * 0.062
	var w := Vector3.ZERO
	var c := Vector3.UP
	var cb := Basis()
	var yaw := side * 0.16 * maxf(0.0, hang) - _steer * 0.4
	for i in 20:      # el tronco se acerca o se aleja hasta que los brazos quedan flexionados
		w = pel + tilt(lean_t * 0.55, roll * 0.6) * PEL
		c = tilt(lean_t * 1.15, roll)
		cb = frame(c, BACK.rotated(Vector3.UP, -yaw))
		var far := 0.0
		var close := 9.0
		for k in 2:
			var l: float = (w + c * CHE + cb.x * SHO * (1.0 if k == 0 else -1.0)).distance_to(hands[k])
			far = maxf(far, l)
			close = minf(close, l)
		if far > 0.520: lean_t += 0.022
		elif close < lerpf(0.340, 0.215, tuck): lean_t -= 0.022
		else: break
	var pb := frame(tilt(lean_t * 0.55, roll * 0.6), BACK)
	_bone("Pelvis", pel, pb)
	_bone("Chest", w, cb)
	# La cabeza busca el horizonte y mira hacia donde gira la curva
	var hy := side * 0.42 - _steer * 0.5
	var up := tilt(clampf(lean_t * 0.35, -0.07, 0.45) - tuck * 0.10, lean * 0.55)
	var hb := frame(up, BACK.rotated(Vector3.UP, -hy))
	var hp := w + c * 0.365
	_bone("Head", hp, hb)
	head = Transform3D(hb, hp)
	helm.transform = head
	var cross := maxf(0.0, -hang) * 1.6
	for i in 2:
		var n := "R" if i == 0 else "L"
		var x := 1.0 if i == 0 else -1.0
		var sh := w + c * CHE + cb.x * SHO * x
		_limb("UpArm" + n, "LoArm" + n, "Hand" + n, sh, hands[i], UP, LO, Vector3(x * (0.75 + cross * 0.5), -0.45 + cross * 0.9, 0.5), frame(tips[i], Vector3.UP))
		var hip := pel + pb.x * 0.092 * x
		var k := (peg + Vector3(-0.035, 0.075, 0.055)) * Vector3(x, 1, 1)
		var toe := Vector3(x * 0.10, -0.28, -1.0)
		var out := in_ * maxf(0.0, hang) if x == s else 0.0      # la rodilla de dentro
		var pole := Vector3(x * (0.22 + out * 1.55 + cross * 0.1), 0.5, -1.0 + out * 0.25)
		if x == s and hang < 0.0 and base > 0.0 and in_ > 0.35:      # en el campo, la pierna de dentro va suelta por delante
			var o := smoothstep(0.35, 0.8, in_)
			k = k.lerp(Vector3(x * 0.42, 0.30 + 0.42 * tan(absf(lean)) * 0.55, -0.42), o)
			toe = toe.lerp(Vector3(x * 0.35, 0.10, -1.0), o)
		if x < 0.0 and ft > 0.0:
			k = k.lerp(gnd, ft) + Vector3(-0.10, 0.02, 0) * sin(ft * PI)
			toe = toe.lerp(Vector3(-0.18, -0.06, -1.0), ft)
			pole = pole.lerp(Vector3(-0.45, 0.25, -1.0), ft)
		if out > 0.0:      # la rodilla roza el asfalto, pero no lo atraviesa
			for t in 7:
				var kn: Vector3 = ik(hip, k, TH, SH, pole)[0]
				if kn.y * cos(lean) - absf(kn.x) * sin(absf(lean)) + 0.09 * (1.0 - cos(lean)) > 0.085: break
				pole = pole.lerp(Vector3(x * 0.15, 0.9, -0.9), 0.22)
		_limb("Thigh" + n, "Shin" + n, "Foot" + n, hip, k, TH, SH, pole, frame(toe, Vector3.UP))


## Los ojos, para la vista en primera persona: lo justo hacia atrás para que el cuadro quede a la vista
func eye() -> Vector3:
	var e := head * Vector3(0, 0.12, -0.10)
	var d: Array = spec.vis.dash
	var z := float(d[2]) + (e.y - float(d[1])) / 0.70
	return Vector3(e.x, e.y, clampf(z, e.z, e.z + 0.26))


## Cuánto baja la vista, en grados, para que asomen las manos en el manillar sin dejar de ver lejos
func gaze() -> float:
	var e := eye()
	var g := (e.y - grip.y) / maxf(0.15, Vector2(grip.x, grip.z - e.z).length())
	return -clampf(rad_to_deg(atan(g)) - 26.0, 8.0, 15.0)


## Sale por encima de la moto con la velocidad que llevaba
func throw(v: Vector3) -> void:
	if fallen: return
	fallen = true
	var xf := bike.body.global_transform
	_p = xf * Vector3(0, seat.x + 0.25, seat.y)
	_v = v * 0.96 + Vector3(0, 1.4 + v.length() * 0.03, 0)
	_r = xf.basis.orthonormalized()
	var h := Vector3(v.x, 0, v.z)
	_w = (Vector3.UP.cross(h.normalized()) if h.length() > 0.5 else xf.basis.x) * clampf(1.5 + h.length() * 0.22, 1.5, 6.5) + Vector3(randf_range(-1, 1), randf_range(-1.5, 1.5), randf_range(-1, 1))
	_t = 0.0
	_rest = 0.0
	top_level = true
	set_inside(false)


func get_up() -> void:
	fallen = false
	top_level = false
	transform = Transform3D()
	side = 0.0
	tuck = 0.0
	foot = 1.0


func _tumble(dt: float) -> void:
	_t += dt
	var world := bike.body.get_world_3d()
	var space := world.direct_space_state if world else null
	_v.y -= 9.81 * dt
	var h := Vector3(_v.x, 0, _v.z)
	if space:
		if h.length() > 0.8:
			var q := PhysicsRayQueryParameters3D.create(_p, _p + h * dt + h.normalized() * 0.32, 1)
			var wall := space.intersect_ray(q)
			if not wall.is_empty() and absf(wall.normal.y) < 0.6:      # contra el muro se queda sin casi toda la velocidad
				_v = _v.bounce(wall.normal) * 0.22
				_w *= 0.4
				h = Vector3(_v.x, 0, _v.z)
		var f := space.intersect_ray(PhysicsRayQueryParameters3D.create(_p + Vector3(0, 0.6, 0), _p + Vector3(0, -1.5, 0), 1))
		_floor = f.position.y if not f.is_empty() else -INF
	_p += _v * dt
	var lie := 0.17 + 0.17 * (1.0 - _rest) + 0.08 * absf(sin(_t * 5.0)) * clampf(h.length() / 8.0, 0.0, 1.0)
	var on := _p.y < _floor + lie
	if on:
		_p.y = _floor + lie
		if _v.y < 0.0: _v.y = -_v.y * 0.22 if _v.y < -2.0 else 0.0
		h = h.move_toward(Vector3.ZERO, 6.2 * dt)
		_v = Vector3(h.x, _v.y, h.z)
	var wl := _w.length()
	if wl > 0.01: _r = (Basis(_w / wl, wl * dt) * _r).orthonormalized()
	if on:
		_w *= exp(-dt * (0.9 if h.length() > 5.0 else 3.2))
		if h.length() < 8.0:      # acaba tendido, boca arriba o boca abajo
			_rest = minf(1.0, _rest + dt * 1.7)
			var y := Vector3(_r.y.x, 0, _r.y.z)
			if y.length() > 0.05:
				var up := Vector3.UP * (signf(_r.z.y) if absf(_r.z.y) > 0.02 else 1.0)
				_r = Basis(_r.get_rotation_quaternion().slerp(Basis(y.normalized().cross(up), y.normalized(), up).orthonormalized().get_rotation_quaternion(), 1.0 - exp(-dt * 7.0)))
	global_transform = Transform3D(_r, _p)
	# Encogido mientras rueda, estirado al parar
	var o := lerpf(0.35, 1.0, _rest)
	var j := sin(_t * 9.0) * (1.0 - _rest)
	_bone("Pelvis", Vector3(0, -0.12, 0), Basis())
	var c := tilt(0.35 * (1.0 - o))
	var w := Vector3(0, 0.03, 0)
	_bone("Chest", w, frame(c, BACK))
	head = Transform3D(frame(tilt(0.45 * (1.0 - o), 0.18 * o), BACK), w + c * 0.365)
	_bone("Head", head.origin, head.basis)
	helm.transform = head
	for i in 2:
		var n := "R" if i == 0 else "L"
		var x := 1.0 if i == 0 else -1.0
		var sh := w + c * CHE + Vector3(SHO * x, 0, 0)
		var hand := sh + Vector3(x * lerpf(0.12, 0.36, o), lerpf(-0.10, -0.30 if x > 0.0 else 0.26, o) + j * 0.08 * x, lerpf(-0.36, -0.03, o))
		_limb("UpArm" + n, "LoArm" + n, "Hand" + n, sh, hand, UP, LO, Vector3(x, -0.3, 0.4), frame(hand - sh, BACK))
		var hip := Vector3(0.092 * x, -0.12, 0)
		var ank := hip + Vector3(x * lerpf(0.08, 0.17, o), lerpf(-0.42, -0.74 if x > 0.0 else -0.62, o), lerpf(-0.22, -0.02, o) + j * 0.10 * x)
		_limb("Thigh" + n, "Shin" + n, "Foot" + n, hip, ank, TH, SH, Vector3(x * 0.6, 0.2, -1), frame(Vector3(x * 0.4, -0.5, -0.8), Vector3.UP))


var _floor := -INF
