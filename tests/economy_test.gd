extends Node
## Economía y progresión sin gráficos: compras, taller, premios, licencias, medallas, logros, desafíos, migración y parrillas.
var fails := 0


func _ok(t: String, v: bool) -> void:
	print("%s %s" % ["OK  " if v else "MAL ", t])
	if not v: fails += 1


func _info(pos: int, extra := {}) -> Dictionary:
	var sp := VehicleSpec.load_id("solenne_pico")
	var d := {"laps": 3, "cars": 8, "difficulty": 1, "class": "D", "gap": 0.0, "wet": false, "night": false, "spec": sp, "start": 4, "damage_on": true,
		"position": pos, "finished": true, "penalty": 0.0, "best": 160.0, "fastest": false, "hits": 0, "pit": 0}
	d.merge(extra, true)
	return d


func _ready() -> void:
	if Array(OS.get_cmdline_user_args()).any(func(q: String) -> bool: return q.begins_with("parrillas=")):
		_grids()
		print("RESULTADO PARRILLAS: ", "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails)
		get_tree().quit(1 if fails else 0)
		return
	_shop()
	_workshop()
	_custom()
	_prizes()
	_trial_laps()
	_progress()
	_saves()
	_fuzz()
	print("RESULTADO ECONOMÍA: ", "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails)
	get_tree().quit(1 if fails else 0)


func _shop() -> void:
	SaveGame.new_game()
	_ok("partida nueva: %s, sin coches y %d plazas" % [Career.fmt(Career.money()), int(SaveGame.data.slots)], Career.money() == 25000 and Career.garage().is_empty())
	_ok("no se puede comprar lo que no se puede pagar (%s)" % Career.cannot_buy("tarvos_seren_gt"), Career.buy("tarvos_seren_gt", 0) == 0 and Career.money() == 25000)
	var u := Career.buy("solenne_pico", 5)
	_ok("compra del Pico: quedan %s" % Career.fmt(Career.money()), u > 0 and Career.money() == 25000 - 9500 and int(Career.current().uid) == u)
	var m := Career.money()
	_ok("el comprado no se puede malvender para quedarse sin nada", Career.sell_value(Career.car(u)) < 9500 * 0.7)
	SaveGame.new_game()
	u = Career.buy("baiyan_dou", 0)      # el más barato del catálogo: con lo que dan por él no llega para ningún otro
	SaveGame.data.money = 0
	_ok("no deja vender el único coche si no llega para otro (%s)" % Career.cannot_sell(Career.car(u)), not Career.sell(u) and Career.garage().size() == 1)
	SaveGame.new_game()
	u = Career.buy("solenne_pico", 5)
	SaveGame.data.money = 400000
	var metal := Career.buy("solenne_pico", 0)
	_ok("dos coches iguales son dos coches con su propio estado, y el metalizado se paga (%s)" % Career.fmt(Career.car(metal).paid), metal != u and Career.car(metal).paid == 9500 + Career.paint_surcharge(0) and Career.paint_surcharge(0) > 0)
	Career.buy("hoshiro_sori", 5)
	_ok("garaje lleno: no deja comprar el cuarto", Career.buy("brennard_lark", 5) == 0 and Career.garage().size() == 3)
	var sp := Career.slot_price()
	m = Career.money()
	_ok("ampliar garaje cuesta %s y la siguiente plaza %s" % [Career.fmt(sp), Career.fmt(Career.slot_price())], Career.buy_slot() and Career.money() == m - sp and Career.slot_price() > sp and Career.buy("brennard_lark", 5) > 0)
	m = Career.money()
	var v := Career.sell_value(Career.car(metal))
	_ok("vender suma %s y quita solo ese coche" % Career.fmt(v), Career.sell(metal) and Career.money() == m + v and Career.garage().size() == 3 and not Career.car(u).is_empty())
	m = Career.money()
	var pp := Career.paint_price(1)
	_ok("pintar cuesta %s; repetir el mismo color no cobra" % Career.fmt(pp), _repaint(u, 1) and Career.money() == m - pp and not _repaint(u, 1) and Career.money() == m - pp)


func _workshop() -> void:
	SaveGame.new_game()
	SaveGame.data.money = 60000
	var u := Career.buy("hoshiro_kanna", 5)
	var c := Career.car(u)
	c.dmg = {"engine": 0.4, "gearbox": 0.2, "aero": 0.5, "suspension": -0.3, "wheels": [0.0, 0.5, 0.0, 0.0]}
	var stock: String = c.compound
	var car := Car.create(c.id, 0, false, "", Career.tune_of(c))
	_ok("el coche sale a pista con sus daños (%.2f, rueda %.2f)" % [car.total_damage(), car.wheels[1].damage], is_equal_approx(car.damage.engine, 0.4) and is_equal_approx(car.wheels[1].damage, 0.5))
	car.wheels[0].wear = 0.31
	car.damage.gearbox = 0.35
	Career.store_condition(u, car, 12.5)
	_ok("y vuelve con lo que ha sufrido: cambio %.2f, desgaste %.2f, %.1f km" % [c.dmg.gearbox, c.sets[c.compound][0], c.km], is_equal_approx(c.dmg.gearbox, 0.35) and is_equal_approx(c.sets[c.compound][0], 0.31) and is_equal_approx(c.km, 12.5))
	car.free()
	var parts := 0
	for p in ["engine", "gearbox", "aero", "suspension", "wheels"]: parts += Career.part_cost(c, p)
	var m := Career.money()
	_ok("reparar todo cuesta %s, la suma de las piezas" % Career.fmt(parts), parts == Career.repair_cost(c) and parts > 1000)
	var e := Career.part_cost(c, "engine")
	_ok("reparar solo el motor", Career.repair(u, "engine") and Career.money() == m - e and c.dmg.engine == 0.0 and c.dmg.aero == 0.5)
	SaveGame.data.money = 10
	_ok("sin dinero no se repara", not Career.repair(u) and c.dmg.aero == 0.5 and Career.money() == 10)
	SaveGame.data.money = 60000
	_ok("reparación completa", Career.repair(u) and Career.damage_level(c) == 0.0 and not Career.repair(u))
	var td := TrackData.load_id("valdoria")
	var i0 := Perf.index(Career.spec_of(c), td)
	_ok("comprar semislick los monta y sube el índice (%d → %d)" % [i0, _buy_index(u, td)], Perf.index(Career.spec_of(c), td) > i0 + 40)
	_ok("los de serie siguen ahí, gastados como estaban", Career.fit_tyres(u, stock) and is_equal_approx(Career.wear_of(c, stock), 0.31) and not Career.fit_tyres(u, "Slick"))
	Career.set_setup(u, 1, {"final": 10, "ride": -15, "arb_f": 3})
	var a := VehicleSpec.load_id(c.id)
	var b := Career.spec_of(c)
	_ok("el reglaje guardado cambia el coche (final %.2f → %.2f, altura %.3f → %.3f)" % [a.final_drive, b.final_drive, a.cg_height, b.cg_height], b.final_drive > a.final_drive * 1.09 and b.cg_height < a.cg_height and b.arb_front > a.arb_front)
	Career.set_setup(u, -1)
	_ok("volver a los reglajes de serie", is_equal_approx(Career.spec_of(c).final_drive, a.final_drive) and c.setups[1].size() == 3)


## Personalización y mejoras: se cobran, se guardan y cambian cómo corre el coche
func _custom() -> void:
	SaveGame.new_game()
	SaveGame.data.money = 900000
	var u := Career.buy("hoshiro_sori", 5)
	var c := Career.car(u)
	var td := TrackData.load_id("valdoria")
	var l := Look.of_car(c)
	l.merge({"hsv": [0.55, 0.8, 0.6], "finish": 2, "pattern": 1, "c2": 1, "number": 27, "rim": "r_malla", "wing": 4, "split": 2, "diff": 1, "tint": 2, "neon": 12, "plate": "VERTICE"}, true)
	var n := Career.look_cost(u, l)
	var m := Career.money()
	var a := Career.spec_of(c)
	_ok("personalizar cuesta %s y se cobra una sola vez" % Career.fmt(n), n > 5000 and Career.apply_look(u, l) and Career.money() == m - n and Career.look_cost(u, l) == 0)
	var b := Career.spec_of(c)
	_ok("alerón, difusor y frontal pegan el coche al suelo (carga %.2f → %.2f, resistencia %.3f → %.3f)" % [a.cla_front + a.cla_rear, b.cla_front + b.cla_rear, a.cda, b.cda], b.cla_rear > a.cla_rear + 0.3 and b.cla_front > a.cla_front + 0.1 and b.cda > a.cda + 0.03)
	SaveGame.load_game()
	c = Career.car(u)
	var same := true
	var r := Look.of_car(c)
	for k in l: if str(r[k]) != str(l[k]): same = false
	_ok("el aspecto sigue igual al volver a cargar la partida", same)
	m = Career.money()
	var z := Look.of_car(c)
	z.merge({"wing": 0, "split": 0, "diff": 0, "pattern": 0, "number": -1, "rim": ""}, true)
	_ok("quitar piezas es gratis y devuelve la aerodinámica de serie", Career.apply_look(u, z) and Career.money() == m and is_equal_approx(Career.spec_of(c).cda, a.cda))
	for q in VehicleSpec.UPGRADES:
		var k: String = q[0]
		var top: int = q[2].size()
		var s0 := Career.spec_of(c)
		var l0 := Perf.lap(s0, td)
		var last := l0
		var line := "%.1f" % l0
		var up_ok := true
		for i in range(1, top + 1):
			var p := Career.upgrade_price(c, k)
			m = Career.money()
			if not Career.set_upgrade(u, k, i) or Career.money() != m - p or p < 300: up_ok = false
			var t := Perf.lap(Career.spec_of(c), td)
			line += " → %.1f" % t
			if t > last + 0.02: up_ok = false
			last = t
		var s1 := Career.spec_of(c)
		var phys: bool = {"engine": s1.peak_power().x > s0.peak_power().x * 1.2, "turbo": s1.peak_torque().x > s0.peak_torque().x * 1.3 and s1.turbo_lag > 0.0, "gear": s1.shift_time < s0.shift_time * 0.5, "weight": s1.mass < s0.mass * 0.9, "forged": s1.forge > s0.forge * 1.3, "nitro": s1.nos_cv >= 100.0 and s0.nos_cv == 0.0, "ecu": Perf.tuned(c.id, {"up": {"ecu": 1}, "map": {"s": 3}}).peak_power().x > s0.peak_power().x * 1.03,
			"brakes": s1.brake_torque > s0.brake_torque * 1.3 and s1.brake_cool > 1.5, "susp": s1.cg_height < s0.cg_height and s1.freq_front > s0.freq_front, "lsd": s1.diff_power > s0.diff_power, "width": s1.grip_front > s0.grip_front}[k]
		_ok("mejora «%s»: vuelta calculada %s s" % [q[1], line], up_ok and phys)
		m = Career.money()
		Career.set_upgrade(u, k, 0)
		_ok("  se puede quitar y el coche vuelve a ser el de antes", Career.money() == m and is_equal_approx(Perf.lap(Career.spec_of(c), td), l0))
	SaveGame.data.money = 100
	_ok("sin dinero no se monta nada", not Career.set_upgrade(u, "engine", 1) and Career.upgrade_level(c, "engine") == 0 and Career.money() == 100)


func _buy_index(u: int, td: TrackData) -> int:
	Career.buy_tyres(u, "Semislick")
	return Perf.index(Career.spec_of(Career.car(u)), td)


func _prizes() -> void:
	SaveGame.new_game()
	var u := Career.buy("solenne_pico", 5)
	var last := 1 << 30
	var down := true
	for p in range(1, 13):
		var x := Career.prize(_info(p, {"cars": 12}), p)
		if x >= last: down = false
		last = x
	_ok("a peor puesto, menos premio (1º %s, 12º %s)" % [Career.fmt(Career.prize(_info(1), 1)), Career.fmt(last)], down and last > 0)
	_ok("más dificultad, más vueltas y más rivales pagan más", Career.prize(_info(1, {"difficulty": 3}), 1) > Career.prize(_info(1), 1) and Career.prize(_info(1, {"laps": 6}), 1) == 2 * Career.prize(_info(1), 1) and Career.prize(_info(1, {"cars": 3}), 1) < Career.prize(_info(1), 1))
	_ok("contra coches mucho más lentos se cobra menos", Career.prize(_info(1, {"gap": -150.0}), 1) < Career.prize(_info(1), 1) * 0.5)
	SaveGame.data.challenges = []
	var m := Career.money()
	var r := Career.race_done(_info(1, {"fastest": true, "pit": 700}), u)
	var sum := 0
	for l in r.lines + r.done: sum += int(l[1])
	for l in r.lines + r.done: print("       %-58s %s" % [l[0], Career.fmt(l[1])])
	_ok("la liquidación cuadra con el saldo: %s" % Career.fmt(r.total), sum == r.total and Career.money() == m + r.total)
	_ok("suma carrera, victoria, podio y experiencia (%d)" % r.xp, int(SaveGame.data.stats.races) == 1 and int(SaveGame.data.stats.wins) == 1 and int(SaveGame.data.stats.podiums) == 1 and int(SaveGame.data.xp) == r.xp and int(Career.car(u).wins) == 1)
	m = Career.money()
	r = Career.race_done(_info(8, {"finished": false, "hits": 4}), u)
	_ok("abandonar no paga nada", r.total == 0 and Career.money() == m and int(SaveGame.data.stats.wins) == 1)
	SaveGame.data.money = 100
	r = Career.race_done(_info(8, {"finished": false, "pit": 900}), u)
	_ok("una parada cara nunca deja el saldo en negativo", Career.money() == 0)


func _trial_laps() -> void:
	SaveGame.new_game()
	SaveGame.data.challenges = []
	var sp := VehicleSpec.load_id("brennard_lark")
	Career.buy("brennard_lark", 5)
	var m0 := Career.money()
	var ref := 140.0
	var best := 0.0
	var paid := 0
	for t in [200.0, 189.0, 180.0, 181.0, 170.0, 165.0, 164.9, 160.0, 158.0]:      # cada mejora paga solo la diferencia
		var g: int = Career.lap_value(t, ref, "C") - (Career.lap_value(best, ref, "C") if best > 0.0 else 0) if best <= 0.0 or t < best else 0
		paid += maxi(0, g)
		Career.lap_done("x|y|seco", t, best, ref, sp)
		best = t if best <= 0.0 else minf(best, t)
	_ok("mejorar poco a poco paga lo mismo que de golpe (%s)" % Career.fmt(paid), paid == Career.lap_value(158.0, ref, "C"))
	_ok("medalla según la referencia: %s" % Career.MEDALS[int(SaveGame.data.medals["x|y|seco"]) - 1][0], int(SaveGame.data.medals["x|y|seco"]) == Career.medal_for(158.0, ref) and Career.medal_for(ref * 1.08, ref) == 3 and Career.medal_for(ref * 1.5, ref) == 0)
	var m := Career.money()
	SaveGame.data.challenges = [{"type": "wet", "goal": 1, "arg": "", "have": 0, "prize": 1}, {"type": "night", "goal": 1, "arg": "", "have": 0, "prize": 1}, {"type": "long", "goal": 1, "arg": "", "have": 0, "prize": 1}]
	for i in 20: Career.lap_done("x|y|seco", 158.0, 158.0, ref, sp)
	_ok("repetir el mismo tiempo no da dinero", Career.money() == m and m > m0)


func _progress() -> void:
	SaveGame.new_game()
	var u := Career.buy("solenne_pico", 5)
	_ok("licencias de inicio D y C; la B pide nivel (%s)" % Career.cannot_licence("B"), Career.has_licence("C") and not Career.has_licence("B") and not Career.buy_licence("B"))
	_ok("no se salta el orden (%s)" % Career.cannot_licence("S"), not Career.buy_licence("S"))
	SaveGame.data.xp = Career.xp_for(3)
	_ok("al nivel 3 se puede comprar la B", Career.level() == 3 and Career.buy_licence("B") and Career.has_licence("B") and Career.money() == 15500 - 4000)
	var a := SaveGame.data.achievements.size() as int
	SaveGame.data.stats.races = 1
	var first := Career.check_achievements()
	_ok("logro una sola vez: %s" % [first], first.size() == 1 and Career.check_achievements().is_empty() and SaveGame.data.achievements.size() == a + 1)
	Career.fill_challenges()
	var l: Array = SaveGame.data.challenges
	_ok("tres desafíos distintos", l.size() == 3 and l[0].type != l[1].type and l[1].type != l[2].type and l[0].type != l[2].type)
	var bad := 0
	var seen := {}
	for i in 240:
		for c in l:
			seen[c.type] = true
			if Career.challenge_text(c) == "" or "%" in Career.challenge_text(c) or int(c.prize) < 500: bad += 1
			if c.type == "drive" and c.arg != "FWD" or c.type == "win_class" and c.arg != "D" or c.type == "brand" and c.arg != "Solenne": bad += 1
		SaveGame.data.money = 5000
		Career.swap_challenge(i % 3)
	_ok("todos los desafíos tienen texto y se pueden hacer con tus coches (%d tipos vistos)" % seen.size(), bad == 0 and seen.size() == Career.CHALLENGES.size())
	# cada tipo de desafío se completa con el suceso que le corresponde
	var win := _info(1, {"laps": 8, "fastest": true, "wet": true, "night": true, "difficulty": 2, "start": 8})
	for q in Career.CHALLENGES:
		var c := {"type": q[0], "goal": q[1], "arg": {"win_class": "D", "drive": "FWD", "brand": "Solenne"}.get(q[0], ""), "have": 0.0, "prize": 1000}
		SaveGame.data.challenges = [c]
		for i in 40:
			if not c in SaveGame.data.challenges: break
			Career._challenge_event("race", win)
			Career._challenge_event("lap", {"record": true, "medal": 2, "spec": win.spec})
			Career._challenge_event("km", {"km": 5.0, "spec": win.spec})
		if c in SaveGame.data.challenges: _ok("desafío imposible: " + q[0], false)
	_ok("los %d tipos de desafío se pueden completar" % Career.CHALLENGES.size(), true)
	# ritmo: carreras de 3 vueltas a nivel intermedio acabando segundo
	SaveGame.new_game()
	u = Career.buy("solenne_pico", 5)
	var n := 0
	var marks := []
	var goals := [["Sori 24", 27500], ["Kanna", 32000], ["Kessin 540 S", 79000], ["Seren GT", 214000]]
	while goals.size() and n < 400:
		n += 1
		var k: String = "D" if n < 12 else ("C" if n < 25 else ("B" if n < 45 else "A"))
		Career.race_done(_info(2, {"class": k}), u)
		SaveGame.data.money = Career.money() - 250      # reparaciones y neumáticos
		if Career.money() >= goals[0][1]: marks.append("%s: %d carreras" % [goals.pop_front()[0], n])
	print("       ritmo sin gastar en otra cosa: ", ", ".join(marks), " · nivel ", Career.level())
	_ok("el coche siguiente llega pronto y el Seren GT cuesta trabajo", marks.size() == 4 and n > 25 and n < 200)


func _saves() -> void:
	var f := FileAccess.open(SaveGame.PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "id": "abc", "updated": 1, "vehicle": "tarvos_seren_gt", "paint": {"tarvos_seren_gt": 4}, "records": {"valdoria|tarvos_seren_gt|seco": {"time": 121.5, "sectors": [40, 41, 40.5], "ghost": []}}, "stats": {"km": 250.0, "races": 9, "wins": 3, "podiums": 5, "laps": 40, "time": 5000.0}}))
	f.close()
	SaveGame.load_game()
	var c := Career.current()
	_ok("una partida de la 0.3 conserva coche, pintura, récord y estadísticas", c.id == "tarvos_seren_gt" and int(c.paint) == 4 and SaveGame.get_record("valdoria", "tarvos_seren_gt", false).time == 121.5 and int(SaveGame.data.stats.wins) == 3 and SaveGame.data.id == "abc")
	_ok("con dinero de inicio y licencia para su Seren GT", Career.money() == 25000 and Career.has_licence("S") and SaveGame.data.stats.has("earned"))
	SaveGame.save_game()
	SaveGame.load_game()
	_ok("guardar y volver a cargar no cambia nada", Career.garage().size() == 1 and int(Career.current().paint) == 4 and Career.money() == 25000 and int(SaveGame.data.version) == 2)
	SaveGame.data.garage.append({"uid": 7, "id": "no_existe"})
	SaveGame.data.garage.append({"uid": 8, "id": "hoshiro_sori"})
	SaveGame.data.current = 7
	SaveGame.data.stats = "roto"
	var s := JSON.stringify(SaveGame.data)
	f = FileAccess.open(SaveGame.PATH, FileAccess.WRITE)
	f.store_string(s)
	f.close()
	SaveGame.load_game()
	_ok("datos sueltos dañados: se descarta lo que no existe y se completa lo que falta", Career.garage().size() == 2 and Career.car(8).has("setups") and not Career.current().is_empty() and int(SaveGame.data.stats.races) == 0 and int(SaveGame.data.next_uid) > 8)


## Miles de operaciones al azar: ni saldo negativo, ni garaje desbordado, ni coche en uso inexistente
func _fuzz() -> void:
	SaveGame.new_game()
	SaveGame.set_block_signals(true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var ids := VehicleSpec.list_ids()
	var bad := ""
	for i in 1500:
		var g := Career.garage()
		var u: int = int(g[rng.randi() % g.size()].uid) if g.size() else 0
		match rng.randi() % 14:
			0: Career.buy(ids[rng.randi() % ids.size()], rng.randi() % 16)
			1: Career.sell(u)
			2: Career.repair(u, ["all", "engine", "wheels", "aero"][rng.randi() % 4])
			3: Career.buy_tyres(u, Career.TYRE_PRICE.keys()[rng.randi() % 8])
			4: _repaint(u, rng.randi() % 16)
			5: Career.buy_slot()
			6: Career.buy_licence(Career.CLASSES[rng.randi() % 6])
			7: Career.swap_challenge(rng.randi() % 3)
			8:
				if u: Career.car(u).dmg.engine = rng.randf()
			9: Career.set_upgrade(u, VehicleSpec.UPGRADES[rng.randi() % VehicleSpec.UPGRADES.size()][0], rng.randi() % 4)
			10:
				if u:
					var l := Look.random(rng)
					l.merge({"wing": rng.randi() % 5, "split": rng.randi() % 3, "skirt": rng.randi() % 2, "rim": Look.RIMS[rng.randi() % Look.RIMS.size()][0]}, true)
					Career.apply_look(u, l)
			_:
				if u: Career.race_done(_info(rng.randi_range(1, 8), {"pit": rng.randi() % 3000, "class": Career.CLASSES[rng.randi() % 6]}), u)
		if Career.money() < 0: bad = "saldo negativo"
		if Career.garage().size() > int(SaveGame.data.slots): bad = "garaje desbordado"
		if g.size() and Career.current().is_empty(): bad = "coche en uso inexistente"
		if Career.garage().is_empty() and Career.money() < Career.cheapest(): bad = "sin coche ni dinero"
		var uids := {}
		for c in Career.garage(): uids[int(c.uid)] = true
		if uids.size() != Career.garage().size(): bad = "identificadores repetidos"
		if bad != "": break
	SaveGame.set_block_signals(false)
	_ok("1.500 operaciones al azar sin estados imposibles %s" % bad, bad == "")


func _grids() -> void:
	var td := TrackData.load_id("valdoria").coarse()
	var rng := RandomNumberGenerator.new()
	for w in [0.0, 1.0]:
		var worst := 0.0
		var few := 99
		var t0 := Time.get_ticks_msec()
		var ids := VehicleSpec.list_ids()
		var part := -1      # «parrillas=0..3»: solo una cuarta parte del catálogo, para repartir la prueba entre procesos
		for q in OS.get_cmdline_user_args(): if q.begins_with("parrillas="): part = int(q.trim_prefix("parrillas="))
		var count := 0
		for k in ids.size():
			if part >= 0 and k % 4 != part: continue
			var id := ids[k]
			count += 1
			rng.seed = 5
			var sp := VehicleSpec.load_id(id)
			var mine := Perf.lap(sp, td, w)
			var g := GridBuilder.pick(sp, 11, GridBuilder.Kind.BALANCED, w, td, rng)
			var models := {}
			for r in g:
				models[r.id] = r.tune.compound
				worst = maxf(worst, absf(float(r.lap) - mine))
			if not sp.category in ["Prototipo", "Monoplaza"]: few = mini(few, models.size())      # el prototipo solo tiene rivales de su mismo modelo
			if "ver" in OS.get_cmdline_user_args() or models.size() < 4: print("       %-18s %.1f s · %d modelos: %s" % [id, mine, models.size(), ", ".join(models.keys().map(func(k: String) -> String: return "%s (%s)" % [k.split("_")[1], models[k]]))])
			_ok("  11 rivales", g.size() == 11) if g.size() != 11 else null
		_ok("parrillas equilibradas en %s: diferencia máxima %.2f s por vuelta, mínimo %d modelos (%d ms por parrilla)" % ["mojado" if w else "seco", worst, few, (Time.get_ticks_msec() - t0) / count], worst <= 0.9 and few >= (2 if w else 3))
	var me := VehicleSpec.load_id("hoshiro_sori")
	_ok("copa monomarca", GridBuilder.pick(me, 5, GridBuilder.Kind.ONE_MAKE, 0.0, td, rng).all(func(r: Dictionary) -> bool: return r.id == "hoshiro_sori"))
	var op := GridBuilder.pick(me, 11, GridBuilder.Kind.OPEN, 0.0, td, rng)
	_ok("sin equilibrar: coches de serie de prestaciones cercanas", op.all(func(r: Dictionary) -> bool: return not r.tune.has("bop")))


## Pintar con un color de fábrica a través de la personalización; falso si no hay nada que cambiar
func _repaint(u: int, i: int) -> bool:
	var l := Look.of_car(Career.car(u))
	if l.paint == i: return false
	l.paint = i
	return Career.apply_look(u, l)
