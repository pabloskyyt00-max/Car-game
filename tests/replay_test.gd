extends Node3D
## Repeticiones: se corre de verdad apuntando dónde estaba cada coche, se vuelve a ver y se compara. Partes: circuito, mundo, guardar.
var game: Game
var rp: Replay
var fails := 0
var truth: Array = []         ## [segundo, {coche: [sitio, giro, vueltas del motor, marcha, velocidad]}]
var _k := 0
var _log := false


func _ok(t: String, v: bool) -> void:
	print("%s %s" % ["OK  " if v else "MAL ", t])
	if not v: fails += 1


func _ready() -> void:
	var part: String = OS.get_cmdline_user_args()[0]
	await call("_" + part)
	print("RESULTADO REPETICION %s: %s" % [part, "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails])
	get_tree().quit(fails)


func _physics_process(dt: float) -> void:
	if not _log or rp.on: return
	_k += 1
	if _k % 37 != 0: return
	var d := {}
	for c: Car in game.cars: d[c] = [c.global_position, c.global_basis.get_rotation_quaternion(), c.rpm(), c.gear, c.speed]
	truth.append([rp.clock + dt, d])


func _secs(t: float) -> void:
	for i in int(t * 60.0): await get_tree().process_frame


func _new(g: Game, over: Dictionary) -> void:
	game = g
	add_child(g)
	var c: Dictionary = Game.default_config() if not g is Roam else Roam.default_roam()
	for a in OS.get_cmdline_user_args(): if a.begins_with("coche="): c.merge({"vehicle": a.get_slice("=", 1), "trial": true, "uid": 0}, true)
	c.merge(over, true)
	await g.build(c)
	rp = g.replay


## Lo que se ve frente a lo que pasó
func _compare() -> void:
	var worst := 0.0
	var ang := 0.0
	var rev := 0.0
	var gears := 0
	var n := 0
	for q in truth:
		if float(q[0]) < rp.a + 0.1 or float(q[0]) > rp.b - 0.1: continue
		rp.seek(q[0])
		for c: Car in q[1]:
			if not is_instance_valid(c) or not c.visible: continue
			var w: Array = q[1][c]
			n += 1
			worst = maxf(worst, c.global_position.distance_to(w[0]))
			ang = maxf(ang, rad_to_deg(c.global_basis.get_rotation_quaternion().angle_to(w[1])))
			rev = maxf(rev, absf(c.rpm() - float(w[2])))
			if c.gear != int(w[3]): gears += 1
	_ok("%d sitios comprobados: como mucho a %.1f cm y %.2f° de donde estaban" % [n, worst * 100.0, ang], n > 20 and worst < 0.06 and ang < 0.8)
	_ok("motor: %.0f rpm de diferencia como mucho y %d marchas cambiadas a destiempo de %d" % [rev, gears, n], rev < 1500.0 and gears < n * 0.05)


## Cada cámara: que siga al coche, que lo tenga en cuadro y que nada lo tape
func _cameras(secs: float) -> void:
	var by := {}
	for m in ReplayCam.NAMES.size():
		if m == ReplayCam.COCKPIT and not rp.cam.can_sit(): continue
		rp.set_speed(1.0)
		rp.seek(lerpf(rp.a, rp.b, 0.2))
		rp.play(true)
		rp.cam.set_mode(m)
		var seen := 0
		var clear := 0
		var n := 0
		var cuts := 0
		var last := {}
		var kinds := {}
		for i in int(secs * 60.0):
			await get_tree().process_frame
			if rp.rate == 0.0: rp.seek(rp.a); rp.play(true)
			if i < 2: continue
			var c := rp.cam.car()
			if not is_same(last, rp.cam.shot):
				cuts += 1
				last = rp.cam.shot
				kinds[rp.cam.shot.get("kind", -1)] = true
			if i % 6 != 0 or rp.cam.shot.get("kind", m) in [ReplayCam.WHEEL, ReplayCam.HOOD, ReplayCam.COCKPIT]: continue
			n += 1
			var p := c.global_position + Vector3(0, 0.7, 0)
			if rp.cam.cam.is_position_in_frustum(p): seen += 1
			if m == ReplayCam.FREE:      # esta la mueves tú: solo se le pide que no atraviese paredes
				if rp.cam._space().intersect_ray(PhysicsRayQueryParameters3D.create(rp.cam.cam.global_position, p, 1)).is_empty(): clear += 1
			elif rp.cam._clear(rp.cam.cam.global_position, p): clear += 1
		by[m] = cuts
		if n > 0: _ok("%s: en cuadro %d de %d, a la vista %d (%d planos de %d clases)" % [ReplayCam.NAMES[m], seen, n, clear, cuts, kinds.size()], seen >= n * 0.96 and clear >= n * 0.92)
		else: _ok("%s: va con el coche a %.2f m" % [ReplayCam.NAMES[m], rp.cam.cam.global_position.distance_to(rp.cam.car().global_position)], rp.cam.cam.global_position.distance_to(rp.cam.car().global_position) < 5.0)
	var us := 0
	var bad := 0
	var no := 0
	for i in 30:
		rp.seek(lerpf(rp.a, rp.b - 3.0, i / 30.0))
		var s := {"side": 1.0}
		var u := Time.get_ticks_usec()
		var ok := rp.cam._plant(s)
		us = maxi(us, Time.get_ticks_usec() - u)
		if not ok: no += 1
		elif rp.cam._green(s.at, s.at, 0.3) or not rp.cam._clear(s.at, s.at + Vector3(0, 0.3, 0)): bad += 1
	_ok("plantar la cámara: %d de 30 sin sitio, %d dentro de algo, %.1f ms la más lenta" % [no, bad, us / 1000.0], bad == 0 and no < 14)
	_ok("la realización cambia de plano (%d en %.0f s)" % [by[0], secs], int(by[0]) >= int(secs / 9.0) + 1)


func _controls() -> void:
	rp.cam.set_mode(ReplayCam.TV)
	rp.set_speed(1.0)
	rp.seek((rp.a + rp.b) * 0.5)
	rp.play(true)
	for q in [[1.0, "normal"], [0.25, "a cámara lenta"], [4.0, "rápida"]]:
		rp.set_speed(q[0])
		await get_tree().process_frame
		var t0 := rp.t
		# el reloj de las pruebas da 1/60 por fotograma ya multiplicado por la escala
		for i in 60: await get_tree().process_frame
		_ok("%s: avanza %.2f s en uno" % [q[1], rp.t - t0], absf(rp.t - t0 - float(q[0])) < 0.12 * maxf(1.0, float(q[0])))
	rp.set_speed(1.0)
	rp.rewind(true)
	var t1 := rp.t
	var c := rp.car_of(rp.who)
	var ang := c.wheels[0].angle
	for i in 30: await get_tree().process_frame
	_ok("hacia atrás retrocede %.2f s y las ruedas giran" % (t1 - rp.t), t1 - rp.t > 0.8 and c.wheels[0].angle != ang)
	rp.rewind(false)
	rp.play(false)
	var t2 := rp.t
	for i in 20: await get_tree().process_frame
	_ok("parada no se mueve", rp.t == t2 and rp.rate == 0.0)
	var h := rp.highlights()
	_ok("%d mejores momentos" % h.size(), h.size() > 0)
	rp.best()
	var g := 0
	while rp.reel.size() and g < 60 * 240:
		g += 1
		await get_tree().process_frame
	_ok("los mejores momentos se ven enteros y se para (%.0f s)" % (g / 60.0), rp.rate == 0.0 and g > 60)


func _circuito() -> void:
	Settings.data.quality = 0
	await _new(Game.new(), {"track": "valdoria", "rivals": 5, "laps": 1, "seed": 5, "weather": 0})
	_ok("todavía no hay nada que ver", not rp.can())
	_log = true
	while game.session.state != RaceSession.State.RUNNING: await get_tree().physics_frame
	game.session._give_ai(game.player, 0.97, 0.4, 1.0, 3)
	var g := 0
	while game.session.state != RaceSession.State.FINISHED and g < 60 * 400:
		g += 1
		await get_tree().process_frame
	await _secs(1.0)
	_log = false
	_ok("carrera grabada: %.0f s en %.1f MB, %d sucesos" % [rp.tape.length(), rp.tape.size() / 1048576.0, rp.tape.events.size()], rp.can() and rp.tape.length() > 60.0)
	var us := Time.get_ticks_usec()
	var probe := Tape.new()
	var l := game.cars.map(func(c: Car) -> Array: return [1, c, false])
	for i in 300: probe.add(i / 30.0, l, [], [])
	print("     grabar un fotograma de %d coches cuesta %.0f µs" % [l.size(), (Time.get_ticks_usec() - us) / 300.0])
	print("     ", rp.tape.events.map(func(e: Array) -> String: return "%.1f %s %s" % [e[0], e[1], e[2]]).slice(0, 14))
	await _watch(true)


func _watch(cams: bool) -> void:
	var p := game.player
	var at := p.global_transform
	var v := p.linear_velocity
	var fr := p.freeze
	var gear := p.gear
	rp.open()
	await get_tree().process_frame
	_ok("se abre y la sesión se queda quieta", rp.on and not game.ui.visible and (game.session == null or not game.session.can_process()))
	_compare()
	if cams: await _cameras(20.0)
	await _controls()
	rp.close()
	_ok("al salir, el coche está donde estaba", p.global_transform.is_equal_approx(at) and p.linear_velocity.is_equal_approx(v) and p.gear == gear and p.freeze == fr)
	_ok("y la partida sigue", game.ui.visible and Engine.time_scale == 1.0 and p.is_physics_processing() and game.rig.cam.current)
	var len0 := rp.tape.length()
	await _secs(1.0)
	_ok("los coches vuelven a tener física", not p.freeze or fr)
	print("     grabado %.1f -> %.1f s" % [len0, rp.tape.length()])


func _tramo() -> void:
	Settings.data.quality = 0
	SaveGame.set_block_signals(true)
	SaveGame.new_game()
	SaveGame.data.money = 900000
	Career.buy("hoshiro_kanna", 5)
	await _new(Game.new(), Rally.loose_cfg("cortijo", 0, 12.0, Career.garage()[-1]))
	_log = true
	while game.session.state != RaceSession.State.RUNNING: await get_tree().physics_frame
	game.session._give_ai(game.player, 0.97, 0.4, 1.0, 3)
	await _secs(70.0)
	_log = false
	await _watch(true)


func _mundo() -> void:
	Settings.data.quality = 0
	await _new(Roam.new(), {"seed": 4, "traffic": 1.0, "police": 2})
	var g := game as Roam
	g.set("pilot", true)
	_log = true
	await _secs(45.0)
	_log = false
	print("     coche a %.0f km/h, tráfico %d, grabado %.0f s, %.2f MB" % [game.player.speed * 3.6, g.traffic.cars.size(), rp.tape.length(), rp.tape.size() / 1048576.0])
	_ok("hay tráfico en la cinta", rp.tape.extras.size() > 5)
	await _watch(true)
	rp.open()
	rp.seek((rp.a + rp.b) * 0.5)
	var l := rp.tape.small_at(rp.t)
	_ok("se ven %d coches del tráfico" % l.size(), l.size() > 2 and rp._puppets.values().filter(func(x: Node3D) -> bool: return x.visible).size() == l.size())
	rp.close()
	_ok("y al salir vuelve el tráfico de verdad", g.traffic.visible and rp._puppets.is_empty())
