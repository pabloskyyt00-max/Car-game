extends Node3D
## Pruebas de derrape con el juego de verdad y dos pilotos: «fino» (analógico, sin ayudas) y «teclas» (todo o nada, 8 decisiones por
## segundo, con la ayuda de dirección), para fijar las medallas. Argumentos: pruebas; modo=fino|teclas; cuentas; coche=
var game: Game
var fails := 0
var mode := "fino"
var own := ""


func _ok(t: String, v: bool) -> void:
	print("%s %s" % ["OK  " if v else "MAL ", t])
	if not v: fails += 1


## «oro»: el piloto repite cada prueba cambiando el ritmo, como una persona, hasta que la saca de oro. Tiene estos intentos.
const TRIES := [6.2, 5.6, 6.6, 6.0, 5.8, 6.4, 6.8, 5.4, 7.0, 6.1, 6.3, 6.5, 5.7, 5.9, 6.7, 7.2, 5.2, 6.9, 5.0, 7.4]
var _want := false


func _ready() -> void:
	var l := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("modo="): mode = a.get_slice("=", 1)
		elif a == "oro": _want = true
		elif a.begins_with("coche="): own = a.get_slice("=", 1)
		else: l.append(a)
	for id in l:
		if id == "cuentas": _sums()
		else:
			await _one(id)
	print("RESULTADO DERRAPE %s: %s (%.0f s)" % [" ".join(OS.get_cmdline_user_args()), "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails, Time.get_ticks_msec() / 1000.0])
	get_tree().quit(fails)


func _sums() -> void:
	var s := DriftScore.new()
	for i in 60: s.step(1.0 / 60.0, 0.3, 18.0, 0.6, true)
	var one := s.chain
	_ok("un segundo de lado suma (%.0f) y no hay multiplicador" % one, one > 150.0 and s.mult == 1.0 and s.total == 0.0)
	_ok("cambiar de lado sube medio punto", s.step(0.016, 0.3, 18.0, -0.6, true) == "cambio" and s.mult == 1.5 and s.links == 1)
	s.clip()
	_ok("pisar una zona sube otro medio y suma %.0f" % DriftScore.CLIP, s.mult == 2.0 and s.chain > one + 399.0)
	var c := s.worth()
	for i in 60: s.step(1.0 / 60.0, 0.3, 18.0, 0.02, true)
	_ok("un segundo recto no cierra la cadena", s.total == 0.0 and s.worth() == c)
	var ev := ""
	for i in 30: ev += s.step(1.0 / 60.0, 0.3, 18.0, 0.02, true)
	_ok("segundo y medio, sí", ev == "cierra" and is_equal_approx(s.total, c) and s.mult == 1.0 and is_equal_approx(s.best, c))
	for i in 60: s.step(1.0 / 60.0, 0.3, 18.0, 0.6, true)
	_ok("un trompo la tira", s.step(0.016, 0.3, 18.0, 2.2, true) == "trompo" and s.chain == 0.0 and is_equal_approx(s.total, c) and s.lost > 100.0)
	for i in 60: s.step(1.0 / 60.0, 0.3, 18.0, 0.6, true)
	s.clip()
	var half := s.chain * 0.5
	_ok("salirse deja la mitad y sin multiplicador", is_equal_approx(s.spoil(), half) and is_equal_approx(s.total, c + half) and s.chain == 0.0)
	for i in 120: s.step(1.0 / 60.0, 0.0, 12.0, 0.8, true)
	_ok("dar vueltas en el sitio no da nada", s.chain == 0.0)
	for i in 60: s.step(1.0 / 60.0, 0.3, 18.0, 0.6, false)
	_ok("por la hierba tampoco", s.chain == 0.0)
	for i in 30: s.step(0.016, 0.3, 18.0, 0.6 if i % 2 == 0 else -0.6, true)
	_ok("los latigazos no suman multiplicador", s.mult == 1.0)
	for i in 400: s.step(0.016, 0.3, 18.0, 0.6 if int(i / 20.0) % 2 == 0 else -0.6, true)
	_ok("el multiplicador tiene techo", s.mult == DriftScore.TOP)
	SaveGame.data = SaveGame._defaults()
	SaveGame.set_block_signals(true)
	var m0 := Career.money()
	var s2 := DriftScore.new()
	s2.best = 777.0
	var g: Array = Drift.LIST[0].goal
	var r := Drift.settle("d_eses", g[1], s2, "hoshiro_oni", [5, 5, 5])
	_ok("la plata paga bronce y plata", r.medal == 2 and Career.money() - m0 >= 1200 + 2800 and Drift.chain() == 777 and Drift.record("d_eses").car == "hoshiro_oni")
	r = Drift.settle("d_eses", g[1] + 5.0, s2, "hoshiro_oni", [5, 5, 5])
	_ok("repetir no vuelve a pagar", r.medal == 2 and not r.new and int(r.total) == 0 and r.best)
	r = Drift.settle("d_eses", g[0], s2, "hoshiro_sori", [5, 5, 5])
	_ok("una marca peor no pisa la buena", Drift.record("d_eses").car == "hoshiro_oni" and Skill.medal("d_eses") == 2)
	var n := Career.garage().size()
	for d in Drift.LIST: Drift.settle(d.id, d.goal[1], s2, "hoshiro_oni", [5, 5, 5])
	_ok("plata en todas: te llevas el %s" % Drift.GIFT, Career.garage().size() == n + 1 and Career.garage()[-1].id == Drift.GIFT)
	for d in Drift.LIST: Drift.settle(d.id, d.goal[2], s2, "hoshiro_oni", [5, 5, 5])
	_ok("y solo una vez", Career.garage().size() == n + 1 and Drift.count(3) == Drift.LIST.size())
	_ok("en coches de tracción delantera no", Drift.why_not({"id": "solenne_midi"}) != "" and Drift.why_not({"id": "hoshiro_oni"}) == "")
	for d in Drift.LIST: _ok("%s: el prestado puede derrapar y las medallas crecen" % d.id, Drift.why_not({"id": d.car}) == "" and d.goal[0] < d.goal[1] and d.goal[1] < d.goal[2])


func _one(id: String) -> void:
	SaveGame.data = SaveGame._defaults()
	SaveGame.set_block_signals(true)
	if game: game.queue_free()
	game = Game.new()
	add_child(game)
	var c := Drift.config(id)
	if own != "": c.vehicle = own
	await game.build(c)
	var d := Drift.by_id(id)
	var sk := game.skill as DriftRun
	var p := game.player
	_ok("%s: %d zonas, sin control de estabilidad" % [id, sk.zones.size()], sk.zones.size() >= 3 and not p.esc_on and p.tc_level == 0.0)
	var t := [0.0]
	sk.pilot = func(dt: float) -> void:
		if mode == "fino": _fine(p)
		else:
			t[0] -= dt
			if t[0] <= 0.0:
				t[0] = 0.125
				_keys(p)
	if OS.has_environment("TRAZA"): _trace(sk, p)
	if _want:
		var got := 0
		var list := []
		for g in TRIES:
			G = g
			var q := await _go(sk, p)
			list.append(int(sk.value) if q.get("ok", false) else 0)
			if int(q.get("medal", 0)) == 3:
				got = list.size()
				break
		_ok("%s: oro al intento %d  %s" % [id, got, list], got > 0)
		return
	var r := await _go(sk, p)
	var s := sk.score
	print("     %-13s %-6s %7.0f puntos  en %3.0f s  mejor cadena %6.0f  x%.1f  zonas %d/%d  cambios %d  perdido %.0f  ángulo %.0f°  %.0f km/h  notas %s  medalla %d %s" % [id, mode, sk.value, sk.clock, s.best, s.top, s.clips, sk.zones.size(), s.links, s.lost, rad_to_deg(s.mean_angle()), s.mean_speed() * 3.6, r.get("notes", []), int(r.get("medal", 0)), r.get("why", "sin acabar")])
	_ok("%s: se acaba y puntúa" % id, r.get("ok", false))


## Una bajada entera desde la salida. Si se queda clavado, se da por perdida.
func _go(sk: DriftRun, p: Car) -> Dictionary:
	var out := [{}]
	var cb := func(r: Dictionary) -> void: out[0] = r
	game.skill_ended.connect(cb)
	sk.restart()
	_tap = 0.0
	var still := 0.0
	for i in 60 * 420:
		await get_tree().process_frame
		still = still + 1.0 if sk.state == Skill.RUN and absf(p.speed) < 2.0 else 0.0
		if not out[0].is_empty() or still > 240.0: break
	game.skill_ended.disconnect(cb)
	return out[0]


func _trace(sk: DriftRun, p: Car) -> void:
	while is_instance_valid(sk) and sk.state != Skill.DONE:
		await get_tree().create_timer(0.25).timeout
		if sk.state == Skill.RUN: print("       %5.1f s  %5.0f m  lat %5.1f  %4.0f km/h  deriva %4.0f°  m%d pat %.2f vol %5.2f  gas %.1f freno %.1f mano %.0f  x%.1f  cadena %5.0f  total %6.0f  %s" % [sk.clock, sk.gone, p.track_lat, p.speed * 3.6, rad_to_deg(sk.score.angle), p.gear, p.wheels[2].omega * p.spec.wheel_radius / maxf(absf(p.speed), 1.0), p.input.steer, p.input.throttle, p.input.brake, p.input.handbrake, sk.score.mult, sk.score.chain, sk.score.total, sk.flash if sk.flash_t > 0.0 else ""])


var G := float(OS.get_environment("G"))
var _tap := 0.0      ## tiempo desde el último tirón de freno de mano


## Lo que hay por delante: [lado de la curva, ángulo del coche, giro que falta, curvatura]
func _see(p: Car) -> Array:
	var td := game.track.data
	var v := p.speed
	var k := td.sample(td.curv, p.track_s + 5.0 + v * 0.45)
	var loc := p.global_basis.inverse() * p.linear_velocity
	var beta := atan2(loc.x, maxf(-loc.z, 1.0))
	var ahead := 7.0 + v * 0.5
	var at: Vector3 = p.to_local(td.point(p.track_s + ahead, td.sample(td.line, p.track_s + ahead) * 0.35))
	return [signf(k) if absf(k) > 0.004 else 0.0, beta, wrapf(atan2(at.x, -at.z) - beta, -PI, PI) - k * ahead * 0.5, absf(k)]


## El ángulo se lleva con el volante; el radio, con el gas: si te cierras de más, más gas
func _drive(p: Car, dt: float, g: float) -> float:
	var q := _see(p)
	var side: float = q[0] if absf(p.track_lat) < game.track.data.sample(game.track.data.half_width, p.track_s) + 1.5 else 0.0      # fuera de la pista, primero volver
	var beta: float = q[1]
	var need: float = q[2]
	var v := p.speed
	_tap += dt
	g *= pow(Surfaces.grip(0, p.wetness) / Surfaces.grip(0, 0.0), 1.3)      # en mojado, bastante menos
	var td := game.track.data
	var vt := 26.0
	for i in 12:      # la curva que más manda en los próximos metros, contando con lo que se puede frenar hasta ella
		var far := i * (4.0 + v * 0.14)
		vt = minf(vt, sqrt(g / maxf(absf(td.sample(td.curv, p.track_s + far)), 0.004) + 2.0 * g * 0.55 * maxf(far - 6.0, 0.0)))
	if side != 0.0: vt -= clampf(need * side, -0.35, 0.35) * 10.0
	if side != 0.0 and beta * -side < 0.14 and absf(p._lean_v) < 0.9 and v > 9.0 and _tap > 1.4: _tap = 0.0
	p.input.handbrake = 1.0 if _tap < 0.38 else 0.0
	p.input.throttle = clampf(0.55 + (vt - v) * 0.25, 0.0, 1.0) * (0.3 if absf(beta) > 0.95 else 1.0) if _tap >= 0.30 else 0.0
	p.input.brake = clampf((v - vt - 3.0) * 0.15, 0.0, 0.8)
	return clampf(side * 0.72 + clampf(need, -0.3, 0.3) * ((0.9 if mode == "fino" else 1.5) if side != 0.0 else 2.4), -1.0, 1.0)


func _fine(p: Car) -> void:
	p.input.analog_steer = true
	p.input.steer = _drive(p, 1.0 / 60.0, G if G > 0.0 else 6.2)


## Como quien juega con el teclado: teclas a tope y reacciones de persona
func _keys(p: Car) -> void:
	var u := _drive(p, 0.125, G if G > 0.0 else 7.0)
	p.input.analog_steer = false
	# con la ayuda basta mantener la tecla en la curva y soltarla al salir
	p.input.steer = signf(u) if absf(u) > (0.40 if absf(u) > 0.0 and p.input.steer == 0.0 else 0.28) else 0.0
	p.input.throttle = 1.0 if p.input.throttle > 0.2 and _tap >= 0.25 else 0.0
	p.input.brake = 1.0 if p.input.brake > 0.4 else 0.0
