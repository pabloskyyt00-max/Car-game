class_name AIDriver
extends RefCounted
## Piloto artificial. Conduce el mismo VehicleBody que el jugador: solo decide volante, gas y freno.
## Percibe a los demás coches, elige por dónde pasar, defiende el interior, se equivoca bajo presión
## y adapta el ritmo al agarre real, a los daños y al desgaste de su coche.

var car: Car
var data: TrackData
var skill := 0.9            ## 0..1: fracción del límite que aprovecha
var aggression := 0.5
var consistency := 0.8      ## alta = menos errores
var rng := RandomNumberGenerator.new()

var lat_target := 0.0
var lat_now := 0.0
var state := "carrera"      ## para depuración y pruebas: carrera, adelantando, defendiendo, error, recuperando
var _bias := 0.0            ## desviación actual respecto a la trazada
var _mistake := 0.0
var _mistake_kind := 0
var _next_mistake := 20.0
var _stuck := 0.0
var _reverse := 0.0
var _pressure := 0.0
var _pass_side := 0.0
var _pass_hold := 0.0
var _v_int := 0.0
var overtakes_tried := 0
var mistakes := 0
var pit_call := false             ## la sesión le ha dicho que entre en boxes
var pit := {}                     ## estado de su parada, lo lleva la sesión
var box_s := 0.0                  ## avance de su hueco en la calle de boxes
var _pit_from := 0.0
var _dodge := 0.0
var stuck_count := 0
var _grip_est := 1.0
var _aero_pace := 1.0
var dbg_a := 0.0
var prof: PackedFloat64Array      ## velocidad de referencia de la trazada para este coche
var _mu := 1.0                    ## agarre del coche respecto al de referencia
var _ka := 0.0
var _yi := 0.0
var home_bias := 0.0              ## en la recta de aceleración cada uno va por su lado
var stop_at := INF                ## avance en el que debe quedarse parado (tras la meta de una carrera de punto a punto)
var _abs := 0.0                   ## lateral fijo al que va mientras esquiva, en lugar de seguir la trazada
var _hold := 0.0                  ## 0 sigue la trazada, 1 va paralelo a la calzada
var _dodging := false
var hazards: Array = []           ## tráfico ajeno a la carrera: [avance, lateral, velocidad, medio largo, medio ancho, velocidad lateral]
var street := false          ## carretera abierta y estrecha: arrimarse al borde se hace con más tiento que en un circuito
var moto: Moto               ## la misma, si lo que lleva es una moto
var _loose := 0.0
var _wide := 1.0             ## una moto ocupa menos y se pasa por huecos más estrechos
var lead := 1.0              ## cuánto se adelanta al corregir el lateral: en caminos estrechos y revirados, menos
## Ganancias del pilotaje (ajustadas con tests/ai_test.gd)
static var G := {"w": 1.8, "wl": 0.5, "z": 0.9, "yaw": 0.12, "yi": 0.6, "us": 0.0016, "pace": 1.0, "brk": 0.1, "aero": 0.07, "mt": 0.28, "mw": 1.5, "mz": 0.9, "mg": 1.0, "ml": 0.6, "mb": 0.16, "ma": 8.8}


func setup(c: Car, d: TrackData, sk: float, aggr: float, cons: float, seed_: int) -> void:
	if c.spec.swapped != "" and not c.is_player: c.esc_on = true      # con un motor que no es el suyo, corre con el control de estabilidad
	car = c
	moto = c as Moto
	_wide = 0.6 if moto else 1.0
	data = d
	skill = sk
	aggression = aggr
	consistency = cons
	rng.seed = seed_
	prof = c.pace_profile(d)
	_mu = c.spec.mu_lat * (c.spec.grip_front + c.spec.grip_rear) * 0.5 / 1.254
	_ka = 0.6 * (c.spec.cla_front + c.spec.cla_rear) / (c.spec.mass * 9.81) if moto == null else 0.0
	_aero_pace = 1.0 - float(G.aero) * clampf((_ka - 0.00034) / 0.0001, 0.0, 1.0)      # con tanta carga aerodinámica el margen se acaba de golpe
	_next_mistake = rng.randf_range(12.0, 50.0) * (0.4 + consistency)
	car.steer_assist = 0.0 if moto == null else 1.0      # en moto es el tacto del piloto: no tumba más de lo que agarra
	car.auto_gears = true
	car.abs_on = true
	car.tc_level = 1.0
	car.esc_on = true


## Recién recolocado: olvida la maniobra que tuviera a medias
func fresh() -> void:
	pit_call = false
	_stuck = 0.0
	_reverse = 0.0
	_pass_side = 0.0
	_yi = 0.0
	_bias = car.track_lat - data.sample(data.line, car.track_s)


## others: lista de coches en pista (incluido el propio)
func drive(dt: float, others: Array) -> void:
	if moto:
		moto.lat_ask = INF
		if moto.down:      # por los suelos no se conduce
			car.input.throttle = 0.0
			car.input.brake = 0.0
			car.input.steer = 0.0
			fresh()
			return
	var s := car.track_s
	var v := maxf(car.speed, 0.0)
	var inp := car.input
	inp.analog_steer = true
	_mistakes(dt, v)
	_grip_est = _estimate_grip()
	var pit_cap := INF
	if pit_call:
		if _pit_drive(dt, s, v, inp, others): return
		var room := fposmod(float(data.pit.lane[0]) - s, data.length)
		if room < 420.0: pit_cap = sqrt(pow(float(data.pit.speed_limit) / 3.6 * 0.96, 2) + 2.0 * 5.0 * _grip_est * maxf(0.0, room - 22.0))
	var look := clampf(5.5 + v * 0.36, 7.0, 42.0)

	# --- Tráfico -------------------------------------------------------------
	var hw := data.sample(data.half_width, s + look) - 1.25 * _wide
	var ideal := data.sample(data.line, s + look)
	var speed_cap := pit_cap
	var want_bias := home_bias
	state = "carrera"
	var ahead: Car = null
	var gap_a := INF
	var behind: Car = null
	var gap_b := INF
	var beside_l := false
	var beside_r := false
	for o: Car in others:
		if o == car: continue
		var ds := wrapf(o.track_s - s, -data.length * 0.5, data.length * 0.5)
		if absf(ds) > 90.0: continue
		var dl := o.track_lat - car.track_lat
		if absf(ds) < 5.2:
			if dl < 0.0 and dl > -3.6 * _wide: beside_l = true
			if dl > 0.0 and dl < 3.6 * _wide: beside_r = true
		if ds > 0.5 and ds < gap_a and absf(dl) < 6.5:
			gap_a = ds
			ahead = o
		if ds < -0.5 and -ds < gap_b:
			gap_b = -ds
			behind = o
	car.slipstream = 0.0
	if ahead:
		var dl := ahead.track_lat - car.track_lat
		car.slipstream = RaceSession.tow(gap_a, dl)
		var closing := v - ahead.speed
		var tta := gap_a / maxf(closing, 0.1)
		_pass_hold -= dt
		if (tta < 3.2 or gap_a < 11.0 + 9.0 * aggression) and gap_a < 70.0:
			_pressure = minf(1.0, _pressure + dt * 0.1)
			var o_lat := ahead.track_lat
			var room_r := hw - o_lat
			var room_l := hw + o_lat
			var corner := _next_corner(s)          # x = metros hasta la próxima curva, y = su curvatura con signo
			if gap_a < 5.6 and absf(dl) > 1.3:
				# Emparejado: conserva el lado y deja sitio, también dentro de la curva.
				_pass_side = -signf(dl)
				_pass_hold = 1.0
			elif corner.x < 12.0:
				# En plena curva y sin estar al lado, lo rápido es la trazada buena: preparar la salida.
				_pass_side = 0.0
				_pass_hold = 0.0
			elif not hazards.is_empty() and _oncoming(s, v):
				_pass_side = 0.0      # viene alguien de frente: a esperar
				_pass_hold = 0.0
			elif _pass_hold <= 0.0 and not (_pass_side != 0.0 and closing > 0.2):
				var brake_zone := corner.x < v * 4.2 + 15.0
				var go := false
				if brake_zone:
					go = gap_a < 9.0 + 7.0 * aggression and closing > -1.5       # ataque en la frenada
				else:
					go = closing > 0.4 and gap_a < 8.0 + closing * 1.5           # sale del rebufo en el último momento
				_pass_side = 0.0
				if go:
					var inside := signf(corner.y) if brake_zone else 0.0
					var score_r := room_r + 2.6 * maxf(inside, 0.0) - (4.0 if beside_r else 0.0) - absf(o_lat + 2.6 * _wide - car.track_lat) * 0.4
					var score_l := room_l + 2.6 * maxf(-inside, 0.0) - (4.0 if beside_l else 0.0) - absf(o_lat - 2.6 * _wide - car.track_lat) * 0.4
					_pass_side = 1.0 if score_r > score_l else -1.0
					if (room_r if _pass_side > 0.0 else room_l) < 2.5: _pass_side = -_pass_side
					if (room_r if _pass_side > 0.0 else room_l) < 2.5: _pass_side = 0.0
					if _pass_side != 0.0:
						overtakes_tried += 1
						_pass_hold = 3.0 if brake_zone else 5.0
			if _pass_side != 0.0:
				want_bias = clampf(o_lat + _pass_side * 2.8 * _wide, -hw, hw) - ideal
				state = "adelantando"
			elif corner.x > 40.0 and gap_a < 40.0:
				want_bias = clampf(o_lat, -hw, hw) - ideal                    # se coloca justo detrás para coger rebufo
			# No embestir: si no hay hueco lateral, ajusta la velocidad a la del de delante.
			if absf(dl) < 2.15 * _wide:
				var safe := (5.4 if moto == null else 3.4) + v * 0.045
				var room_brake := maxf(0.0, gap_a - safe)
				speed_cap = minf(pit_cap, ahead.speed + sqrt(2.0 * 2.6 * room_brake))      # frenada relativa al de delante
				if gap_a < safe: speed_cap = maxf(ahead.speed - (safe - gap_a) * 0.8, 0.0)
		else:
			_pass_side = 0.0
	else:
		_pass_side = 0.0
	if behind and state == "carrera" and gap_b < 14.0 and behind.speed > v - 1.0:
		_pressure = minf(1.0, _pressure + dt * 0.16)
		# Defensa: un único movimiento hacia el interior antes de frenar, si el rival aún no está al lado.
		var nk := data.sample(data.curv, s + clampf(v * 2.0, 30.0, 150.0))
		if absf(nk) > 0.006 and absf(data.sample(data.curv, s)) < 0.003 and aggression > 0.35 and gap_b > 5.0:
			want_bias = signf(nk) * minf(2.4, hw * 0.45) * aggression
			state = "defendiendo"
	else:
		_pressure = maxf(0.0, _pressure - dt * 0.05)
	var rate := lerpf(2.0, 4.2, aggression)
	if stop_at < INF:
		want_bias = data.sample(data.half_width, s) * 0.62 - ideal
		speed_cap = minf(speed_cap, sqrt(2.0 * 3.8 * maxf(0.0, stop_at - s - 1.0)))
	if not hazards.is_empty():
		var q := _avoid(s, v, want_bias, minf(hw, data.sample(data.half_width, s) - 1.1), beside_l, beside_r)
		speed_cap = minf(speed_cap, q.y)
		var at := s + v * 0.16 + 1.0
		if q.x != INF:
			if not _dodging: _abs = clampf(data.sample(data.line, at) + _bias, -hw, hw)
			_abs = move_toward(clampf(_abs, -hw - 1.0, hw + 1.0), q.x, dt * clampf(1.5 + v * 0.14, 2.0, 5.5))
			_dodging = true
		else: _dodging = false
	else: _dodging = false
	_hold = move_toward(_hold, float(_dodging), dt * 4.0)
	if beside_l and want_bias + ideal < car.track_lat: want_bias = maxf(want_bias, car.track_lat + 0.5 - ideal)
	if beside_r and want_bias + ideal > car.track_lat: want_bias = minf(want_bias, car.track_lat - 0.5 - ideal)
	_bias = move_toward(_bias, want_bias, dt * rate)
	if _dodging: _bias = _abs - data.sample(data.line, s + v * 0.16 + 1.0)
	lat_target = clampf(ideal + _bias, -hw, hw) if not _dodging else _abs
	if _mistake > 0.0 and _mistake_kind == 1: lat_target = clampf(lat_target + 1.6 * signf(-ideal + 0.01), -hw - 1.5, hw + 1.5)

	# --- Dirección: curvatura prevista + error de rumbo (sobre la velocidad, no el morro) + error lateral ---
	var wb := car.spec.rear_z - car.spec.front_z
	var pre := v * 0.16 + 1.0
	var here := s + pre
	var lat_here := _edge(data.sample(data.line, here) + _bias, hw)
	if _mistake > 0.0 and _mistake_kind == 1: lat_here = lat_target
	var k := data.sample(data.line_curv, here)
	var l1 := _edge(data.sample(data.line, here + 2.0) + _bias, hw)
	var l0 := _edge(data.sample(data.line, here - 2.0) + _bias, hw)
	if street and absf(_bias) > 0.6 and absf(data.sample(data.line, here) + _bias) > hw:      # pegado al borde se va paralelo a la calzada, no a la trazada
		k = data.sample(data.curv, here)
	if _hold > 0.0:      # esquivando: paralelo a la calzada, no a la trazada
		k = lerpf(k, data.sample(data.curv, here), _hold)
		l1 = lerpf(l1, lat_here, _hold)
		l0 = lerpf(l0, lat_here, _hold)
	var tan_v := data.point(here + 2.0, l1) - data.point(here - 2.0, l0)
	var vel := car.linear_velocity if v > 3.0 else -car.global_basis.z
	var psi := wrapf(atan2(tan_v.x, -tan_v.z) - atan2(vel.x, -vel.z), -PI, PI)
	var beta := atan2(car.linear_velocity.dot(car.global_basis.x), maxf(car.speed, 2.0))
	psi = wrapf(psi - car.angular_velocity.y * -0.0 - k * pre * (1.0 - 0.65 * lead), -PI, PI)
	if lead < 1.0: lat_here = _edge(data.sample(data.line, s + pre * lead) + _bias, hw)
	var e := clampf(lat_here - car.track_lat, -6.0, 6.0)
	# Dinámica de segundo orden para volver a la trazada, expresada como curvatura y limitada por el agarre.
	var vs := maxf(v, 6.0)
	var cap := _cap(v)
	var a_lim := 9.81 * (1.22 if moto == null else 1.06) * _grip_est * cap
	var w0 := float(G.w) * lerpf(float(G.wl), 1.0, clampf((a_lim - 3.5) / 5.0, 0.0, 1.0))     # con poco agarre, correcciones más suaves: si no, serpentea
	var a_corr := clampf(w0 * w0 * e + 2.0 * float(G.z) * w0 * vs * sin(clampf(psi, -1.2, 1.2)), -7.5, 7.5)
	var a_want := vs * vs * k + a_corr
	dbg_a = a_want
	var kd := clampf(a_want, -a_lim, a_lim) / (vs * vs)
	var ang := atan(wb * kd) + float(G.us) * v * v * kd / maxf(_grip_est, 0.4)
	# Lazo interno sobre la guiñada: se adapta a si el coche subvira o sobrevira en cada momento.
	var yaw_err := clampf(v * kd + car.angular_velocity.y, -0.6, 0.6)
	if v > 9.0 and absf(beta) < 0.12: _yi = clampf(_yi + yaw_err * float(G.yi) * dt, -0.07, 0.07)
	else: _yi *= maxf(0.0, 1.0 - 3.0 * dt)
	ang += float(G.yaw) * yaw_err + _yi
	ang += signf(beta) * maxf(0.0, absf(beta) - 0.075) * 1.1       # contravolante
	# Parado o casi, la corrección lateral no gasta agarre: sin este mínimo, con lluvia no arrancaban de la parrilla.
	if v > 8.0 and absf(a_want) > a_lim * 1.05: speed_cap = minf(speed_cap, v * clampf(sqrt(a_lim * 1.05 / absf(a_want)), 0.95, 1.0))
	inp.steer = clampf(ang / car.spec.steer_lock, -1.0, 1.0)
	if moto: _ride(s, v, hw, a_lim)

	# --- Velocidad ----------------------------------------------------------------
	var pace := lerpf(0.84, float(G.pace), skill) * _aero_pace * (1.0 if moto == null else float(G.mg))
	var g := sqrt(_grip_est / data.known_grip(s, car.spec)) * pace
	var tv := INF
	var brake_a := (9.3 if moto == null else float(G.ma)) * _grip_est * cap * lerpf(0.80, 1.0, skill)
	if state == "adelantando": brake_a *= 1.0 + 0.10 * aggression      # apura la frenada
	var dd := 0.0
	while dd < 230.0:                                    # mira la pista por delante y calcula dónde hay que frenar
		var i := data.idx(s + dd)
		var lv := prof[i] * g
		var off := absf(_bias)
		if off > 0.6 and absf(data.curv[i]) > 0.004: lv *= 1.0 - minf(0.07, off * (0.016 if _bias * data.curv[i] > 0.0 else 0.008))
		# Esquivando, o tan apartado que toca ir pegado al borde, el radio es el de la calzada y no el de la trazada.
		var par := _hold if dd < 90.0 else 0.0
		if street and off > 0.6 and dd < 160.0: par = maxf(par, clampf((absf(data.line[i] + _bias) - data.half_width[i] + 1.25) / 0.6, 0.0, 1.0))
		if par > 0.0: lv *= lerpf(1.0, sqrt(minf(1.0, (absf(data.line_curv[i]) + 0.0015) / (absf(data.curv[i]) + 0.0015))), par)
		tv = minf(tv, sqrt(lv * lv + 2.0 * brake_a * dd * (0.93 if _mistake_kind != 2 or _mistake <= 0.0 else 1.12)))
		dd += 6.0
	tv = minf(tv, speed_cap)
	var err := tv - v
	# Frenada anticipada: la deceleración que pide el perfil de velocidad, más la corrección del error.
	var s1 := s + v * float(G.brk if moto == null else G.mb)
	var v1 := data.sample(prof, s1) * g
	var v2 := data.sample(prof, s1 + 10.0) * g
	var need := maxf(0.0, (v1 * v1 - v2 * v2) / 20.0) / ((10.5 if moto == null else 9.6) * maxf(_grip_est, 0.3) * cap)
	if speed_cap < v: need = maxf(need, clampf((v - speed_cap) * 0.12, 0.0, 0.5))
	need -= maxf(0.0, err) * 0.16
	if err > 0.0 and need < 0.08:
		inp.throttle = clampf(0.25 + err * 0.55, 0.0, 1.0)
		if absf(beta) > 0.10: inp.throttle *= 0.4
		inp.brake = 0.0
	else:
		inp.throttle = clampf(0.25 + err * 0.5, 0.0, 0.25) if need < 0.08 else 0.0
		# Círculo de adherencia: lo que se gasta en girar no está disponible para frenar.
		var lat_use := clampf(maxf(absf(car.g_lat), v * v * absf(k) / 9.81) / (1.22 * _grip_est * cap), 0.0, 1.0)
		var room := sqrt(maxf(0.0, 1.0 - lat_use * lat_use))
		inp.brake = clampf(need * float(need > 0.08) + (-err - 0.2) * 0.30, 0.0, clampf(room + 0.12 + maxf(0.0, -err - 1.5) * 0.12, 0.12, 1.0))
		if absf(beta) > 0.09: inp.brake *= clampf(1.0 - (absf(beta) - 0.09) * 6.0, 0.15, 1.0)
	if moto and inp.brake > 0.0 and v > 8.0 and moto.lat_ask < INF:      # tumbado se frena lo que sobra: lo primero es que gire
		var turn := clampf(maxf(absf(moto.lat_ask) * 0.9, absf(car.g_lat) * 9.81) / a_lim, 0.0, 1.0)
		inp.brake = minf(inp.brake, sqrt(1.0 - turn * turn) * 0.92 + 0.06)
	if _loose > 0.0 and v > 8.0: inp.brake = minf(inp.brake, 0.14)
	inp.handbrake = 0.0
	if stop_at < INF:
		if v < 1.0 and speed_cap < 1.5:      # aparcado: con el freno de mano, que el de pie metería la marcha atrás
			inp.throttle = 0.0
			inp.brake = 0.0
			inp.handbrake = 1.0
		return
	_recover(dt, v, inp)


## Llevar una moto: tumbar tarda, así que se piensa en dónde estará y hacia dónde irá cuando la inclinación que se pide ahora haga efecto,
## y se pide la que hace falta allí.
func _ride(s: float, v: float, hw: float, a_lim: float) -> void:
	if v < 2.0:
		moto.lat_ask = INF
		return
	var td := float(G.mt)
	var vel := car.linear_velocity
	var dir := Vector3(vel.x, 0, vel.z).normalized()
	var side := Vector3(-dir.z, 0, dir.x)
	var a_now := 9.81 * tan(clampf(lerpf(moto.lean, moto.lean_to, float(G.ml)), -1.1, 1.1))      # cuenta con lo que ya está tumbando
	var far := v * td + 0.5 * clampf(car.g_long, -1.2, 0.6) * 9.81 * td * td
	var v1 := maxf(v + clampf(car.g_long, -1.2, 0.6) * 9.81 * td, 3.0)
	var at := car.global_position + dir * far + side * (0.5 * a_now * td * td)
	var sp := s + far
	var tan_v := data.point(sp + 2.0, _aim(sp + 2.0, hw)) - data.point(sp - 2.0, _aim(sp - 2.0, hw))
	tan_v.y = 0.0
	tan_v = tan_v.normalized()
	var e := clampf((data.point(sp, _aim(sp, hw)) - at).dot(Vector3(-tan_v.z, 0, tan_v.x)), -5.0, 5.0)
	var psi := wrapf(atan2(tan_v.x, -tan_v.z) - atan2(dir.x, -dir.z) - a_now / maxf(v, 4.0) * td, -PI, PI)
	var k := lerpf(data.sample(data.line_curv, sp), data.sample(data.curv, sp), _hold)
	var w := float(G.mw) * clampf(v / 9.0, 0.6, 1.0)
	var a := v1 * v1 * k + clampf(w * w * e + 2.0 * float(G.mz) * w * v1 * sin(clampf(psi, -1.0, 1.0)), -7.0, 7.0)
	dbg_a = a
	moto.lat_ask = clampf(a, -a_lim * 1.1, a_lim * 1.1)
	if car.wheels[0].surface != Surfaces.ASPHALT and car.wheels[0].contact:      # con la de delante en el piano o en la hierba, nada de tocar el freno ni de tumbar más
		_loose = 1.0
	_loose = maxf(0.0, _loose - 0.03)
	if _loose > 0.0 and v > 8.0: moto.lat_ask = clampf(moto.lat_ask, -a_lim * 0.55, a_lim * 0.55)


## Por dónde quiere ir en ese punto
func _aim(s: float, hw: float) -> float:
	if _hold > 0.5: return _abs
	var l := data.sample(data.line, s) + _bias
	if _mistake > 0.0 and _mistake_kind == 1: l += 1.4 * signf(0.01 - l)
	return _edge(l, hw + 0.4)


## Límite de la calzada con llegada suave: cerca del borde el objetivo se frena poco a poco en vez de clavarse
func _edge(l: float, hw: float) -> float:
	var room := minf(minf(1.2, hw * 0.4), absf(_bias) * 0.6)      # yendo por la trazada no se toca nada
	if room < 0.05 or not street: return clampf(l, -hw, hw)
	var over := absf(l) - (hw - room)
	return l if over <= 0.0 else signf(l) * (hw - room + room * (1.0 - exp(-over / room)))


## ¿Viene alguien de frente a menos de cinco segundos en una calzada en la que no caben tres coches?
func _oncoming(s: float, v: float) -> bool:
	if data.sample(data.half_width, s) > 6.0: return false
	for h in hazards:
		var ds := fposmod(float(h[0]) - s, data.length)
		if float(h[2]) < -1.0 and ds < (v - float(h[2])) * 5.0: return true
	return false


## Tráfico por delante: busca el hueco lateral más a mano por el que se cabe y, si no da tiempo a llegar a él, frena.
## Devuelve (lateral al que ir, velocidad máxima); INF si no hace falta cambiar nada.
func _avoid(s: float, v: float, bias: float, hw: float, busy_l: bool, busy_r: bool) -> Vector2:
	for i in range(1, 6): hw = minf(hw, data.sample(data.half_width, s + v * 0.5 * i) - 1.1)      # la calzada puede estrecharse antes del cruce
	var half := car.spec.dimensions.x * 0.5
	var walls := []      # [desde, hasta, segundos hasta alcanzarlo, su velocidad, hueco, si cabe rozando]
	for h in hazards:
		var ds := wrapf(float(h[0]) - s, -data.length * 0.5, data.length * 0.5)
		var gap := absf(ds) - float(h[3]) - 2.4
		if ds < 0.0 and gap > 0.4: continue
		gap = maxf(gap, 0.0)
		var closing := v - float(h[2])
		if gap > 7.0 and closing < 0.5: continue
		var t := gap / maxf(closing, 0.5)
		if gap > 12.0 and t > 4.2: continue
		var body := float(h[4]) + half
		var m := body + 0.35 * clampf(v / 12.0, 0.3, 1.0) + minf(v, 50.0) * 0.012
		var a := float(h[1])
		var b := a + float(h[5]) * minf(t, 2.0)      # hacia dónde cruza
		walls.append([minf(a, b) - m, maxf(a, b) + m, t, float(h[2]), gap, absf(car.track_lat - a) > body - 0.35])
	if walls.is_empty(): return Vector2(INF, INF)
	# ¿Basta con seguir la trazada? Se mira dónde estará la trazada cuando se cruce con cada uno.
	var free := true
	var slack := 0.35 if _dodging else 0.0
	for w in walls:
		var l := clampf(data.sample(data.line, s + v * minf(w[2], 4.0)) + bias, -hw, hw)
		if float(w[3]) < -1.0 and l > w[0] - 0.4 and l < w[1] + 0.4: free = false
		if float(w[3]) < -1.0 and float(w[2]) < 2.6 and car.track_lat > w[0] - 0.1 and car.track_lat < w[1] + 0.1: free = false
		if l > w[0] - slack and l < w[1] + slack or float(w[4]) < 6.0 and car.track_lat > w[0] - slack and car.track_lat < w[1] + slack: free = false
	if free: return Vector2(INF, INF)
	var want := clampf(_abs, -hw, hw) if _dodging else clampf(data.sample(data.line, s + v * 1.0) + bias, -hw, hw)
	var cand := [want]
	for w in walls:
		for c in [w[0] - 0.05, w[1] + 0.05]: if absf(c) <= hw: cand.append(c)
		if float(w[3]) < -1.0:      # viene de frente: mejor con más sitio de sobra
			for c in [w[0] - 0.9, w[1] + 0.9]: if absf(c) <= hw: cand.append(c)
	var best := INF
	var to := 0.0
	var me := car.track_lat
	for c: float in cand:
		var cost := absf(c - want) * 0.5 + absf(c - me)
		if busy_l and c < me - 0.4 or busy_r and c > me + 0.4: cost += 25.0
		for w in walls:
			if c > w[0] and c < w[1]: cost += 220.0 / (1.0 + float(w[2]))
			elif float(w[3]) < -1.0 and c > w[0] - 0.85 and c < w[1] + 0.85: cost += 5.0
			if float(w[4]) < 3.0 and (c <= w[0] or c >= w[1]) and (me <= w[0] and c >= w[1] or me >= w[1] and c <= w[0]): cost += 40.0      # habría que atravesarlo
		if cost < best:
			best = cost
			to = c
	var cap := INF
	for w in walls:
		if me <= w[0] or me >= w[1]:
			if to <= w[0] or to >= w[1]: continue
		var side := absf((w[0] if to <= w[0] else w[1]) - me)
		var need := side / 3.6 + 0.25
		if (to <= w[0] or to >= w[1]) and float(w[2]) > need * 1.1: continue      # da tiempo a apartarse
		cap = minf(cap, maxf(3.5 if w[5] else 0.0, float(w[3])) + sqrt(2.0 * 6.0 * _grip_est * maxf(0.0, float(w[4]) - 2.0)))
	if busy_l and to < me - 0.4 or busy_r and to > me + 0.4: cap = minf(cap, maxf(4.0, v - 4.0))      # hay un rival al lado: se pone detrás de él
	if state == "carrera": state = "esquivando"
	return Vector2(to, cap)


## Entrada, calle de boxes, parada en su hueco y vuelta a la pista. Devuelve false mientras aún va por el circuito.
func _pit_drive(dt: float, s: float, v: float, inp: DriverInput, others: Array) -> bool:
	var P := data.pit
	var e0 := float(P.entry[0])
	var u := fposmod(s - e0 + 500.0, data.length) - 500.0      # metros desde el principio de la entrada
	var a := float(P.entry[1]) - e0
	var x0 := float(P.exit[0]) - e0
	var x1 := float(P.exit[1]) - e0
	if u < 0.0:
		_pit_from = car.track_lat
		return false
	if u > x1:
		pit_call = false
		_bias = car.track_lat - data.sample(data.line, s)
		return false
	state = "boxes"
	_stuck = 0.0
	_pass_side = 0.0
	car.slipstream = 0.0
	var side := float(P.side)
	var done: bool = pit.get("done", false)
	var box := box_s - e0
	var lane := func(q: float) -> float:
		var hw := data.sample(data.half_width, e0 + q)
		var l := data.pit_lane_lat(e0 + q) - side * 1.3
		if q < a: return lerpf(_pit_from, l, smoothstep(0.0, a, q))
		if q > x0: return lerpf(l, side * hw * 0.45, smoothstep(x0, x1, q))
		return l + side * (4.4 * (1.0 - smoothstep(7.0, 24.0, absf(q - box))) + _dodge)
	var ahead := clampf(3.5 + v * 0.55, 5.0, 24.0)
	var at := car.to_local(data.point(e0 + u + ahead, lane.call(u + ahead)))
	var alpha := atan2(at.x, -at.z)
	inp.analog_steer = true
	inp.steer = clampf(atan((car.spec.rear_z - car.spec.front_z) * 2.0 * sin(alpha) / ahead) / car.spec.steer_lock, -1.0, 1.0)
	var lim := float(P.speed_limit) / 3.6 * 0.96
	var cap := data.sample(prof, s) * 0.9
	if u < a: cap = minf(cap, sqrt(lim * lim + 2.0 * 5.0 * _grip_est * maxf(0.0, a - u - 22.0)))
	elif u < x0: cap = lim
	if not done and u < box + 3.0: cap = minf(cap, sqrt(2.0 * 3.6 * maxf(0.0, box - u - 0.4)))
	elif not done and u < x0: cap = 0.0      # se ha pasado: para aquí mismo
	var want_dodge := 0.0
	var mid := absf(data.pit_lane_lat(s)) - 1.3
	var in_box := u > a and u < x0 and car.track_lat * side > mid + 2.6      # dentro de su hueco
	for o in others:
		if o == car: continue
		var ds := wrapf(o.track_s - s, -data.length * 0.5, data.length * 0.5)
		if in_box and done and v < 4.0 and ds < 6.0 and ds > -8.0 - o.speed * 1.6 and o.speed > 1.5 and o.track_lat * side < mid + 2.0 and o.track_lat * side > mid - 6.0:
			cap = 0.0      # para salir del hueco espera a que la calle esté libre
			continue
		var queue: bool = o.speed > 1.5 and o.track_lat * side < mid + 2.0 and o.track_lat * side > mid - 6.0 and not in_box      # va por la calle o entra a la vez: el de detrás cede
		if not queue and not in_box and o.speed > 1.0 and ds < 25.0 and o.linear_velocity.dot(data.right(s)) * side < -0.25: queue = true      # sale de su hueco
		if ds < 0.0 or (ds == 0.0 and o.get_instance_id() < car.get_instance_id()) or ds > 40.0 or absf(o.track_lat - car.track_lat) > (5.0 if queue else 2.3): continue
		if ds < 6.5 and queue:
			cap = minf(cap, maxf(0.0, o.speed - (7.5 - ds) * 0.8))
			continue
		if absf(o.speed) < 1.5 and ds > 7.0 and u > a and u < x0 - 30.0: want_dodge = 3.2 if o.track_lat * side < absf(data.pit_lane_lat(s)) + 1.0 else -1.0
		cap = minf(cap, maxf(0.0, o.speed) + sqrt(2.0 * 2.4 * maxf(0.0, ds - 7.5)))
	_dodge = move_toward(_dodge, want_dodge, dt * 2.5)
	if cap < 0.6 and v < 1.2:      # quieto: con el freno de mano, que el de pie metería la marcha atrás
		inp.throttle = 0.0
		inp.brake = 0.0
		inp.handbrake = 1.0
		return true
	inp.handbrake = 0.0
	inp.throttle = clampf((cap - v) * 0.5, 0.0, 0.5 if absf(car.track_lat - float(lane.call(u))) > 0.5 or absf(inp.steer) > 0.15 else 1.0)      # sin patinar al salir del hueco
	inp.brake = clampf((v - cap) * 0.35, 0.0, 1.0) if v > cap + 0.2 else 0.0
	return true


## Capacidad de agarre del coche a esta velocidad (neumático y carga aerodinámica) respecto al de referencia
func _cap(v: float) -> float:
	return _mu * (1.0 + _ka * v * v) / (1.0 + 3.84e-5 * v * v)


## Metros hasta la siguiente curva de verdad y su curvatura (positiva a la derecha).
func _next_corner(s: float) -> Vector2:
	var d := 0.0
	while d < 260.0:
		var c := data.sample(data.curv, s + d)
		if absf(c) > 0.0045: return Vector2(d, c)
		d += 8.0
	return Vector2(d, 0.0)


func _estimate_grip() -> float:
	var g := 0.0
	for w in car.wheels: g += minf(w.grip / (car.spec.grip_front if w.front else car.spec.grip_rear), car.spec.road_k(car.wetness, car.snow_road))
	g = lerpf(_grip_est, maxf(0.12, g * 0.25), 0.02)
	return g * (1.0 - 0.10 * absf(float(car.damage.suspension))) if absf(float(car.damage.suspension)) > 0.3 else g


## Errores humanos: pasarse de frenada, abrir la trazada o tocar el gas antes de tiempo. Más probables bajo presión.
func _mistakes(dt: float, v: float) -> void:
	_mistake = maxf(0.0, _mistake - dt)
	_next_mistake -= dt * (1.0 + 1.6 * _pressure) * (1.0 + car.wetness + car.snow_road)
	if _next_mistake <= 0.0 and v > 20.0:
		_mistake = rng.randf_range(0.7, 1.8)
		_mistake_kind = 1 + rng.randi() % 2
		mistakes += 1
		_next_mistake = rng.randf_range(25.0, 90.0) * (0.25 + 1.5 * consistency)
	if _mistake > 0.0 and state == "carrera": state = "error"


func _recover(dt: float, v: float, inp: DriverInput) -> void:
	if car.frozen_controls: return
	var fwd := data.forward(car.track_s)
	var facing := -car.global_basis.z.dot(fwd)
	if v < 1.5 and _reverse <= 0.0: _stuck += dt
	else: _stuck = maxf(0.0, _stuck - dt * 2.0)
	if moto and _stuck > 2.4:      # baja un pie, la empuja y la pone mirando a la pista
		_stuck = 0.0
		stuck_count += 1
		var at := car.global_position
		var side := data.right(car.track_s) * -signf(car.track_lat)
		car.place(Transform3D(Basis.looking_at(Vector3(fwd.x, 0, fwd.z) + side * 0.25, Vector3.UP), at + side * minf(1.2, absf(car.track_lat)) + Vector3(0, 0.05, 0)))
		return
	if _stuck > 1.8 and moto == null:
		_reverse = 2.6
		stuck_count += 1
		_stuck = 0.0
	if _reverse > 0.0:
		_reverse -= dt
		state = "recuperando"
		inp.throttle = 0.0
		inp.brake = 0.9
		inp.steer = -inp.steer if facing > 0.0 else inp.steer
	elif facing < 0.2:
		state = "recuperando"
		if moto: moto.lat_ask = INF
		inp.throttle = 0.45
		inp.brake = 0.0
		inp.steer = 1.0 if car.global_basis.x.dot(fwd) > 0.0 else -1.0
