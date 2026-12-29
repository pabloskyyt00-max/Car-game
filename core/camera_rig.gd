class_name CameraRig
extends Node3D
## Cámaras de conducción: habitáculo, capó, persecución cercana y lejana, y realización de TV.
enum { COCKPIT, HOOD, CHASE, FAR, TV }
const NAMES := ["Habitáculo", "Capó", "Exterior", "Exterior lejana", "Cinematográfica"]
var mode := CHASE
var car: Car
var foot: OnFoot             ## a pie manda su cámara
var track: Track
var net: RoadNet             ## en el mundo abierto, en lugar del circuito
var cam: Camera3D
var _yaw := 0.0
var _pos := Vector3.ZERO
var _g := Vector3.ZERO
var _tv := Vector3.ZERO
var _tv_s := -1e9
var _shake := 0.0
var _roll := 0.0
var _ready_cam := false
var _fov := 62.0
var _look := Vector2.ZERO
var aim := Vector3.INF       ## desde arriba, el sitio donde hay que meterse: la cámara encuadra a los dos
var high := false            ## desde arriba, para maniobrar marcha atrás; el botón de cámara la quita


func _ready() -> void:
	cam = Camera3D.new()
	cam.near = 0.06
	cam.far = 9000.0
	add_child(cam)
	cam.make_current()
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func follow(c: Car, t: Track) -> void:
	car = c
	track = t
	_ready_cam = false
	if not c.has_meta("cam"):
		c.set_meta("cam", true)
		c.collided.connect(func(dv: float, _p: Vector3) -> void: _shake = minf(1.0, _shake + dv * 0.12))
	set_mode(int(Settings.data.camera))


## Salta de golpe a la nueva posición (tras recolocar el coche)
func follow_reset() -> void:
	_ready_cam = false
	_tv_s = -1e9


func set_mode(m: int) -> void:
	mode = posmod(m, NAMES.size())
	_ready_cam = false
	_tv_s = -1e9
	if car: car.visual.set_inside(mode == COCKPIT and not high)
	CarAudio.set_inside(mode == COCKPIT and not high)


## Desde lo alto, con el morro hacia arriba: se ve a la vez el coche y dónde se mete
func from_above(on: bool, at := Vector3.INF) -> void:
	high = on
	aim = at
	_g = Vector3.ZERO
	set_mode(mode)


func next() -> void:
	if high:
		from_above(false)
		return
	set_mode(mode + 1)
	Settings.data.camera = mode
	Settings.save_settings()


func is_inside() -> bool:
	return mode == COCKPIT and not high and not (foot and foot.on)


func _process(dt: float) -> void:
	if car == null: return
	dt = minf(dt, 0.1)
	if foot and foot.on:
		foot.view(cam, dt)
		return
	var xf := car.get_global_transform_interpolated()
	var b := xf.basis
	var v := car.linear_velocity
	var sp := v.length()
	var base: float = Settings.data.fov
	_shake = maxf(0.0, _shake - dt * 2.2)
	var rough := 0.0
	for w in car.wheels:
		if w.contact and (w.surface in [Surfaces.GRASS, Surfaces.GRAVEL, Surfaces.KERB] or Surfaces.loose(w.surface)): rough += 0.10 if Surfaces.loose(w.surface) else 0.25
	var sh := (_shake + rough * clampf(sp / 40.0, 0.0, 1.0) * 0.16 + pow(clampf(sp / 95.0, 0.0, 1.0), 2.0) * 0.03)
	var tm := Time.get_ticks_msec() * 0.001
	var jit := Vector3(sin(tm * 41.0) + sin(tm * 67.0), sin(tm * 53.0) + sin(tm * 79.0), 0.0) * 0.010 * sh
	var back := PlayerInput.look_back and mode != TV
	_look = _look.lerp(PlayerInput.look if mode != TV else Vector2.ZERO, 1.0 - exp(-dt * 9.0))
	var bike := car.visual as BikeVisual
	var view := mode if not high else -1
	if bike and bike.down and view in [COCKPIT, HOOD]: view = CHASE      # por los suelos se mira desde fuera
	match view:
		-1:
			var fw := -b.z
			fw.y = 0.0
			fw = fw.normalized()
			var to := xf.origin - fw * 5.0
			var up_m := 15.5
			if aim.is_finite():
				to = xf.origin.lerp(aim, 0.5)
				up_m = clampf(xf.origin.distance_to(aim) * 1.05 + 9.0, 15.5, 32.0)
				if Kit.big():      # abajo van los mandos táctiles: todo más pequeño y hacia arriba
					up_m *= 1.35
					to -= fw * up_m * 0.13
			_g.y = up_m if not _ready_cam else lerpf(_g.y, up_m, 1.0 - exp(-dt * 2.0))
			_pos = to if not _ready_cam else _pos.lerp(to, 1.0 - exp(-dt * 5.0))
			_yaw = atan2(-fw.x, -fw.z) if not _ready_cam else lerp_angle(_yaw, atan2(-fw.x, -fw.z), 1.0 - exp(-dt * 3.0))
			_ready_cam = true
			var up := Basis(Vector3.UP, _yaw) * Vector3.FORWARD
			cam.global_position = _pos + Vector3(0, _g.y, 0) - up * _g.y * 0.22
			cam.look_at(_pos, up)
			_fov = lerpf(_fov, 52.0, 0.2)
		COCKPIT, HOOD:
			# La cabeza del piloto se desplaza con la inercia.
			var g := Vector3(clampf(-car.g_lat, -1.6, 1.6) * 0.020, 0.0, clampf(car.g_long, -1.4, 1.4) * 0.022)
			_g = _g.lerp(g if mode == COCKPIT else g * 0.3, 1.0 - exp(-dt * 7.0))
			var p := (bike.eye() if bike else car.spec.cam_cockpit) if mode == COCKPIT else car.spec.cam_hood
			var look := car.steer_state * -0.16 if mode == COCKPIT else 0.0
			var dip := -3.0 if mode == COCKPIT else -2.0
			if bike:      # la cabeza se queda más derecha que la moto y mira hacia dentro de la curva
				b = b * Basis(Vector3.BACK, bike.lean * (0.42 if mode == COCKPIT else 0.25))
				look = -bike.lean * 0.20
				dip = bike.gaze() if mode == COCKPIT else -3.0
				_g.x = 0.0
			var bb := b * Basis(Vector3.UP, look - _look.x * 1.75 + (PI if back else 0.0)) * Basis(Vector3.RIGHT, deg_to_rad(dip) - _look.y * 0.45)
			if back: p = Vector3(0, 1.25, 1.0)
			cam.global_transform = Transform3D(bb.orthonormalized(), xf * (p + _g + jit))
			_fov = lerpf(_fov, base + 4.0 + clampf(sp / 90.0, 0.0, 1.0) * 5.0, 0.2)
		CHASE, FAR:
			var dist := car.spec.chase_dist * (1.45 if mode == FAR else 1.0)
			var hgt := car.spec.chase_height * (1.35 if mode == FAR else 1.0)
			var f := -b.z
			var dir := f
			if sp > 4.0 and car.speed > 0.0: dir = (f * 0.62 + v.normalized() * 0.38)
			var climb := asin(clampf(b.z.y, -1, 1))
			if bike:      # un caballito no levanta la cámara, y con la moto en el suelo se sigue mirando hacia donde resbala
				climb = clampf(-v.y / maxf(sp, 8.0), -0.4, 0.4)
				if bike.down: dir = v if sp > 3.0 else Vector3(-sin(_yaw), 0, -cos(_yaw))
			var yaw := atan2(-dir.x, -dir.z)
			if not _ready_cam:
				_yaw = yaw
				_pos.y = xf.origin.y
				_ready_cam = true
			_yaw = lerp_angle(_yaw, yaw, 1.0 - exp(-dt * 8.5))
			_pos.y = lerpf(_pos.y, xf.origin.y, 1.0 - exp(-dt * 14.0))
			var yy := _yaw - _look.x * 2.7 + (PI if back else 0.0)
			var stretch := dist + clampf(car.g_long, -1.2, 1.2) * 0.28 + sp * 0.006
			_g.x = lerpf(_g.x, stretch, 1.0 - exp(-dt * 6.0)) if _g.x > 1.0 else stretch
			var o := Vector3(sin(yy), 0, cos(yy)) * _g.x
			var tgt := Vector3(xf.origin.x, _pos.y, xf.origin.z) + Vector3(0, 0.98, 0)
			var cp := tgt + o + Vector3(0, hgt - 0.98 + sin(climb) * _g.x * 0.85, 0)
			cam.global_position = cp + b * jit * 1.6
			cam.look_at(tgt - o.normalized() * 1.8 + Vector3(0, 0.05, 0), Vector3.UP)
			if bike:
				_roll = lerpf(_roll, 0.0 if bike.down else bike.lean * 0.22, 1.0 - exp(-dt * 5.0))
				cam.rotate_object_local(Vector3.BACK, -_roll)
			_fov = lerpf(_fov, base + clampf(sp / 85.0, 0.0, 1.0) * 13.0, 1.0 - exp(-dt * 4.0))
		TV:
			# Cámaras fijas a pie de pista que se relevan según avanza el coche.
			if track == null: _roadside(sp, v)
			else: _trackside(sp)
			cam.global_position = _tv
			var t := xf.origin + Vector3(0, 0.55, 0) + v * 0.02
			if _tv.distance_squared_to(t) > 0.5: cam.look_at(t, Vector3.UP)
			_fov = lerpf(_fov, clampf(rad_to_deg(2.0 * atan(3.6 / maxf(4.0, _tv.distance_to(t)))), 9.0, 58.0), 0.12)
	cam.fov = clampf(_fov, 8.0, 100.0)
	cam.global_basis = cam.global_basis * Basis(Vector3(1, 0.4, 0.6).normalized(), sin(tm * 47.0) * 0.004 * sh)


func _trackside(sp: float) -> void:
	var s := car.track_s
	var ahead := fposmod(_tv_s - s + track.data.length * 0.5, track.data.length) - track.data.length * 0.5
	if ahead >= -75.0 and ahead <= 190.0: return
	_tv_s = fposmod(s + clampf(sp * 1.7, 28.0, 105.0), track.data.length)
	var k := track.data.sample(track.data.curv, _tv_s)
	var side := -1.0 if k > 0.0 else 1.0
	if absf(k) < 0.002: side = 1.0 if int(_tv_s / 90.0) % 2 == 0 else -1.0
	var lim := track.data.sample(track.data.lim_r if side > 0 else track.data.lim_l, _tv_s)
	var hw := track.data.sample(track.data.half_width, _tv_s)
	_tv = track.data.point(_tv_s, side * (hw + minf(lim - 0.8, 7.0))) + Vector3(0, 1.8 + 2.2 * float(int(_tv_s) % 3) / 2.0, 0)


## En el mundo abierto la cámara se planta al borde de la carretera por la que va el coche
func _roadside(sp: float, v: Vector3) -> void:
	var to := _tv - car.global_position
	if _tv_s > -1e8 and to.length() < 190.0 and to.dot(v) > -75.0 * maxf(sp, 0.1): return
	_tv_s = 0.0
	var h := net.locate(car.global_position, 60.0)
	if h.is_empty():
		_tv = car.global_position + car.global_basis * Vector3(7, 2.2, -clampf(sp * 1.7, 14.0, 90.0))
		return
	var e: RoadNet.Edge = h[0]
	var dir := signf(e.dir(h[1]).dot(-car.global_basis.z) + 0.001)
	var s := clampf(float(h[1]) + dir * clampf(sp * 1.7, 14.0, 105.0), 4.0, e.length - 4.0)
	_tv = e.side(s, dir * (e.hw + 1.2)) + Vector3(0, 1.5 + float(int(s) % 3), 0)
