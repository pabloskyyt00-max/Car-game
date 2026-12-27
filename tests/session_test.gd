extends Node3D
## Reglas de la sesión. Partes: «crono» (récord, fantasma, sectores, guardado), «boxes», «teclado» (piloto con pulsaciones
## digitales, como una persona con teclado), «adelantar» (un élite sale detrás de tres aficionados) y «salidas» (arrancan todos
## los modelos, en seco y en mojado, de principiante a élite, sin que nadie se quede en la parrilla ni meta la marcha atrás).
var tr: Track
var ses: RaceSession
var car: Car
var fails := 0


func _ok(t: String, v: bool) -> void:
	print("%s %s" % ["OK  " if v else "MAL ", t])
	if not v: fails += 1


func _ready() -> void:
	var part: String = OS.get_cmdline_user_args()[0]
	tr = Track.new()
	add_child(tr)
	await tr.load_track("valdoria")
	if part.begins_with("salidas"): await _salidas(int(part.substr(7)))      # salidas0…salidas3: un cuarto del catálogo cada una
	else: await call("_" + part)
	print("RESULTADO %s: %s" % [part.to_upper(), "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails])
	get_tree().quit(fails)


func _mk(mode: int, n: int, laps: int, player_slot := 0, diff := 0) -> void:
	var cars := []
	for i in n:
		var c := Car.create("tarvos_seren_gt", i, i == player_slot, "Tú" if i == player_slot else RaceSession.NAMES[i])
		cars.append(c)
		add_child(c)
		if i == player_slot: car = c
	ses = RaceSession.new()
	add_child(ses)
	ses.start(mode, tr, null, cars, car, laps, diff, 7)


func _secs(t: float) -> void:
	for i in int(t * 60.0): await get_tree().process_frame


func _crono() -> void:
	_mk(RaceSession.Mode.TIME_TRIAL, 1, 0)
	ses._give_ai(car, 0.97, 0.3, 1.0, 3)
	var lt: LapTimer = ses.timers[car]
	var got := []
	lt.lap_completed.connect(func(t: float, v: bool, s: Array) -> void: got.append([t, v, s]))
	var g := 0
	while got.size() < 2 and g < 60 * 300:
		g += 1
		await get_tree().process_frame
	_ok("dos vueltas cronometradas", got.size() == 2)
	_ok("vuelta de referencia %s: medalla de %s y %s ganados" % [LapTimer.fmt(ses.ref_lap), Career.MEDALS[int(SaveGame.data.medals.values()[0]) - 1][0], Career.fmt(int(SaveGame.data.stats.earned))], int(SaveGame.data.medals.values()[0]) == 3 and Career.money() > Career.START_MONEY)
	for l in got:
		print("     %s válida=%s sectores %s" % [LapTimer.fmt(l[0]), l[1], l[2]])
		_ok("tres sectores que suman la vuelta", l[2].size() == 3 and absf(l[2][0] + l[2][1] + l[2][2] - l[0]) < 0.002)
	var best := INF
	for l in got: if l[1]: best = minf(best, l[0])
	SaveGame.load_game()
	var rec := SaveGame.get_record("valdoria", "tarvos_seren_gt", false)
	_ok("récord guardado en disco %s" % LapTimer.fmt(float(rec.get("time", 0))), absf(float(rec.get("time", 0)) - best) < 0.001)
	ses.ghost_ref = rec.get("ghost", [])
	_ok("fantasma grabado (%d muestras)" % (ses.ghost_ref.size() / 7), absf(ses.ghost_ref.size() / 70.0 - best) < 0.3)
	var worst := 0.0
	for t in range(1, int(best) - 1):
		var x: Transform3D = ses.ghost_at(t + 0.05)
		worst = maxf(worst, absf(tr.data.project(x.origin).y))
	_ok("el fantasma recorre la pista (desvío máx. %.1f m)" % worst, worst < 10.0)


func _boxes() -> void:
	_mk(RaceSession.Mode.RACE, 1, 3)
	while ses.state != RaceSession.State.RUNNING: await get_tree().process_frame
	var s0 := float(tr.data.pit.lane[0]) + 40.0
	car.damage.engine = 0.5
	car.damage.aero = 0.4
	for w in car.wheels: w.wear = 0.6
	car.place(tr.data.frame(s0, tr.data.pit_lane_lat(s0), 0.05), 30.0)
	await _secs(0.5)
	_ok("detecta la entrada en boxes", ses.pit[car]["in"])
	_ok("sanciona el exceso de velocidad (+%d s)" % int(ses.penalties[car]), float(ses.penalties[car]) == 5.0)
	car.input.brake = 1.0
	await _secs(2.5)
	car.input.brake = 0.3
	var need := ses.pit_time(car)
	await _secs(1.0)
	_ok("la parada no es instantánea (necesita %.1f s)" % need, car.wheels[0].wear > 0.5)
	await _secs(need + 1.5)
	_ok("la parada queda apuntada para descontarla del premio (%s)" % Career.fmt(ses.pit_bill), ses.pit_bill > Career.tyre_price(car.spec, car.spec.compound))
	_ok("neumáticos nuevos y coche reparado", car.wheels[0].wear < 0.01 and car.total_damage() < 0.01)
	_ok("el suelo de boxes es sólido", car.on_track_wheels >= 0 and car.wheels.all(func(w: WheelState) -> bool: return w.contact))


func _teclado() -> void:
	_mk(RaceSession.Mode.TIME_TRIAL, 1, 0)
	var dr := AIDriver.new()
	dr.setup(car, tr.data, 0.25, 0.3, 1.0, 5)
	dr._next_mistake = 1e9
	car.steer_assist = 1.0
	ses.set_physics_process(false)
	var lt: LapTimer = ses.timers[car]
	var best := []
	lt.lap_completed.connect(func(t: float, v: bool, _s: Array) -> void: best.append([t, v]))
	var h := [0.0, 0.0, 0.0]
	var out := 0.0
	var k := 0
	while best.is_empty() and k < 120 * 240:
		k += 1
		await get_tree().physics_frame
		var pr := tr.data.project(car.global_position, car.track_s)
		car.track_s = pr.x
		car.track_lat = pr.y
		lt.update(1.0 / 120.0, pr.x, pr.y, car.speed, car.on_track_wheels)
		dr.drive(1.0 / 120.0, [car])
		if absf(pr.y) > tr.data.sample(tr.data.half_width, pr.x) + 2.0: out += 1.0 / 120.0
		if k % 8 == 0:      # una persona corrige unas 15 veces por segundo como mucho
			var e: float = car.input.steer - car.steer_state
			h[0] = signf(car.input.steer) if absf(car.input.steer) > absf(car.steer_state) + 0.03 or (absf(e) > 0.05 and signf(e) == signf(car.input.steer)) else (signf(e) if absf(e) > 0.12 else 0.0)
			h[1] = 1.0 if car.input.throttle > 0.4 else 0.0
			h[2] = 1.0 if car.input.brake > 0.25 else 0.0
		car.input.steer = h[0]
		car.input.throttle = h[1]
		car.input.brake = h[2]
		car.input.analog_steer = false
	_ok("vuelta completa con teclado: %s" % (LapTimer.fmt(best[0][0]) if best.size() else "no llegó, s=%.0f" % car.track_s), best.size() == 1)
	_ok("tiempo fuera de pista %.1f s" % out, out < 6.0)


func _adelantar() -> void:
	_mk(RaceSession.Mode.RACE, 4, 2, 3, 0)
	ses._give_ai(car, 0.99, 0.8, 1.0, 9)
	var hits := [0]
	car.collided.connect(func(dv: float, _p: Vector3) -> void: if dv > 1.0: hits[0] += 1)
	var log := []
	var last := 4
	for i in 60 * 235:
		await get_tree().process_frame
		var p := ses.position_of(car)
		if i % 60 == 0 and i > 900 and "traza" in OS.get_cmdline_user_args() and i < 5400:
			var a: Car = ses.order[maxi(0, p - 2)]
			var d: AIDriver = ses.ai[car]
			print("s=%4.0f v=%3.0f va=%3.0f gap=%5.1f lat=%4.1f/%4.1f rival=%4.1f bias=%4.1f thr=%.1f br=%.1f %s" % [car.track_s, car.speed * 3.6, a.speed * 3.6, ses.timers[a].progress - ses.timers[car].progress, car.track_lat, tr.data.sample(tr.data.line, car.track_s), a.track_lat, d._bias, car.input.throttle, car.input.brake, d.state])
		if p != last:
			log.append("P%d a los %.0f s (s=%.0f)" % [p, ses.clock, car.track_s])
			last = p
		if last == 1 and ses.timers[car].lap >= 2: break
	print("     ", log)
	_ok("remonta de la 4ª a la %dª posición" % last, last == 1)
	_ok("golpes fuertes del coche: %d, daño %.2f" % [hits[0], car.total_damage()], car.total_damage() < 0.25)


## Partida dañada, coche fuera de pista, lluvia que llega a mitad de carrera y jugador que no se mueve.
func _varios() -> void:
	SaveGame.data.money = 777
	SaveGame.save_game()
	SaveGame.save_game()
	var f := FileAccess.open(SaveGame.PATH, FileAccess.WRITE)
	f.store_string("{\"version\": 2, \"money\": 5, \"gar")
	f.close()
	SaveGame.load_game()
	_ok("partida cortada: se recupera la copia de seguridad", int(SaveGame.data.money) == 777)
	for p in [SaveGame.PATH, SaveGame.PATH + ".bak"]:
		f = FileAccess.open(p, FileAccess.WRITE)
		f.store_string("basura")
		f.close()
	SaveGame.load_game()
	_ok("partida y copia ilegibles: empieza de cero sin fallar", int(SaveGame.data.stats.races) == 0 and SaveGame.data.has("records"))
	SaveGame.save_game()

	var at := Atmosphere.new()
	add_child(at)
	at.setup(0, 12.0)
	var cars := []
	for i in 4:
		var c := Car.create("tarvos_seren_gt", i, i == 3, "Tú" if i == 3 else RaceSession.NAMES[i])
		cars.append(c)
		add_child(c)
	car = cars[3]
	ses = RaceSession.new()
	add_child(ses)
	var got := []
	ses.finished.connect(func(r: Array) -> void: got.append(r))
	ses.start(RaceSession.Mode.RACE, tr, at, cars, car, 1, 2, 5)
	while ses.state != RaceSession.State.RUNNING: await get_tree().process_frame
	car.place(tr.data.frame(900.0, 24.0, 0.3), 0.0)
	await _secs(1.0)
	ses.reset_to_track(car)
	await _secs(1.0)
	var pr := tr.data.project(car.global_position)
	_ok("recolocar devuelve el coche a la pista (lateral %.1f m)" % pr.y, absf(pr.y) < 3.5 and car.on_track_wheels == 4)
	await _secs(20.0)
	var dry: float = cars[0].wheels[0].grip
	at.weather = 3
	var g := 0
	while got.is_empty() and g < 60 * 260:
		g += 1
		car.input.throttle = 0.0
		car.input.brake = 1.0
		await get_tree().process_frame
	_ok("la lluvia moja la pista (%.2f) y baja el agarre (%.2f → %.2f)" % [at.wetness, dry, cars[0].wheels[0].grip], at.wetness > 0.5 and cars[0].wheels[0].grip < dry - 0.1)
	_ok("la carrera se cierra aunque el jugador no llegue", got.size() == 1)
	if got.is_empty(): return
	for r in got[0]: print("     %-12s %s llegó=%s" % [r.name, LapTimer.fmt(r.time), r.finished])
	_ok("los rivales terminan bajo la lluvia", got[0].filter(func(r: Dictionary) -> bool: return r.finished and not r.player).size() == 3)
	_ok("el jugador parado no figura como llegado ni gana", not got[0][3].finished and got[0][3].player and int(SaveGame.data.stats.wins) == 0 and int(SaveGame.data.stats.races) == 1)


func _salidas(part: int) -> void:
	var all := VehicleSpec.list_ids()
	var ids := []
	for i in all.size(): if i % 4 == part: ids.append(all[i])
	for wet: float in [0.0, 0.5, 1.0]:
		for turn in 2:
			var cars := []
			for i in ids.size():
				var c := Car.create(ids[(i + turn * 5) % ids.size()], i, i == 0, RaceSession.NAMES[i])
				cars.append(c)
				add_child(c)
			ses = RaceSession.new()
			add_child(ses)
			ses.start(RaceSession.Mode.RACE, tr, null, cars, null, 1, turn * 3, 5 + turn)
			for c: Car in cars: c.wetness = wet
			var from := cars.map(func(c: Car) -> float: return ses.timers[c].progress)
			var back := 0
			var t := 0.0
			while ses.clock < 9.0 and t < 40.0:
				await get_tree().physics_frame
				t += 1.0 / 120.0
				for c: Car in cars: if c.speed < -0.8: back += 1
			var slow := cars.filter(func(c: Car) -> bool: return ses.timers[c].progress - from[cars.find(c)] < 60.0)
			var worst: float = cars.map(func(c: Car) -> float: return ses.timers[c].progress - from[cars.find(c)]).min()
			_ok("salida con agua %.1f, nivel %d: a los 9 s el más lento ha recorrido %.0f m" % [wet, turn * 3, worst], slow.is_empty() and back == 0)
			for c: Car in slow: print("     se queda: ", c.spec.id, " ", snappedf(c.speed * 3.6, 1), " km/h, marcha ", c.gear, ", atascos ", ses.ai[c].stuck_count, ", daño ", snappedf(c.total_damage(), 0.01))
			ses.queue_free()
			for c in cars: c.queue_free()
			for i in 3: await get_tree().process_frame
