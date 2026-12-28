class_name TrafficCar
extends RigidBody3D
## Coche del tráfico. Mientras circula sigue un recorrido calculado por carriles; si alguien lo golpea pasa a ser un cuerpo
## suelto con su masa real y se queda donde acabe.
const LAYER := 8
var spec: VehicleSpec
var view: CarLite
var net: RoadNet
var half_len := 2.2
var half_wid := 0.9
## Recorrido por delante: puntos, avance acumulado y velocidad prudente en cada uno
var pts := PackedVector3Array()
var cum := PackedFloat32Array()
var vm := PackedFloat32Array()
var stops: Array = []            ## [avance, tipo 0 semáforo / 1 ceda el paso, nudo, eje, giro a la izquierda]
var s := 0.0
var v := 0.0
var acc := 0.0
var temper := 1.0                ## cuánto se acerca al límite
var driving := true
var crashed := 0.0               ## segundos desde el golpe
var stuck := 0.0
var braking := false
var waiting := false             ## parado por un semáforo, un ceda el paso o un coche
var by_player := false
var shy := 0.0                   ## metros que se arrima al borde para dejar pasar una carrera
var shy_to := 0.0
var polite := 0.0            ## segundos que le queda de hacerse a un lado porque le han pitado
var reply := -1.0            ## y cuándo contesta, si es de los que contestan
var tail: Array = []             ## [tramo, sentido, carril] con el que acaba el recorrido
var tag := 0                     ## turno de decisión
var ended := false
var patrol := false             ## coche de policía de servicio
var _k := 0
var _roll := 0.0
var _near := false
var _pose := Transform3D()
var _flash := 0.0


func setup(sp: VehicleSpec, look: Dictionary, n: RoadNet) -> void:
	spec = sp
	net = n
	set_meta("look", look)
	view = CarLite.new()
	add_child(view)
	var r := sp.wheel_radius
	view.setup(sp, look, [Vector3(-sp.track_half, r, sp.front_z), Vector3(sp.track_half, r, sp.front_z), Vector3(-sp.track_half, r, sp.rear_z), Vector3(sp.track_half, r, sp.rear_z)])
	half_len = sp.dimensions.z * 0.5
	half_wid = sp.dimensions.x * 0.5
	mass = sp.mass + 90.0
	var b := BoxShape3D.new()
	b.size = Vector3(sp.dimensions.x * 0.95, sp.dimensions.y * 0.72, sp.dimensions.z * 0.96)
	var cs := CollisionShape3D.new()
	cs.shape = b
	cs.position = Vector3(0, b.size.y * 0.5 + 0.04, (float(sp.vis.z_front) + float(sp.vis.z_rear)) * 0.5)
	add_child(cs)
	center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, 0.45, 0)
	var pm := PhysicsMaterial.new()
	pm.friction = 0.62
	pm.bounce = 0.12
	physics_material_override = pm
	collision_layer = LAYER
	collision_mask = 0
	contact_monitor = true
	max_contacts_reported = 4
	linear_damp_mode = DAMP_MODE_REPLACE
	angular_damp_mode = DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp = 0.0
	custom_integrator = true
	can_sleep = false


# --- Recorrido -----------------------------------------------------------------------------------------------------------
func begin(e: RoadNet.Edge, dir: int, lane: int, at: float) -> void:
	tail = [e, dir, lane]
	var to := _exit_of(e, dir)
	_append(net.lane_points(e, dir, e.lanes[lane], at, to), e)
	_mark_stop(e, dir)
	s = 0.0
	v = minf(vm[0], e.limit) * 0.9
	_pose = pose_at(s)


## Avance donde termina el carril: la línea de detención o la entrada de la glorieta
func _exit_of(e: RoadNet.Edge, dir: int) -> float:
	var cut := maxf(e.ib if dir > 0 else e.ia, 0.0)
	cut = cut + 1.0 if cut > 0.0 else 8.0
	return e.length - cut if dir > 0 else cut


func _entry_of(e: RoadNet.Edge, dir: int) -> float:
	var cut := maxf(e.ia if dir > 0 else e.ib, 0.0)
	cut = cut + 1.0 if cut > 0.0 else 8.0
	return cut if dir > 0 else e.length - cut


func _end_node(e: RoadNet.Edge, dir: int) -> String:
	return e.b if dir > 0 else e.a


func _mark_stop(e: RoadNet.Edge, dir: int) -> void:
	var n := _end_node(e, dir)
	if n.begins_with("c"):
		var d := pts[-1] - pts[-2]
		stops.append([cum[-1] - 4.6, 0, n, 0 if absf(d.x) > absf(d.z) else 1, false])      # se detiene antes del paso de peatones
	elif net.meta.round.has(n): stops.append([cum[-1] - 2.0, 1, n, 0, false])


func _append(p: PackedVector3Array, e: RoadNet.Edge, fixed := 0.0) -> void:
	var at := cum[-1] if cum.size() > 0 else 0.0
	var first := maxi(cum.size() - 1, 0)
	for i in p.size():
		if pts.size() > 0:
			var d := p[i].distance_to(pts[-1])
			if d < 0.3: continue
			at += d
		pts.append(p[i])
		cum.append(at)
		vm.append(fixed)
	if fixed == 0.0:      # velocidad del tramo: límite y curvas
		for i in range(first, pts.size()):
			var q := minf(e.limit, 30.0)
			if i > 0 and i < pts.size() - 1:
				var a := pts[i] - pts[i - 1]
				var b := pts[i + 1] - pts[i]
				var k := absf(Vector2(a.x, a.z).angle_to(Vector2(b.x, b.z))) / maxf(1.0, (a.length() + b.length()) * 0.5)
				q = minf(q, sqrt(2.8 / maxf(k, 1e-4)))
			vm[i] = q if vm[i] == 0.0 else minf(q, vm[i])
	for i in range(pts.size() - 2, -1, -1):      # frenar con tiempo
		var q := sqrt(vm[i + 1] * vm[i + 1] + 3.6 * (cum[i + 1] - cum[i]))
		if vm[i] > q: vm[i] = q
		elif i < first - 1: break


## Añade el cruce y el tramo siguiente. Al llegar al final de una carretera sin salida marca «ended».
func extend(rng: RandomNumberGenerator) -> void:
	var e: RoadNet.Edge = tail[0]
	var node := _end_node(e, tail[1])
	var opts: Array = net.out[node].filter(func(q: Array) -> bool: return q[0] != e and not q[0].quiet and not q[0].lanes.is_empty())
	if opts.is_empty():
		ended = true
		return
	var d0 := (pts[-1] - pts[-2]).normalized()
	var p0 := pts[-1]
	var pick: Array = opts[rng.randi() % opts.size()]
	if node.begins_with("c") and rng.randf() < 0.45:      # en la ciudad lo más normal es seguir recto
		for q in opts:
			if (q[0].dir(_entry_of(q[0], q[1])) * q[1]).dot(d0) > 0.8: pick = q
	var e2: RoadNet.Edge = pick[0]
	var dir: int = pick[1]
	var lane := mini(int(tail[2]), e2.lanes.size() - 1) if e2.lanes.size() == e.lanes.size() else (e2.lanes.size() - 1 if rng.randf() < 0.75 else 0)
	var from := _entry_of(e2, dir)
	var next := net.lane_points(e2, dir, e2.lanes[lane], from, _exit_of(e2, dir))
	var p1 := next[0]
	var d1 := (next[1] - next[0]).normalized()
	if net.meta.round.has(node): _append(net.around(net.nodes[node], p0, d0, p1, d1), null, 8.2)
	else:
		var turn := Vector2(d0.x, d0.z).angle_to(Vector2(d1.x, d1.z))      # + derecha, - izquierda
		if stops.size() > 0: stops[-1][4] = turn < -0.5
		var r := p0.distance_to(p1) / maxf(0.05, 2.0 * sin(absf(turn) * 0.5))
		_append(RoadNet.curve(p0, d0, p1, d1), e2, clampf(sqrt(2.6 * r), 3.6, minf(e.limit, e2.limit)))
	tail = [e2, dir, lane]
	_append(next, e2)
	_mark_stop(e2, dir)


## Suelta los puntos ya recorridos
func trim() -> void:
	if _k < 12: return
	var c := _k - 3
	pts = pts.slice(c)
	cum = cum.slice(c)
	vm = vm.slice(c)
	_k -= c


func left() -> float:
	return cum[-1] - s


func at(d: float) -> Vector3:
	while _k > 0 and cum[_k] > d: _k -= 1
	while _k < pts.size() - 2 and cum[_k + 1] < d: _k += 1
	return pts[_k].lerp(pts[_k + 1], (d - cum[_k]) / maxf(cum[_k + 1] - cum[_k], 0.01))


func limit_at(d: float) -> float:
	var k := _k
	while k < pts.size() - 2 and cum[k + 1] < d: k += 1
	return lerpf(vm[k], vm[k + 1], clampf((d - cum[k]) / maxf(cum[k + 1] - cum[k], 0.01), 0.0, 1.0))


func pose_at(d: float) -> Transform3D:
	var r := at(d + spec.rear_z * -1.0)
	var f := at(d - spec.front_z)
	var z := (r - f).normalized()
	var x := Vector3.UP.cross(z).normalized()
	return Transform3D(Basis(x, z.cross(x), z), r.lerp(f, spec.rear_z / (spec.rear_z - spec.front_z)) + x * shy)


func forward() -> Vector3:
	return -global_basis.z


# --- Movimiento ----------------------------------------------------------------------------------------------------------
func set_near(n: bool) -> void:
	if n == _near and freeze != n: return
	_near = n
	if driving: freeze = not n


func advance(dt: float) -> void:
	v = maxf(0.0, v + acc * dt)
	s += v * dt
	shy = move_toward(shy, shy_to, dt * minf(1.1, v * 0.25))
	_pose = pose_at(s)
	_roll = fposmod(_roll - v * dt / spec.wheel_radius, TAU)
	if not _near: global_transform = _pose


func _integrate_forces(st: PhysicsDirectBodyState3D) -> void:
	if not driving:
		_knock(st)
		return
	for i in st.get_contact_count():
		var o := st.get_contact_collider_object(i)
		if o is VehicleBody or o is TrafficCar:
			crash(o is VehicleBody)
			_knock(st)
			return
	var h := st.step
	st.linear_velocity = (_pose.origin - st.transform.origin) / h
	if st.linear_velocity.length_squared() > 6400.0:      # recién aparecido: se coloca sin barrer el camino
		st.transform = _pose
		st.linear_velocity = forward() * v
	var q := (_pose.basis * st.transform.basis.inverse()).get_rotation_quaternion()
	st.angular_velocity = (q.get_axis() * q.get_angle() / h) if q.get_angle() > 1e-5 else Vector3.ZERO


var crash_vis: CrashVisual
var _knock_t := 0.0


## Golpe en la chapa de un coche del tráfico
func _knock(st: PhysicsDirectBodyState3D) -> void:
	_knock_t -= st.step
	if _knock_t > 0.0 or st.get_contact_count() == 0 or not CrashVisual.on(): return
	var sum := Vector3.ZERO
	var at := Vector3.ZERO
	var total := 0.0
	for i in st.get_contact_count():
		var j := st.get_contact_impulse(i)
		var k := j.length()
		sum += j
		total += k
		at += to_local(st.get_contact_local_position(i)) * k
	var dv := total / mass
	if dv < 0.9: return
	at /= total
	_knock_t = 0.15
	var push := (sum * global_basis).normalized() if sum.length_squared() > 0.01 else -at.normalized()
	if push.y > 0.75 and at.y < 0.45: return
	dent.call_deferred(Crash.make(at, push, 0.2, dv, v * 0.3))


func dent(h: Array) -> void:
	if crash_vis == null: crash_vis = CrashVisual.light(self, spec, view, Look.of(get_meta("look", {})))
	crash_vis.strike(h)


## Deja de conducir: a partir de aquí manda la física
func crash(player: bool) -> void:
	if not driving: return
	driving = false
	by_player = player
	freeze = false
	custom_integrator = false
	collision_mask = 1 | 2 | 4 | LAYER
	linear_damp = 0.25
	angular_damp = 0.9
	acc = 0.0


## Ruedas y luces
func dress(dt: float, night: float) -> void:
	if driving:
		var d := at(minf(s + 5.0, cum[-1])) - _pose.origin
		at(s)
		var steer := clampf(atan2(d.dot(-_pose.basis.x), d.dot(-_pose.basis.z)) * 0.9, -0.55, 0.55) if d.length_squared() > 1.0 else 0.0
		for i in 4: view.pose_wheel(i, spec.wheel_radius, steer if i < 2 else 0.0, _roll)
		view.set_lights(night, 1.0 if braking else 0.0)
	else:
		_flash = fposmod(_flash + dt, 0.8)
		var on := 1.0 if _flash < 0.4 else 0.0
		view.set_lights(maxf(night * 0.6, on * 0.6), on)
