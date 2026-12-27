class_name PoliceUnit
extends RefCounted
## Un coche de policía en una persecución. Conduce un coche de verdad con volante, gas y freno: sigue tu rastro si te ve, llega por carretera si no,
## y de cerca te adelanta para frenarte, te empuja por la aleta o te encajona, según lo seria que se haya puesto la cosa.
enum { TRAIL, ROAD, AIM, REVERSE }
var car: Car
var boss: Police
var kit: PoliceKit
var siren: AudioStreamPlayer3D
var ix := 0
var sees := false
var dist := 1e9
var mode := ROAD
var gone := 0.0              ## segundos sin que lo vea la cámara
var leaving := false
var hits := 0
var goal := Vector3.INF      ## adonde va cuando no te sigue
var _path := PackedVector3Array()
var _k := 0
var _plan := 0.0
var _route_t := 0.0
var _to := Vector3.ZERO      ## destino para el que se calculó la ruta
var _by := TRAIL             ## de qué es el recorrido guardado
var _want := 0.0
var _aim := Vector3.ZERO
var _side := 0.0
var _side_to := 0.0
var _stuck := 0.0
var _back := 0.0
var _jam := 0.0


func setup(b: Police, id: String, n: int, tune: Dictionary) -> void:
	boss = b
	ix = n
	car = Car.create(id, PoliceKit.look(n), false, "Policía", tune)
	car.damage_enabled = false
	car.wear_enabled = false
	car.steer_assist = 0.0
	car.auto_gears = true
	car.abs_on = true
	car.tc_level = 1.0
	car.esc_on = true
	car.collision_mask |= TrafficCar.LAYER
	PoliceKit.paint([car.visual.paint_mat, car.visual.far.mat if car.visual.far else null])
	kit = PoliceKit.fit(car, car.spec, int(Settings.gfx("lamps")) > 4)
	siren = AudioStreamPlayer3D.new()
	siren.bus = "Efectos"
	siren.unit_size = 11.0
	siren.max_distance = 420.0
	siren.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP
	car.add_child(siren)
	car.collided.connect(func(_dv: float, _p: Vector3) -> void: hits += 1)


func place(xf: Transform3D, v: float) -> void:
	car.place(xf, v)
	_path = PackedVector3Array()
	_plan = 0.0
	_route_t = 0.0
	_stuck = 0.0
	_back = 0.0
	_jam = 0.0
	_side = 0.0
	gone = 0.0


func lights(v: bool) -> void:
	kit.set_on(v)
	if not v: siren.stop()


## Sonido de la sirena: cada unidad, el suyo
func wail(kind: int) -> void:
	var s: AudioStream = boss.sirens[kind % boss.sirens.size()]
	if siren.stream == s and siren.playing: return
	siren.stream = s
	siren.pitch_scale = 0.97 + 0.02 * (ix % 4)
	siren.volume_db = 3.0
	siren.play(randf() * s.get_length())


func tick(dt: float) -> void:
	_plan -= dt
	_route_t -= dt
	if _plan <= 0.0:
		_plan = 0.11 + 0.01 * (ix % 3)
		_think()
	_drive(dt)


# --- Decidir ---------------------------------------------------------------------------------------------------------------
func _think() -> void:
	var p := car.global_position
	var t := boss.player
	var v := maxf(car.speed, 0.0)
	dist = p.distance_to(t.global_position)
	var l := car.global_transform.affine_inverse() * t.global_position
	if not leaving and l.z > 7.0 and absf(l.x) < 7.0 and dist < 140.0 and t.speed < 9.0 and _walled(p):      # se ha pasado de largo y en la autovía no se puede dar la vuelta
		mode = REVERSE
		_path = PackedVector3Array()
		_by = TRAIL
		_aim = t.global_position
		_want = -clampf((dist - 6.5) * 0.6, 0.0, 12.0)
		return
	if leaving or (boss.phase == Police.SEARCH and not sees):
		_by_road(goal, v)
		if leaving: _want = minf(_want, 16.0)
	elif sees and dist >= 26.0 and t.speed > 9.0 and t.linear_velocity.normalized().dot((p - t.global_position) / dist) > 0.75:      # vienes hacia él: te espera rodando delante
		_by_road(p + t.linear_velocity.normalized() * 140.0, v)
		_want = minf(_want, t.speed * (0.75 if dist > 90.0 else 0.6))
	elif sees and dist < 26.0 and absf(p.y - t.global_position.y) < 4.0: _close_in(p, t, v)
	else:
		var i := boss.crumb_near(p, 11.0)
		if i >= 0:
			mode = TRAIL
			_by = TRAIL
			_path = boss.crumbs.slice(i)
			_path.append(t.global_position)
			_k = 0
			_want = _pace(v)
			if dist < 70.0: _want = minf(_want, maxf(t.speed, 0.0) + 3.0 + (dist - 12.0) * 0.42)
			_aim = _ahead_on(v)
		else: _by_road(t.global_position + t.linear_velocity * 1.2, v)
	_dodge(p, v)


func _walled(p: Vector3) -> bool:
	var h := boss.net.locate(p, 30.0)
	return not h.is_empty() and h[0].type == RoadNet.HIGHWAY


func _by_road(to: Vector3, v: float) -> void:
	mode = ROAD
	if to == Vector3.INF:
		_want = 0.0
		return
	var p := car.global_position
	# la ruta se rehace cuando el destino se ha ido lejos o ya se acaba: si no, cambia de idea en cada cruce
	if _by != ROAD or _path.size() < 2 or (_route_t <= 0.0 and (_to.distance_to(to) > minf(90.0, p.distance_to(to) * 0.4) or _k > _path.size() - 5)) or _path[_k].distance_to(p) > 45.0:
		_route_t = 1.5 + 0.2 * ix
		_to = to
		_path = boss.net.trace(boss.net.route(p, to, -car.global_basis.z if absf(car.speed) > 3.0 or _by != ROAD else Vector3.ZERO, 22.0), 8.0)
		if _path.is_empty(): _path = PackedVector3Array([p, to])
		_k = 0
	_by = ROAD
	while _k < _path.size() - 2 and _path[_k + 1].distance_squared_to(p) < _path[_k].distance_squared_to(p): _k += 1
	_want = _pace(v)
	_aim = _ahead_on(v)
	# por su carril, no por la raya
	var j := mini(_k + 1, _path.size() - 1)
	var d := _path[j] - _path[maxi(j - 1, 0)]
	d.y = 0.0
	if d.length_squared() > 0.1 and p.distance_to(to) > 30.0: _aim += d.normalized().cross(Vector3.UP) * 1.7


## A menos de treinta metros y viéndote
func _close_in(p: Vector3, t: VehicleBody, v: float) -> void:
	mode = AIM
	_by = TRAIL
	_path = PackedVector3Array()
	var tv := t.linear_velocity.length()
	var l := t.global_transform.affine_inverse() * p      # dónde está respecto a ti: +z, detrás
	var off := Vector3.ZERO
	var level := boss.level()
	if tv < 8.0:      # casi parado: cada uno ocupa un lado para que no salgas
		var spots := [Vector3(0, 0, 6.2), Vector3(0, 0, -6.0), Vector3(-2.7, 0, -1.0), Vector3(2.7, 0, -1.0), Vector3(-2.8, 0, 5.0)]
		if level < 2 and boss.phase == Police.STOP: spots[0].z = 8.0
		off = spots[ix % spots.size()]
		_aim = t.global_transform * off
		var d := p.distance_to(_aim)
		_want = clampf(d * 0.7, 0.0, 10.0) if d > 2.2 else 0.0
		return
	var lead := t.linear_velocity * clampf(0.28 + dist * 0.012, 0.0, 0.6)
	if level <= 1:      # solo sirena y espejo
		_aim = t.global_position + lead
		_want = tv + (dist - 11.0) * 0.55
	elif level == 2 or ix % 3 == 1:      # se pone delante y frena
		var s := 1.0 if l.x >= 0.0 else -1.0
		if l.z < -4.5:
			off = Vector3(0, 0, -14.0)
			_want = tv * (0.62 if level < 4 else 0.45)
		else:
			off = Vector3(2.5 * s, 0, -9.0)
			_want = tv + 7.0
		_aim = t.global_transform * off + lead
	else:      # empujón en la aleta trasera
		var s2 := (1.0 if l.x >= 0.0 else -1.0) if absf(l.x) > 0.4 else (1.0 if ix % 2 == 0 else -1.0)
		off = Vector3(0.75 * s2, 0, 1.0) if l.z < 7.5 else Vector3(1.5 * s2, 0, 3.5)
		_aim = t.global_transform * off + lead
		_want = tv + 4.0 + level + maxf(0.0, dist - 9.0) * 0.5


## Punto del recorrido al que apunta: más lejos cuanto más deprisa
func _ahead_on(v: float) -> Vector3:
	var need := 6.0 + v * 0.42
	var d := car.global_position.distance_to(_path[_k])
	var j := _k
	while j < _path.size() - 1 and d < need:
		d += _path[j].distance_to(_path[j + 1])
		j += 1
	return _path[j]


## Velocidad que admiten las curvas que vienen, frenando a tiempo
func _pace(v: float) -> float:
	var sp := car.spec
	var g := boss.grip * sp.mu_lat * (sp.grip_front + sp.grip_rear) * 0.5 * 9.81
	var out := 88.0
	var d := car.global_position.distance_to(_path[_k])
	var far := 30.0 + v * v / 11.0
	var i := maxi(_k, 1)
	while i < _path.size() - 1 and d < far:
		var a := _path[i] - _path[maxi(i - 2, 0)]
		var b := _path[mini(i + 2, _path.size() - 1)] - _path[i]
		var q := absf(Vector2(a.x, a.z).angle_to(Vector2(b.x, b.z))) / maxf(2.0, (a.length() + b.length()) * 0.5)
		q /= 1.0 + 3.5 * q
		var vc := sqrt(g * (0.78 + 0.03 * boss.level()) / maxf(q, 1e-4))
		out = minf(out, sqrt(vc * vc + 2.0 * g * 0.62 * maxf(0.0, d - 3.0)))
		d += _path[i].distance_to(_path[i + 1])
		i += 1
	return maxf(5.0, out)


## Rodea a los coches que haya en medio, y si no hay sitio frena
func _dodge(p: Vector3, v: float) -> void:
	var inv := car.global_transform.affine_inverse()
	var look := 9.0 + v * 1.5
	var best := look
	var bl := 0.0
	var bv := 0.0
	for o: Node3D in boss.obstacles(self):
		var to := o.global_position - p
		if to.length_squared() > look * look: continue
		var q := inv * o.global_position
		if q.z > -1.5 or absf(q.y) > 4.0: continue
		var line := (inv * _aim).x * clampf(-q.z / maxf(4.0, -(inv * _aim).z), 0.0, 1.0)
		if absf(q.x - line) < 2.25 and -q.z < best:
			best = -q.z
			bl = q.x - line
			bv = (o as RigidBody3D).linear_velocity.dot(-car.global_basis.z)
	if best < look and v - bv > 1.0:
		if absf(_side_to) < 0.1 or best > 30.0: _side_to = -2.9 * signf(bl if absf(bl) > 0.15 else (0.5 if ix % 2 else -0.5))
		if absf(bl - _side) < 2.0 and best < 7.0 + (v - bv) * 0.6: _want = minf(_want, maxf(3.0, bv + (best - 5.0) * 0.6))
	else: _side_to = 0.0


# --- Conducir --------------------------------------------------------------------------------------------------------------
func _drive(dt: float) -> void:
	var inp := car.input
	inp.analog_steer = true
	inp.handbrake = 0.0
	var v := car.speed
	_side = move_toward(_side, _side_to, dt * (2.0 + absf(v) * 0.16))
	var l := car.global_transform.affine_inverse() * _aim
	l.x += _side
	var a := atan2(l.x, -l.z)
	if mode == REVERSE:
		var sr := atan(2.0 * (car.spec.rear_z - car.spec.front_z) * l.x / maxf(9.0, l.x * l.x + l.z * l.z))
		inp.steer = clampf(sr / car.spec.steer_lock * 1.6, -1.0, 1.0) if v < -0.5 else 0.0
		inp.throttle = 0.0 if v > _want else clampf((_want - v) * 0.3, 0.0, 0.6)
		inp.brake = clampf((v - _want) * 0.4, 0.0, 1.0) if _want < -0.5 or v > 0.5 else 0.0
		inp.handbrake = 1.0 if _want > -0.5 and absf(v) < 1.0 else 0.0
		return
	# atascado: marcha atrás girando al revés, para salir encarado
	if _want > 2.5 and absf(v) < 1.2 and _back <= 0.0: _stuck += dt
	else: _stuck = maxf(0.0, _stuck - dt * 0.6)
	if _stuck > 1.1:
		_stuck = 0.0
		_back = 1.7
		_jam += 1.0
	if absf(v) > 8.0: _jam = maxf(0.0, _jam - dt * 0.2)
	if _back > 0.0:
		_back -= dt
		inp.throttle = 0.0
		inp.brake = 1.0
		inp.steer = clampf(-a * 1.5, -1.0, 1.0)
		return
	var want := _want
	if absf(a) > 1.1: want = minf(want, 7.5)      # lo tiene a la espalda: hay que dar la vuelta
	elif absf(a) > 0.45: want = minf(want, 17.0)
	var sp := car.spec
	var vf := maxf(v, 0.0)
	var k := 2.0 * sin(clampf(a, -1.5, 1.5)) / maxf(3.5, Vector2(l.x, l.z).length())
	var lim := 9.81 * boss.grip * 1.12 / maxf(vf * vf, 16.0)
	k = clampf(k, -lim, lim)
	var ang := atan((sp.rear_z - sp.front_z) * k) + 0.0016 * vf * vf * k
	var beta := atan2(car.linear_velocity.dot(car.global_basis.x), maxf(vf, 2.0))
	ang += signf(beta) * maxf(0.0, absf(beta) - 0.075) * 1.1
	inp.steer = clampf(ang / sp.steer_lock, -1.0, 1.0)
	if want < 0.3 and vf < 1.0:
		inp.throttle = 0.0
		inp.brake = 0.25 if vf > 0.25 else 0.0
		inp.handbrake = 1.0
		return
	inp.throttle = clampf((want - vf) * 0.45, 0.0, 1.0)
	inp.brake = clampf((vf - want - 0.6) * 0.3, 0.0, 1.0) if vf > 0.6 else 0.0


## Lleva demasiado tiempo sin poder salir de donde está
func jammed() -> bool: return _jam >= 2.0
