extends Node
## Carreras urbanas sin dibujar: carrera=ensanche,muelle | todas  nivel=1  coche=id  trafico=1.0  semilla=5  vueltas=
## En el coche del jugador va la misma IA que en los rivales. Comprueba que la carrera se puede correr y ganar de verdad.
var o := {"carrera": "ensanche", "nivel": "1", "coche": "kessin_340c", "trafico": "1.0", "semilla": "5", "clima": "0", "habil": "0.95"}
var bad := 0


func check(ok: bool, what: String) -> void:
	print(("  bien  " if ok else "  FALLO ") + what)
	if not ok: bad += 1


func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if "=" in a: o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	SaveGame.set_block_signals(true)
	SaveGame.data = SaveGame._defaults()
	Settings.set_quality(int(o.get("calidad", "0")))
	var g := Roam.new()
	add_child(g)
	var ids := Array(String(o.carrera).split(",")) if o.carrera != "todas" else StreetData.index().map(func(r: Dictionary) -> String: return r.id)
	var r0 := StreetData.find(ids[0])
	for id: String in ids:      # una carrera mal escrita no puede contar como superada
		if StreetData.find(id).is_empty():
			print("RESULTADO: no existe la carrera «%s»" % id)
			get_tree().quit(1)
			return
	var cfg := Roam.default_roam()
	cfg.merge({"vehicle": o.coche, "trial": true, "uid": 0, "start": 0, "seed": 7, "traffic": float(o.trafico), "weather": int(o.clima), "hour": 12.0, "hour_speed": 0.0}, true)
	await g.build(cfg)
	for rid in ids: await _race(g, rid)
	print("RESULTADO ", "TODO CORRECTO" if bad == 0 else "%d FALLOS" % bad)
	get_tree().quit(1 if bad else 0)


func _race(g: Roam, rid: String) -> void:
	var t0 := Time.get_ticks_msec()
	if o.has("ritmo"): StreetData.find(rid).rivals = 0
	await g.start_race(rid, int(o.nivel), int(o.semilla))
	var s: StreetSession = g.session
	var st := {}
	for c: Car in s.cars: st[c] = {"hits": 0, "big": 0.0, "off": 0.0, "sleep": 0.0, "sos": 0, "where": [], "miss": 0.0}
	for c: Car in s.cars:
		c.collided.connect(func(dv: float, p: Vector3) -> void:
			if dv > 1.0:
				if o.has("contacto"): print("  ROCE %s %.1f en %.0f (%.1f) punto %s empuje %s con %s" % [c.driver_name, dv, c.track_s, c.track_lat, p, c.hit_push, c.get_colliding_bodies().map(func(b: Node) -> String: return String(b.name))])
				st[c].hits += 1
				st[c].big = maxf(st[c].big, dv)
				if o.has("traza") and dv > 9.0 and st[c].get("told", 0) < 1:
					st[c].told = 1
					print("  CHOQUE %.0f m/s de %s en %.0f" % [dv, c.driver_name, c.track_s])
					for l in get_meta("tape").get(c, []): print(l)
				if st[c].where.size() < 4: st[c].where.append("%.1f@%d(%.1f)" % [dv, c.track_s, c.track_lat]))
	s._give_ai(g.player, float(o.habil), 0.6, 0.9, 3)
	if s.road.kind == "drag": s.ai[g.player].home_bias = s.road.lane_of(s.cars.find(g.player))
	for c: Car in s.cars: print("     nivel %-14s %.3f %s" % [c.driver_name, s.ai[c].skill, c.spec.id])
	if o.has("fotos"):
		await _shots(g, s)
		return
	var s_from: float = g.player.track_s
	var load_ := Time.get_ticks_msec() - t0
	var done := []
	s.finished.connect(func(r: Array) -> void: done.append(r))
	var talk := []
	s.message.connect(func(t: String, k: String) -> void: if k != "gate": talk.append(t))
	var lim := 60.0 + s.road.lap_len() * s.laps / 9.0
	var resets := [0]
	var tape := {}
	set_meta("tape", tape)
	var tick := 0
	while done.is_empty() and s.clock < lim:
		await get_tree().physics_frame
		tick += 1
		if o.has("traza") and tick % 24 == 0:
			for c: Car in s.cars:
				var near := ""
				for h in s.haz:
					var ds := wrapf(float(h[0]) - c.track_s, -s.road.length * 0.5, s.road.length * 0.5)
					if ds > -8.0 and ds < 260.0: near += " [%.0f m lat %.1f v %.0f hl %.1f hw %.1f vl %.1f]" % [ds, h[1], h[2], h[3], h[4], h[5]]
				for q: Car in s.cars:
					var ds := wrapf(q.track_s - c.track_s, -s.road.length * 0.5, s.road.length * 0.5)
					if q != c and absf(ds) < 14.0: near += " {%.0f m lat %.1f v %.0f}" % [ds, q.track_lat, q.speed]
				var l: Array = tape.get_or_add(c, [])
				var on := 0
				for w in c.wheels: on += int(w.load_n > 1.0)
				l.append("       s %.0f lat %.1f v %.0f → %.1f %s gas %.1f freno %.1f dir %.2f/%.2f β %.2f giro %.2f pide %.1f lat %.1f agarre %.2f ap %d eje %d %s" % [c.track_s, c.track_lat, c.speed, s.ai[c].lat_target, s.ai[c].state, c.input.throttle, c.input.brake, c.input.steer, c.steer_state, atan2(c.linear_velocity.dot(c.global_basis.x), maxf(c.speed, 2.0)), -c.angular_velocity.y, s.ai[c].dbg_a, c.g_lat * 9.81, s.ai[c]._grip_est, on, c.on_track_wheels, ("(lejos)" if s.asleep.has(c) else "") + near])
				var z: Dictionary = st[c]
				z.still = float(z.get("still", 0.0)) + 0.2 if c.speed < 1.5 and s.clock > 8.0 and not s.finish_order.has(c) else 0.0
				if z.still > 0.9 and z.still < 1.15:
					print("  PARADO %s en %.0f lat %.1f lejos %s" % [c.driver_name, c.track_s, c.track_lat, s.asleep.has(c)])
					for q in l.slice(-10): print(q)
				if l.size() > 18: l.pop_front()
		for c: Car in s.cars:
			if s.asleep.has(c): st[c].sleep += 1.0 / 120.0
			if absf(c.track_lat) > s.road.sample(s.road.half_width, c.track_s) + 0.8: st[c].off += 1.0 / 120.0
			if s.timers[c].missed and not s.finish_order.has(c): st[c].miss += 1.0 / 120.0
	print("== %s · %.1f km · tráfico %d · carga %d ms · %.0f s de reloj" % [s.def.name, s.def.km, g.traffic.cars.size(), load_, (Time.get_ticks_msec() - t0) / 1000.0])
	if done.is_empty():
		for c: Car in s.cars: print("     %-14s %-22s s %.0f lat %.1f v %.0f prog %.0f ctrl %d %s" % [c.driver_name, c.spec.id, c.track_s, c.track_lat, c.speed * 3.6, s.timers[c].progress, s.timers[c].next, s.ai[c].state])
	else:
		for r in done[0]:
			var q: Dictionary = st[r.car]
			print("     %-14s %-20s %9s  golpes %d (%.1f) fuera %.1f s · lejos %.0f s · atascos %d · sin control %.0f s  %s" % [r.name, r.car.spec.id, LapTimer.fmt(r.time) if r.finished else "--", q.hits, q.big, q.off, q.sleep, s.ai[r.car].stuck_count, q.miss, " ".join(q.where)])
	check(not done.is_empty(), "%s termina" % s.def.name)
	if not done.is_empty():
		check(done[0].all(func(r: Dictionary) -> bool: return r.finished), "llegan todos")
		check(s.finish_order.has(g.player), "el coche del jugador completa el recorrido con todos sus controles")
	if o.has("ritmo") and not done.is_empty(): _fit(s, s_from, float(done[0][0].time))
	g.end_race()
	check(g.cars.size() == 1 and g.session == null and not g.goals.busy, "la ciudad vuelve a lo suyo")
	await get_tree().physics_frame


## Cuánto tardaría este coche en modo lejano con distintos ajustes, para compararlo con lo que ha tardado de verdad
func _fit(s: StreetSession, from: float, real: float) -> void:
	var c: Car = s.player
	var dr: AIDriver = s.ai[c]
	var goal := (s.road.lap_len() * s.laps) + fposmod(s.road.start_s - from, s.road.length)
	for v in [0.88, 0.90, 0.92, 0.94, 0.96]:
		for p in [0.55, 0.65, 0.75, 0.85]:
			for a in [5.0, 6.5, 8.0]:
				for b in [6.0, 8.0, 10.0]:
					StreetSession.PACE = {"v": v, "p": p, "a": a, "b": b}
					var q := 0.0
					var w := 0.0
					var t := 0.2
					while q < goal and t < 900.0:
						w = StreetSession.far_speed(c.spec, w, StreetSession.far_target(s.road, c, dr, from + q), 1.0 / 30.0)
						q += w / 30.0
						t += 1.0 / 30.0
					print("AJUSTE %s %s %.3f %.3f %.2f %.2f %.1f %.1f" % [s.def.id, c.spec.id, real, t, v, p, a, b])


## Capturas en los segundos de carrera pedidos (a=…); entre una y otra no se dibuja, para ir deprisa
func _shots(g: Roam, s: StreetSession) -> void:
	var k := 0
	g.rig.set_mode(int(o.get("vista", "2")))
	var marks: Array = Array(String(o.get("a", "-1.5,3,12,30")).split(","))
	for t in marks:
		RenderingServer.render_loop_enabled = false
		if t == "meta" or String(t).begins_with("s"):
			var at := s.road.finish - 45.0 if t == "meta" else float(String(t).substr(1))
			g.world.fill(s.road.center(at))
			g.player.place(s.ground(s.road.frame(at, 0.0, 0.1)), 25.0)
			for i in 10: await get_tree().physics_frame
			g.rig.follow_reset()
			for i in 40: await get_tree().physics_frame
		else:
			while s.clock < float(t) and (s.state != RaceSession.State.GRID or float(t) > -2.0):
				await get_tree().physics_frame
				if float(t) < 0.0 and g.hud._lights >= 3: break
		RenderingServer.render_loop_enabled = true
		for i in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		im.save_png("%s/%s_%d.png" % [o.fotos, s.def.id, k])
		print("captura %s t=%.1f s=%.0f" % [s.def.id, s.clock, g.player.track_s])
		k += 1
