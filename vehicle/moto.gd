class_name Moto
extends Car
## Moto: mismas ruedas, motor y frenos que un coche, pero se sostiene tumbando. El piloto lleva la moto a la inclinación
## que pide la curva y los neumáticos hacen el resto; si falta agarre, se va al suelo de verdad.
signal fell(kind: String)      ## "trazada" (se va la rueda), "golpe", "vuelco" (caballito o invertido de más)
signal remounted
signal stunt(m: float)          ## acaba un caballito: metros sobre la rueda de atrás

const RIDER := 78.0
const DOWN_MIN := 1.7
const DOWN_MAX := 5.0
var lean := 0.0              ## inclinación respecto a la vertical, positiva a la derecha
var lean_v := 0.0
var lean_to := 0.0           ## la que busca el piloto
var pitch := 0.0             ## positivo con la rueda delantera arriba
var down := false            ## en el suelo
var down_t := 0.0
var can_fall := true         ## con las caídas quitadas el piloto siempre la sujeta
var wheelie := 0.0           ## segundos seguidos sobre la rueda de atrás
var wheelie_m := 0.0         ## metros del caballito en curso
var stoppie := 0.0
var lat_ask := INF           ## aceleración lateral que pide la IA; INF: manda el volante
var fall_dir := 1.0
var ghostly := false        ## la mueve una repetición: aquí no se calcula nada
var foot := 1.0              ## 1: con el pie en el suelo
var tuck := 0.0              ## 1: tumbado tras la cúpula
var _head := Vector3.FORWARD
var _miss := 0.0
var _hard := 0.0
var _ctl := 0.0


func setup(s: VehicleSpec) -> void:
	super(s)
	inertia = Vector3(0.200, 0.185, 0.072) * s.mass * Vector3(pow((s.rear_z - s.front_z) / 1.42, 2.0), pow((s.rear_z - s.front_z) / 1.42, 2.0), 1.0)
	for w in wheels:
		w.side = -1.0 if w.idx % 2 == 0 else 1.0
		w.anchor = Vector3(0.0, radius(w.front) - w.preload_comp, s.front_z if w.front else s.rear_z)
	physics_material_override.friction = 0.42
	collided.connect(_bumped)


## Dos envolventes: la moto, estrecha para que pueda tumbar, y el cuerpo del piloto
static func hull(c: VehicleBody) -> void:
	var spec := c.spec
	var f: float = spec.vis.z_front
	var r: float = spec.vis.z_rear
	var h := spec.dimensions.y
	var grip: Array = spec.vis.get("grip", [0.34, h * 0.8, -0.35])
	var seat: Array = spec.vis.get("seat", [0.8, 0.2])
	var low := maxf(0.24, spec.wheel_radius * 0.75)
	for pts in [
		[Vector3(0.05, spec.radius_f * 0.75, f + 0.02), Vector3(0.05, spec.wheel_radius * 0.75, r - 0.02), Vector3(0.13, low, -0.25), Vector3(0.13, low, 0.30), Vector3(0.14, float(seat[0]) - 0.04, float(seat[1])), Vector3(0.08, float(seat[0]) - 0.02, r - 0.12),
		 Vector3(float(grip[0]) + 0.06, float(grip[1]), float(grip[2])), Vector3(0.10, h * 0.86, f + 0.30), Vector3(0.06, spec.radius_f * 1.9, f + 0.10)],
		[Vector3(0.17, float(seat[0]) + 0.05, float(seat[1]) + 0.10), Vector3(0.20, float(seat[0]) + 0.35, float(seat[1]) - 0.20), Vector3(0.12, float(seat[0]) + 0.68, float(seat[1]) - 0.22), Vector3(0.18, float(seat[0]) + 0.05, float(seat[1]) - 0.25)],
	]:
		var all := PackedVector3Array()
		for p: Vector3 in pts:
			all.append(p)
			all.append(Vector3(-p.x, p.y, p.z))
		var s := ConvexPolygonShape3D.new()
		s.points = all
		var cs := CollisionShape3D.new()
		cs.shape = s
		c.add_child(cs)


func radius(front: bool) -> float: return spec.radius_f if front else spec.wheel_radius
func crown(front: bool) -> float: return (spec.tyre_wf if front else spec.tyre_wr) * 0.5


## Una sola rueda por eje: se calcula una vez y las dos medias ruedas comparten el resultado. El neumático es redondo y,
## con la moto tumbada o levantada, el punto que toca el suelo se mueve por la goma.
func _contacts(dt: float, xf: Transform3D, up: Vector3) -> void:
	var space := get_world_3d().direct_space_state
	on_track_wheels = 0
	_bump_phase += absf(speed) * dt
	var rt := xf.basis.x
	for axle in 2:
		var w := wheels[axle * 2]
		var w2 := wheels[axle * 2 + 1]
		var n0 := w.normal if w.contact else Vector3.UP
		var d := -(n0 - rt * n0.dot(rt)).normalized()      # hacia el suelo sin salirse del plano de la rueda
		var r := radius(w.front)
		var rc := crown(w.front)
		var a := xf * w.anchor
		_query.from = a - d * 0.22
		_query.to = a + d * (r + 0.12)
		var hit := space.intersect_ray(_query)
		w.comp_prev = w.compression
		w.contact = false
		if not hit.is_empty():
			var n: Vector3 = hit.normal
			var side := n.dot(up)
			if side > 0.25 and n.dot(-d) > 0.25:
				var s: int = _surface_of(hit.collider)
				var rough: float = Surfaces.ROUGH[s]
				var ph := _bump_phase * 2.1 + (0.0 if w.front else 2.8 * 2.1)
				var bump := rough * (sin(ph) + 0.6 * sin(ph * 2.37) + 0.4 * sin(ph * 5.1))
				var gone := (a - Vector3(hit.position)).dot(n)
				var comp := ((r - rc) * n.dot(-d) + rc + bump - gone) / maxf(side, 0.35) - (0.03 if w.flat else 0.0)
				if comp > 0.0:
					w.contact = true
					w.normal = n
					w.point = hit.position
					w.surface = s
					w.compression = minf(comp, spec.travel + 0.05)
					if s != Surfaces.GRASS and s != Surfaces.GRAVEL: on_track_wheels += 2
		if not w.contact:
			w.compression = maxf(0.0, w.compression - 3.0 * dt)
			w.load_n = 0.0
		w2.comp_prev = w.comp_prev
		w2.compression = w.compression
		w2.contact = w.contact
		w2.normal = w.normal
		w2.point = w.point
		w2.surface = w.surface
		w2.load_n = w.load_n


func _physics_process(dt: float) -> void:
	if spec == null: return
	if down:
		_lying(dt)
		return
	var b := global_basis
	var fwd := -b.z
	var flat := Vector3(fwd.x, 0, fwd.z)
	if flat.length_squared() > 0.04: _head = flat.normalized()
	var right := _head.cross(Vector3.UP)
	lean = atan2(b.y.dot(right), maxf(b.y.y, 0.001) if b.y.y > 0.0 else b.y.y)
	pitch = asin(clampf(fwd.y, -1.0, 1.0))
	lean_v = angular_velocity.dot(fwd)
	for w in wheels:
		w.camber = 0.0
		if not w.contact: continue
		# Empuje por caída: una rueda redonda tumbada tira hacia dentro sin necesidad de derivar.
		var s := fwd.cross(w.normal)
		var t := clampf(b.y.dot(s) / maxf(b.y.dot(w.normal), 0.2) / maxf(spec.mu_lat * w.grip, 0.1), -0.94, 0.94)
		w.camber = -tan(asin(t) / w.mc) / w.mb
	super(dt)
	if not (wheels[0].contact or wheels[2].contact):
		_miss += dt
	else: _miss = 0.0
	_balance(dt, b, fwd)
	_stunts(dt)
	foot = move_toward(foot, 1.0 if absf(speed) < 1.3 and wheels[2].contact else 0.0, dt * 4.0)
	tuck = move_toward(tuck, 1.0 if speed > 30.0 and absf(lean) < 0.22 and input.throttle > 0.5 and pitch < 0.12 else 0.0, dt * 2.5)
	_check(b)


## Con tanto gas la rueda delantera se levanta y con tanto freno, la trasera: la electrónica lo corta antes, si está puesta.
func _simulate_drivetrain(dt: float, thr: float, brk: float, hb: float) -> void:
	if spec.cvt > 1.0:      # el variador busca el régimen de más potencia y va alargando
		var om := maxf(wheels[2].omega, 0.1)
		var best := spec.peak_power().y if _best <= 0.0 else _best
		_best = best
		var want := lerpf(spec.idle_rpm * 1.9, best * 0.98, sqrt(clampf(thr, 0.0, 1.0))) * TAU / 60.0
		_cvt = move_toward(_cvt, clampf(want / om / spec.final_drive, 1.0, spec.cvt), dt * 1.6)
	var up_ask := input.nitro and speed > 3.0 and absf(lean) < 0.30 and not spec.no_wheelie      # el piloto tira del manillar a propósito
	if tc_level > 0.0 and not up_ask:
		var over := pitch - _road_pitch() - 0.035 - _squat()
		var rate := angular_velocity.dot(global_basis.x)
		if clutch_locked and gear > 0:      # primero, no pedir más de lo que cabe; luego, corregir
			var full := spec.torque_at(rpm())
			var drag := spec.friction_base + spec.friction_rpm * rpm()
			var geared := total_ratio(gear) * spec.efficiency
			var busy := clampf(maxf(absf(lean_v) * 0.6, absf(lean_to - lean) * 3.0), 0.0, 1.0)      # cambiando de lado hace falta la rueda de delante en el suelo
			if full > 1.0: thr = minf(thr, ((push_cap() * (1.0 - 0.5 * busy) + 0.6 * spec.cda * speed * speed * spec.wheel_radius) / geared + drag) / (full + drag))
		if not wheels[0].contact and absf(lean_to) > 0.12: thr *= 0.35
		if over > 0.0 or rate > 0.25: thr *= clampf(1.10 - maxf(0.0, over) * 6.0 - maxf(0.0, rate) * 0.75, 0.0, 1.0)
	elif up_ask:
		var e := _road_pitch() + spec.wheelie_at - pitch
		thr = clampf(0.45 + e * 2.2 - angular_velocity.dot(global_basis.x) * 0.55, 0.0, 1.0) * maxf(thr, 0.6)
	if abs_on and brk > 0.0 and speed > 2.0:
		var weight := spec.mass * 9.81
		# ABS en curva: tumbada solo se frena con el agarre que deja libre la curva
		var g := 9.0
		for i in [0, 2]: if wheels[i].contact: g = minf(g, wheels[i].grip)
		if g < 9.0 and absf(lean) > 0.12:
			var use := clampf(tan(absf(lean)) / maxf(0.1, spec.mu_lat * g), 0.0, 1.0)
			brk = minf(brk, maxf(0.10, sqrt(1.0 - use * use)) * spec.mu_long * g * weight * spec.wheel_radius / spec.brake_torque)
			if wheels[0].slip > 0.9: brk *= clampf(2.8 - wheels[0].slip * 2.0, 0.0, 1.0)
		var rear := wheels[2].load_n * 2.0 / weight
		if rear < 0.08: brk *= clampf(0.80 + rear * 2.5 - maxf(0.0, -angular_velocity.dot(global_basis.x)) * 0.9 - maxf(0.0, _road_pitch() - pitch - 0.06) * 5.0, 0.15, 1.0)
	if gear < 0: thr *= clampf((speed + 1.6) * 1.5, 0.0, 0.5)      # marcha atrás: a empujones con los pies
	super(dt, thr, brk, hb)


var _cvt := 1.0
var _best := 0.0


## Par en la rueda trasera con el que la delantera empieza a despegarse
func push_cap() -> float: return spec.mass * 9.81 * (spec.rear_z - spec.front_z) * spec.weight_front / spec.cg_height * spec.wheel_radius * 0.97


## Embrague antirrebote: al reducir de golpe patina antes de que la trasera, casi en el aire, se bloquee
func hold_cap(ratio: float) -> float:
	var w := wheels[2]
	var k := clampf(1.0 + minf(w.kappa, 0.0) * 14.0, 0.0, 1.0)
	return maxf(2.0, w.load_n * 2.0 * spec.mu_long * w.grip * spec.wheel_radius * 0.45 * k) / maxf(ratio, 0.1)


func total_ratio(g: int) -> float: return super(g) * (_cvt if g > 0 else 1.0)


## Lo que se sienta de atrás y se estira de delante al acelerar: con mucho recorrido se nota, y eso todavía no es un caballito
func _squat() -> float:
	return maxf(0.0, (wheels[2].compression - wheels[2].preload_comp + wheels[0].preload_comp - wheels[0].compression) / (spec.rear_z - spec.front_z))


## Pendiente de lo que pisa
func _road_pitch() -> float:
	var w := wheels[2]
	if not w.contact: return 0.0
	return asin(clampf(-_head.dot(w.normal), -0.6, 0.6))


## Lo que puede tumbar: lo que da la moto y, con la ayuda puesta, lo que admite el suelo
func lean_limit() -> float:
	var top := spec.lean_max
	if steer_assist > 0.0:
		var g := INF
		for i in [0, 2]: if wheels[i].contact: g = minf(g, wheels[i].grip)
		if g < INF:
			var use := absf(g_long) / maxf(spec.mu_long * g, 0.1)
			top = minf(top, atan(spec.mu_lat * g * 0.96 * sqrt(maxf(0.30, 1.0 - use * use * 0.8)))) * (1.0 - _ease)
	return top


func _update_steering(dt: float, vel: Vector3, b: Basis) -> void:
	var v := maxf(speed, 0.0)
	var ask := clampf(input.steer, -1.0, 1.0)
	var tight := 1.0 / spec.turn_min
	# Si una rueda empieza a irse, el piloto la nota y levanta un poco la moto antes de perderla
	var worst := 0.0
	for i in [0, 2]: if wheels[i].contact: worst = maxf(worst, wheels[i].slip)
	_ease = move_toward(_ease, clampf((worst - 0.80) * 0.9, 0.0, 0.35), dt * (2.5 if worst > 0.80 + _ease * 1.1 else 0.35))
	var top := lean_limit()
	var want: float
	if lat_ask < INF:
		want = clampf(atan(lat_ask / 9.81), -top, top)
		ask = clampf(lat_ask / maxf(v * v, 4.0) / tight, -1.0, 1.0)
	else: want = ask * minf(top, atan(v * v * tight / 9.81))
	if frozen_controls: want = 0.0
	var rate := spec.lean_rate * (1.0 if input.analog_steer or lat_ask < INF else 0.62) * (1.35 if absf(want) < absf(lean_to) or want * lean_to < 0.0 else 1.0)
	lean_to = move_toward(lean_to, want, rate * dt * clampf(absf(want - lean_to) * 5.0 + 0.15, 0.15, 1.0))
	var wb := spec.rear_z - spec.front_z
	var fast := smoothstep(2.0, 6.0, v)
	_slow = move_toward(_slow, ask, dt * (8.0 if input.analog_steer or lat_ask < INF else 3.0))
	var k := lerpf(_slow * minf(tight, 9.81 * tan(top) / maxf(v * v, 0.5)), 9.81 * tan(clampf(lean, -1.2, 1.2)) / maxf(v * v, 9.0), fast)
	var turn := k * v
	# En marcha la rueda delantera se alinea sola con hacia dónde va (avance de la dirección) y el piloto solo corrige lo que falta
	# de giro: así contravolantea por sí misma cuando la de atrás se va.
	var err := turn + angular_velocity.y
	# Si la de delante ya resbala, girarla más solo la pierde: se abre hasta que vuelve a agarrar
	var bite := clampf(2.6 - wheels[0].slip * 1.6, -0.35, 1.0) if wheels[0].contact and steer_assist > 0.0 else 1.0
	_turn_i = clampf(_turn_i * (1.0 - (1.0 - bite) * minf(1.0, dt * 12.0)) + err * 0.35 * dt * bite, -0.05, 0.05) * (1.0 if fast > 0.0 else 0.0)
	var n := wheels[0].normal if wheels[0].contact else Vector3.UP
	var f := (-b.z - n * (-b.z).dot(n)).normalized()
	var fv := vel + Vector3(0, angular_velocity.y, 0).cross(b * (Vector3(0, 0, spec.front_z) - _cg))
	var drift := atan2(fv.dot(f.cross(n)), maxf(fv.dot(f), 1.0))
	var free := clampf(drift, -0.5, 0.5) + clampf(err * 0.16, -0.09, 0.09) * bite + _turn_i
	var ang := clampf(atan(tan(lerpf(atan(wb * k), free, fast)) / maxf(cos(lean), 0.35)), -spec.steer_lock, spec.steer_lock)
	if speed < -0.1: ang = _slow * spec.steer_lock * 0.8
	steer_state = ang / spec.steer_lock
	wheels[0].steer = ang
	wheels[1].steer = ang


var _slow := 0.0
var _ease := 0.0
var _turn_i := 0.0


## El piloto sujeta la moto con su peso y con el contramanillar: fuerza de sobra para llevarla, pero no infinita.
func _balance(dt: float, b: Basis, fwd: Vector3) -> void:
	var com := b * _cg
	var ext := 0.0
	var on := 0
	for w in wheels:
		if not w.contact: continue
		on += 1
		var f := fwd.rotated(b.y, -w.steer) if w.steer != 0.0 else fwd
		f = (f - w.normal * f.dot(w.normal)).normalized()
		var s := f.cross(w.normal)
		var fo := f * w.fx + s * w.fy + w.normal * w.load_n
		ext += (w.point - global_position - com).cross(fo).dot(fwd)
	var want := lean_to
	if asleep: want = 0.0      # sobre la pata: la inclinación la pone el modelo
	elif foot > 0.5 and absf(speed) < 1.0: want = -0.035      # parada, descansa un poco sobre el pie izquierdo
	var i := inertia.z
	var wn := 9.0 if on > 0 else 4.0
	var tq := i * (wn * wn * clampf(want - lean, -0.5, 0.5) - 2.0 * 0.95 * wn * lean_v)
	var room := spec.mass * 9.81 * spec.cg_height * (0.42 if can_fall else 3.0) * (1.0 if on > 0 else 0.5)
	if absf(speed) < 4.0: room *= 2.0
	_ctl = clampf(tq - ext, -room, room)
	apply_torque(fwd * _ctl)
	# En el aire el piloto también corrige el cabeceo; y el cuerpo amortigua el balanceo de delante atrás
	var px := angular_velocity.dot(b.x)
	if on == 0: apply_torque(b.x * inertia.x * (clampf(-0.05 - pitch, -0.6, 0.6) * 6.0 - px * 3.5))
	elif input.nitro and speed > 3.0 and absf(lean) < 0.30 and not spec.no_wheelie:
		var e := _road_pitch() + spec.wheelie_at - pitch
		apply_torque(b.x * clampf(e * 5.0 - px * 1.2, -1.0, 1.0) * spec.mass * 9.81 * 0.24)
	if not can_fall and on > 0: apply_torque(b.x * inertia.x * (-px * 2.0 - maxf(0.0, absf(pitch) - 0.5) * signf(pitch) * 60.0))


func _stunts(dt: float) -> void:
	if not wheels[0].contact and wheels[2].contact and pitch - _road_pitch() > 0.10 and speed > 3.0:
		wheelie += dt
		wheelie_m += speed * dt
	elif wheels[0].contact:
		if wheelie > 0.8: stunt.emit(wheelie_m)
		wheelie = 0.0
		wheelie_m = 0.0
	stoppie = stoppie + dt if wheels[0].contact and not wheels[2].contact and speed > 2.0 else 0.0


func _check(b: Basis) -> void:
	if not can_fall: return
	if absf(lean) > minf(1.22, spec.lean_max + 0.24) and (wheels[0].contact or wheels[2].contact or (_miss > 0.12 and absf(linear_velocity.y) < 2.0)): fall("trazada")
	elif pitch > 1.12 or (pitch < -1.0 and _miss < 0.05): fall("vuelco")
	elif b.y.y < 0.15: fall("vuelco")


func _bumped(dv: float, at: Vector3) -> void:
	if down or not can_fall: return
	# Un roce no tira a nadie: hace falta que empuje de lado o que frene de golpe
	var push := absf(hit_push.x) * dv * 1.25 + maxf(0.0, hit_push.z) * dv * 0.75 + maxf(0.0, -hit_push.z) * dv * 0.45
	if push > 4.2 and at.y > 0.15: fall("golpe")


## Al suelo: el piloto sale despedido y la moto resbala hasta que se para
func fall(kind: String) -> void:
	if down: return
	down = true
	down_t = 0.0
	fall_dir = signf(lean) if absf(lean) > 0.05 else (1.0 if hit_push.x > 0.0 else -1.0)
	lean_to = 0.0
	wheelie = 0.0
	wheelie_m = 0.0
	stoppie = 0.0
	throttle_eff = 0.0
	clutch = 0.0
	clutch_locked = false
	angular_velocity += -global_basis.z * fall_dir * 1.5
	for w in wheels:
		w.contact = false
		w.load_n = 0.0
		w.fx = 0.0
		w.fy = 0.0
		w.slip = 0.0
		w.camber = 0.0
	fell.emit(kind)


func _lying(dt: float) -> void:
	down_t += dt
	var vel := linear_velocity
	speed = vel.dot(-global_basis.z)
	g_lat = lerpf(g_lat, 0.0, 0.05)
	g_long = lerpf(g_long, 0.0, 0.05)
	_prev_vel = vel
	_hit_cooldown = maxf(0.0, _hit_cooldown - dt)
	on_track_wheels = 0
	engine_omega = maxf(engine_omega * (1.0 - 1.5 * dt), spec.idle_rpm * TAU / 60.0)
	steer_state = move_toward(steer_state, fall_dir * 0.7, dt * 2.0)
	for w in wheels:
		w.compression = move_toward(w.compression, 0.0, dt * 0.4)
		w.omega *= 1.0 - 0.6 * dt
		w.angle = fposmod(w.angle + w.omega * dt, TAU)
	if vel.length() < 12.0: angular_velocity *= 1.0 - 1.2 * dt
	if asleep: return      # la han tirado estando aparcada: ahí se queda hasta que alguien la levante
	if down_t > DOWN_MIN and (vel.length() < 1.2 or down_t > DOWN_MAX): remount()


## Levanta la moto donde ha quedado, mirando hacia donde iba
func remount() -> void:
	if not down: return
	var p := global_position + global_basis * _cg
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.5, 0), p + Vector3(0, -6, 0), 1, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var at := Vector3(hit.position) if not hit.is_empty() else p - Vector3(0, spec.cg_height, 0)
	var ahead := _head
	down = false
	place(Transform3D(Basis.looking_at(ahead, Vector3.UP), at + Vector3(0, 0.03, 0)))
	remounted.emit()


func place(xf: Transform3D, initial_speed := 0.0) -> void:
	super(xf, initial_speed)
	var was := down
	down = false
	lean_to = 0.0
	lean = 0.0
	_slow = 0.0
	_ease = 0.0
	_turn_i = 0.0
	_miss = 0.0
	_head = Vector3(-xf.basis.z.x, 0, -xf.basis.z.z).normalized()
	if was: remounted.emit()
