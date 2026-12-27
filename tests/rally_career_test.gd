extends Node
## Carrera de rally y patrocinios sin conducir: reglas, dinero, puntos y dureza de los rivales. «liga=N» simula temporadas enteras de ese nivel.
var fails := 0


func _ok(t: String, v: bool) -> void:
	if not v: fails += 1
	print("OK   " if v else "MAL  ", t)


func _ready() -> void:
	seed(11)
	Cloud.leave()
	Cloud.url = "http://127.0.0.1:9"
	var a := OS.get_cmdline_user_args()
	var liga := -1
	for x in a: if x.begins_with("liga="): liga = int(x.substr(5))
	if liga >= 0: _league(liga)
	elif "patrocinio" in a: _sponsors()
	else: _rules()
	print("RESULTADO: ", "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails)
	get_tree().quit(1 if fails else 0)


func _new(money: int) -> void:
	SaveGame.data = SaveGame._defaults()
	SaveGame.data.money = money
	SaveGame.data.slots = 9


func _car(id: String, up := 0) -> int:
	var m := Career.money()
	SaveGame.data.money = 90000000
	var uid := Career.buy(id, 1)
	RallyKit.fit(uid, "kit", 1)
	RallyKit.fit(uid, "susp", 2)
	RallyKit.fit(uid, "guard", 1)
	for t in ["Tierra blanda", "Rally asfalto", "Nieve con clavos"]: Career.buy_tyres(uid, t)
	for k in RallyKit.UP_LEVELS[up]: Career.set_upgrade(uid, k, int(RallyKit.UP_LEVELS[up][k]))
	SaveGame.data.money = m
	return uid


func _base(s: Dictionary, st: Dictionary, uid: int) -> float:
	var sd := StageData.load_stage(String(st.id))
	sd.wet = 0.0 if sd.surface == "nieve" else [0.0, 0.0, 0.55, 1.0, 0.0, 0.3][int(st.weather)]
	var c := Career.car(uid)
	var sp := VehicleSpec.load_id(c.id)
	var t := Career.tune_of(c, true)
	t.compound = RallyKit.tyre_for(sd)
	sp.apply_tune(t)
	return Perf.stage(sp, sd)[-1]


func _rules() -> void:
	_new(5000)
	_ok("sin coche no hay licencia", Rally.cannot_licence(0) == "Primero compra un coche" and not Rally.buy_licence(0))
	var uid := _car("hoshiro_kanna")
	_ok("sin dinero tampoco", not Rally.buy_licence(0) and Rally.licence() == 0 and Career.money() == 5000)
	SaveGame.data.money = 60000
	_ok("la segunda no se puede comprar antes", Rally.cannot_licence(1) != "" and not Rally.buy_licence(1))
	_ok("licencia pagada una sola vez", Rally.buy_licence(0) and Career.money() == 48000 and not Rally.buy_licence(0) and Career.money() == 48000)
	_ok("la nacional pide un podio antes", Rally.cannot_licence(1).begins_with("Acaba entre los 3"))
	_ok("no hay temporada de un nivel sin licencia", not Rally.new_season(1, 1) and Rally.season().is_empty())
	_ok("temporada", Rally.new_season(0, 1))
	_ok("el calendario no cambia al mirarlo", var_to_str(Rally.calendar(Rally.season())) == var_to_str(Rally.calendar(Rally.season())))
	var bad := []
	for l in 3:
		for sd in 40:
			var cal := Rally.calendar({"level": l, "seed": sd * 97 + 1})
			for r in cal:
				var ids: Array = r.stages.map(func(x: Dictionary) -> String: return x.id)
				var uniq := {}
				for x in ids: uniq[x] = 1
				if ids.size() != int(Rally.LEVELS[l].stages) or uniq.size() != ids.size(): bad.append(ids)
				for x in ids: if not FileAccess.file_exists("res://data/rally/%s.bin" % String(x).trim_suffix("_r")) and StageData.info(x).is_empty(): bad.append(x)
	_ok("120 calendarios sin tramos repetidos ni inventados", bad.is_empty())
	# Qué coches entran
	var r1 := _car("tarvos_fiocina") if "tarvos_fiocina" in RallyKit.eligible() else 0
	_ok("uno demasiado rápido no entra en la Regional", r1 > 0 and Rally.car_why_not(Career.car(r1), 0).contains("máximo") and Rally.car_why_not(Career.car(r1), 2) == "")
	var sold := 0
	for id in VehicleSpec.list_ids(): if RallyKit.why_not(VehicleSpec.peek(id)) != "": sold += 1
	_ok("no todos los coches sirven: %d sí y %d no, cada uno con su motivo" % [RallyKit.eligible().size(), sold], sold > 60 and RallyKit.eligible().size() > 40)
	var m0 := Career.money()
	_ok("inscripción", Rally.enter(uid) == "" and Career.money() == m0 - 1500 and Rally.enter(uid) != "")
	_ok("no se empieza otra temporada a medias de un rally", not Rally.new_season(0, 2))
	# Abandono y retirados
	var e := Rally.event()
	var tm := Rally.rival_times(Rally.season(), e, 0)
	_ok("los tiempos de los rivales están decididos de antemano", var_to_str(tm) == var_to_str(Rally.rival_times(Rally.season(), e, 0)))
	_ok("parciales crecientes", tm.all(func(r: Dictionary) -> bool: return r.times[0] < r.times[1] and r.times[1] < r.times[2]))
	tm[4].out = true
	var out := Rally.stage_done(-1.0, tm)
	_ok("abandonar un tramo: peor tiempo más dos minutos y sin premio", out.dnf and out.lines.is_empty() and out.pos >= 9)
	_ok("un rival retirado no vuelve", Rally.rival_times(Rally.season(), Rally.event(), 1)[4].out)
	_ok("coche en parque cerrado", not Career.sell(uid) and not RallyKit.fit(uid, "pods", 1) and not Career.set_upgrade(uid, "engine", 1))
	# Asistencia
	var c := Career.car(uid)
	c.dmg.engine = 1.0
	c.dmg.suspension = -0.5
	SaveGame.data.money = 50000
	var j := Rally.service_job("engine")
	var min0 := int(Rally.event().left)
	_ok("la asistencia corta no da para un motor roto entero", j[2] < 1.0 and j[0] == min0)
	_ok("se arregla lo que da tiempo", Rally.service("engine") and absf(float(c.dmg.engine) - (1.0 - j[2])) < 0.001 and int(Rally.event().left) == 0)
	_ok("y sin minutos no se arregla nada más", not Rally.service("suspension") and absf(float(c.dmg.suspension) + 0.5) < 0.001)
	Rally.stage_done(100.0, Rally.rival_times(Rally.season(), Rally.event(), 1), {"clean": true})
	c.dmg.engine = 0.0
	Rally.service("suspension")
	_ok("en la siguiente vuelve a haber tiempo", absf(float(c.dmg.suspension)) < 0.5)
	SaveGame.data.money = 0
	c.dmg.gearbox = 0.3
	_ok("sin dinero no se arregla", not Rally.service("gearbox"))
	var res := Rally.stage_done(100.0, Rally.rival_times(Rally.season(), Rally.event(), 2), {})
	_ok("fin del rally: puesto, puntos y premio", res.over and res.rally_pos >= 1 and Career.money() == res.total and Rally.event().is_empty() and int(Rally.season().round) == 1)
	var o: Array = Rally.season().results[0].table
	_ok("el retirado queda el último y sin puntos", int(o[-1][0]) == 5 and not res.got.has("5"))
	_ok("después ya se puede vender", Career.cannot_sell(Career.car(uid)) == "")
	SaveGame.data.money = 100000
	for k in 2:
		_ok("rally %d" % (k + 2), Rally.enter(uid) == "")
		while not Rally.event().is_empty(): res = Rally.stage_done(90.0, Rally.rival_times(Rally.season(), Rally.event(), int(Rally.event().next)), {"clean": true})
	_ok("temporada cerrada con su puesto", Rally.season_over() and res.season_pos == Rally.table(Rally.season()).find(0) + 1 and Rally.enter(uid) != "")
	_ok("abre la puerta a la nacional", Rally.best(0) <= 3 and Rally.cannot_licence(1) == "")
	SaveGame.save_game()
	var before := var_to_str(SaveGame.data.rally)
	SaveGame.load_game()
	_ok("todo se guarda y se carga igual", var_to_str(SaveGame.data.rally).length() > 200 and Rally.season_over() and Rally.table(Rally.season()) == Rally.table(SaveGame.data.rally.season) and before != "")
	_ok("otra temporada después", Rally.new_season(1 if Rally.buy_licence(1) else 0, 0))


## Temporadas enteras con un ritmo fijo sobre lo que da de sí el coche: puesto medio y dinero que queda
func _league(l: int) -> void:
	var car: String = ["hoshiro_kanna", "norrland_storm", "norrland_storm"][l]
	var up: int = [0, 0, 2][l]
	print(Rally.LEVELS[l].name, " con ", car, " preparado ", up)
	var win_easy := 0.0
	var win_hard := 0.0
	for q in [[1, 0.06], [1, 0.13], [1, 0.22], [0, 0.22], [2, 0.09], [3, 0.06]]:
		_new(5000000)
		var uid := _car(car, up)
		if l == 1:      # el Storm pasa de clase en la Nacional: se busca uno que quepa
			for id in ["kessin_340c", "hoshiro_ronin", "hoshiro_shiden", "arrizu_galerna"]:
				uid = _car(id, 0)
				if Rally.car_why_not(Career.car(uid), 1) == "": break
		Rally.data().licence = 3
		var m0 := Career.money()
		var ps := []
		var rp := []
		var sp := []
		for n in 1 if l == 2 else 2:
			Rally.new_season(l, q[0])
			while not Rally.season_over():
				var no := Rally.enter(uid)
				if no != "":
					print("  no entra: ", no)
					fails += 1
					return
				while not Rally.event().is_empty():
					var k := int(Rally.event().next)
					var t: float = _base(Rally.season(), Rally.event().stages[k], uid) * (1.0 + q[1] + randfn(0.0, 0.012))
					var r := Rally.stage_done(t, Rally.rival_times(Rally.season(), Rally.event(), k), {"clean": randf() < 0.5})
					ps.append(r.pos)
					if r.over: rp.append(r.rally_pos)
					if r.has("season_pos"): sp.append(r.season_pos)
		print("  rivales %-10s ritmo +%2d %%: tramos %.1fº  rallies %s  campeonato %s  ganado %s" % [["fáciles", "normales", "duros", "élite"][q[0]], int(q[1] * 100), ps.reduce(func(x: float, y: float) -> float: return x + y, 0.0) / ps.size(), str(rp), str(sp), Career.fmt((Career.money() - m0) / sp.size())])
		if q[0] == 1 and q[1] < 0.07: win_easy = sp[0]
		if q[0] == 3: win_hard = sp[0]
	_ok("conducir rápido gana con rivales normales", win_easy <= 2.0)
	_ok("los de élite aprietan más", win_hard >= win_easy)


func _sponsors() -> void:
	_new(20000)
	var uid := _car("hoshiro_kanna")
	var u2 := _car("tarvos_seren_gt")
	Sponsors.refresh(true)
	_ok("ofertas para un novato", Sponsors.data().offers.size() == Sponsors.OFFERS and Sponsors.data().offers.all(func(o: Dictionary) -> bool: return int(Sponsors.BRANDS[int(o.brand)][2]) <= 1 or Career.level() >= int(Sponsors.BRANDS[int(o.brand)][2])))
	_ok("no se pone publicidad donde no cabe", Sponsors.free_slots(u2).is_empty() and not Sponsors.sign_deal(0, u2, "hood"))
	var was := var_to_str(Sponsors.data().offers)
	Sponsors.refresh()
	_ok("las ofertas no cambian por mirarlas", var_to_str(Sponsors.data().offers) == was)
	var o: Dictionary = Sponsors.data().offers[0].duplicate()
	o.goal = "podium"
	o.n = 2
	o.total = 3
	Sponsors.data().offers[0] = o
	var t := Sponsors.terms(o, "hood")
	var m := Career.money()
	_ok("firmar paga la prima", Sponsors.sign_deal(0, uid, "hood") and Career.money() == m + t[0] + 2000 and Sponsors.active().size() == 1)      # y el logro del primer contrato
	_ok("el sitio queda ocupado y se ve en el coche", not "hood" in Sponsors.free_slots(uid) and not Sponsors.sign_deal(0, uid, "hood") and int(Look.of_car(Career.car(uid)).ads[0]) == int(o.brand))
	_ok("no se puede vender", Career.cannot_sell(Career.car(uid)) != "" and not Career.sell(uid))
	m = Career.money()
	var l := Sponsors.event_done(uid, {"pos": 2, "cars": 6, "finished": true, "clean": true, "rally": false})
	_ok("cada salida paga", l.size() == 1 and Career.money() == m + t[1])
	m = Career.money()
	_ok("salir con otro coche no paga", Sponsors.event_done(u2, {"pos": 1, "cars": 6, "finished": true, "clean": true, "rally": false}).is_empty() and Career.money() == m)
	l = Sponsors.event_done(uid, {"pos": 1, "cars": 6, "finished": false, "clean": true, "rally": false})
	_ok("sin llegar a la meta no se cobra", l.is_empty() and Career.money() == m and int(Sponsors.active()[0].have) == 1)
	l = Sponsors.event_done(uid, {"pos": 3, "cars": 6, "finished": true, "clean": false, "rally": false})
	_ok("objetivo cumplido y contrato terminado", l.size() == 2 and Career.money() == m + t[1] + t[2] and Sponsors.active().is_empty() and int(Sponsors.data().friend[str(int(o.brand))]) == 1)
	_ok("pasadas unas salidas hay ofertas nuevas", (func() -> bool:
		Sponsors.refresh()
		return var_to_str(Sponsors.data().offers) != was).call())
	Sponsors.sign_deal(0, uid, "hood")
	var a: Dictionary = Sponsors.active()[0]
	m = Career.money()
	var b := int(a.brand)
	_ok("romper cuesta más que la prima", Sponsors.break_cost(a) > int(a.sign) and Sponsors.break_deal(a) and Career.money() == m - Sponsors.break_cost(a) and int(Sponsors.data().friend[str(b)]) <= 0)
	_ok("no se puede firmar y romper para ganar dinero", Career.money() < m)
	SaveGame.data.money = 0
	Sponsors.refresh(true)
	Sponsors.sign_deal(0, uid, "hood")
	SaveGame.data.money = 0
	_ok("sin dinero no se rompe", not Sponsors.break_deal(Sponsors.active()[0]) and Sponsors.active().size() == 1)
	SaveGame.save_game()
	SaveGame.load_game()
	_ok("los contratos se conservan", Sponsors.active().size() == 1 and int(Look.of_car(Career.car(uid)).ads[0]) >= 0)
	# Cuánto suma a la economía: cuatro contratos sin parar frente a lo que da una carrera
	for lv in [1, 8, 20, 40]:
		SaveGame.data.xp = 0
		while Career.level() < lv: SaveGame.data.xp = int(SaveGame.data.xp) + 400
		var sum := 0.0
		for i in 60:
			Sponsors.refresh(true)
			var best := 0.0
			for q in Sponsors.data().offers:
				var x := Sponsors.terms(q, "hood")
				best += float(x[0] + x[1] * int(q.total) + x[2]) / int(q.total)
			sum += best / maxi(1, Sponsors.data().offers.size())
		print("    nivel %d: un capó deja %s por salida; el coche entero, %s" % [lv, Career.fmt(int(sum / 60.0)), Career.fmt(int(sum / 60.0 * 3.0))])
