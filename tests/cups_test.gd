extends Node3D
## Competiciones. «puntos»: calendario, inscripción, clasificación, premios y guardado, sin conducir. Las demás corren una carrera
## entera con el juego de verdad: «elim», «caza», «parada» (resistencia con paradas obligatorias de los rivales) y «duelo».
var fails := 0
var game: Game


func _ok(t: String, v: bool) -> void:
	print("%s %s" % ["OK  " if v else "MAL ", t])
	if not v: fails += 1


func _ready() -> void:
	var part: String = OS.get_cmdline_user_args()[0]
	SaveGame.load_game()
	SaveGame.data.licences = ["D", "C", "B", "A", "S", "R"]
	await call("_" + part)
	print("     (%.0f s de reloj)" % (Time.get_ticks_msec() / 1000.0))
	print("RESULTADO %s: %s" % [part.to_upper(), "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails])
	get_tree().quit(fails)


func _puntos() -> void:
	var bad := []
	for d in Cups.LIST + CupGroups.all():
		var el := Cups.eligible(d)
		if el.size() < (1 if d.has("tyre") else 3): bad.append("%s: solo %d modelos" % [d.id, el.size()])
		for r in d.rounds: if not Circuits.exists(r[0]): bad.append("%s: circuito %s" % [d.id, r[0]])
		if d.has("gift") and not d.gift in VehicleSpec.list_all(): bad.append("%s: premio %s" % [d.id, d.gift])
		if d.has("rival") and not d.rival in VehicleSpec.list_all(): bad.append("%s: rival" % d.id)
		print("     %-16s %2d rondas %2d modelos · %s" % [d.id, d.rounds.size(), el.size(), Cups.terms(d)])
	_ok("todas las competiciones se pueden correr con coches del catálogo %s" % [bad], bad.is_empty())
	var ids := (Cups.LIST + CupGroups.all()).map(func(d: Dictionary) -> String: return d.id)
	ids.sort()
	var dup := false
	for i in range(1, ids.size()): dup = dup or ids[i] == ids[i - 1]
	_ok("sin identificadores repetidos", not dup)
	# Requisitos
	var d := Cups.by_id("delantera")
	_ok("un tracción trasera no entra en la copa de tracción delantera", Cups.why_not(d, {"id": "hoshiro_sori"}, 400) != "")
	_ok("un coche por encima del límite no entra", Cups.why_not(Cups.by_id("primer_volante"), {"id": "hoshiro_yama"}, 340).contains("índice"))
	SaveGame.data.licences = ["D"]
	_ok("sin licencia no se corre", Cups.why_not(Cups.by_id("mundial"), {"id": "tarvos_furia"}, 901).contains("licencia"))
	SaveGame.data.licences = ["D", "C", "B", "A", "S", "R"]
	# Temporada completa ganando siempre
	SaveGame.data.garage = [Career.new_car("hoshiro_yama", 0)]
	SaveGame.data.garage[0].uid = 1
	SaveGame.data.current = 1
	var m0 := Career.money()
	Cups.enter("primer_volante", 1)
	var a := Cups.active("primer_volante")
	_ok("cinco rivales con nombre, coche y nivel propios", a.field.size() == 5 and a.pts.size() == 6)
	var names: Array = a.field.map(func(f: Dictionary) -> String: return f.name)
	_ok("nombres sin repetir", names.all(func(n: String) -> bool: return names.count(n) == 1))
	var c1 := Cups.config("primer_volante")
	_ok("parrilla sorteada con todos los inscritos", c1.order.size() == 6 and range(6).all(func(i: int) -> bool: return i in c1.order))
	var r1 := Cups.round_done("primer_volante", [0, 1, 2, 3, 4, 5], 0)
	_ok("victoria con vuelta rápida: 26 puntos", int(Cups.active("primer_volante").pts[0]) == 26 and r1.final == 0)
	SaveGame.load_game()
	a = Cups.active("primer_volante")
	_ok("la temporada a medias se guarda y se continúa (ronda %d)" % int(a.round), int(a.round) == 1 and int(a.pts[1]) == 18)
	var c2 := Cups.config("primer_volante")
	_ok("segunda ronda en %s, con el líder saliendo el último" % c2.track, c2.track == "kurohane" and c2.order[-1] == 0)
	_ok("mismos rivales toda la temporada", a.field.map(func(f: Dictionary) -> String: return f.name) == names)
	Cups.round_done("primer_volante", [1, 0, 2, 3, 4, 5], 3)
	_ok("vuelta rápida de otro: el punto es suyo", int(Cups.active("primer_volante").pts[3]) == 12 + 12 + 1)
	var r3 := Cups.round_done("primer_volante", [0, 1, 2, 3, 4, 5], -1)
	_ok("campeón: %d Cr y vitrina" % (Career.money() - m0), r3.final == 1 and Career.money() - m0 == 6000 and Cups.best("primer_volante") == 1 and int(SaveGame.data.stats.titles) == 1)
	_ok("la inscripción se cierra al terminar", Cups.active("primer_volante").is_empty())
	_ok("repetir paga menos (%d)" % Cups.payout(Cups.by_id("primer_volante"), 1), Cups.payout(Cups.by_id("primer_volante"), 1) == 2100)
	# Coche de premio
	Cups.enter("duelo_imp", 0)
	var g := Cups.round_done("duelo_imp", [0, 1], 0)
	_ok("duelo ganado: el coche está en el garaje", Career.garage().size() == 2 and Career.garage()[1].id == "brennard_imp" and g.gift == "brennard_imp")
	_ok("un coche regalado no se puede revender caro (%d Cr)" % Career.sell_value(Career.garage()[1]), Career.sell_value(Career.garage()[1]) < VehicleSpec.load_id("brennard_imp").price * 0.25)
	Cups.enter("duelo_imp", 0)
	Cups.round_done("duelo_imp", [0, 1], 0)
	_ok("el coche solo se regala una vez", Career.garage().size() == 2)
	# Copas por grupos
	SaveGame.data.garage = []
	for q in [["hoshiro_kanna", 11], ["solenne_midi", 12], ["hoshiro_sori", 13]]:
		var nc := Career.new_car(q[0], 0)
		nc.uid = q[1]
		SaveGame.data.garage.append(nc)
	Career.select(11)
	var kn := Cups.by_id("modelo_hoshiro_kanna")
	_ok("una copa monomarca solo admite su modelo", Cups.why_not(kn, Career.car(11), 600) == "" and Cups.why_not(kn, Career.car(13), 600) != "")
	Cups.enter(kn.id, 1)
	_ok("todos con el mismo coche", Cups.active(kn.id).field.all(func(f: Dictionary) -> bool: return f.id == "hoshiro_kanna"))
	var kc := Cups.config(kn.id)
	_ok("y con la misma preparación (%s)" % kc.same.compound, kc.same.compound == "Semislick")
	var home := TrackData.load_id("valdoria")
	var fl := GridBuilder.field(Perf.tuned("hoshiro_kanna", kc.same), Cups.active(kn.id).field, 0.0, TrackData.load_id(kc.track), home, Callable(), kc.same)
	_ok("sin equilibrar a nadie", fl.all(func(f: Dictionary) -> bool: return f.tune == kc.same))
	var p160 := Cups.by_id("casa_solenne_pop")
	_ok("marca y caballos: el Midi 16S de 150 CV entra (%s)" % Cups.terms(p160), Cups.why_not(p160, Career.car(12), 526) == "" and Cups.why_not(p160, Career.car(13), 500) != "")
	SaveGame.data.money = 900000
	for k in 3: Career.set_upgrade(12, "engine", k + 1)
	_ok("con el motor preparado ya no: %s" % Cups.why_not(p160, Career.car(12), 560), Cups.why_not(p160, Career.car(12), 560).contains("CV y el máximo"))
	for d2 in CupGroups.all():
		if d2.has("tyre"): continue
		var out_cv := Cups.eligible(d2).filter(func(id: String) -> bool: return CupGroups.cv(VehicleSpec.peek(id)) > int(d2.filter.cv[1]) or VehicleSpec.peek(id).category in CupGroups.RACE)
		if not out_cv.is_empty(): bad.append(d2.id)
	_ok("en las de potencia y marca nadie se pasa de caballos %s" % [bad], bad.is_empty())
	Career.select(13)
	Cups.enter("cv_cv250", 1)
	var f250: Array = Cups.active("cv_cv250").field
	print("     Copa 250 CV con un Sori: ", f250.map(func(f: Dictionary) -> String: return "%s %d CV" % [f.id, CupGroups.cv(VehicleSpec.peek(f.id))]))
	var me := Career.spec_of(Career.current())
	var kc2 := Cups.config("cv_cv250")
	var ff := GridBuilder.field(me, f250, 0.0, TrackData.load_id(kc2.track), home)
	var mine := Perf.lap(me, TrackData.load_id(kc2.track).coarse(), 0.0)
	var spread: Array = ff.map(func(f: Dictionary) -> float: return float(f.lap) - mine)
	_ok("parrilla apretada: de %+.1f a %+.1f s por vuelta" % [spread.min(), spread.max()], spread.min() > -1.5 and spread.max() < 3.0)
	Cups.quit("cv_cv250")
	var tt := int(SaveGame.data.stats.titles)
	for k in kn.rounds.size(): Cups.round_done(kn.id, [0, 1, 2, 3, 4, 5, 6, 7, 8, 9], 0)
	_ok("ganarla cuenta como título y como copa de grupo", int(SaveGame.data.stats.titles) == tt + 1 and int(SaveGame.data.stats.group_titles) == 1 and Cups.best(kn.id) == 1)
	SaveGame.data.garage = [Career.new_car("hoshiro_yama", 0), Career.new_car("brennard_imp", 0)]
	# Abandono y derrota
	Cups.enter("duelo_rampart", 2)
	var x := Cups.round_done("duelo_rampart", [1, 0], 1, [0])
	_ok("no terminar no da premio ni trofeo", Cups.best("duelo_rampart") == 0 and x.lines.is_empty() and Career.garage().size() == 2)
	# Eventos con fecha
	var seen := {}
	for i in 40:
		var e := Cups.daily("2027-01-%02d" % (i + 1))
		seen[e.loan + e.rounds[0][0] + str(e.rule)] = true
		if e.about == "" or not Circuits.exists(e.rounds[0][0]): bad.append("diario")
	_ok("el evento del día cambia (%d distintos de 40) y es siempre válido" % seen.size(), seen.size() > 33 and bad.is_empty())
	_ok("mismo día, mismo evento", str(Cups.daily("2027-01-05")) == str(Cups.daily("2027-01-05")))
	_ok("la semana cambia en lunes", Cups.weekly("1").id == "semana:1")
	var today := Cups.daily(Cups.day_key())
	Cups.enter(today.id, 1)
	var m1 := Career.money()
	var field := range(Cups.active(today.id).pts.size())
	Cups.round_done(today.id, field, 0)
	_ok("el evento del día se cobra (%d)" % (Career.money() - m1), Career.money() - m1 == int(today.prize))
	Cups.enter(today.id, 1)
	Cups.round_done(today.id, field, 0)
	_ok("pero solo una vez", Career.money() - m1 == int(today.prize) and Cups.dated_done(today.id))
	# Pruebas de habilidad
	var s0 := Career.money()
	var r := Skill.settle("recta", float(Skill.by_id("recta").goal[1]))
	_ok("plata de golpe: paga bronce y plata", r.medal == 2 and Career.money() - s0 >= 1300)
	r = Skill.settle("recta", float(Skill.by_id("recta").goal[0]))
	_ok("repetir con peor marca no paga ni borra la buena", r.total == 0 and Skill.medal("recta") == 2 and is_equal_approx(Skill.best("recta"), float(Skill.by_id("recta").goal[1])))
	print("     total %d  medalla %d  marca %.17f  plata %.17f" % [r.total, Skill.medal("recta"), Skill.best("recta"), float(Skill.by_id("recta").goal[1])])
	r = Skill.settle("derrape", 5000.0)
	_ok("en el derrape, más es mejor", r.medal == 3)
	SaveGame.data.licences = ["D", "C"]
	for q in Skill.group(0): Skill.settle(q.id, float(q.goal[0]))
	_ok("las cuatro básicas en bronce regalan la licencia B", Career.has_licence("B") and not Career.has_licence("A"))
	SaveGame.load_game()
	_ok("medallas guardadas", Skill.count(1) == 5 and Skill.count(3) == 1)


# --- Carreras ------------------------------------------------------------------------------------------------------------
func _build(cfg: Dictionary, auto := 0.95) -> void:
	game = Game.new()
	add_child(game)
	await game.build(cfg)
	game.session.message.connect(func(t: String, _k: String) -> void: print("     [%5.1f] %s" % [game.session.clock, t]))
	if auto > 0.0: game.session._give_ai(game.player, auto, 0.6, 1.0, 9)


func _until(f: Callable, secs: float) -> bool:
	for i in int(secs * 60.0):
		if f.call(): return true
		await get_tree().process_frame
	return false


func _grid_pack() -> void:
	SaveGame.data.garage = [Career.new_car("hoshiro_sori", 0)]
	SaveGame.data.garage[0].uid = 1
	SaveGame.data.current = 1


func _table(res: Array) -> void:
	for r in res: print("     %-12s %s  vueltas %d  %s" % [r.name if r.has("name") else r.car.driver_name, LapTimer.fmt(float(r.time)) if float(r.time) > 0.0 else "--", int(r.laps), r.get("note", "")])


## Una ronda entera de una copa monomarca: todos iguales, y el coche propio vuelve como estaba salvo los kilómetros
func _modelo() -> void:
	_grid_pack()
	var c0 := Career.new_car("solenne_pico", 0)
	c0.uid = 5
	c0.sets[c0.compound] = [0.5, 0.5, 0.5, 0.5]
	c0.dmg.engine = 0.4
	SaveGame.data.garage = [c0]
	Career.select(5)
	Cups.enter("modelo_solenne_pico", 1)
	var c := Cups.config("modelo_solenne_pico")
	c.laps = 1      # una vuelta basta para todo lo que se mira aquí
	await _build(c)
	var s := game.session
	_ok("ocho coches iguales: %s con %s" % [game.player.spec.display_name(), game.player.spec.compound], s.cars.size() == 8 and s.cars.all(func(q: Car) -> bool: return q.spec.id == "solenne_pico" and q.spec.compound == "Deportivo" and absf(q.spec.mass - game.player.spec.mass) < 0.1 and absf(q.spec.peak_power().x - game.player.spec.peak_power().x) < 0.1))
	_ok("el mío sale sin sus averías ni sus ruedas gastadas", game.player.total_damage() < 0.01 and game.player.wheels[0].wear < 0.05)
	var res := []
	s.finished.connect(func(r: Array) -> void: res.append_array(r))
	_ok("la carrera termina", await _until(func() -> bool: return not res.is_empty(), 480.0))
	_table(res)
	var tot := res.filter(func(r: Dictionary) -> bool: return r.finished).map(func(r: Dictionary) -> float: return r.time)
	_ok("con el mismo coche, del primero al último hay un %.1f %%" % ((tot.max() / tot.min() - 1.0) * 100.0), tot.size() == 8 and tot.max() < tot.min() * 1.065)
	game.queue_free()
	for i in 3: await get_tree().process_frame
	var k := Career.car(5)
	_ok("vuelve igual que salió: motor %.1f, ruedas %.1f, %.1f km más" % [k.dmg.engine, k.sets[k.compound][0], k.km], absf(float(k.dmg.engine) - 0.4) < 0.001 and float(k.sets[k.compound][0]) == 0.5 and float(k.km) > 3.0)
	_ok("la ronda cuenta para la copa", int(Cups.active("modelo_solenne_pico").round) == 1)


func _elim() -> void:
	_grid_pack()
	Cups.enter("elim_ovalo", 1)
	var c := Cups.config("elim_ovalo")
	await _build(c)
	var s := game.session
	_ok("siete vueltas para ocho coches", s.laps == 7 and s.cars.size() == 8)
	var res := []
	s.finished.connect(func(r: Array) -> void: res.append_array(r))
	var seen := []
	var ok := await _until(func() -> bool:
		if s.gone.size() > seen.size():
			var o: Car = s.gone[-1]
			var lap := s.gone.size()
			seen.append(o)
			var alive := s.cars.filter(func(q: Car) -> bool: return not s.gone.has(q))
			var bad := alive.filter(func(q: Car) -> bool: return s.timers[q].lap <= lap and s.timers[q].progress < s.timers[o].progress - 1.0)
			if not bad.is_empty(): _ok("vuelta %d: se fue %s con %d por detrás" % [lap, o.driver_name, bad.size()], false)
		return not res.is_empty(), 420.0)
	_ok("la carrera termina", ok)
	_table(res)
	_ok("han caído %d y queda uno" % s.gone.size(), s.gone.size() == 7 or s.gone.has(game.player))
	_ok("los eliminados desaparecen de la pista", s.gone.filter(func(q: Car) -> bool: return q != game.player and q.visible).size() <= 1)
	var me := res.map(func(r: Dictionary) -> bool: return r.car == game.player).find(true) + 1
	if s.gone.has(game.player): _ok("mi puesto (%d) coincide con cuándo caí (%d)" % [me, s.gone.find(game.player) + 1], me == 8 - s.gone.find(game.player))
	else: _ok("el último en pie gana", me == 1)
	_ok("premio cobrado y evento cerrado: %s" % [s.reward.get("done", [])], Cups.active("elim_ovalo").is_empty() and s.reward.has("cup"))


func _caza() -> void:
	_grid_pack()
	Cups.enter("caza_sierra", 1)
	var c := Cups.config("caza_sierra")
	c.track = "kurohane"      # más corto: la regla es la misma
	c.laps = 2
	await _build(c, 1.0)
	var s := game.session
	var h: Array = s.cars.map(func(q: Car) -> float: return float(s.hold.get(q, 0.0)))
	print("     ventajas: ", h.map(func(x: float) -> String: return "%.1f" % x))
	_ok("salen de más lento a más rápido, y yo el último", s.cars[-1] == game.player and h[0] == 0.0 and h[-1] > 4.0 and range(1, h.size()).all(func(i: int) -> bool: return h[i] >= h[i - 1]))
	await _until(func() -> bool: return s.state == RaceSession.State.RUNNING, 30.0)
	await _until(func() -> bool: return s.clock > float(h[-1]) - 1.0, 60.0)
	_ok("sigo parado mientras los demás corren (%.1f km/h; el primero va a %.0f)" % [game.player.speed * 3.6, s.cars[0].speed * 3.6], game.player.speed < 0.3 and s.cars[0].speed > 15.0)
	var res := []
	s.finished.connect(func(r: Array) -> void: res.append_array(r))
	await _until(func() -> bool: return s.clock > float(h[-1]) + 4.0, 20.0)
	_ok("me sueltan a mi hora", game.player.speed > 8.0)
	_ok("la carrera termina", await _until(func() -> bool: return not res.is_empty(), 420.0))
	_table(res)
	var t: Array = res.filter(func(r: Dictionary) -> bool: return r.finished).map(func(r: Dictionary) -> float: return r.time)
	_ok("llegan juntos: %.1f s entre el primero y el último" % (t[-1] - t[0]), t[-1] - t[0] < 25.0)


func _parrilla_boxes(laps: int) -> void:
	_grid_pack()
	if OS.get_environment("SEMILLA") != "": SaveGame.data.id = OS.get_environment("SEMILLA")
	Cups.enter("res_valdoria", 2)
	var c := Cups.config("res_valdoria")
	c.track = "kurohane"
	c.laps = laps      # todos paran a la vez en la primera vuelta: el peor caso para la calle de boxes
	c.field = c.field.slice(0, 5)
	c.order = [1, 2, 0, 3, 4, 5]
	c.rivals = 5
	Cups.active("res_valdoria").field = c.field
	Cups.active("res_valdoria").pts = Cups._zeros(6)
	Cups.active("res_valdoria").wins = Cups._zeros(6)
	await _build(c, 0.95)


## Solo la parada: todos entran a la vez y nadie se toca ni se queda atascado. SEMILLA elige la parrilla.
func _cola() -> void:
	await _parrilla_boxes(3)
	var s := game.session
	for q: Car in s.cars: if s.pit[q].has("plan"): s.pit[q].plan = [1]
	var hit := [0]
	var still := {}
	var jam := {}
	var near := func(q: Car) -> String: return " | ".join(s.cars.filter(func(w: Car) -> bool: return absf(wrapf(w.track_s - q.track_s, -900.0, 900.0)) < 40.0).map(func(w: Car) -> String: return "%s s %.0f lat %.1f v %.0f %s hueco %.0f %s" % [w.driver_name, w.track_s, w.track_lat, w.speed * 3.6, s.ai[w].state, s.ai[w].box_s, "listo" if s.pit[w].done else ""]))
	for q: Car in s.cars: q.collided.connect(func(dv: float, _p: Vector3) -> void:
		if s.pit[q]["in"] and dv > 1.5:
			hit[0] += 1
			print("     golpe en boxes [%5.1f] dv %.1f · " % [s.clock, dv], near.call(q)))
	var riv: Array = s.cars.filter(func(q: Car) -> bool: return q != game.player)
	var ok := await _until(func() -> bool:
		for q: Car in riv:
			still[q] = float(still.get(q, 0.0)) + 1.0 / 60.0 if absf(q.speed) < 0.5 and s.state == RaceSession.State.RUNNING else 0.0
			if still[q] > 14.0 and not jam.has(q):
				jam[q] = true
				print("     ATASCO [%5.1f] vuelta %d parada %s · " % [s.clock, s.timers[q].lap, s.pit[q]], near.call(q))
		return riv.all(func(q: Car) -> bool: return s.timers[q].lap >= 2 and q.track_s > 640.0), 260.0)
	_ok("todos paran y vuelven a la pista", ok and riv.all(func(q: Car) -> bool: return int(s.pit[q].stops) == 1))
	if not ok: for q: Car in riv: print("     %-12s s %.0f lat %.1f vuelta %d v %.0f %s paradas %d" % [q.driver_name, q.track_s, q.track_lat, s.timers[q].lap, q.speed * 3.6, s.ai[q].state, s.pit[q].stops])
	_ok("sin golpes en boxes (%d) ni atascos (%d)" % [hit[0], jam.size()], hit[0] == 0 and jam.is_empty())
	_ok("sin exceso de velocidad", riv.all(func(q: Car) -> bool: return float(s.penalties[q]) == 0.0))


func _parada() -> void:
	await _parrilla_boxes(2)
	var s := game.session
	var res := []
	s.finished.connect(func(r: Array) -> void: res.append_array(r))
	var low := {}
	var hit := [0]
	for q: Car in s.cars: q.collided.connect(func(dv: float, _p: Vector3) -> void: 
		if s.pit[q]["in"] and dv > 2.0:
			hit[0] += 1
			print("     golpe en boxes [%5.1f] dv %.1f · " % [s.clock, dv], " | ".join(s.cars.filter(func(w: Car) -> bool: return absf(wrapf(w.track_s - q.track_s, -900.0, 900.0)) < 30.0).map(func(w: Car) -> String: return "%s s %.0f lat %.1f v %.0f %s hueco %.0f" % [w.driver_name, w.track_s, w.track_lat, w.speed * 3.6, s.ai[w].state, s.ai[w].box_s]))))
	var ok := await _until(func() -> bool:
		for q: Car in s.cars:
			if s.pit[q]["in"]: low[q] = minf(low.get(q, 99.0), absf(q.speed))
			if q.driver_name == OS.get_environment("SIGUE") and Engine.get_process_frames() % 120 == 0: print("     sigo [%5.1f] s %.0f lat %.1f v %.0f %s vuelta %d gas %.2f freno %.2f mano %.1f  parada %s" % [s.clock, q.track_s, q.track_lat, q.speed * 3.6, s.ai[q].state, s.timers[q].lap, q.input.throttle, q.input.brake, q.input.handbrake, s.pit[q]])
		return not res.is_empty(), 520.0)
	_ok("la carrera termina", ok)
	_table(res)
	for q: Car in s.cars: print("     %-12s paradas %d  desgaste máx. %.2f  sanción %.0f%s  atascos %d" % [q.driver_name, s.pit[q].stops, q.wheels.map(func(w: WheelState) -> float: return w.wear).max(), s.penalties[q], " (velocidad)" if s.pit[q].speeding else "", s.ai[q].stuck_count if s.ai.has(q) else 0])
	var riv: Array = s.cars.filter(func(q: Car) -> bool: return q != game.player)
	_ok("todos los rivales han parado de verdad", riv.all(func(q: Car) -> bool: return int(s.pit[q].stops) >= 1 and float(low.get(q, 99.0)) < 1.2))
	_ok("sin sanción por velocidad ni por no parar", riv.all(func(q: Car) -> bool: return float(s.penalties[q]) < 5.0))
	_ok("sin golpes fuertes en boxes (%d)" % hit[0], hit[0] == 0)
	_ok("yo, que no he parado, llevo un minuto de sanción", float(s.penalties[game.player]) >= 60.0)


## Cuánto se gastan los neumáticos en una vuelta, para que las paradas de la resistencia tengan sentido
func _goma() -> void:
	var tr := Track.new()
	add_child(tr)
	await tr.load_track("valdoria")
	var cars := []
	for id in ["hoshiro_kumo", "dunmore_rampart", "hoshiro_sori", "brennard_kestrel", "tarvos_vento", "tarvos_furia"]:
		var c := Car.create(id, {}, cars.is_empty(), id)
		c.wear_k = 40.0
		add_child(c)
		cars.append(c)
	var s := RaceSession.new()
	add_child(s)
	s.start(RaceSession.Mode.RACE, tr, null, cars, cars[0], 3, 2, 3)
	s._give_ai(cars[0], 0.92, 0.5, 1.0, 4)
	await _until(func() -> bool: return cars.all(func(c: Car) -> bool: return s.timers[c].lap >= 2), 200.0)
	for c: Car in cars: print("     %-20s %d vueltas, por vuelta con desgaste 1: %.5f" % [c.driver_name, s.timers[c].lap - 1, c.wheels.map(func(w: WheelState) -> float: return w.wear).max() / 40.0 / (s.timers[c].progress / tr.data.length)])


## La resistencia de Valdoria entera, con su desgaste real: diez vueltas, unos cinco minutos de reloj
func _resistencia() -> void:
	SaveGame.data.garage = [Career.new_car("dunmore_rampart", 0)]
	SaveGame.data.garage[0].uid = 1
	SaveGame.data.current = 1
	Cups.enter("res_valdoria", 2)
	await _build(Cups.config("res_valdoria"), 0.93)
	var s := game.session
	s._plan_stops(game.player, 11, RandomNumberGenerator.new())      # que mi piloto automático también pare
	var res := []
	s.finished.connect(func(r: Array) -> void: res.append_array(r))
	var top := {}
	var ok := await _until(func() -> bool:
		for q: Car in s.cars: top[q] = maxf(top.get(q, 0.0), q.wheels.map(func(w: WheelState) -> float: return w.wear).max())
		return not res.is_empty(), 1900.0)
	_ok("la carrera de diez vueltas termina", ok)
	_table(res)
	for q: Car in s.cars: print("     %-12s %-22s paradas %d  desgaste máx. %.2f  sanción %.0f  atascos %d  daños %.2f" % [q.driver_name, q.spec.display_name(), s.pit[q].stops, top[q], s.penalties[q], s.ai[q].stuck_count, q.total_damage()])
	_ok("todos paran al menos una vez", s.cars.all(func(q: Car) -> bool: return int(s.pit[q].stops) >= 1))
	_ok("el desgaste pesa (máximo %.2f) sin dejar a nadie tirado" % top.values().max(), top.values().max() > 0.45 and res.filter(func(r: Dictionary) -> bool: return r.finished).size() >= 6)
	_ok("anochece durante la carrera (%.1f h)" % game.atmo.hour, game.atmo.hour > 21.0 or game.atmo.hour < 6.0)


## Bandera a cuadros: el doblado acaba su vuelta y se clasifica con las que lleve; quien no llega al 60 % se queda sin clasificar
func _bandera() -> void:
	var tr := Track.new()
	add_child(tr)
	await tr.load_track("kurohane")
	var cars := []
	for id in ["tarvos_lmh", "tarvos_furia", "solenne_porter", "hoshiro_kumo"]:
		var c := Car.create(id, cars.size(), id == "hoshiro_kumo", "Tú" if id == "hoshiro_kumo" else id)
		cars.append(c)
		add_child(c)
	var me: Car = cars[3]
	var s := RaceSession.new()
	add_child(s)
	s.message.connect(func(t: String, _k: String) -> void: print("     [%5.1f] %s" % [s.clock, t]))
	var res := []
	s.finished.connect(func(r: Array) -> void: res.append_array(r))
	s.official = false
	s.start(RaceSession.Mode.RACE, tr, null, cars, me, 4, 3, 7)
	s._give_ai(me, 0.7, 0.4, 1.0, 9)
	var first := [0.0]
	_ok("la carrera termina", await _until(func() -> bool:
		if first[0] == 0.0 and not s.finish_order.is_empty(): first[0] = s.clock
		return not res.is_empty(), 700.0))
	_table(res)
	var mine: Dictionary = res.filter(func(r: Dictionary) -> bool: return r.player)[0]
	_ok("espera a que el doblado acabe su vuelta (%.0f s tras el ganador)" % (s.clock - first[0]), s.finish_order.has(me) and s.clock - first[0] > 5.0)
	_ok("me clasifico con %d vueltas de 4" % mine.laps, mine.finished and mine.laps < 4 and mine.laps >= 3)
	var ok := true
	for i in range(1, res.size()): if res[i].finished: ok = ok and (res[i - 1].laps > res[i].laps or res[i - 1].laps == res[i].laps and res[i - 1].time <= res[i].time)
	_ok("orden por vueltas y luego por tiempo", ok and res[0].laps == 4)
	var pos := res.find(mine) + 1
	_ok("la posición en pista (%d) coincide con la del resultado (%d)" % [s.position_of(me), pos], s.position_of(me) == pos)


## Un rival metido en la calle de boxes sin querer (tras un golpe) y otro mirando al revés contra el muro: los dos vuelven a la carrera
func _perdido() -> void:
	var tr := Track.new()
	add_child(tr)
	await tr.load_track("valdoria")
	var cars := []
	for i in 3:
		var c := Car.create("hoshiro_sori", i, false, str(i))
		cars.append(c)
		add_child(c)
	var s := RaceSession.new()
	add_child(s)
	s.start(RaceSession.Mode.RACE, tr, null, cars, null, 3, 2, 5)
	await _until(func() -> bool: return s.clock > 4.0, 30.0)
	cars[0].place(tr.data.frame(330.0, tr.data.pit_lane_lat(330.0), 0.1).rotated_local(Vector3.UP, 1.5), 0.0)
	cars[1].place(tr.data.frame(700.0, tr.data.sample(tr.data.half_width, 700.0) + 4.0, 0.1).rotated_local(Vector3.UP, PI * 0.8), 0.0)
	var at := s.clock
	for i in 2:
		var ok := await _until(func() -> bool: return wrapf(cars[i].track_s - [330.0, 700.0][i], -2000.0, 2000.0) > 400.0 and absf(cars[i].track_lat) < 9.0 and cars[i].speed > 20.0, 70.0)
		_ok("el coche %d vuelve a correr (%.0f s, s %.0f, lateral %.1f, %.0f km/h)" % [i, s.clock - at, cars[i].track_s, cars[i].track_lat, cars[i].speed * 3.6], ok)


# --- Por equipos, rey de la pista y contra el reloj -----------------------------------------------------------------------
func _equipos() -> void:
	_grid_pack()
	Cups.enter("equipos_valdoria", 1)
	var c := Cups.config("equipos_valdoria")
	c.track = "kurohane"
	c.laps = 1
	await _build(c, 1.0)
	var s := game.session
	var n := [0, 0]
	for q: Car in s.cars: n[s.book.team[q]] += 1
	_ok("cuatro contra cuatro, y yo de naranja", n == [4, 4] and s.book.team[game.player] == 0)
	var p0 := s.book.points(s.order)
	_ok("los puntos siempre suman lo mismo (%s)" % [p0], p0[0] + p0[1] == 36)
	var res := []
	s.finished.connect(func(r: Array) -> void: res.append_array(r))
	var m0 := Career.money()
	_ok("la carrera termina", await _until(func() -> bool: return not res.is_empty(), 420.0))
	_table(res)
	var l: Array = res.filter(func(r: Dictionary) -> bool: return r.finished).map(func(r: Dictionary) -> Car: return r.car)
	var p := s.book.points(l)
	var won := s.book.winner(l) == 0
	print("     naranjas %d, azules %d · %s" % [p[0], p[1], s.reward.lines])
	_ok("cobra por lo que hace el equipo (%d)" % (Career.money() - m0), Cups.best("equipos_valdoria") == (1 if won else 2) and Career.money() - m0 >= Cups.prize(Cups.by_id("equipos_valdoria"), 1 if won else 2))


func _rey() -> void:
	_grid_pack()
	Cups.enter("rey_desierto", 1)
	var c := Cups.config("rey_desierto")
	c.laps = 3
	await _build(c, 1.0)
	var s := game.session
	var res := []
	s.finished.connect(func(r: Array) -> void: res.append_array(r))
	var low := [1.0]
	var back := [false]
	var end := [0.0]
	_ok("la carrera termina", await _until(func() -> bool:
		if s._over_t < 0.0: end[0] = s.clock
		for q: Car in s.cars:
			if q.rule_power < low[0]: low[0] = q.rule_power
			if q != s.book.king and q.rule_power < 0.95: back[0] = true
		return not res.is_empty(), 420.0))
	for r in res: print("     %-14s %-20s %s  cruza la meta el %d" % [r.name, r.get("note", "sin clasificar"), r.finished, s.finish_order.find(r.car) + 1])
	var t := 0.0
	for q: Car in s.cars: t += float(s.book.lead[q])
	_ok("siempre hay un líder y solo uno: %.1f de %.1f s" % [t, end[0]], absf(t - end[0]) < 3.0)
	_ok("al líder le afloja el motor (hasta %.2f) y a quien lo pierde se le recupera poco a poco" % low[0], low[0] < 0.95 and low[0] >= 0.899 and back[0])
	var o: Array = res.filter(func(r: Dictionary) -> bool: return r.finished).map(func(r: Dictionary) -> float: return float(s.book.lead[r.car]))
	_ok("gana quien más tiempo ha ido en cabeza", range(1, o.size()).all(func(i: int) -> bool: return o[i - 1] >= o[i] - 0.06))


## NIVEL: nivel de los rivales; HABIL: lo bien que conduce el coche del jugador; PISTA: circuito
func _reloj() -> void:
	_grid_pack()
	var lv := int(OS.get_environment("NIVEL")) if OS.get_environment("NIVEL") != "" else 1
	Cups.enter("reloj_kurohane", lv)
	var c := Cups.config("reloj_kurohane")
	if OS.get_environment("PISTA") != "": c.track = OS.get_environment("PISTA")
	if OS.get_environment("VUELTAS") != "": c.laps = int(OS.get_environment("VUELTAS"))
	await _build(c, float(OS.get_environment("HABIL")) if OS.get_environment("HABIL") != "" else 0.9)
	var s := game.session
	print("     sectores ideales %s (vuelta %.1f) · margen %.2f, %.2f, %.2f…" % [s.book.ref.map(func(x: float) -> String: return "%.1f" % x), s.ref_lap, s.book.margin(0), s.book.margin(1), s.book.margin(2)])
	if OS.get_environment("LARGO") != "": s.book.bank[game.player] += 9999.0      # para medir a los rivales, el jugador no cae nunca
	_ok("los tres sectores suman la vuelta", absf(s.book.ref[0] + s.book.ref[1] + s.book.ref[2] - s.ref_lap) < 0.01)
	var res := []
	var fell := []
	s.finished.connect(func(r: Array) -> void: res.append_array(r))
	var out := {}
	_ok("la carrera termina", await _until(func() -> bool:
		for q: Car in s.gone:
			if not out.has(q):
				out[q] = s.clock
				fell.append(float(s.book.bank[q]))
		return not res.is_empty(), 1500.0))
	for r in res: print("     %-14s %-10s sectores %d  fuera al segundo %.0f" % [r.name, r.note, s.book.done[r.car], out.get(r.car, 0.0)])
	var top: int = res.filter(func(r: Dictionary) -> bool: return OS.get_environment("LARGO") == "" or r.car != game.player).map(func(r: Dictionary) -> int: return s.book.done[r.car]).max()
	_ok("dura lo anunciado: el mejor completa %d sectores de unos %d" % [top, s.book.span], top >= s.book.span - 3 and top <= s.book.span + 5)
	_ok("se va cada uno cuando se le acaba el tiempo", fell.size() >= 1 and fell.all(func(x: float) -> bool: return x <= 0.0))
	var t := res.filter(func(r: Dictionary) -> bool: return out.has(r.car)).map(func(r: Dictionary) -> float: return out[r.car])
	_ok("gana el que más aguanta", range(1, t.size()).all(func(i: int) -> bool: return t[i - 1] >= t[i]))
	_ok("se cobra el premio de ese puesto", s.reward.size() > 0)


## Carrera rápida con cada regla, tal y como la monta el menú
func _rapida() -> void:
	_grid_pack()
	for r in [Cups.CHASE, Cups.TEAM, Cups.CLOCK]:
		var c := Game.default_config()
		c.merge({"mode": RaceSession.Mode.RACE, "track": "kurohane", "rule": r, "rivals": 3, "laps": 1, "grid": 2, "kind": 0, "seed": 9}, true)
		await _build(c, 0.9)
		var s := game.session
		var res := []
		s.finished.connect(func(q: Array) -> void: res.append_array(q))
		if r == Cups.CHASE:
			var h: Array = s.cars.map(func(q: Car) -> float: return float(s.hold.get(q, 0.0)))
			_ok("persecución rápida: salen escalonados %s" % [h.map(func(x: float) -> String: return "%.1f" % x)], s.cars[-1] == game.player and h[-1] > 1.5)
		_ok("regla %d: termina y paga" % r, await _until(func() -> bool: return not res.is_empty(), 400.0) and int(s.reward.total) > 0)
		print("     ", s.reward.lines)
		game.queue_free()
		game = null
		for i in 4: await get_tree().process_frame
