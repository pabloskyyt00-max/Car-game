extends Node
## Carreras ilegales sin dibujar. prueba=reglas | carrera (carrera=id,id|todas) | huida | cogido | rival | dejarlo   [coche=id] [apuesta=0..3] [semilla=]
var o := {"prueba": "reglas", "carrera": "callejones", "coche": "kessin_340c", "apuesta": "1", "semilla": "5", "habil": "0.95", "trafico": "1.0", "calidad": "0", "policia": "0"}
var bad := 0
var g: Roam
var uid := 0


func ok(v: bool, what: String) -> void:
	print(("  bien  " if v else "  FALLO ") + what)
	if not v: bad += 1


func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if "=" in a: o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	SaveGame.set_block_signals(true)
	SaveGame.data = SaveGame._defaults()
	Settings.set_quality(int(o.calidad))
	SaveGame.data.money = 20000000
	uid = Career.buy(o.coche, 0)
	SaveGame.data.money = 400000
	if o.prueba == "reglas": _rules()
	else:
		Outlaw.data().rep = 400
		g = Roam.new()
		add_child(g)
		var cfg := Roam.default_roam()
		cfg.merge({"start": 0, "seed": 7, "traffic": float(o.trafico), "weather": 0, "hour": 12.0, "hour_speed": 0.0, "police": int(o.policia)}, true)
		await g.build(cfg)
		await call("_" + String(o.prueba))
	print("RESULTADO ", "TODO CORRECTO" if bad == 0 else "%d FALLOS" % bad)
	get_tree().quit(1 if bad else 0)


func step(n := 1) -> void: for i in n: await get_tree().physics_frame


# --- Las cuentas -----------------------------------------------------------------------------------------------------------
func _rules() -> void:
	Outlaw.rng.seed = 11
	Outlaw.rng.set_meta("on", true)
	ok(Outlaw.index().size() >= 8, "%d rutas ilegales" % Outlaw.index().size())
	var legal := StreetData.index().map(func(r: Dictionary) -> String: return r.id)
	for r in Outlaw.index():
		var d := StreetData.load_race(r.id)
		ok(not r.id in legal and d.n > 100 and int(r.night) == 1 and float(r.traffic) > 0.0, "%s: ruta propia, de noche y con tráfico" % r.name)
		for q in StreetData.index(): if q.path == r.path: ok(false, "%s copia %s" % [r.name, q.name])
	# riesgo
	ok(is_equal_approx(Outlaw.risk(), Outlaw.RISK), "sin antecedentes, %d %%" % roundi(Outlaw.risk() * 100.0))
	var n := {"": 0, "me": 0, "rival": 0}
	for i in 3000:
		Outlaw.data().hot = []
		SaveGame.data.money = 400000
		n[Outlaw.enter("callejones", 0, uid).cop] += 1
	var f: float = 1.0 - n[""] / 3000.0
	ok(absf(f - Outlaw.RISK) < 0.02 and absf(n.me / float(n.me + n.rival) - Outlaw.FOR_ME) < 0.05, "en 3.000 carreras aparecen en el %.1f %%, y a por ti en el %.1f %%" % [f * 100.0, n.me / 30.0])
	var now := Time.get_unix_time_from_system()
	Outlaw.data().hot = range(20).map(func(i: int) -> float: return now - i * 10.0)
	ok(is_equal_approx(Outlaw.risk(), Outlaw.TOP_RISK), "por muchas que corras no pasa del %d %%" % roundi(Outlaw.TOP_RISK * 100.0))
	ok(is_equal_approx(Outlaw.risk(now + Outlaw.COOL + 5.0), Outlaw.RISK), "y se olvida en %d minutos" % int(Outlaw.COOL / 60.0))
	Outlaw.data().hot = []
	# apostar
	SaveGame.data.money = 400000
	ok(Outlaw.cannot(0, uid) == "" and Outlaw.cannot(1, uid) != "" and Outlaw.cannot(3, uid) != "", "de entrada solo la apuesta pequeña: %s" % Outlaw.cannot(1, uid))
	ok(Outlaw.cannot(0, uid, true) != "" and Outlaw.cannot(0, 999) != "", "con un coche prestado, no")
	SaveGame.data.money = 500
	ok(Outlaw.enter("callejones", 0, uid).is_empty() and Career.money() == 500, "sin dinero no se apuesta")
	SaveGame.data.money = 100000
	Outlaw.rig = {"cop": ""}
	var b := Outlaw.enter("callejones", 0, uid)
	ok(b.size() > 0 and Career.money() == 99000, "la apuesta se paga al entrar")
	var out := Outlaw.settle(b, 1, 95.0, 5)
	ok(Career.money() == 99000 + Outlaw.pot(Outlaw.find("callejones"), 0) + _sum(out.done) and out.total == Career.money() - 100000, "ganar: +%s en total, cuadra" % Career.fmt(out.total))
	ok(int(Outlaw.data().rep) == Outlaw.WIN[0] and Outlaw.data().best.callejones == 1 and SaveGame.data.achievements.has("clandestino"), "respeto y logro")
	var m0 := Career.money()
	b = Outlaw.enter("callejones", 0, uid)
	out = Outlaw.settle(b, 2, 99.0, 5)
	ok(Career.money() == m0 + _sum(out.done), "segundo: recuperas lo tuyo")
	m0 = Career.money()
	b = Outlaw.enter("caraacara", 0, uid)
	out = Outlaw.settle(b, 2, 99.0, 2)
	ok(Career.money() == m0 - 1000 + _sum(out.done) and out.total == Career.money() - m0, "segundo de dos: pierdes")
	b = Outlaw.enter("callejones", 0, uid)
	out = Outlaw.settle(b, 0)
	ok(out.lines[0][1] == 0 and out.lines[1][1] == -1000, "sin llegar a meta: pierdes")
	for r in Outlaw.index(): for k in 4: if Outlaw.pot(r, k) <= int(Outlaw.STAKES[k][0]) or Outlaw.pot(r, k) > int(Outlaw.STAKES[k][0]) * (int(r.rivals) + 1): ok(false, "bote imposible en %s" % r.name)
	# el depósito
	Outlaw.data().rep = 800
	ok(Outlaw.rank() == Outlaw.RANKS.size() - 1 and Outlaw.cannot(3, uid) == "", "con fama se abre la apuesta grande")
	Outlaw.rig = {"cop": "me", "seize": 1.0}
	var c := Career.car(uid)
	c.dmg.engine = 0.31
	c.up = {"engine": 2}
	c.km = 123.5
	b = Outlaw.enter("callejones", 3, uid)
	m0 = Career.money()
	var q := Outlaw.nabbed(b, 3)
	ok(q.seized and Career.garage().is_empty() and Outlaw.held().size() == 1 and Career.money() == m0, "te quitan el coche: %s" % q.car)
	ok(int(SaveGame.data.current) == 0 and Career.current().is_empty() and Career.taken() == 1, "sin coche al volante, y la plaza sigue ocupada")
	var j: Dictionary = JSON.parse_string(JSON.stringify(SaveGame.data))
	SaveGame._adopt(j)
	ok(Outlaw.held().size() == 1 and int(Outlaw.held()[0].car.uid) == uid and int(SaveGame.data.next_uid) > uid, "se guarda y se carga con la partida")
	SaveGame.data.money = 49999
	ok(not Outlaw.redeem(uid) and Outlaw.cannot_redeem() != "", "con 49.999 no sale: %s" % Outlaw.cannot_redeem())
	SaveGame.data.money = 61000
	ok(Outlaw.cannot_owe() != "", "quien puede pagar, paga")
	ok(Outlaw.redeem(uid) and Career.money() == 11000 + 2000 and Outlaw.held().is_empty(), "sacarlo cuesta 50.000 justos (y salta un logro de 2.000)")
	c = Career.car(uid)
	ok(is_equal_approx(float(c.dmg.engine), 0.31) and int(c.up.engine) == 2 and is_equal_approx(float(c.km), 123.5) and int(SaveGame.data.current) == uid, "vuelve tal como estaba, y es tu coche")
	SaveGame.data.money = 30000
	b = Outlaw.enter("callejones", 0, uid)
	Outlaw.nabbed(b, 5)
	ok(Outlaw.owe(uid) and Outlaw.debt() == 50000 and Career.garage().size() == 1, "sin dinero, a plazos: el coche ya")
	ok(Outlaw.cannot(0, uid) != "", "con deudas no se apuesta: %s" % Outlaw.cannot(0, uid))
	m0 = Career.money()
	Career.earn(10000, "Prueba")
	ok(Career.money() == m0 + 5000 and Outlaw.debt() == 45000, "la mitad de lo ganado va a la deuda")
	Career.earn(200000, "Prueba")
	ok(Outlaw.debt() == 0 and Career.money() == m0 + 5000 + 155000, "y al saldarla no se cobra de más")
	SaveGame.data.money = 60000
	b = Outlaw.enter("callejones", 0, uid)
	Outlaw.nabbed(b, 5)
	ok(Outlaw.give_up(uid) and Career.taken() == 0, "renunciar libera la plaza")
	SaveGame.data.outlaw = "roto"
	ok(Outlaw.rank() == 0 and Outlaw.held().is_empty(), "una partida con esa parte estropeada no rompe nada")
	SaveGame.data.outlaw = {"cars": [{"car": {"id": "no_existe"}}, 7, {"car": null}], "debt": 0}
	SaveGame._clean_garage()
	ok(Outlaw.held().is_empty(), "coches imposibles, fuera")
	Outlaw.rig = {}


func _sum(l: Array) -> int:
	var t := 0
	for q in l: t += int(q[1])
	return t


# --- En la calle -----------------------------------------------------------------------------------------------------------
func _begin(rid: String) -> OutlawSession:
	Outlaw.rng.seed = int(o.semilla)
	Outlaw.rng.set_meta("on", true)
	if not await g.start_outlaw(rid, int(o.apuesta), int(o.semilla)):
		ok(false, "no se ha podido apostar en %s: %s" % [rid, Outlaw.cannot(int(o.apuesta), uid)])
		return null
	var s := g.session as OutlawSession
	s._give_ai(g.player, float(o.habil), 0.6, 0.9, 3)
	s.message.connect(func(t: String, k: String) -> void: if k != "gate": print("     %5.1f  %s" % [s.clock, t]))
	return s


func _carrera() -> void:
	Outlaw.rig = {"cop": ""}
	var ids := Array(String(o.carrera).split(",")) if o.carrera != "todas" else Outlaw.index().map(func(r: Dictionary) -> String: return r.id)
	for rid in ids:
		SaveGame.data.money = 400000
		Outlaw.data().rep = 400
		var m0 := Career.money()
		var s := await _begin(rid)
		if s == null: continue
		var done := []
		s.finished.connect(func(r: Array) -> void: done.append(r))
		var lim := 60.0 + s.road.lap_len() * s.laps / 9.0
		var hits := [0]
		for c: Car in s.cars: c.collided.connect(func(dv: float, p: Vector3) -> void:
			if dv < 4.0: return
			hits[0] += 1
			if o.has("traza"): print("       golpe[%s] %.0f m/s %s en %.0f (lat %.1f de %.1f) v %.0f · por %s · cerca %s" % [str(c.get_colliding_bodies().map(func(b: Node) -> String: return "%s/%s" % [b.get_parent().name, b.name])), dv, c.driver_name, c.track_s, c.track_lat, s.road.sample(s.road.half_width, c.track_s), c.speed, "delante" if p.z < -1.2 else ("detrás" if p.z > 1.2 else "un lado"), str(s.cars.filter(func(q: Car) -> bool: return q != c and q.global_position.distance_to(c.global_position) < 6.5).map(func(q: Car) -> String: return q.driver_name))]))
		while done.is_empty() and s.clock < lim: await step()
		ok(done.size() == 1, "%s: se corre y se acaba (%.0f s)" % [rid, s.clock])
		if done.is_empty(): continue
		if o.has("traza"): for r in done[0]: print("     %-14s %s %s %.1f  en %.0f v %.1f" % [r.name, r.finished, r.car.spec.id, r.time, r.car.track_s, r.car.speed])
		var pos := 0
		for i in done[0].size(): if done[0][i].player: pos = i + 1
		ok(done[0].all(func(r: Dictionary) -> bool: return r.finished) and s.reward.total == Career.money() - m0, ("" if s.reward.total == Career.money() - m0 else "(debería ser %d: %s) " % [Career.money() - m0, str(SaveGame.data.get("ledger", []).slice(-4))]) + "%dº de %d · %s · choques fuertes %d · guests %d" % [pos, s.cars.size(), Career.fmt(s.reward.total), hits[0], (g.props as OutlawProps)._guests.size()])
		g.end_race()
		ok(g.bet.is_empty() and g.cars == [g.player] and g.session == null, "la calle queda limpia")
		await step(30)


## Barre la ruta entera con una caja del tamaño de un coche: dentro de la calzada no puede haber nada fijo. en=desde,hasta para mirar un trozo.
func _barrido() -> void:
	Outlaw.rig = {"cop": ""}
	var ids := Array(String(o.carrera).split(",")) if o.carrera != "todas" else Outlaw.index().map(func(r: Dictionary) -> String: return r.id)
	for rid in ids:
		var s := await _begin(rid)
		if s == null: continue
		g.set_physics_process(false)
		s.set_physics_process(false)
		for c: Car in s.cars: c.freeze = true
		g.traffic.density = 0.0
		var box := BoxShape3D.new()
		box.size = Vector3(1.6, 0.8, 4.0)
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = box
		q.collision_mask = 0xFFFFFFFF
		var seen := {}
		var a := 0.0
		while a < s.road.length - 5.0:
			var at := s.road.center(a)
			if int(a) % 60 == 0:
				g.player.global_position = at + Vector3(0, 30, 0)
				await g.world.fill(at)
				await step(2)
			var hw := s.road.sample(s.road.half_width, a)
			if o.has("bordes"):      # dónde empieza lo primero que hay a cada lado
				var sp := get_viewport().find_world_3d().direct_space_state
				var out := []
				for d: float in [-1.0, 1.0]:
					var r := PhysicsRayQueryParameters3D.create(s.road.frame(a, 0.0, 0.6).origin, s.road.frame(a, d * (hw + 6.0), 0.6).origin, 0xFFFFFFFF)
					var h := sp.intersect_ray(r)
					out.append("libre" if h.is_empty() else "%.1f %s" % [s.road.project(h.position, a).y, h.collider.get_meta("surface", h.collider.name)])
				if a >= float(String(o.bordes).split("-")[0]) and a <= float(String(o.bordes).split("-")[1]): print("     s %.0f ancho %.1f línea %.1f  izq %s  der %s" % [a, hw, s.road.sample(s.road.line, a), out[0], out[1]])
				a += 3.0
				continue
			for lat: float in [-hw + 0.9, -hw * 0.4, 0.0, hw * 0.4, hw - 0.9]:
				q.transform = s.road.frame(a, lat, 0.95)
				for h in get_viewport().find_world_3d().direct_space_state.intersect_shape(q, 6):
					var b: Node = h.collider
					if b is Car or b is TrafficCar: continue
					var k := "%s/%s" % [b.get_parent().name, b.name]
					if not seen.has(k):
						seen[k] = true
						var n := (b as Node3D).global_position
						print("     s %.0f lat %.1f de %.1f: %s  %s capa %d meta %s" % [a, lat, hw, b.get_path(), n.snapped(Vector3.ONE * 0.1), b.collision_layer, b.get_meta_list()])
			a += 3.0
		ok(seen.is_empty(), "%s: %d cosas fijas dentro de la calzada" % [rid, seen.size()])
		for c: Car in s.cars: c.freeze = false
		g.set_physics_process(true)
		g.leave_race()
		await step(10)


## Vienen a por ti, acabas la carrera con ellos detrás y luego los pierdes
func _huida() -> void:
	Outlaw.rig = {"cop": "me", "at": 0.3}
	var m0 := Career.money()
	var s := await _begin(o.carrera)
	if s == null: return
	ok(g.police != null and g.traffic.cars.filter(func(c: TrafficCar) -> bool: return c.patrol).size() == 0, "sin patrullas en la calle, la policía está lista igual")
	var got := []
	g.shaken.connect(func(q: Dictionary) -> void: got.append(q))
	var put := int(g.bet.put)
	g.arrested.connect(func(q: Dictionary) -> void:
		got.append({"mal": true, "fine": q.fine, "seized": q.seized})
		print("     detenido en %s a %.1f m/s · unidades %s" % [g.player.global_position.snapped(Vector3.ONE), g.player.speed, g.police.units.map(func(u: PoliceUnit) -> String: return "%.0f m %s" % [u.dist, u.sees])]))
	var extra := []
	g.police.away.connect(func(q: Dictionary) -> void: extra.append_array([["", q.money]] + q.notes))
	var most := 0
	var near := 1e9
	var sight := 0.0
	var chased := 0.0
	var alive := 0.0
	var end := []
	s.finished.connect(func(r: Array) -> void: end.append(r))
	while g.session and s.clock < 400.0 and end.is_empty() and got.is_empty():
		await step()
		if g.police.busy():
			chased += 1.0 / 120.0
			most = maxi(most, g.police.units.size())
			for u in g.police.units:
				near = minf(near, u.dist)
				if u.sees: sight += 1.0 / 120.0 / g.police.units.size()
	if got.size() and got[0].has("mal"):      # al piloto lo han parado en plena carrera: también vale, si queda bien cerrado
		ok(g.bet.is_empty() and int(Outlaw.data().runs) == 0, "te cogen antes de la meta: ni fuga ni apuesta pendiente")
		ok(Career.money() == m0 - put - int(got[0].fine), "se pierde la apuesta y, si no se llevan el coche, se paga la multa (%s, coche %s)" % [Career.fmt(Career.money() - m0), "incautado" if got[0].seized else "contigo"])
		g.end_race()
		return
	ok(most > 0, "aparecen %d coches; el más cercano, a %.0f m; te ven %.0f s de %.0f" % [most, near, sight, chased])
	var fin: Dictionary = g.bet.get("fin", {})
	print("     acabada: ", fin, " dinero ", Career.money() - m0)
	if g.wanted():
		ok(g.session == null and not fin.is_empty(), "la carrera se deshace y la persecución sigue")
		ok(Career.money() == m0 - int(g.bet.put), "el bote no se cobra todavía")
		ok(g.atmo.night > 0.5, "sigue siendo de noche")
		var n0 := g.cars.size()
		await step(360)
		alive = g._ghosts.s.cars.size() if g._ghosts.size() else 0
		print("     tres segundos después quedan %d rivales a la vista, de %d coches; fase %d, retenido %.2f" % [alive, n0, g.police.phase, g.police.hold])
		for u: PoliceUnit in g.police.units:      # lo último que vieron no vale: el salto no existe en el juego
			u.sees = false
			u.dist = 1e6
		g.police._chase(4.0, 1e9)      # nadie te ve
		g.police._spawn_t = 99.0
		var far := g._lane_pose(g.net.edges[210], 900.0)      # de golpe a tres kilómetros: lo que se prueba aquí es lo que viene después
		g.player.freeze = true
		g.player.global_position = far.origin
		await g.world.fill(far.origin)
		await step(3)
		g.player.freeze = false
		g._drop(far)
		g.set_physics_process(false)      # el freno lo lleva la prueba, no el teclado
		var t := 0.0
		while g.wanted() and t < 90.0:
			await step()
			t += 1.0 / 120.0
			g.player.input = DriverInput.new()
			g.player.input.handbrake = 1.0
			if not g._ghosts.is_empty() and t > 3.0: ok(false, "los rivales siguen ahí")
			if int(t * 120.0) % 1200 == 0: print("     fase %d nivel %d perdido %.1f de %.1f · unidades %s · v %.1f" % [g.police.phase, g.police.level(), g.police.lost, g.police.need(), str(g.police.units.map(func(u: PoliceUnit) -> String: return "%d%s" % [u.dist, "*" if u.sees else ""])), g.player.speed])
	if end.size():
		ok(got.is_empty() and s.reward.total == Career.money() - m0 - _sum(extra), "los has perdido antes de la meta: la carrera se acaba como siempre (%s)" % Career.fmt(s.reward.total))
		ok(int(Outlaw.data().runs) == 1, "y la fuga cuenta")
		g.end_race()
		return
	ok(got.size() == 1 and got[0].has("pay"), "escapas y se liquida la apuesta" if got.size() and got[0].has("pay") else "te han cogido: %s" % str(got))
	if got.size() and got[0].has("pay"): ok(Career.money() - m0 == int(got[0].pay.total) + int(got[0].money) + _sum(got[0].notes), "%dº · %s · cuadra al céntimo" % [got[0].pos, Career.fmt(got[0].pay.total)])
	ok(g.bet.is_empty() and int(Outlaw.data().runs) == 1, "apuesta cerrada")


## Vienen a por ti y te paras: detenido, coche incautado y 50.000
func _cogido() -> void:
	Outlaw.rig = {"cop": "me", "at": 0.25, "seize": 1.0}
	var s := await _begin(o.carrera)
	if s == null: return
	var got := []
	g.arrested.connect(func(q: Dictionary) -> void: got.append(q))
	while not g.wanted() and s.clock < 200.0: await step()
	ok(g.wanted(), "aparecen a los %.0f s" % s.clock)
	var m0 := Career.money()
	s.ai.erase(g.player)
	g.set_physics_process(false)
	var t := 0.0
	while got.is_empty() and t < 60.0:
		await step()
		t += 1.0 / 120.0
		g.player.input = DriverInput.new()
		g.player.input.brake = 1.0 if g.player.speed > 0.5 else 0.0
		g.player.input.handbrake = 1.0
	ok(got.size() == 1, "te detienen en %.0f s" % t)
	if got.is_empty(): return
	ok(got[0].seized and int(got[0].fine) == 0 and Career.money() == m0 and Outlaw.held().size() == 1 and Career.garage().is_empty(), "coche al depósito, sin multa aparte: %s" % got[0].car)
	var had: Dictionary = SaveGame.data.achievements.duplicate()
	ok(Outlaw.redeem(uid), "pagas y es tuyo otra vez")
	var extra := 0
	for a in Career.achievements(): if SaveGame.data.achievements.has(a[0]) and not had.has(a[0]): extra += int(a[4])
	ok(Career.money() == m0 - 50000 + extra, "50.000 justos, aparte de %s de logros" % Career.fmt(extra))
	g.end_race()
	g.police.release()
	ok(g.session == null and not g.wanted() and g.bet.is_empty(), "sigues conduciendo")
	g.set_physics_process(true)
	await step(240)
	ok(float(Career.car(uid).km) > 0.2, "con sus kilómetros: %.1f" % float(Career.car(uid).km))


## La policía viene, pero a por otro
func _rival() -> void:
	Outlaw.rig = {"cop": "rival", "at": 0.25}
	var s := await _begin(o.carrera)
	if s == null: return
	var done := []
	s.finished.connect(func(r: Array) -> void: done.append(r))
	var lim := 60.0 + s.road.lap_len() * s.laps / 9.0
	var said := false
	while done.is_empty() and s.clock < lim:
		await step()
		if s.stopped.size() and s.stopped.cop != null and not said:
			said = true
			var c: Car = s.stopped.car
			print("     patrulla detrás de %s: a %.1f m, lateral %.1f, altura %.2f · a %.0f m de ti" % [c.driver_name, c.global_position.distance_to(s.stopped.cop.global_position), c.track_lat, s.stopped.cop.global_position.y - c.global_position.y, c.global_position.distance_to(g.player.global_position)])
		if o.has("traza") and s.stopped.size() and s.clock - float(get_meta("tz", 0.0)) > 6.0:
			set_meta("tz", s.clock)
			var c: Car = s.stopped.car
			print("     t %.0f parado %s s %.0f lat %.1f de %.1f v %.1f" % [s.clock, c.driver_name, c.track_s, c.track_lat, s.road.sample(s.road.half_width, c.track_s), c.speed])
			for q: Car in s.cars: if q != c: print("         %-14s s %.0f lat %.1f v %.1f a %.0f m dormido %s" % [q.driver_name, q.track_s, q.track_lat, q.speed, q.global_position.distance_to(c.global_position), s.asleep.has(q)])
			for q in g.traffic.cars: if q.global_position.distance_to(c.global_position) < 60.0:
				var w := s.road.project(q.global_position)
				print("         tráfico s %.0f lat %.1f v %.1f" % [w.x, w.y, q.v])
	ok(s.stopped.size() > 0 and s.stopped.car.speed < 0.5, "han parado a %s" % (s.stopped.car.driver_name if s.stopped.size() else "nadie"))
	ok(said, "con una patrulla detrás")
	ok(done.size() == 1 and not g.wanted(), "la carrera sigue y se acaba (%.0f s)" % s.clock)
	if done.size():
		for r in done[0]: print("     ", r.name, " ", r.finished, " ", r.get("note", ""), " %.1f" % r.time)
		ok(done[0].filter(func(r: Dictionary) -> bool: return not r.finished).size() == 1 and done[0][-1].get("note", "") != "", "él no se clasifica y los demás sí")
	g.end_race()
	ok(g.cars == [g.player], "todo recogido")


## Cierras el juego en plena persecución: cuenta como si te cogieran
func _dejarlo() -> void:
	Outlaw.rig = {"cop": "me", "at": 0.25, "seize": 1.0}
	var s := await _begin(o.carrera)
	if s == null: return
	while not g.wanted() and s.clock < 200.0: await step()
	await step(240)
	remove_child(g)
	ok(Outlaw.held().size() == 1 and Career.garage().is_empty() and g.notices.size() > 0 and int(g.notices[0][1]) == 0, "coche incautado al salir: %s" % str(g.notices[0]))
	ok(float(Outlaw.held()[0].car.km) > 0.2, "con sus kilómetros: %.2f" % float(Outlaw.held()[0].car.km))
	g.free()
