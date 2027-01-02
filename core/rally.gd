class_name Rally
extends RefCounted
## Carrera deportiva de rally: licencias que se pagan con créditos, temporadas, rallies de varios tramos con asistencia limitada,
## rivales que siguen contigo, puntos y premios. Todo son funciones sobre SaveGame.data.rally, sin interfaz.

## nombre, licencia, inscripción por rally, rallies por temporada, tramos, clase máxima, premios por puesto, prima por tramo ganado, título, ventaja de los rivales [mejor, peor]
const LEVELS := [
	{"name": "Copa Regional", "about": "Tres rallies cortos por la zona. Aquí se aprende a leer el camino y a no romper.", "licence": 12000, "entry": 1500, "rallies": ["olivares", "robledal", "acantilados"], "stages": 3, "group": "R3",
		"prize": [12000, 8000, 5600, 4200, 3200, 2400, 1700, 1200, 800, 500], "win": 700, "title": [40000, 18000, 8000], "gap": [0.165, 0.36], "night": false},
	{"name": "Campeonato Nacional", "about": "Cuatro rallies con nieve, puertos y tramos de noche. Los coches ya van muy preparados.", "licence": 35000, "entry": 5000, "rallies": ["robledal", "sarran", "olivares", "korvanda"], "stages": 4, "group": "R2",
		"prize": [32000, 21000, 15000, 11500, 9000, 7000, 5200, 3800, 2600, 1800], "win": 1900, "title": [120000, 55000, 25000], "gap": [0.105, 0.27], "night": true},
	{"name": "Copa del Mundo", "about": "Las cinco pruebas contra los mejores. Sin límite de clase y sin sitio para los errores.", "licence": 110000, "entry": 15000, "rallies": ["korvanda", "olivares", "acantilados", "robledal", "sarran"], "stages": 5, "group": "R1",
		"prize": [95000, 62000, 44000, 33000, 26000, 20000, 15000, 11000, 8000, 5500], "win": 5200, "title": [420000, 180000, 80000], "gap": [0.058, 0.185], "night": true},
]
const POINTS := [25, 18, 15, 12, 10, 8, 6, 4, 2, 1]
const EXTRA := [5, 4, 3, 2, 1]                  ## puntos del último tramo de cada rally
## Cuánto pesa la ventaja según el nivel elegido (los mismos cuatro del resto del juego)
const DIFF_K := [1.55, 1.0, 0.60, 0.32]
## piloto, copiloto, ritmo (0 el mejor, 1 el peor), tierra, asfalto, nieve (segundos por mil que gana o pierde), regularidad, propensión a fallar
const DRIVERS := [
	["Telmo Arriaga", "Nuria Costa", 0.62, -6, 4, 9, 0.9, 0.9], ["Greta Nyman", "Olle Brandt", 0.50, 3, 5, -9, 0.7, 0.7], ["Pau Montcada", "Inés Rovira", 0.72, 5, -7, 6, 1.1, 1.0],
	["Bruno Caselli", "Dario Neri", 0.80, 4, -5, 8, 1.2, 1.4], ["Saoirse Kelleher", "Finn Doyle", 0.45, -4, -4, 3, 0.8, 0.8], ["Marek Hruby", "Jana Vesela", 0.35, -3, 2, -3, 0.7, 0.7],
	["Luc Delmas", "Hélène Baud", 0.40, 6, -9, 5, 0.8, 0.9], ["Aino Rautala", "Eero Salmi", 0.25, -2, 5, -10, 0.6, 0.6], ["Yuto Kisaragi", "Ren Aoba", 0.55, -5, -2, 4, 1.0, 1.1],
	["Gwen Pritchard", "Owen Rees", 0.30, -5, -3, 2, 0.7, 0.8], ["Tomás Etxeandia", "Leire Goñi", 0.38, 2, -8, 4, 0.8, 0.9], ["Vera Lindholm", "Anton Sjö", 0.14, -4, 3, -8, 0.5, 0.6],
	["Enzo Barbero", "Livia Conti", 0.20, 3, -8, 6, 0.6, 1.0], ["Nils Aaberg", "Maja Fosse", 0.06, -5, 2, -9, 0.45, 0.5], ["Oriane Fabre", "Théo Lunel", 0.02, 1, -9, 2, 0.4, 0.5],
	["Kalle Tuominen", "Iiro Halla", 0.10, -8, 4, -7, 0.5, 0.9], ["Diego Maldonado Ruiz", "Elsa Pardo", 0.16, -7, -1, 7, 0.6, 0.8], ["Isla Drummond", "Callum Weir", 0.09, -3, -4, 0, 0.45, 0.5],
]
const FIRST := [0, 5, 9]                        ## primer piloto de la lista en cada nivel: algunos suben de categoría contigo
const RIVALS := 9
const SERVICE := 30                             ## minutos de asistencia completa
const REMOTE := 12                              ## minutos con lo que lleva el equipo a pie de tramo
const MINUTES := {"engine": 46.0, "gearbox": 34.0, "aero": 14.0, "suspension": 28.0, "wheels": 16.0}
const SNOW_W := {0: "Despejado", 1: "Nublado", 2: "Nieva", 3: "Ventisca", 4: "Niebla", 5: "Variable"}


static func data() -> Dictionary:
	var d: Dictionary = SaveGame.data.rally
	for q in [["licence", 0], ["season", {}], ["event", {}], ["titles", {}], ["best", {}], ["stats", {"stages": 0, "stage_wins": 0, "rallies": 0, "wins": 0, "podiums": 0, "titles": 0, "km": 0.0}]]:
		if not d.has(q[0]): d[q[0]] = q[1].duplicate(true) if q[1] is Dictionary else q[1]
	return d


static func licence() -> int: return int(data().licence)
static func season() -> Dictionary: return data().season
static func event() -> Dictionary: return data().event


static func level_of(s: Dictionary) -> Dictionary: return LEVELS[int(s.level)]


# --- Licencias y temporadas ------------------------------------------------------------------------------------------------
## Mejor puesto en la general final de un campeonato (99 si no se ha acabado ninguno)
static func best(level: int) -> int: return int(data().best.get(str(level), 99))


static func cannot_licence(l: int) -> String:
	if licence() > l: return "La tienes"
	if l > licence(): return Loc.f("Antes, la de %s", LEVELS[l - 1].name)
	if l > 0 and best(l - 1) > 3: return Loc.f("Acaba entre los 3 primeros en %s", LEVELS[l - 1].name)
	if Career.garage().is_empty(): return "Primero compra un coche"
	if Career.free_money() < LEVELS[l].licence: return Loc.f("Te faltan %s", Career.fmt(LEVELS[l].licence - Career.free_money()))
	return ""


static func buy_licence(l: int) -> bool:
	if cannot_licence(l) != "" or not Career.spend_extra(LEVELS[l].licence, Loc.t("Licencia de rally: ") + LEVELS[l].name): return false
	data().licence = l + 1
	Career.check_achievements()
	SaveGame.save_game()
	return true


## Empieza una temporada (abandona la que hubiera a medias)
static func new_season(level: int, diff: int) -> bool:
	if level >= licence() or not event().is_empty(): return false
	var pts := {}
	for i in RIVALS + 1: pts[str(i)] = 0
	data().season = {"level": level, "diff": clampi(diff, 0, 3), "round": 0, "points": pts, "results": [], "field": [], "seed": randi() % 100000 + 1}
	SaveGame.save_game()
	return true


static func quit_season() -> void:
	data().season = {}
	data().event = {}
	SaveGame.save_game()


## Quién es el rival i (1…9) de la temporada
static func driver(s: Dictionary, i: int) -> Array: return DRIVERS[(FIRST[int(s.level)] + i - 1) % DRIVERS.size()]


## Las pruebas de la temporada, con sus tramos, hora y tiempo. Salen de la semilla: no cambian al volver a mirar.
static func calendar(s: Dictionary) -> Array:
	var L := level_of(s)
	var out := []
	for r in L.rallies.size():
		var rng := RandomNumberGenerator.new()
		rng.seed = int(s.seed) * 131 + r * 17
		var ra := StageData.rally(L.rallies[r])
		var pool := []
		for x in ra.stages: pool.append(x.id)
		for x in ra.stages: pool.append(String(x.id) + "_r")
		var ids := []
		for i in 3: ids.append(pool[i] if rng.randf() < 0.6 else pool[i + 3])      # los tres caminos, cada uno en un sentido
		for i in range(ids.size() - 1, 0, -1):
			var j := rng.randi() % (i + 1)
			var t: String = ids[i]
			ids[i] = ids[j]
			ids[j] = t
		while ids.size() < int(L.stages):      # y se repite alguno en el otro sentido
			var x: String = ids[ids.size() - 3]
			ids.append(x.trim_suffix("_r") if x.ends_with("_r") else x + "_r")
		var hours := [9.6, 12.4, 16.8, 18.9, 11.2]
		if L.night: hours[mini(int(L.stages) - 2, 3)] = 21.8
		var w: Array = [[0, 0, 1, 1], [1, 2, 4, 2], [0, 1, 5, 2], [1, 4, 2, 3], [0, 2, 3, 1]][["olivares", "robledal", "acantilados", "sarran", "korvanda"].find(String(ra.id))]
		var base: int = w[rng.randi() % 4]
		var st := []
		for i in int(L.stages): st.append({"id": ids[i], "hour": hours[i], "weather": base if rng.randf() < 0.65 else int(w[rng.randi() % 4]), "service": SERVICE if i > 0 and i % 2 == 0 else REMOTE if i > 0 else 0})
		out.append({"rally": ra.id, "name": ra.name, "stages": st})
	return out


static func weather_name(sid: String, w: int) -> String:
	return SNOW_W[w] if String(StageData.info(sid).surface) == "nieve" else Atmosphere.W_NAMES[w]


# --- Inscripción -------------------------------------------------------------------------------------------------------------
static func group_ok(level: int, ix: int) -> bool:
	var top := 0
	var mine := 0
	for i in RallyKit.GROUPS.size():
		if RallyKit.GROUPS[i][0] == LEVELS[level].group: top = i
		if RallyKit.GROUPS[i][0] == RallyKit.group_of(ix): mine = i
	return mine <= top


## Por qué este coche no puede salir en el próximo rally ("" si puede)
static func car_why_not(c: Dictionary, level: int) -> String:
	if c.is_empty(): return "Elige un coche"
	var no := RallyKit.why_not(VehicleSpec.peek(c.id))
	if no != "": return no
	if not RallyKit.has_kit(c): return "Le falta la jaula: móntala en Garaje › Taller › Rally"
	var ix := RallyKit.index(c.id, Career.tune_of(c, true))
	if not group_ok(level, ix): return Loc.f("Es de clase %s y aquí el máximo es %s", [RallyKit.group_of(ix), LEVELS[level].group])
	if usable_tyres(c).is_empty(): return "No tiene ningún juego de ruedas"
	return ""


static func usable_tyres(c: Dictionary) -> Array: return c.sets.keys()


static func entry_fee(level: int) -> int: return int(roundf(LEVELS[level].entry * (1.0 - Team.perk("entry"))))


## Inscribe el coche en el siguiente rally de la temporada. Devuelve el motivo si no se puede.
static func enter(uid: int) -> String:
	var s := season()
	if s.is_empty() or s.has("done") or not event().is_empty(): return "No hay rally que correr"
	var c := Career.car(uid)
	var why := car_why_not(c, int(s.level))
	if why != "": return why
	var fee := entry_fee(int(s.level))
	if Career.free_money() < fee: return Loc.f("La inscripción cuesta %s", Career.fmt(fee))
	var cal: Dictionary = calendar(s)[int(s.round)]
	if not Career.spend_extra(fee, Loc.t("Inscripción: ") + String(cal.name)): return "No hay dinero"
	var ix := RallyKit.index(c.id, Career.tune_of(c, true))
	if s.field.is_empty(): s.field = _field(ix, int(s.level), int(s.seed))
	for f in s.field: f.up = _best_up(f.id, ix, int(s.level))      # los demás equipos también van mejorando
	data().event = {"rally": cal.rally, "name": cal.name, "uid": uid, "stages": cal.stages, "next": 0, "times": [], "left": 0, "won": 0, "served": -1, "earned": 0}
	Career.select(uid)
	SaveGame.save_game()
	return ""


## Nivel de preparación que deja a ese coche más cerca de un índice, sin pasarse de clase
static func _best_up(id: String, ix: int, level: int) -> int:
	var l: Array = RallyKit.table()[id]
	var b := 0
	for k in l.size(): if group_ok(level, int(l[k])) and absi(int(l[k]) - ix) < absi(int(l[b]) - ix): b = k
	return b


static func _field(ix: int, level: int, sd: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd * 7 + 5
	var l := []
	var T := RallyKit.table()
	for id: String in T:
		var u := _best_up(id, ix, level)
		if group_ok(level, int(T[id][u])): l.append([absf(int(T[id][u]) - ix) + rng.randf() * 45.0, id, u])
	l.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	l = l.slice(0, RIVALS)
	for i in range(l.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t: Array = l[i]
		l[i] = l[j]
		l[j] = t
	return l.map(func(q: Array) -> Dictionary: return {"id": q[1], "up": q[2], "look": rng.randi() % 100000})


# --- Tiempos ---------------------------------------------------------------------------------------------------------------------
## Lo que hacen los nueve rivales en un tramo: lo que da de sí su coche en ese camino, con ese tiempo, más lo que pierde cada piloto.
static func rival_times(s: Dictionary, e: Dictionary, k: int) -> Array:
	var st: Dictionary = e.stages[k]
	var sd := StageData.load_stage(String(st.id))
	sd.wet = 0.0 if sd.surface == "nieve" else [0.0, 0.0, 0.55, 1.0, 0.0, 0.3][int(st.weather)]
	var L := level_of(s)
	var out := []
	for i in range(1, RIVALS + 1):
		var f: Dictionary = s.field[i - 1]
		var d := driver(s, i)
		var rng := RandomNumberGenerator.new()
		rng.seed = int(s.seed) * 9973 + int(s.round) * 641 + k * 53 + i * 7
		var sp := VehicleSpec.load_id(f.id)
		sp.apply_tune({"compound": RallyKit.tyre_for(sd), "up": RallyKit.UP_LEVELS[int(f.up)], "rally": RallyKit.standard(sd.surface)})
		var base := Perf.stage(sp, sd)
		var lo: float = 1e9
		var hi: float = -1e9
		for q in range(1, RIVALS + 1):
			lo = minf(lo, driver(s, q)[2])
			hi = maxf(hi, driver(s, q)[2])
		var gap: float = lerpf(L.gap[0], L.gap[1], (float(d[2]) - lo) / maxf(hi - lo, 0.01)) * DIFF_K[int(s.diff)]
		gap += float(d[{"tierra": 3, "asfalto": 4, "nieve": 5}.get(sd.surface, 3)]) / 1000.0 + rng.randfn(0.0, 0.010) * float(d[6])
		if float(st.hour) > 20.5: gap += 0.012 + rng.randf() * 0.01
		gap = maxf(gap, 0.022)
		var lost := 0.0
		var note := ""
		if rng.randf() < 0.055 * float(d[7]):
			lost = rng.randf_range(6.0, 34.0)
			note = ["trompo", "pinchazo", "salida de camino", "motor calado"][rng.randi() % 4]
		var gone := rng.randf() < 0.010 * float(d[7])
		var t := []
		var at := rng.randi() % 3
		for j in base.size(): t.append(snappedf(base[j] * (1.0 + gap * (1.0 + (0.10 * rng.randfn() if j < 2 else 0.0))) + (lost if j >= at else 0.0), 0.001))
		for j in range(1, t.size()): t[j] = maxf(t[j], t[j - 1] + 5.0)
		out.append({"name": d[0], "co": d[1], "car": VehicleSpec.peek(f.id).display_name(), "times": t, "who": i, "out": gone, "note": note})
	for r in out:      # quien ya se retiró en un tramo anterior no vuelve
		if out_since(e, int(r.who)) >= 0: r.out = true
	return out


## Tramo en el que se retiró un piloto (-1 si sigue)
static func out_since(e: Dictionary, who: int) -> int:
	for k in e.times.size(): if float(e.times[k][who]) < 0.0: return k
	return -1


## Configuración para correr el tramo que toca, con los tiempos de los rivales ya decididos
static func stage_cfg() -> Dictionary:
	var e := event()
	var st: Dictionary = e.stages[int(e.next)]
	var c := Career.car(int(e.uid))
	var times := rival_times(season(), e, int(e.next))
	var cfg := loose_cfg(String(st.id), int(st.weather), float(st.hour), c)
	cfg.merge({"rally": true, "stage_no": int(e.next), "times": times, "best_splits": _lead(times)}, true)
	return cfg


## Parciales del más rápido: con ellos se compara uno durante el tramo
static func _lead(times: Array) -> Array:
	var b := []
	for r in times: if not r.out and (b.is_empty() or float(r.times[-1]) < float(b[-1])): b = r.times
	return b


## Un tramo suelto, contra el crono y las medallas
static func loose_cfg(sid: String, weather: int, hour: float, c: Dictionary) -> Dictionary:
	var cfg := Game.default_config()
	cfg.merge({"mode": RaceSession.Mode.TIME_TRIAL, "stage": sid, "vehicle": c.id, "look": Look.of_car(c, true), "uid": int(c.uid), "trial": false, "rivals": 0, "laps": 1, "weather": weather, "hour": hour}, true)
	return cfg


## El coche de la escuela: para probar un tramo sin tener coche preparado. No cuenta para nada.
const SCHOOL := "norrland_rask"
static func school_cfg(sid: String, weather: int, hour: float) -> Dictionary:
	var sd := StageData.load_stage(sid)
	var r := RallyKit.standard(sd.surface)
	if hour > 20.0 or hour < 7.0: r.pods = 2
	var cfg := loose_cfg(sid, weather, hour, {"id": SCHOOL, "uid": 0, "look": {"rally": r, "number": 1}})
	cfg.merge({"trial": true, "look": Look.of({"rally": r, "number": 1}), "tune": {"compound": RallyKit.tyre_for(sd), "rally": r}}, true)
	return cfg


## Coste y minutos de arreglar una parte en la asistencia, con lo que queda de tiempo. Devuelve [minutos, precio, parte que se arregla]
static func service_job(part: String) -> Array:
	var e := event()
	var c := Career.car(int(e.uid))
	var d := 0.0
	d = Career.part_level(c, part)
	if d < 0.005: return [0, 0, 0.0]
	var need := maxf(1.0, MINUTES[part] * d / (1.0 + Team.perk("service")))
	var k := clampf(float(e.left) / need, 0.0, 1.0)
	return [ceili(need * k), int(ceilf(Career.part_cost(c, part) * k * (1.0 - Team.perk("parts")) / 5.0) * 5.0), k]


static func service(part: String) -> bool:
	var e := event()
	var j := service_job(part)
	if j[2] <= 0.0 or Career.money() < j[1]: return false
	if not Career.spend(j[1], Loc.f("Asistencia: %s", part_name(part))): return false
	var c := Career.car(int(e.uid))
	if part == "wheels": c.dmg.wheels = c.dmg.wheels.map(func(w: Variant) -> float: return float(w) * (1.0 - j[2]))
	else: c.dmg[part] = float(c.dmg[part]) * (1.0 - j[2])
	if part == "aero" and c.has("hits"):      # si no da tiempo a todo, se enderezan los golpes que quepan
		c.hits = (c.hits as Array).slice(0, int(ceilf(c.hits.size() * (1.0 - j[2]) - 0.001)))
		if c.hits.is_empty(): c.erase("hits")
	e.left = maxi(0, int(e.left) - int(j[0]))
	SaveGame.save_game()
	return true


static func part_name(p: String) -> String:
	for q in Career.PARTS: if q[0] == p: return q[1]
	return "Llantas y bujes"


## Mientras se corre un rally el coche está en parque cerrado: ni taller normal ni venta
## any: también cuenta estar inscrito sin haber salido todavía
static func locked(uid: int, any := false) -> bool:
	return not event().is_empty() and int(event().uid) == uid and (any or int(event().next) > 0)


# --- Resultado --------------------------------------------------------------------------------------------------------------------
## Apunta el tramo recién corrido. mine < 0: no se ha terminado. Devuelve lo que se enseña al acabar.
static func stage_done(mine: float, rivals: Array, info := {}) -> Dictionary:
	var s := season()
	var e := event()
	var L := level_of(s)
	var worst := 0.0
	for r in rivals: if not r.out: worst = maxf(worst, float(r.times[-1]))
	var dnf := mine < 0.0
	if dnf: mine = worst + 120.0
	var row := [snappedf(mine, 0.001)]
	for r in rivals: row.append(-1.0 if r.out else float(r.times[-1]))
	e.times.append(row)
	var k: int = e.next
	e.next = k + 1
	var pos := 1
	for t in row.slice(1): if float(t) > 0.0 and float(t) < mine: pos += 1
	var out := {"lines": [], "total": 0, "xp": 0, "done": [], "pos": pos, "dnf": dnf, "stage": k, "over": int(e.next) >= e.stages.size()}
	var st: Dictionary = data().stats
	st.stages = int(st.stages) + 1
	if not dnf:
		out.xp = int(70.0 + 60.0 * (11 - pos) / 10.0) * (1 + int(s.level))
		if pos == 1:
			st.stage_wins = int(st.stage_wins) + 1
			e.won = int(e.won) + 1
			out.lines.append(["Tramo ganado", int(L.win)])
		elif pos <= 3: out.lines.append([Loc.f("%dº en el tramo", pos), int(L.win * 0.4)])
		if bool(info.get("clean", false)): out.lines.append(["Tramo limpio", int(L.win * 0.3)])
	else: out.xp = 10
	for l in out.lines:
		Career.earn(l[1], Loc.t("Rally: ") + String(l[0]))
		out.total += l[1]
	for l in Sponsors.event_done(int(e.uid), {"pos": pos, "cars": RIVALS + 1, "finished": not dnf, "clean": bool(info.get("clean", false)), "rally": true}):
		out.lines.append(l)
		out.total += l[1]
	if out.over: _close_event(out)
	else: e.left = int(e.stages[k + 1].service)
	out.done += Career.add_xp(out.xp) + Career.check_achievements()
	for l in out.done: out.total += l[1]
	out.level = Career.level()
	SaveGame.save_game()
	return out


## General del rally: [[quién, tiempo total o -1], …] en orden
static func overall(e: Dictionary, upto := -1) -> Array:
	var n: int = e.times.size() if upto < 0 else mini(upto, e.times.size())
	var l := []
	for who in RIVALS + 1:
		var t := 0.0
		for k in n:
			if float(e.times[k][who]) < 0.0:
				t = -1.0
				break
			t += float(e.times[k][who])
		l.append([who, t])
	l.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1] if (a[1] >= 0.0) == (b[1] >= 0.0) else a[1] >= 0.0)
	return l


static func _close_event(out: Dictionary) -> void:
	var s := season()
	var e := event()
	var L := level_of(s)
	var o := overall(e)
	var got := {}
	for i in o.size():
		if o[i][1] < 0.0: continue
		got[str(o[i][0])] = POINTS[i]
	var last: Array = e.times[-1]
	var ord := range(RIVALS + 1).filter(func(w: int) -> bool: return float(last[w]) > 0.0)
	ord.sort_custom(func(a: int, b: int) -> bool: return float(last[a]) < float(last[b]))
	for i in mini(EXTRA.size(), ord.size()): got[str(ord[i])] = int(got.get(str(ord[i]), 0)) + EXTRA[i]
	for w in got: s.points[w] = int(s.points[w]) + int(got[w])
	var pos := 1
	for i in o.size(): if o[i][0] == 0: pos = i + 1
	out.rally_pos = pos
	out.got = got
	out.points = int(got.get("0", 0))
	var p := int(L.prize[pos - 1])
	Career.earn(p, Loc.f("%s: %dº", [e.name, pos]))
	out.lines.append([Loc.f("%s · %dº en la general", [e.name, pos]), p])
	out.total += p
	var st: Dictionary = data().stats
	st.rallies = int(st.rallies) + 1
	if pos == 1: st.wins = int(st.wins) + 1
	if pos <= 3: st.podiums = int(st.podiums) + 1
	out.xp += int(160.0 * (1 + int(s.level)) * (11 - pos) / 10.0)
	s.results.append({"rally": e.rally, "name": e.name, "pos": pos, "points": out.points, "table": o})
	s.round = int(s.round) + 1
	data().last = {"event": e.duplicate(true), "level": int(s.level), "field": s.field.duplicate(true), "got": got, "pos": pos}
	data().event = {}
	if int(s.round) >= L.rallies.size(): _close_season(out)


static func table(s: Dictionary) -> Array:
	var l := range(RIVALS + 1)
	l.sort_custom(func(a: int, b: int) -> bool: return int(s.points[str(a)]) > int(s.points[str(b)]) or (int(s.points[str(a)]) == int(s.points[str(b)]) and a < b))
	return l


static func _close_season(out: Dictionary) -> void:
	var s := season()
	var L := level_of(s)
	var pos := table(s).find(0) + 1
	out.season_pos = pos
	data().best[str(int(s.level))] = mini(best(int(s.level)), pos)
	if pos <= 3:
		var p := int(L.title[pos - 1])
		Career.earn(p, Loc.f("%s: %dº del campeonato", [L.name, pos]))
		out.lines.append([Loc.f("¡Campeón de %s!" if pos == 1 else "%s: %dº del campeonato", (L.name if pos == 1 else [L.name, pos])), p])
		out.total += p
	if pos == 1:
		data().stats.titles = int(data().stats.titles) + 1
		data().titles[str(int(s.level))] = int(data().titles.get(str(int(s.level)), 0)) + 1
		out.xp += 800 * (1 + int(s.level))
	s.done = pos


static func season_over() -> bool: return season().has("done")
