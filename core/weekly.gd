class_name Weekly
extends RefCounted
## Retos de la semana del mundo abierto: seis, los mismos para todo el mundo, según la estación que toca. Los que piden un coche concreto
## lo dicen antes; el objetivo se elige mirando qué coches del catálogo llegan a él. Con cuatro hay un extra y con los seis, un coche.
const COUNT := 6
const PAY := {"radar": 3500, "zone": 4000, "drift": 4500, "route": 6000, "race": 8000, "job": 5000, "meet": 5000, "km": 4000}
const XP := 90
const FOUR := 12000
const RACERS := ["Monoplaza", "Monoplaza clásico", "Prototipo", "Prototipo de montaña", "Stock car", "Time attack", "GT3", "GT de carreras", "Turismo de carreras", "Camión de raid", "Rallycross", "Drift", "Buggy", "Hot rod", "Servicio público", "Clásico de preguerra", "Clásico de carreras", "Ligero de circuito", "Track day"]
## Lo que se puede pedir en cada estación: qué, y cómo se dice
const NEEDS := [
	[[{"mass": 1000.0}, "de menos de 1.000 kg"], [{"until": 1989}, "anterior a 1990"], [{"drive": "FWD"}, "de tracción delantera"], [{"most": "C"}, "de clase C o inferior"], [{"cats": ["Kei", "Utilitario", "Compacto deportivo", "Descapotable", "Roadster"]}, "pequeño o descapotable"]],
	[[{"least": "A"}, "de clase A o superior"], [{"drive": "RWD"}, "de tracción trasera"], [{"until": 1975}, "de 1975 o anterior"], [{"cats": ["Muscle car", "Pick-up", "Pick-up deportiva", "Clásico"]}, "clásico, muscle car o pick-up"], [{"least": "B"}, "de clase B o superior"]],
	[[{"cats": ["Familiar", "Familiar deportivo", "Berlina", "Berlina deportiva", "Superberlina", "Monovolumen", "Clásico familiar"]}, "familiar o berlina"], [{"drive": "RWD"}, "de tracción trasera"], [{"from": 1980, "until": 1999}, "de los ochenta o los noventa"], [{"most": "B"}, "de clase B o inferior"], [{"drive": "FWD"}, "de tracción delantera"]],
	[[{"drive": "AWD"}, "de tracción total"], [{"cats": ["Todoterreno", "SUV", "SUV deportivo", "SUV de lujo", "Pick-up", "Pick-up deportiva"]}, "todoterreno, SUV o pick-up"], [{"most": "C"}, "de clase C o inferior"], [{"drive": "FWD"}, "de tracción delantera"], [{"cats": ["Rally", "Homologación", "Todoterreno"]}, "de rally o todoterreno"]],
]
static var live := -1            ## estación en la que se conduce ahora con un coche propio; -1 si no cuenta
static var _meta := {}
static var _made := {}


static func _world() -> Dictionary:
	if _meta.is_empty():
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/aldamar.json"))
		for k in ["radars", "zones", "drifts", "routes"]: _meta[k] = d[k].map(func(r: Dictionary) -> Dictionary: return {"name": r.name, "goal": r.get("goal", [])})
	return _meta


## ¿Vale ese coche para lo que se pide?
static func fits(need: Dictionary, sp: VehicleSpec) -> bool:
	if sp.bike and not need.is_empty(): return false      # los retos con condiciones piden un coche
	if need.has("mass") and sp.mass >= float(need.mass): return false
	if need.has("until") and sp.year > int(need.until): return false
	if need.has("from") and sp.year < int(need.from): return false
	if need.has("drive") and sp.drivetrain != need.drive: return false
	if need.has("cats") and not sp.category in need.cats: return false
	var k := Career.CLASSES.find(VehicleSpec.class_of(sp.index))
	if need.has("most") and k > Career.CLASSES.find(need.most): return false
	return not (need.has("least") and k < Career.CLASSES.find(need.least))


## La medalla más alta que está al alcance de varios de esos coches, alguno de ellos barato
static func _tier(goal: Array, need: Dictionary, margin: float) -> int:
	for t in ([2, 1, 0] if need.has("least") else [1, 0]):
		var n := 0
		var low := 0
		for id in VehicleSpec.list_ids():
			var s := VehicleSpec.peek(id)
			if s.category in RACERS or not fits(need, s) or float(s.raw.measured.v_max) < float(goal[t]) * margin: continue
			n += 1
			if s.price <= 60000: low += 1
		if n >= 4 and low >= (0 if need.has("least") else 1): return t + 1
	return 1


static func _medal(t: int) -> String: return Loc.low(Goals.MEDAL[t])


## Los seis de una semana
static func events(w := -1) -> Array:
	if w < 0: w = Season.week()
	if _made.has(w): return _made[w]
	var d := _world()
	var s := Season.of_week(w)
	var g := RandomNumberGenerator.new()
	g.seed = hash(["semana", w])
	var needs: Array = NEEDS[s].duplicate()
	for i in range(needs.size() - 1, 0, -1):
		var j := g.randi_range(0, i)
		var x: Array = needs[i]
		needs[i] = needs[j]
		needs[j] = x
	var pick := func(l: Array) -> Dictionary: return l[g.randi() % l.size()]
	var out := []
	var add := func(kind: String, name_: String, tier: int, need: Array, text: String, n := 1.0) -> void:
		var pay := float(PAY[kind]) * (1.5 if need.size() else 1.0) * (1.4 if tier == 3 else 1.0)
		out.append({"i": out.size(), "kind": kind, "name": name_, "tier": tier, "need": need[0] if need.size() else {}, "ask": need[1] if need.size() else "", "text": text, "n": n, "pay": int(roundf(pay / 100.0) * 100.0)})
	var r: Dictionary = pick.call(d.radars)
	var t := _tier(r.goal, needs[0][0], 1.12)
	add.call("radar", r.name, t, needs[0], Loc.f("Pasa por el radar a %d km/h o más", int(r.goal[t - 1])))
	r = pick.call(d.zones)
	add.call("zone", r.name, 2, [], Loc.f("Mantén una media de %d km/h o más", int(r.goal[1])))
	r = pick.call(d.drifts)
	add.call("drift", r.name, 1 + int(s == Season.SUMMER), [], Loc.f("Consigue %s puntos en un derrape", Career.fmt(int(r.goal[int(s == Season.SUMMER)])).trim_suffix(" Cr")))
	r = pick.call(d.routes)
	add.call("route", r.name, 2, needs[1], Loc.f("Haz la ruta en tiempo de %s", _medal(2)))
	r = pick.call(StreetData.index())
	add.call("race", r.name, 1, needs[2], "Gana la carrera, con el nivel de rivales que quieras")
	match [ "job", "km", "meet"][posmod(w, 3)]:
		"job": add.call("job", "Encargos", 4, [], "Completa 2 encargos con cuatro estrellas o más", 2.0)
		"km": add.call("km", "Kilómetros", 0, [], "Recorre 25 km por la comarca", 25.0)
		_: add.call("meet", "Concurso de estilo", 1, [], "Queda entre los tres primeros en el concurso de una quedada")
	_made[w] = out
	return out


# --- Lo conseguido -------------------------------------------------------------------------------------------------------
## Lo de esta semana. Mirarlo no apunta nada en la partida: eso lo hace «hit» cuando se avanza en alguno
static func state() -> Dictionary:
	var w := Season.week()
	var st: Dictionary = SaveGame.data.get("weekly", {})
	if int(st.get("w", -1)) != w or not st.get("have") is Array or st.have.size() != COUNT:
		st = {"w": w, "have": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0], "four": false, "six": false}
	return st


static func done(i: int) -> bool: return float(state().have[i]) >= float(events()[i].n)


static func count() -> int:
	var k := 0
	for i in COUNT: k += int(done(i))
	return k


## El reto de esta semana sobre ese radar, tramo, ruta… que sigue sin hacer, o {}
static func about(kind: String, name_: String) -> Dictionary:
	for e in events(): if e.kind == kind and e.name == name_ and not done(e.i): return e
	return {}


## Algo que acaba de hacer el jugador. tier: medalla, estrellas o puesto conseguido. Paga lo que toque y devuelve [texto, créditos] de cada cosa.
static func hit(kind: String, name_: String, tier: int, sp: VehicleSpec, amount := 1.0) -> Array:
	if live < 0 or live != Season.of_week(Season.week()): return []
	var out := []
	var st := state()
	for e in events():
		if e.kind != kind or done(e.i) or tier < int(e.tier) or (e.name != name_ and kind in ["radar", "zone", "drift", "route", "race"]) or not fits(e.need, sp): continue
		SaveGame.data.weekly = st
		st.have[e.i] = snappedf(minf(float(st.have[e.i]) + amount, float(e.n)), 0.01)
		if not done(e.i): continue
		Career.earn(int(e.pay), Loc.t("Reto de la semana: ") + e.name)
		out.append([Loc.t("Reto de la semana: ") + e.name, int(e.pay)])
		out.append_array(Career.add_xp(XP))
		SaveGame.data.stats.weekly = int(SaveGame.data.stats.get("weekly", 0)) + 1
	if out.is_empty(): return []
	if count() >= 4 and not st.four:
		st.four = true
		Career.earn(FOUR, "Cuatro retos de la semana")
		out.append(["Cuatro retos de la semana", FOUR])
	if count() == COUNT and not st.six:
		st.six = true
		SaveGame.data.stats.weeks = int(SaveGame.data.stats.get("weeks", 0)) + 1
		out.append_array(Cups._give(prize(), "Retos de la semana", prize_look()))
	return out


# --- El coche de la semana -----------------------------------------------------------------------------------------------
static func prize(w := -1) -> String:
	if w < 0: w = Season.week()
	var l := Array(VehicleSpec.list_ids()).filter(func(id: String) -> bool:
		var s := VehicleSpec.peek(id)
		return s.price >= 24000 and s.price <= 95000 and s.scrappable() and not s.category in RACERS)
	l.sort()
	var g := RandomNumberGenerator.new()
	g.seed = hash("coche de la semana")      # siempre el mismo orden: ninguno vuelve hasta que han salido todos
	for i in range(l.size() - 1, 0, -1):
		var j := g.randi_range(0, i)
		var x: String = l[i]
		l[i] = l[j]
		l[j] = x
	return l[posmod(w, l.size())]


## Lo que hace distinto a ese coche: la decoración de su estación, que no está en ninguna tienda
static func prize_look(w := -1) -> Dictionary:
	if w < 0: w = Season.week()
	var s := Season.of_week(w)
	var g := RandomNumberGenerator.new()
	g.seed = hash(["vinilo", w])
	var tones: Array = [
		[_paint("Blanco"), Color(0.90, 0.36, 0.52), Color(0.98, 0.72, 0.80), 18, 54, Color(0.50, 0.05, 0.20)],
		[_paint("Naranja"), Color(1.0, 0.80, 0.20), Color(0.98, 0.95, 0.88), 8, 52],
		[_paint("Granate"), Color(0.95, 0.46, 0.06), Color(0.98, 0.76, 0.24), 6, 55],
		[_paint("Azul"), Color(0.93, 0.96, 1.0), Color(0.55, 0.80, 1.0), 13, 53]][s]
	var l := []
	var add := func(sh: int, z: int, x: float, y: float, k: float, r: float, c: Color, a := 1.0) -> void:
		var q := Vinyl.layer(sh, z)
		q.merge({"x": x, "y": y, "w": k, "h": k / Vinyl.aspect(q), "r": r, "c": c, "a": a, "sym": z == Vinyl.LEFT}, true)
		l.append(q)
	add.call(Vinyl.FADE, Vinyl.LEFT, 0.93, 0.55, 0.55, 180.0, tones[1], 0.75)
	for i in 11:      # más apretados y grandes hacia atrás
		var f := (i + 0.5) / 11.0
		add.call(int(tones[4]), Vinyl.LEFT, 0.26 + 0.70 * f + g.randf_range(-0.03, 0.03), g.randf_range(0.34, 0.80), lerpf(0.030, 0.105, f) * g.randf_range(0.75, 1.25), g.randf_range(0.0, 360.0), tones[1] if i % 3 else tones[2], lerpf(0.65, 1.0, f))
	for i in 5: add.call(int(tones[4]), Vinyl.TOP, g.randf_range(0.12, 0.92), g.randf_range(0.22, 0.78), g.randf_range(0.05, 0.12), g.randf_range(0.0, 360.0), tones[1 + i % 2], 0.9)
	var t := Vinyl.layer(Vinyl.TEXT, Vinyl.LEFT)
	t.merge({"t": Loc.up(Season.NAMES[s]), "f": 1, "x": 0.50, "y": 0.60, "h": 0.034, "c": tones[2], "sym": true}, true)
	if tones.size() > 5: t.c = tones[5]
	t.w = t.h * Vinyl.aspect(t)
	l.append(t)
	return {"paint": tones[0], "finish": 2, "art": Vinyl.encode(l)}


static func _paint(n: String) -> int:
	for i in CarVisual.PAINTS.size(): if n in str(CarVisual.PAINTS[i][0]): return i
	return 0
