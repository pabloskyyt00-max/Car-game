extends Node
## La máquina corre un tramo de punta a punta con el mismo coche que el jugador y se compara con el tiempo calculado.
## -- tramos=a,b,… coche=<id> gomas=<compuesto> habil=0.9 clima=0 traza
func _ready() -> void:
	var o := {"habil": "0.9", "clima": "0", "coche": "", "gomas": "", "tramos": "cortijo"}
	for a in OS.get_cmdline_user_args():
		var q := a.split("=")
		o[q[0]] = q[1] if q.size() > 1 else "1"
	RenderingServer.render_loop_enabled = false
	Settings.data.damage = false
	Settings.data.cloud_asked = true
	for sid in String(o.tramos).split(","): await _run(sid, o)
	get_tree().quit()


func _run(sid: String, o: Dictionary) -> void:
	var white: bool = StageData.info(sid).surface == "nieve"
	var gom: String = o.gomas if o.gomas != "" else ("Nieve con clavos" if white else ("Rally asfalto" if StageData.info(sid).surface == "asfalto" else "Tierra blanda"))
	var id: String = o.coche if o.coche != "" else "tarvos_seren_gt"
	for k in AIDriver.G: if o.has(k): AIDriver.G[k] = float(o[k])
	var g := Game.new()
	get_tree().root.add_child.call_deferred(g)
	await get_tree().process_frame
	var tune := {"compound": gom}
	if o.has("lead"): RallySession.LEAD = float(o.lead)
	if o.has("rally"): tune.rally = {"kit": 1, "susp": 2}
	if o.has("piezas"):      # piezas=kit:1,susp:3,guard:2
		tune.rally = {}
		for q in String(o.piezas).split(",", false): tune.rally[q.get_slice(":", 0)] = int(q.get_slice(":", 1))
	Settings.data.damage = o.has("dano")
	g.build({"mode": 1, "track": Circuits.HOME, "stage": sid, "vehicle": id, "look": Look.of({}), "uid": 0, "trial": true, "tune": tune, "laps": 1, "rivals": 0, "kind": 0, "difficulty": 1, "weather": int(o.clima), "hour": 13.0, "grid": 0, "hour_speed": 0.0, "seed": 5,
		"autopilot": {"skill": float(o.habil)}})
	while not g.ready_to_run: await get_tree().process_frame
	var s: RallySession = g.session
	var sd := s.sd
	var calc := Perf.stage(g.player.spec, sd)
	var st := {"top": 0.0, "off": 0.0, "air": 0.0, "slip": 0.0, "n": 0, "hit": 0.0, "where": []}
	var told := []
	s.message.connect(func(t: String, k: String) -> void: if k == "warn": told.append("%s@%d" % [t.left(22), g.player.track_s]))
	g.player.collided.connect(func(dv: float, _p: Vector3) -> void:
		if dv > 2.0:
			st.hit = maxf(st.hit, dv)
			if o.has("golpe") and st.where.size() < 6:
				for b in g.player.get_colliding_bodies():
					print("  golpe s %d lat %.1f/%.1f con %s capa %d hijos %s normal %s" % [g.player.track_s, g.player.track_lat, sd.sample(sd.half_width, g.player.track_s), b.get_class(), b.collision_layer, b.get_child_count(), g.player.global_basis.inverse() * (_p - g.player.global_position)])
			if st.where.size() < 5: st.where.append("%.0f@%d" % [dv, g.player.track_s]))
	var shots := Array(String(o.get("fotos", "")).split(",", false)).map(func(x: String) -> float: return float(x))
	if o.has("camara"):
		for k in int(o.camara): g.rig.next()
	var over := [false]
	s.finished.connect(func(_r: Array) -> void: over[0] = true)
	if o.has("caida"):      # se deja caer el coche desde esas alturas y se mira qué se rompe
		while s.state != RaceSession.State.RUNNING: await get_tree().physics_frame
		s.ai.clear()
		for h in String(o.caida).split(","):
			g.player.place(sd.frame(sd.start_s + 40.0, 0.0, float(h)), 22.0)
			g.player.damage.suspension = 0.0
			g.player.damage.engine = 0.0
			var dv := [0.0]
			var f := func(x: float) -> void: dv[0] = maxf(dv[0], x)
			g.player.landed.connect(f)
			for k in 240: await get_tree().physics_frame
			g.player.landed.disconnect(f)
			print("  %-24s desde %s m: toca a %.1f m/s, suspensión %.1f %%, motor %.1f %%" % [o.get("piezas", "de serie"), h, dv[0], absf(g.player.damage.suspension) * 100.0, g.player.damage.engine * 100.0])
		g.queue_free()
		return
	var last_s := 0.0
	var lat2 := 0.0
	var cnt := 0
	var tr := 0.0
	while not over[0] and s.clock < 420.0:
		await get_tree().physics_frame
		if not shots.is_empty() and (g.player.track_s >= shots[0] and s.state == RaceSession.State.RUNNING or shots[0] < 0.0 and s.state == RaceSession.State.LIGHTS and s._count == 3):
			RenderingServer.render_loop_enabled = true
			for k in 5: await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s_%d.png" % [o.salida, int(shots.pop_front())])
			RenderingServer.render_loop_enabled = false
			if shots.is_empty(): return
		if s.state != RaceSession.State.RUNNING: continue
		var c := g.player
		st.top = maxf(st.top, c.speed)
		if absf(c.track_lat) > sd.sample(sd.half_width, c.track_s) + 0.4: st.off += 1.0 / 120.0
		if c.wheels.all(func(w: WheelState) -> bool: return not w.contact): st.air += 1.0 / 120.0
		tr += 1.0 / 120.0
		lat2 += pow(c.track_lat - sd.sample(sd.line, c.track_s), 2)
		cnt += 1
		if o.has("aire") and st.air > last_s + 0.15:
			last_s = st.air
			print("  aire s %4d v %3d sobre el camino %.2f lat %.1f vy %.1f" % [c.track_s, c.speed * 3.6, c.global_position.y - sd.point(c.track_s, c.track_lat).y, c.track_lat, c.linear_velocity.y])
		if o.has("traza") and tr > float(o.traza):
			tr = 0.0
			print("  s %4d v %3d lat %5.1f/%.1f linea %5.1f obj %3d est %.2f vol %5.2f gas %.2f fre %.2f beta %5.2f %s" % [c.track_s, c.speed * 3.6, c.track_lat, sd.sample(sd.half_width, c.track_s), sd.sample(sd.line, c.track_s), sd.sample(s.ai[c].prof, c.track_s) * 3.6, s.ai[c]._grip_est, c.input.steer, c.input.throttle, c.input.brake, atan2(c.linear_velocity.dot(c.global_basis.x), maxf(c.speed, 2.0)), s.ai[c].state])
	var lt: StageTimer = s.timers[g.player]
	print("%.2f " % RallySession.LEAD, "%-11s %-16s hábil %s  %s  %s calc %s  x%.3f  media %3.0f km/h punta %3.0f  fuera %.1f s  aire %.1f s  notas %d/%d  rescates %d  atajos %d  golpes %d máx %.0f %s %s desvío %.2f" % [sid, gom, o.habil, "META" if lt.done else "NO LLEGA (%d de %d)" % [g.player.track_s, sd.finish],
		LapTimer.fmt(lt.last), LapTimer.fmt(calc[-1]), lt.last / calc[-1], (sd.finish - sd.start_s) / maxf(lt.last, 1.0) * 3.6, st.top * 3.6, st.off, st.air, s.note, sd.notes.size(), s.resets, s.cuts, s.hits, st.hit, st.where, told.slice(0, 6), sqrt(lat2 / maxi(cnt, 1))])
	if o.has("dano"):
		print("    %s: %.0f kg, centro a %.0f cm, recorrido %.0f cm, daños motor %.0f %% caja %.0f %% carrocería %.0f %% suspensión %.0f %%" % [o.get("piezas", "de serie"), g.player.mass, g.player.spec.cg_height * 100.0, g.player.spec.travel * 100.0, g.player.damage.engine * 100.0, g.player.damage.gearbox * 100.0, g.player.damage.aero * 100.0, g.player.damage.suspension * 100.0])
	g.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
