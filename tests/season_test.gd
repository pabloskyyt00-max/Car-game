extends Node
## Estaciones y retos de la semana.  prueba=tabla | premios | suelo | carrera | reto
var o := {"prueba": "tabla", "nieve": "0.90", "rid": "", "seg": "150"}
var bad := 0


func ok(what: String, v: bool) -> void:
	print(("  bien   " if v else "  FALLO  ") + what)
	if not v: bad += 1


func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if "=" in a: o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	SaveGame.set_block_signals(true)
	SaveGame.data = SaveGame._defaults()
	Settings.set_quality(0)
	await call("_" + String(o.prueba))
	print("RESULTADO ", "TODO CORRECTO" if bad == 0 else "%d FALLOS" % bad)
	get_tree().quit(1 if bad else 0)


## Dos años de semanas: que cada reto se pueda hacer con varios coches, alguno asequible, y que los premios no se repitan
func _tabla() -> void:
	var w0 := Season.week()
	var kinds := {}
	var prizes := {}
	var low := 99
	var dear := 0
	var asks := {}
	for w in range(w0, w0 + 104):
		var l := Weekly.events(w)
		if l.size() != Weekly.COUNT: ok("la semana %d trae %d retos" % [w, l.size()], false)
		var seen := {}
		for e in l:
			kinds[e.kind] = int(kinds.get(e.kind, 0)) + 1
			if seen.has(e.kind + e.name): ok("reto repetido en la semana %d: %s" % [w, e.name], false)
			seen[e.kind + e.name] = true
			if e.ask == "": continue
			asks[e.ask] = true
			var n := 0
			var cheap := 1 << 40
			for id in VehicleSpec.list_ids():
				var s := VehicleSpec.peek(id)
				if not Weekly.fits(e.need, s): continue
				if e.kind == "radar":
					var goal := 0.0
					for r in Weekly._world().radars: if r.name == e.name: goal = float(r.goal[int(e.tier) - 1])
					if float(s.raw.measured.v_max) < goal * 1.05: continue
				n += 1
				cheap = mini(cheap, s.price)
			low = mini(low, n)
			dear = maxi(dear, cheap)
			if n < 3: ok("solo %d coches sirven para %s (%s) en la semana %d" % [n, e.name, e.ask, w], false)
		if prizes.has(Weekly.prize(w)) and w - int(prizes[Weekly.prize(w)]) < 40: ok("el premio de la semana %d se repite pronto" % w, false)
		prizes[Weekly.prize(w)] = w
	ok("104 semanas: %s" % kinds, true)
	ok("cada reto con requisito lo cumplen al menos %d coches; el más barato, como mucho %s" % [low, Career.fmt(dear)], low >= 3 and dear <= 130000)
	ok("%d requisitos distintos y %d premios distintos" % [asks.size(), prizes.size()], asks.size() >= 14 and prizes.size() >= 50)
	print("  premios: ", prizes.keys().slice(0, 12))
	for w in range(w0, w0 + 4):
		print("  semana %d · %s · %s" % [w, Season.NAMES[Season.of_week(w)], VehicleSpec.peek(Weekly.prize(w)).display_name()])
		for e in Weekly.events(w): print("     %-10s %-26s %s%s · %s" % [e.kind, e.name, e.text, " · coche " + e.ask if e.ask != "" else "", Career.fmt(int(e.pay))])
		var art: String = Weekly.prize_look(w).art
		ok("la decoración se lee (%d capas)" % Vinyl.count(art), Vinyl.count(art) == 18 and Vinyl.checked(art) == art)
	ok("cada semana dura siete días y cambia el lunes", Season.week(1798416000.0 - 1.0) + 1 == Season.week(1798416000.0) and Season.left(1798416000.0) == Season.WEEK and Season.of_week(Season.week(1798416000.0)) == Season.WINTER)


## Apuntar, cobrar una vez, los extras, el coche y el cambio de semana
func _premios() -> void:
	Career.garage().append(Career.new_car("kessin_340c", 0))
	Career.garage()[0].uid = 1
	SaveGame.data.current = 1
	var s := Season.of_week(Season.week())
	var l := Weekly.events()
	var car := func(e: Dictionary, good: bool) -> VehicleSpec:
		for id in VehicleSpec.list_ids(): if Weekly.fits(e.need, VehicleSpec.peek(id)) == good: return VehicleSpec.peek(id)
		return null
	Weekly.live = -1
	ok("con un coche prestado no cuenta", Weekly.hit(l[0].kind, l[0].name, 3, car.call(l[0], true)).is_empty())
	Weekly.live = (s + 1) % 4
	ok("en otra estación no cuenta", Weekly.hit(l[0].kind, l[0].name, 3, car.call(l[0], true)).is_empty())
	Weekly.live = s
	ok("con un coche que no vale, tampoco", Weekly.hit(l[0].kind, l[0].name, 3, car.call(l[0], false)).is_empty())
	ok("si no se llega al objetivo, tampoco", Weekly.hit(l[0].kind, l[0].name, int(l[0].tier) - 1, car.call(l[0], true)).is_empty())
	ok("en otro radar, tampoco", Weekly.hit("radar", "No existe", 3, car.call(l[0], true)).is_empty() and Weekly.count() == 0)
	ok("mirar los retos no toca la partida", not SaveGame.data.has("weekly") or SaveGame.data.weekly.is_empty())
	ok("el mapa lo marca", Weekly.about(l[0].kind, l[0].name) == l[0])
	var had := Career.garage().size()
	for i in 6:
		var e: Dictionary = l[i]
		var sp: VehicleSpec = car.call(e, true)
		var m0 := Career.money()
		var got := []
		var times := 1
		if e.kind == "km":
			times = 0
			while not Weekly.done(i) and times < 200:
				got = Weekly.hit("km", "", 0, sp, 0.25)
				times += 1
			ok("25 km en %d apuntes de 250 m" % times, times == 100)
		else:
			for k in int(e.n):
				if k > 0: ok("va por la mitad (%s)" % SeasonPages._progress(e), not Weekly.done(i))
				got = Weekly.hit(e.kind, e.name, 4 if e.kind == "job" else 3, sp)
		var sum := 0
		for q in got: sum += int(q[1])
		ok("%d. %s: %s → el dinero cuadra (+%d)" % [i + 1, e.name, got, sum], Weekly.done(i) and Career.money() - m0 == sum and sum >= int(e.pay))
		ok("no se cobra dos veces", Weekly.hit(e.kind, e.name, 4, sp).is_empty())
	ok("los cuatro primeros dan el extra y los seis, el coche", Weekly.state().four and Weekly.state().six and Career.garage().size() == had + 1)
	var c: Dictionary = Career.garage()[-1]
	ok("el coche es el %s, con su decoración y sin poder revenderse caro" % c.id, c.id == Weekly.prize() and Look.of_car(c).art == Weekly.prize_look().art and Look.of_car(c).paint == Weekly.prize_look().paint and c.has("gift") and Career.sell_value(c) <= VehicleSpec.peek(c.id).price * 0.25)
	var js: Dictionary = JSON.parse_string(JSON.stringify(SaveGame.data))
	SaveGame.data = js
	ok("al volver a abrir la partida sigue todo hecho", Weekly.count() == 6 and Weekly.state().six)
	SaveGame.data.weekly.w = Season.week() - 1
	ok("la semana siguiente empieza de cero", Weekly.count() == 0 and not Weekly.state().six and int(SaveGame.data.stats.weeks) == 1 and int(SaveGame.data.stats.weekly) == 6)


func _world(season: int, weather: int, car := "kessin_340c", tyre := "") -> Roam:
	var g := Roam.new()
	add_child(g)
	var cfg := Roam.default_roam()
	cfg.merge({"vehicle": car, "trial": true, "uid": 0, "start": 0, "seed": 7, "traffic": 0.0, "weather": weather, "hour": 12.0, "hour_speed": 0.0, "season": season, "tune": {"compound": tyre} if tyre != "" else {}}, true)
	await g.build(cfg)
	return g


## Frenada desde 80 y paso por el prado: cada piso y cada neumático, distinto
func _suelo() -> void:
	var g := await _world(Season.WINTER, 0)
	var e: RoadNet.Edge
	for r in g.net.meta.radars: if r.name == "Recta de Levante": e = g.net.edges[int(r.edge)]
	var xf := Transform3D(Basis.looking_at(e.dir(200.0)), RoadNet.level(e, e.side(200.0, float(e.lanes[0]))))
	await g.travel(xf)
	var stop := func(tyre: String, snow: float) -> float:
		g.player.spec.fit_compound(tyre)
		g.set_physics_process(false)
		g.player.place(xf, 80.0 / 3.6)
		g.player.snow_road = snow
		g.player.wetness = 0.0
		for w in g.player.wheels: w.temp = g.player.spec.temp_opt
		g.player.input.throttle = 0.0
		for i in 12: await get_tree().physics_frame
		g.player.input.brake = 1.0
		var a := g.player.global_position
		var v0 := g.player.speed
		for i in 6000:
			await get_tree().physics_frame
			if g.player.speed < 0.5: break
		g.player.input.brake = 0.0
		return a.distance_to(g.player.global_position) * pow(80.0 / 3.6 / v0, 2)
	var d := {}
	for t in ["Deportivo", "Invierno", "Semislick"]: for s in [0.0, 0.90]: d["%s %.2f" % [t, s]] = await stop.call(t, s)
	print("  frenada desde 80: ", d)
	ok("en seco, el deportivo frena antes que el de invierno", d["Deportivo 0.00"] < d["Invierno 0.00"])
	ok("con la calzada nevada cuesta mucho más parar", d["Deportivo 0.90"] > d["Deportivo 0.00"] * 2.3)
	ok("con nieve, los de invierno paran en mucho menos", d["Invierno 0.90"] < d["Deportivo 0.90"] * 0.72)
	ok("y los semislicks son un peligro", d["Semislick 0.90"] > d["Deportivo 0.90"])
	var side := Transform3D(Basis.looking_at(e.dir(900.0)), RoadNet.level(e, e.side(900.0, e.hw + 14.0)))
	g._drop(side)
	for i in 60: await get_tree().physics_frame
	var su: Array = g.player.wheels.map(func(w: WheelState) -> String: return Surfaces.NAMES[w.surface])
	ok("fuera de la carretera se pisa nieve: %s" % [su], su.count("Nieve") == 4)
	ok("cada estación tiene su día: el sol, a mediodía, a %.0f°" % rad_to_deg(asin(Atmosphere.sun_direction(13.2).y)), rad_to_deg(asin(Atmosphere.sun_direction(13.2).y)) < 32.0)
	g.queue_free()
	for i in 4: await get_tree().process_frame
	ok("al salir, el paisaje de los circuitos vuelve a lo suyo", rad_to_deg(asin(Atmosphere.sun_direction(13.2).y)) < 32.0 and Weekly.live == -1)
	var a := Atmosphere.new()
	add_child(a)
	a.setup(0, 13.2)
	ok("y el sol de los circuitos sigue a 67°", absf(rad_to_deg(asin(Atmosphere.sun_direction(13.2).y)) - 67.0) < 1.0 and a.road_snow == 0.0 and not a.snow)


## Una carrera de calle en plena nevada: los rivales llegan, y sin salirse a cada curva
func _carrera() -> void:
	var g := await _world(Season.WINTER, 3)
	g.atmo.road_snow = float(o.nieve)
	var id := String(o.rid) if o.rid != "" else String(StreetData.index()[0].id)
	await g.start_race(id, 1)
	var s := g.session
	s.ai[g.player] = null
	s.ai.erase(g.player)
	StreetSession.FAR = 1e9
	var t := 0.0
	var off := 0.0
	var n := 0
	var top := 0.0
	print("  %s · neumáticos %s" % [StreetData.find(id).name, s.cars.map(func(c: Car) -> String: return c.spec.compound)])
	await get_tree().physics_frame
	while t < float(o.seg):
		for i in 60: await get_tree().physics_frame
		t += 0.5
		g.player.freeze = true
		for c: Car in s.cars:
			if c == g.player: continue
			n += 1
			top = maxf(top, c.speed)
			if absf(c.track_lat) > (s as StreetSession).road.sample((s as StreetSession).road.half_width, c.track_s) + 1.0: off += 1.0
		if s.finish_order.size() >= s.cars.size() - 1: break
	var fin := 0
	for c: Car in s.cars: if c != g.player and s.finish_order.has(c): fin += 1
	ok("con la calzada al %d %% acaban %d de %d rivales en %.0f s (punta %d km/h)" % [roundi(g.atmo.road_snow * 100.0), fin, s.cars.size() - 1, t, roundi(top * 3.6)], fin >= s.cars.size() - 2)
	ok("fuera de la calzada, el %.1f %% del tiempo" % (100.0 * off / maxi(n, 1)), off / maxi(n, 1) < 0.06)


## Un reto de verdad, conduciendo: el radar de la semana
func _reto() -> void:
	var e: Dictionary = Weekly.events()[0]
	var id := ""
	for q in VehicleSpec.list_ids():
		var s := VehicleSpec.peek(q)
		if Weekly.fits(e.need, s) and (id == "" or float(s.raw.measured.v_max) > float(VehicleSpec.peek(id).raw.measured.v_max)): id = q
	var c := Career.new_car(id, 0)
	c.uid = 1
	Career.garage().append(c)
	SaveGame.data.current = 1
	var pages := SeasonPages.new(null)
	var g := Roam.new()
	add_child(g)
	var cfg := Roam.default_roam()
	cfg.merge({"traffic": 0.0, "weather": 0, "hour": 12.0, "hour_speed": 0.0}, true)
	ok("sin tocar nada, sale en la estación de la semana", Season.chosen() == Season.of_week(Season.week()))
	await g.build(cfg)
	var r: Dictionary = g.net.meta.radars.filter(func(x: Dictionary) -> bool: return x.name == e.name)[0]
	var ed: RoadNet.Edge = g.net.edges[int(r.edge)]
	var s := float(r.f) * ed.length
	var said := []
	g.goals.message.connect(func(t: String, _k: String) -> void: said.append(t))
	await g.travel(SeasonPages._on(ed, s - 120.0))
	var goal := float(r.goal[int(e.tier) - 1]) / 3.6
	var m0 := Career.money()
	g.player.place(SeasonPages._on(ed, s - 120.0), goal * 1.06)
	g.pilot = true
	for i in 500:
		g.pilot_input = [0.0, 1.0, 0.0]
		if g.player.speed < goal * 1.04 and i < 120: g.player.linear_velocity = -g.player.global_basis.z * goal * 1.06
		await get_tree().physics_frame
	print("  ", VehicleSpec.peek(id).display_name(), " · ", said)
	ok("el radar cuenta para el reto (%s)" % e.text, Weekly.done(0) and said.any(func(t: String) -> bool: return t.begins_with("Reto de la semana")) and Career.money() - m0 >= int(e.pay))
