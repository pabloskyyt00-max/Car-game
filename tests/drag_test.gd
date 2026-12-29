extends Node3D
## Pruebas de la pista de aceleración: godot --headless --fixed-fps 120 res://tests/drag_test.tscn -- <prueba> [opciones]
var opt := {}
var bad := 0


func check(ok: bool, what: String) -> void:
	print("  %s  %s" % ["bien " if ok else "FALLO", what])
	if not ok: bad += 1


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	for q in a.slice(1): opt[q.get_slice("=", 0)] = q.get_slice("=", 1)
	await call("_" + a[0])
	print("RESULTADO %s" % ("TODO CORRECTO" if bad == 0 else "%d FALLOS" % bad))
	get_tree().quit(0 if bad == 0 else 1)


func _floor() -> void:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	b.add_child(cs)
	add_child(b)


## Banco: lo que tarda cada coche de verdad, con su física, frente a lo calculado
func _banco() -> void:
	_floor()
	var ids: Array = Array(VehicleSpec.list_ids())
	if opt.has("coches"): ids = Array(String(opt.coches).split(","))
	else: ids = ids.filter(func(q: String) -> bool: return hash(q) % int(opt.get("de", 8)) == int(opt.get("parte", 0)))
	var tune := {"compound": opt.comp} if opt.has("comp") else {}
	if opt.has("up"):
		tune.up = {}
		for k in String(opt.up).split(","): tune.up[k.get_slice(":", 0)] = int(k.get_slice(":", 1))
	var l := []
	for i in ids.size():
		var c: VehicleBody = Moto.new() if VehicleSpec.is_bike(ids[i]) else VehicleBody.new()
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		var sp := Perf.tuned(ids[i], tune)
		bx.size = Vector3(1.6, 0.7, 3.4)
		cs.shape = bx
		cs.position.y = 0.75
		c.add_child(cs)
		add_child(c)
		c.setup(sp)
		c.wear_enabled = false
		c.damage_enabled = false
		c.nos_ok = opt.has("nitro")
		c.collision_mask = 1
		c.collision_layer = 0
		c.place(Transform3D(Basis(), Vector3(i * 12.0, 0.06, 0)))
		for w in c.wheels: w.temp = sp.temp_opt - 8.0
		c.launch = 2
		l.append({"c": c, "sp": sp, "t0": -1.0, "k": 0, "t": [], "v": [], "z": 0.0, "peor": 0.0})
	var t := 0.0
	var dt := 1.0 / 120.0
	while t < 40.0 and l.any(func(q: Dictionary) -> bool: return q.k < 5):
		for q in l:
			var c: VehicleBody = q.c
			c.input.throttle = 1.0
			c.input.brake = 1.0 if t < 2.0 else 0.0
			c.input.nitro = opt.has("nitro") and t > 2.5
			c.input.steer = clampf(-c.global_basis.z.x * -4.0 - (c.global_position.x - l.find(q) * 12.0) * 0.1, -1.0, 1.0)
		await get_tree().physics_frame
		t += dt
		for q in l:
			var c: VehicleBody = q.c
			var x := -c.global_position.z
			if t < 2.0: q.z = x
			if opt.has("traza") and t > 1.95 and t < 5.0 and int(t * 120.0) % 12 == 0: print("%.2f  %.1f m  %.1f m/s  g %.2f  marcha %d  %d rpm  embrague %.2f %s gas %.2f soplo %.2f tc %s  desliz %.2f/%.2f  carga %d temp %d" % [t, x - q.z, c.speed, c.g_long, c.gear, roundi(c.rpm()), c.clutch, c.clutch_locked, c.throttle_eff, c.boost, c.tc_active, c.wheels[0].kappa / c.wheels[0].kp, c.wheels[2].kappa / c.wheels[2].kp, roundi(c.wheels[2].load_n), roundi(c.wheels[2].temp)])
			if opt.has("traza") and c is Moto and t > 1.95 and t < 5.0 and int(t * 120.0) % 12 == 0: print("      cabeceo %.3f sentada %.3f giro %.2f delante %s gas %.2f" % [c.pitch, c._squat(), c.angular_velocity.dot(c.global_basis.x), c.wheels[0].contact, c.throttle_eff])
			q.peor = maxf(q.peor, absf(c.global_position.x - l.find(q) * 12.0))
			var d: float = x - q.z - Drag.ROLL
			if q.t0 < 0.0 and d >= 0.0: q.t0 = t - d / maxf(c.speed, 0.1)
			while q.k < 6 and d >= float(Drag.MARKS[q.k]):
				q.t.append(t - q.t0 - (d - float(Drag.MARKS[q.k])) / maxf(c.speed, 0.1))
				q.v.append(c.speed * 3.6)
				q.k += 1
	var e2 := 0.0
	var worst := 0.0
	for q in l:
		var s := Drag.strip(q.sp, opt.has("nitro"))
		while q.t.size() < 6:
			q.t.append(0.0)
			q.v.append(0.0)
		var e: float = s.t[4] / q.t[4] - 1.0
		e2 += e * e
		worst = maxf(worst, absf(e))
		print("%-22s %s %4d CV %5d kg · 18 m %.2f/%.2f · 201 m %.2f/%.2f · 402 m %6.2f/%6.2f a %3d/%3d km/h · %+.1f %% · lado %.1f m · castigo %.2f" % [q.sp.id, q.sp.drivetrain, roundi(q.sp.peak_power().x), roundi(q.sp.mass), q.t[0], s.t[0], q.t[2], s.t[2], q.t[4], s.t[4], q.v[4], s.v[4], e * 100.0, q.peor, q.c.strain])
	print("error medio %.2f %% · peor %.2f %%" % [sqrt(e2 / l.size()) * 100.0, worst * 100.0])


# --- En la pista de verdad -------------------------------------------------------------------------------------------------------------
var g: Roam
var uid := 0


func _garage(id: String) -> void:
	SaveGame.set_block_signals(true)
	SaveGame.data = SaveGame._defaults()
	Settings.set_quality(0)
	SaveGame.data.money = 90000000
	uid = Career.buy(id, 0)


func _open() -> void:
	g = Roam.new()
	add_child(g)
	var cfg := Roam.default_roam()
	cfg.merge({"at": Drag.spot(), "seed": 7, "traffic": 0.0, "weather": 0, "hour": 12.0, "hour_speed": 0.0, "police": 0}, true)
	await g.build(cfg)


func _press(a: String, on: bool) -> void:
	if on: Input.action_press(a)
	else: Input.action_release(a)


## Una pasada entera con los mandos del jugador. react: segundos tras el verde (negativo: se adelanta)
func _run(o: Dictionary, react: float, nitro := false) -> DragSession:
	await g.start_drag(o)
	var s := g.session as DragSession
	var end := []
	g.results_ready.connect(func(r: Array) -> void: end.append(r), CONNECT_ONE_SHOT)
	var t := 0.0
	var last := -1
	var burnt := false
	while end.is_empty() and t < 120.0:
		var ped := s.one_pedal
		match s.step:
			DragSession.Step.BURN:
				if DragSession.blankets(s.player): pass
				elif s.warm < 0.98 and not burnt: _press("gas", true)
				else:
					burnt = true
					_press("gas", false)
					_press("freno", true)
			DragSession.Step.CREEP:
				_press("freno", false)
				_press("gas", false)
			DragSession.Step.STAGE: if not ped:
				_press("freno", true)
				_press("gas", true)
			DragSession.Step.TREE, DragSession.Step.RUN:
				var go: bool = s._now - s._go >= react if s.green else (react < 0.0 and s._st > s._wait + 1.5 + react)
				if go:
					if ped: _press("gas", true)
					else: _press("freno", false)
				_press("nitro", nitro and s.green and s.player.speed > 8.0)
		if s.step != last:
			last = s.step
			if opt.has("traza"): print("    %5.1f s  %s  ruedas %.0f grados  a %.2f m de la línea" % [t, DragSession.Step.keys()[last], s.player.wheels[2].temp, s.ahead(s.player)])
		if opt.has("traza") and s.foe and int(t * 120.0) % 120 == 0: print("      rival %.2f m  %.1f m/s  tú %.2f m  %.1f m/s  lado %.2f" % [s.ahead(s.foe), s.foe.speed, s.ahead(s.player), s.player.speed, s.player.track_lat])
		await get_tree().physics_frame
		t += 1.0 / 120.0
	for a in ["gas", "freno", "nitro"]: _press(a, false)
	check(not end.is_empty(), "la pasada acaba (%.0f s)" % t)
	return s


func _line(s: DragSession, c: Car) -> String:
	var q: Dictionary = s.slips[c]
	return "%s %s: reacción %.3f%s · %s" % [c.driver_name, c.spec.id, q.rt, " ROJO" if q.foul else "", "  ".join(range(q.t.size()).map(func(k: int) -> String: return "%s %.3f a %.0f" % [Drag.NAMES[k], q.t[k], q.v[k]]))]


## Pasada de prueba: pedal=0|1, to=2|4|5
func _pasada() -> void:
	_garage(opt.get("coche", "hoshiro_genbu"))
	var c := Career.car(uid)
	c.compound = opt.get("comp", c.compound)
	if not c.sets.has(c.compound): c.sets[c.compound] = [0.0, 0.0, 0.0, 0.0]
	if opt.has("up"):
		c.up = {}
		for k in String(opt.up).split(","): c.up[k.get_slice(":", 0)] = int(k.get_slice(":", 1))
	Settings.data.drag_pedal = int(opt.get("pedal", 0))
	await _open()
	var to := int(opt.get("to", 4))
	var s := await _run({"to": to}, float(opt.get("reac", 0.12)), opt.has("nitro"))
	print("  ", _line(s, s.player))
	var q: Dictionary = s.slips[s.player]
	var e := Drag.strip(s.player.spec, opt.has("nitro"))
	check(q.t.size() > to, "llega a la meta")
	check(q.foul == (float(opt.get("reac", 0.12)) < 0.0), "salida %s" % ("en rojo, como tocaba" if q.foul else "limpia"))
	if q.t.size() > to and not q.foul: check(absf(float(q.t[to]) / float(e.t[to]) - 1.0) < 0.05, "previsto %.2f, real %.2f" % [e.t[to], q.t[to]])
	check(Drag.best_of(Career.car(uid), to).size() == 2, "marca guardada: %s" % [Career.car(uid).get("drag", {})])
	if opt.has("nitro"): check(s.player.nos < 0.9, "la botella baja: %.2f" % s.player.nos)
	g.end_race()
	check(not g.player.launch and g.session == null, "la pista se recoge")


## Una eliminatoria contra un rival con tiempo previsto
func _duelo() -> void:
	_garage(opt.get("coche", "hoshiro_genbu"))
	Drag.data()
	var k := int(opt.get("k", 3))
	check(Drag.enter(k, uid, int(opt.get("semilla", 3))), "inscrito en %s" % Drag.CLASSES[k][0])
	var f := Drag.foe()
	print("  rival: %s con %s, previsto %.3f, tuyo %.3f" % [f.name, f.id, f.t, Drag.guess(Career.car(uid))])
	await _open()
	var s := await _run({"to": 4, "k": k, "round": 0, "foe": f}, float(opt.get("reac", 0.12)))
	for c in s.cars: print("  ", _line(s, c))
	print("  gana %s: %s" % ["el jugador" if s.victory else "el rival", s.why])
	check(absf(float(s.slips[s.foe].t[4]) - float(f.t)) < 0.35, "el rival hace lo previsto: %.3f y %.3f" % [f.t, s.slips[s.foe].t[4]])
	check(not s.paid.is_empty() and s.paid.done == not s.victory, "el torneo avanza: %s" % [s.paid])
	g.end_race()


## Las cuentas: categorías, veredictos, torneo, premios, nitro, centralita y que todo siga ahí al volver
func _reglas() -> void:
	SaveGame.new_game()
	SaveGame.data.money = 400000
	check(Drag.class_for(30.0) == 0 and Drag.class_for(18.0) == 0 and Drag.class_for(17.99) == 1 and Drag.class_for(12.5) == 5 and Drag.class_for(10.0) == 7 and Drag.class_for(9.9) == 8, "cada tiempo cae en su categoría")
	var run := func(rt: float, t: float, foul := false) -> Dictionary: return {"rt": rt, "t": [1.0, 2.0, 3.0, 4.0, t] if t > 0.0 else [1.0], "v": [1, 2, 3, 4, 5], "foul": foul}
	for q in [[run.call(0.15, 12.5), run.call(0.1, 12.6), 12.0, 0, "gana quien llega antes"], [run.call(0.4, 12.5), run.call(0.1, 12.6), 12.0, 1, "la reacción cuenta"], [run.call(-0.1, 12.2, true), run.call(0.5, 13.0), 12.0, 1, "salir en rojo es perder"],
			[run.call(0.1, 11.9), run.call(0.5, 13.0), 12.0, 1, "bajar del límite es perder"], [run.call(0.1, 11.9), run.call(0.5, 11.8), 12.0, 0, "si bajan los dos, quien menos"], [run.call(0.1, 11.9), run.call(0.1, 12.0), 0.0, 0, "en Libre no hay límite"],
			[run.call(0.1, -1.0), run.call(0.5, 13.0), 12.0, 1, "quien no llega pierde"], [run.call(-0.1, 12.2, true), run.call(-0.3, 12.0, true), 12.0, 0, "los dos en rojo: pierde quien salió antes"], [run.call(0.3, 12.0), run.call(0.3, 12.3), 12.0, 0, "clavar el límite no es bajarlo"]]:
		var v := Drag.verdict(q[0], q[1], q[2], 4)
		check(v[0] == q[3], "%s (%s)" % [q[4], v[1]])
	# torneo entero, ganado
	var uid := Career.buy("kessin_340c", 1)
	var c := Career.car(uid)
	var k := Drag.class_for(Drag.guess(c))
	var m0 := Career.money()
	var t0 := Time.get_ticks_msec()
	check(Drag.enter(k, uid, 7), "inscrito en %s con un coche de %.2f s (cuadro en %d ms)" % [Drag.CLASSES[k][0], Drag.guess(c), Time.get_ticks_msec() - t0])
	check(Career.money() == m0 - int(Drag.CLASSES[k][2]), "se paga la inscripción")
	check(not Drag.enter(k, uid, 8), "no se puede entrar en dos a la vez")
	var f: Array = Drag.cup().field.slice(1)
	var ids := {}
	for r in f: ids[r.id] = true
	check(f.size() == 7 and ids.size() == 7, "siete rivales y ningún modelo repetido")
	check(f.all(func(r: Dictionary) -> bool: return float(r.t) >= float(Drag.CLASSES[k][1]) - 0.001 and float(r.t) < float(Drag.CLASSES[k][1]) + 0.62), "todos en el margen: %s" % str(f.map(func(r: Dictionary) -> float: return r.t)))
	var ach: Dictionary = SaveGame.data.achievements.duplicate()
	var a := Drag.cup_result(true)
	check(not a.done and int(Drag.cup().round) == 1 and Drag.cup().alive.size() == 4 and int(Drag.cup().alive[0]) == 0, "a semifinales, contra %s" % Drag.foe().name)
	# guardar y volver
	var txt := JSON.stringify(SaveGame.data)
	SaveGame._adopt(JSON.parse_string(txt))
	c = Career.car(uid)
	check(int(Drag.cup().round) == 1 and Drag.foe().has("name") and Drag.cup().field.size() == 8, "el torneo sigue ahí al volver a abrir el juego")
	Drag.cup_result(true)
	m0 = Career.money()
	var z := Drag.cup_result(true)
	var extra := 0
	for q in Career.achievements(): if SaveGame.data.achievements.has(q[0]) and not ach.has(q[0]): extra += int(q[4])
	var lv := 0
	for n in z.notes: if String(n[0]).begins_with("Nivel"): lv += int(n[1])
	check(z.won and int(z.prize) == int(Drag.CLASSES[k][3]) and Drag.cup().is_empty(), "torneo ganado: %s" % Career.fmt(int(z.prize)))
	check(Career.money() == m0 + int(z.prize) * 2 + _sum_new(z.notes) - int(z.prize), "premio, primera victoria y avisos cuadran: %s" % Career.fmt(Career.money() - m0))
	Drag.enter(k, uid, 9)
	Drag.cup_result(true)
	m0 = Career.money()
	z = Drag.cup_result(false)
	check(z.done and not z.won and int(z.prize) == int(roundf(int(Drag.CLASSES[k][3]) * 0.12 / 10.0) * 10.0) and Drag.cup().is_empty(), "caer en semifinales da %s" % Career.fmt(int(z.prize)))
	# marcas
	var got := Drag.note_run(uid, {"t": [2.0, 5.5, 8.4, 10.9, 13.0], "v": [50, 100, 130, 150, 170]}, 4)
	check(got == [2, 4] and is_equal_approx(float(Drag.best_of(c, 4)[0]), 13.0), "marcas apuntadas: 201 y 402")
	check(Drag.note_run(uid, {"t": [2.0, 5.5, 8.3, 10.9, 13.1], "v": [50, 100, 130, 150, 170]}, 4) == [2], "solo se cambia la que mejora")
	# nitro
	check(Drag.refill_cost(c) == 0 and not Drag.refill(uid), "sin kit no hay nada que rellenar")
	check(Career.set_upgrade(uid, "nitro", 1) and Career.spec_of(c).nos_cv > 0.0, "kit de %d CV" % roundi(Career.spec_of(c).nos_cv))
	check(float(c.get("nos", 1.0)) == 1.0, "la botella viene llena")
	c.nos = 0.25
	m0 = Career.money()
	var n := Drag.refill_cost(c)
	check(n > 0 and Drag.refill(uid) and Career.money() == m0 - n and float(c.nos) == 1.0, "rellenar tres cuartos: %s" % Career.fmt(n))
	# centralita
	check(not Drag.set_map(uid, "t", 2), "sin centralita no se toca el mapa")
	Career.set_upgrade(uid, "ecu", 1)
	var p0 := Career.spec_of(c).peak_power().x
	for q in VehicleSpec.MAP: Drag.set_map(uid, q[0], int(q[2]))
	var sp := Career.spec_of(c)
	check(sp.peak_power().x > p0 * 1.03, "a tope, de %d a %d CV" % [roundi(p0), roundi(sp.peak_power().x)])
	check(Drag.lasts(sp, true) > 0.0, "y con la botella no dura: %.1f s" % Drag.lasts(sp, true))
	check(Career.set_upgrade(uid, "forged", 3) and Drag.stress(Career.spec_of(c), true) < Drag.stress(sp, true), "con forjados pasa del %d al %d %%" % [roundi(Drag.stress(sp, true) * 100.0), roundi(Drag.stress(Career.spec_of(c), true) * 100.0)])
	# banco
	var r := DynoGraph.pull(sp)
	check(absf(r.cv - sp.peak_power().x) < sp.peak_power().x * 0.02 and r.nm <= sp.peak_torque().x * 1.01 and r.nm > sp.peak_torque().x * 0.9 and r.p.max() < r.cv, "los rodillos miden %d CV y %d Nm (ficha: %d y %d)" % [roundi(r.cv), roundi(r.nm), roundi(sp.peak_power().x), roundi(sp.peak_torque().x)])


func _sum_new(l: Array) -> int:
	var t := 0
	for q in l: t += int(q[1])
	return t


## Romper un motor apretándolo de más, y que el mismo coche con interiores forjados aguante
func _romper() -> void:
	_floor()
	var ups := [{"ecu": 1, "nitro": 3}, {"ecu": 1, "nitro": 3, "forged": 3}, {}]
	var l := []
	for i in 3:
		var c := VehicleBody.new()
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(1.6, 0.7, 3.4)
		cs.shape = bx
		cs.position.y = 0.75
		c.add_child(cs)
		add_child(c)
		var t := {"compound": "Drag", "up": ups[i]}
		if i < 2: t.map = {"b": 4, "a": 4, "r": 4}
		c.setup(Perf.tuned(opt.get("coche", "kessin_340c"), t))
		c.collision_layer = 0
		c.nos_ok = true
		c.place(Transform3D(Basis(), Vector3(i * 12.0, 0.06, 0)))
		var out := {"c": c, "at": -1.0, "cv": c.spec.peak_power().x, "x": Drag.stress(c.spec, c.spec.nos_cv > 0.0), "says": Drag.lasts(c.spec, c.spec.nos_cv > 0.0)}
		l.append(out)
	var secs := [0.0]
	for q in l: q.c.engine_blown.connect(func() -> void: q.at = secs[0])
	while secs[0] < float(opt.get("t", 40.0)):
		await get_tree().physics_frame
		secs[0] += 1.0 / 120.0
		for q in l:
			var c: VehicleBody = q.c
			c.input.throttle = 1.0
			c.input.nitro = true
			c.nos = 1.0
			c.input.steer = clampf(-c.global_basis.z.x * -4.0 - (c.global_position.x - l.find(q) * 12.0) * 0.1, -1.0, 1.0)
	for q in l: print("     %d CV, al %d %% de lo que aguanta; avisa de %.1f s; roto a los %.1f; va a %d km/h con el motor al %d %%" % [roundi(q.cv), roundi(q.x * 100.0), q.says, q.at, roundi(q.c.speed * 3.6), roundi(100.0 - float(q.c.damage.engine) * 100.0)])
	check(l[0].at > 0.0 and l[0].at < 40.0, "el que va pasado se rompe")
	check(l[1].at < 0.0 or l[1].at > l[0].at * 1.5, "con forjados aguanta más")
	check(l[2].at < 0.0, "de serie no se rompe nunca")
	check(l[0].c.speed < l[2].c.speed + 40.0 and l[0].c.blown(), "un motor roto ya no empuja")
