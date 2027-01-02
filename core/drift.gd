class_name Drift
extends RefCounted
## Pruebas de derrape: nueve tramos de circuito en tres ligas, con coche prestado o con el tuyo. Puntúa DriftScore; el montaje es DriftRun.
const GROUPS := ["Iniciación", "Semiprofesional", "Maestros"]
const PRIZE := [[1200, 2800, 6000], [2500, 6000, 13000], [5000, 12000, 26000]]
const XP := [50, 110, 220]
const GIFT := "hoshiro_oni"
## Como en Skill: s, avance de salida; d, metros; v, velocidad de salida en m/s; goal, bronce, plata y oro (medidos en tests/drift_test.gd)
const LIST := [
	{"id": "d_eses", "g": 0, "kind": "chain", "name": "Las eses", "how": "Cuatro curvas que se enlazan solas. Cambia de lado sin enderezar y el multiplicador sube.", "car": "hoshiro_shiden", "track": "kurohane", "s": 950.0, "d": 510.0, "v": 24.0, "hour": 17.5, "weather": 0, "goal": [2500.0, 9000.0, 18000.0]},
	{"id": "d_valle", "g": 0, "kind": "chain", "name": "Derecha larga", "how": "Una derecha, una izquierda y otra derecha que no se acaba nunca. Aguántala con el gas.", "car": "dunmore_rampart", "track": "valdoria", "s": 600.0, "d": 520.0, "v": 24.0, "hour": 12.0, "weather": 0, "goal": [2500.0, 7000.0, 13000.0]},
	{"id": "d_tres", "g": 0, "kind": "chain", "name": "Tres seguidas", "how": "Pisa las zonas pintadas yendo de lado: cada una suma puntos y medio multiplicador.", "car": "hoshiro_sori", "track": "kurohane", "s": 1465.0, "d": 480.0, "v": 24.0, "hour": 9.0, "weather": 0, "goal": [2500.0, 6000.0, 10000.0]},
	{"id": "d_lluvia", "g": 1, "kind": "chain", "name": "Agua y paciencia", "how": "En mojado el coche se va solo. Lo difícil es que no se vaya del todo.", "car": "hoshiro_aoi", "track": "kurohane", "s": 2130.0, "d": 620.0, "v": 22.0, "hour": 15.0, "weather": 3, "goal": [3500.0, 8000.0, 14000.0]},
	{"id": "d_puerto", "g": 1, "kind": "chain", "name": "Curvas de montaña", "how": "Cuatro curvas de Sierra Alta entre guardarraíles. Tocar la valla tira la cadena entera.", "car": "hoshiro_shiden", "track": "sierra", "s": 600.0, "d": 590.0, "v": 24.0, "hour": 18.8, "weather": 0, "goal": [2500.0, 7000.0, 14000.0]},
	{"id": "d_horquillas", "g": 1, "kind": "chain", "name": "Tres horquillas", "how": "Freno de mano, contravolante y gas. Cuesta abajo y cerradas.", "car": "kessin_340c", "track": "sierra", "s": 2300.0, "d": 560.0, "v": 24.0, "hour": 11.0, "weather": 0, "goal": [2000.0, 5500.0, 9500.0]},
	{"id": "d_muros", "g": 2, "kind": "chain", "name": "Entre muros", "how": "Las calles de Puerto Escarlata, de noche. Noventa grados, muro, y otra vez.", "car": "hoshiro_oni", "track": "puerto", "s": 610.0, "d": 730.0, "v": 22.0, "hour": 22.5, "weather": 0, "goal": [3000.0, 6500.0, 10000.0]},
	{"id": "d_descenso", "g": 2, "kind": "chain", "name": "El descenso", "how": "Dos kilómetros de puerto sin un respiro. Una cadena larga vale más que diez cortas.", "car": "hoshiro_oni", "track": "sierra", "s": 1320.0, "d": 2080.0, "v": 26.0, "hour": 6.8, "weather": 0, "goal": [6000.0, 13000.0, 21000.0]},
	{"id": "d_final", "g": 2, "kind": "chain", "name": "Kurohane entero", "how": "Las diez curvas buenas de Kurohane, del tirón. Aquí se ve quién sabe.", "car": "hoshiro_oni", "track": "kurohane", "s": 950.0, "d": 1810.0, "v": 26.0, "hour": 18.5, "weather": 0, "goal": [9000.0, 18000.0, 27000.0]},
]


static func by_id(id: String) -> Dictionary:
	for d in LIST: if d.id == id: return d
	return {}


static func group(g: int) -> Array: return LIST.filter(func(d: Dictionary) -> bool: return int(d.g) == g)


static func count(m: int) -> int: return LIST.filter(func(d: Dictionary) -> bool: return Skill.medal(d.id) >= m).size()


## Datos de la mejor marca: {best, medal, car, notes, chain}
static func record(id: String) -> Dictionary: return Cups.state().skill.get(id, {})


## Mejor cadena de siempre
static func chain() -> int: return int(SaveGame.data.stats.get("chain", 0))


## Por qué un coche tuyo no puede ir ("" si puede)
static func why_not(c: Dictionary) -> String:
	if c.is_empty(): return "No tienes coche"
	if Career.is_bike(c): return "Es una moto: aquí se derrapa en coche"
	return "La tracción delantera no derrapa" if VehicleSpec.peek(c.id).drivetrain == "FWD" else ""


## uid: coche del garaje (va con sus mejoras, pero nuevo, y no se gasta); 0 = el que presta la organización
static func config(id: String, uid := 0) -> Dictionary:
	var d := by_id(id)
	var c := Game.default_config()
	var mine := Career.car(uid) if uid > 0 else {}
	if why_not(mine) != "": mine = {}
	c.merge({"mode": RaceSession.Mode.TIME_TRIAL, "track": d.track, "weather": int(d.weather), "hour": float(d.hour), "hour_speed": 0.0, "uid": 0, "trial": true, "rivals": 0, "field": [], "order": [], "seed": 7, "skill": id, "own": 0 if mine.is_empty() else uid,
		"vehicle": d.car if mine.is_empty() else String(mine.id), "look": Look.of({"paint": VehicleSpec.peek(d.car).default_paint}) if mine.is_empty() else Look.of_car(mine), "tune": {"up": {"engine": 2, "lsd": 1, "susp": 1}} if mine.is_empty() else Practice.fresh(Career.tune_of(mine))}, true)
	return c


## Guarda la marca, paga las medallas nuevas y, con plata en todas, regala el coche de derrape
static func settle(id: String, v: float, s: DriftScore, car: String, notes: Array) -> Dictionary:
	var d := by_id(id)
	var st: Dictionary = Cups.state().skill
	var had := Skill.medal(id)
	var m := Skill.medal_for(d, v)
	var old := Skill.best(id)
	var out := {"medal": m, "new": m > had, "best": v > old, "old": old, "lines": [], "total": 0, "xp": 0}
	if v > old: st[id] = {"best": roundf(v), "medal": maxi(m, had), "car": car, "notes": notes, "chain": roundi(s.best)}
	SaveGame.data.stats.chain = maxi(chain(), roundi(s.best))
	if m > had:
		var sum := 0
		for i in range(had, m): sum += int(PRIZE[d.g][i])
		Career.earn(sum, Loc.f("Derrape: %s", d.name))
		out.lines.append([Loc.f("Medalla de %s", Loc.low(Career.MEDALS[m - 1][0])), sum])
		out.xp = XP[m - 1]
		out.lines += Career.add_xp(out.xp)
		if count(2) == LIST.size() and int(Cups.state().get("drift_gift", 0)) == 0:
			Cups.state().drift_gift = 1
			out.lines += Cups._give(GIFT, "Pruebas de derrape")
	out.lines += Career.check_achievements()
	for l in out.lines: out.total += int(l[1])
	SaveGame.save_game()
	return out
