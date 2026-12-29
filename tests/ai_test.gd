extends Node3D
## IA en pista, sin gráficos. Uso: -- <coches> <dificultad> <vueltas> <segundos máx> [clima]
var ses: RaceSession
var tr: Track
var cars := []
var t := 0.0
var limit := 200.0
var off := {}
var hits := 0
var tele := []
var ring := []
var pista := "valdoria"
var ids := ["tarvos_seren_gt"]
var e2 := 0.0
var en := 0
var emax := 0.0
var emax_s := 0.0
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	for x in a:
		if x.begins_with('coche='): ids = x.substr(6).split(',')
		elif x.begins_with('pista='): pista = x.substr(6)
		elif '=' in x: AIDriver.G[x.split('=')[0]] = float(x.split('=')[1])
	var n := int(a[0]); var diff := int(a[1]); var laps := int(a[2]); limit = float(a[3])
	tr = Track.new(); add_child(tr); await tr.load_track(pista)
	for i in n:
		var c := Car.create(ids[i % ids.size()].get_slice("+", 0), i, false, RaceSession.NAMES[i], {"eng": ids[i % ids.size()].get_slice("+", 1)} if "+" in ids[i % ids.size()] else {})
		cars.append(c); add_child(c); off[c] = 0.0
		c.collided.connect(func(dv: float, _p: Vector3) -> void: if dv > 1.0: hits += 1)
	for c in cars: if c is Moto: c.fell.connect(func(k: String) -> void: print("CAÍDA %s %s s=%d v=%d lean=%.0f° pide %.1f freno %.2f gas %.2f lat %.1f sup %d/%d slip %.2f/%.2f pitch %.2f" % [c.spec.id, k, c.track_s, c.speed * 3.6, rad_to_deg(c.lean), c.lat_ask, c.input.brake, c.input.throttle, c.track_lat, c.wheels[0].surface, c.wheels[2].surface, c.wheels[0].slip, c.wheels[2].slip, c.pitch]))
	ses = RaceSession.new(); add_child(ses)
	ses.start(RaceSession.Mode.RACE, tr, null, cars, null, laps, diff, 11)
	if a.size() > 4: for c in cars: c.wetness = float(a[4])
	if 'ayudas' in a: for c in cars: c.esc_on = true
	if 'sin_errores' in a: for c in cars: ses.ai[c]._next_mistake = 1e9
	for c in cars:
		ses.timers[c].lap_completed.connect(func(tm: float, v: bool, sc: Array) -> void: print("  %-14s %-16s vuelta %s %s  sectores %s" % [c.driver_name, c.spec.id, LapTimer.fmt(tm), "" if v else "(anulada)", sc.map(func(q: float) -> String: return "%.1f" % q)]))
	ses.finished.connect(func(r: Array) -> void:
		print("CLASIFICACIÓN"); for i in r.size(): print("  %d. %-14s %-16s %s  mejor %s  daño %.2f" % [i + 1, r[i].name, r[i].car.spec.id, LapTimer.fmt(r[i].time) if r[i].finished else "+%d v" % (laps - r[i].laps), LapTimer.fmt(r[i].best), r[i].car.total_damage()])
		_end())
func _physics_process(dt: float) -> void:
	if ses == null: return
	t += dt
	for c in cars: if absf(c.track_lat) > tr.data.sample(tr.data.half_width, c.track_s) + 1.5: off[c] += dt
	if cars.size() == 1 and int(t * 120) % 240 == 0 and tele.size() < 75:
		var c: Car = cars[0]
		tele.append("%5.0f s=%4.0f v=%3.0f obj=%3.0f lat=%5.1f/%5.1f T=%d g=%.2f %s" % [ses.timers[c].time, c.track_s, c.speed * 3.6, tr.data.sample(ses.ai[c].prof, c.track_s) * 3.6, c.track_lat, tr.data.sample(tr.data.line, c.track_s), c.wheels[2].temp, c.g_lat, ses.ai[c].state] + " a=%.1f sup=%d%d%d%d" % [ses.ai[c].dbg_a, c.wheels[0].surface, c.wheels[1].surface, c.wheels[2].surface, c.wheels[3].surface])
	if cars.size() == 1 and 'tele' in OS.get_cmdline_user_args() and ses.ai[cars[0]].stuck_count > 0: print('ATASCADO en ', int(cars[0].track_s)); _end()
	if cars.size() == 1 and cars[0].speed > 5.0:
		var e: float = absf(cars[0].track_lat - tr.data.sample(tr.data.line, cars[0].track_s))
		e2 += e * e; en += 1
		if e > emax: emax = e; emax_s = cars[0].track_s
	if "zoom" in OS.get_cmdline_user_args():
		var c: Car = cars[0]; var z := OS.get_cmdline_user_args().find("zoom")
		var A := OS.get_cmdline_user_args()
		if c.track_s > float(A[z + 1]) and c.track_s < float(A[z + 2]) and Engine.get_physics_frames() % 12 == 0 and ses.timers[c].lap == int(A[z + 3]):
			var bt := atan2(c.linear_velocity.dot(c.global_basis.x), maxf(c.speed, 2.0))
			ring.append("Z s=%4.0f v=%3.0f obj=%3.0f lat=%4.1f/%4.1f st=%5.2f thr=%.2f br=%.2f beta=%5.1f yaw=%5.2f gl=%5.2f gx=%5.2f m%d slipF=%.2f slipR=%.2f kR=%.2f %s" % [c.track_s, c.speed * 3.6, tr.data.sample(ses.ai[c].prof, c.track_s) * 3.6, c.track_lat, tr.data.sample(tr.data.line, c.track_s), c.input.steer, c.throttle_eff, c.input.brake, rad_to_deg(bt), -c.angular_velocity.y, c.g_lat, c.g_long, c.gear, c.wheels[0].slip, maxf(c.wheels[2].slip, c.wheels[3].slip), c.wheels[2].kappa, ses.ai[c].state] + " a=%.1f sup=%d%d%d%d" % [ses.ai[c].dbg_a, c.wheels[0].surface, c.wheels[1].surface, c.wheels[2].surface, c.wheels[3].surface])
			if ring.size() > 40: ring.pop_front()
			if absf(c.track_lat - tr.data.sample(tr.data.line, c.track_s)) > 3.4 or c.speed < 5.0:
				for l in ring: print(l)
				print('PRIMER FALLO'); _end()
	if t > limit: print("TIEMPO AGOTADO"); _end()
func _end() -> void:
	if "tele" in OS.get_cmdline_user_args(): for l in tele: print(l)
	var mis := 0; var ov := 0
	for c in cars: mis += ses.ai[c].mistakes; ov += ses.ai[c].overtakes_tried
	print("golpes>1 m/s: %d  errores: %d  intentos de adelantamiento: %d  fuera de pista: %s" % [hits, mis, ov, off.values().map(func(q: float) -> String: return "%.1f" % q)])
	var w: Car = cars[0]; print("neumáticos %s desgaste %s frenos %s" % [w.wheels.map(func(q: WheelState) -> int: return int(q.temp)), w.wheels.map(func(q: WheelState) -> String: return "%.3f" % q.wear), w.brake_temp.map(func(q: float) -> int: return int(q))])
	if en > 0: print("desvío medio de la trazada %.2f m, máximo %.2f m en s=%.0f" % [sqrt(e2 / en), emax, emax_s])
	get_tree().quit()
