class_name School
extends RefCounted
## Autoescuela: lecciones cortas en las que un instructor explica una cosa, corrige sobre la marcha y pone nota a cómo se ha hecho,
## no a lo deprisa que se ha ido. La mecánica está en Lesson; aquí, la lista, las notas y los premios.
const GRADES := ["Suspenso", "Aprobado", "Notable", "Sobresaliente"]
const CUT := [50.0, 75.0, 90.0]
const PRIZE := [[300, 500, 900], [600, 1000, 1800], [1200, 2000, 3500]]
const XP := [40, 70, 120]
const GROUPS := ["Primeros pasos", "Control", "Carrera"]
const GIFT := "arrizu_cierzo"            ## por aprobarlas todas
const GIFT_TOP := "hoshiro_shiden"       ## por sacar sobresaliente en todas
## s: avance de salida; d: metros; v: velocidad de salida en m/s; ref: lo que consigue el instructor (medido con tests/school_test.gd)
const LIST := [
	{"id": "e_pedales", "lat": 0.0, "g": 0, "kind": "pedales", "name": "Gas y freno", "how": "Acelera con suavidad, mantén una velocidad y detente donde toca.", "car": "solenne_midi", "track": "valdoria", "s": 40.0, "d": 350.0, "box": 14.0, "v": 0.0, "hour": 11.0, "weather": 0},
	{"id": "e_marcha", "lat": 0.0, "g": 0, "kind": "marcha", "name": "Marcha atrás", "how": "Mete el coche de culo en el recuadro, recto y sin tirar los conos.", "car": "solenne_midi", "track": "valdoria", "s": 190.0, "d": 26.0, "side": 3.2, "v": 0.0, "hour": 12.0, "weather": 0},
	{"id": "e_umbral", "lat": 0.0, "g": 0, "kind": "umbral", "name": "Frenar al límite", "how": "Sin antibloqueo: la frenada más corta es la que está a punto de bloquear, no la que bloquea.", "car": "kessin_340c", "track": "valdoria", "s": 40.0, "d": 90.0, "v": 36.0, "ref": 1.0, "hour": 17.0, "weather": 0},
	{"id": "e_trazada", "g": 0, "kind": "trazada", "name": "La trazada", "how": "Abierto a la entrada, vértice por dentro y abierto a la salida. Pisa todas las marcas.", "car": "hoshiro_kanna", "track": "valdoria", "s": 500.0, "d": 980.0, "v": 30.0, "ref": 34.0, "hour": 16.0, "weather": 0},
	{"id": "e_cambio", "lat": 0.0, "g": 1, "kind": "cambio", "name": "Cambiar a mano", "how": "Sube de marcha en la zona roja y baja de una en una al frenar.", "car": "hoshiro_sori", "track": "landas", "s": 2060.0, "d": 960.0, "v": 0.0, "hour": 10.0, "weather": 0},
	{"id": "e_lanzada", "lat": 0.0, "g": 1, "kind": "lanzada", "name": "La salida", "how": "Arranca sin control de tracción y sin dejar las ruedas en el sitio.", "car": "dunmore_stallard", "track": "valdoria", "s": 40.0, "d": 420.0, "v": 0.0, "ref": 5.6, "hour": 18.0, "weather": 0},
	{"id": "e_salida", "g": 1, "kind": "salida", "name": "Gas a la salida", "how": "Mucho motor y nada que lo sujete: en las curvas, primero enderezar y luego acelerar.", "car": "dunmore_stallard", "track": "valdoria", "s": 880.0, "d": 660.0, "v": 28.0, "ref": 40.0, "hour": 9.0, "weather": 0},
	{"id": "e_trompo", "lat": 0.0, "g": 1, "kind": "trompo", "name": "Salvar un trompo", "how": "Tres placas deslizantes te tiran la cola. Suelta el gas y gira hacia donde quieres ir.", "car": "hoshiro_sori", "track": "landas", "s": 2060.0, "d": 520.0, "v": 22.0, "hour": 15.0, "weather": 0},
	{"id": "e_mojado", "g": 2, "kind": "mojado", "name": "Con lluvia", "how": "Curvas enlazadas bajo el agua. Cuenta más ir suave que ir deprisa.", "car": "hoshiro_tenzan", "track": "kurohane", "s": 860.0, "d": 760.0, "v": 26.0, "ref": 38.0, "hour": 14.0, "weather": 3},
	{"id": "e_rebufo", "g": 2, "kind": "rebufo", "name": "Rebufo y adelantar", "how": "Aprovecha el hueco de aire del coche de delante y pásalo sin rozarlo.", "car": "kessin_340c", "track": "desierto", "s": 1400.0, "d": 3000.0, "v": 52.0, "hour": 19.0, "weather": 0, "rivals": ["dunmore_stallard"], "gap": 45.0, "weaker": 150},
	{"id": "e_derrape", "g": 2, "kind": "derrape", "name": "De lado a propósito", "how": "Provoca el derrape y aguántalo. Sin prisa: cuenta el tiempo que lo mantienes.", "car": "hoshiro_shiden", "track": "kurohane", "s": 1440.0, "d": 1010.0, "v": 20.0, "hour": 18.5, "weather": 0},
	{"id": "e_examen", "g": 2, "kind": "examen", "name": "Examen final", "how": "Una vuelta entera a Valdoria con la instructora callada. Limpia, por el sitio y a buen ritmo.", "car": "brennard_lark", "track": "valdoria", "s": 200.0, "d": 4600.0, "v": 36.0, "ref": 145.0, "hour": 17.5, "weather": 0},
]


static func by_id(id: String) -> Dictionary:
	for d in LIST: if d.id == id: return d
	return {}


static func group(g: int) -> Array: return LIST.filter(func(d: Dictionary) -> bool: return int(d.g) == g)


static func data() -> Dictionary:
	return SaveGame.data.get("school", {})


static func best(id: String) -> float: return float(data().get(id, 0.0))


static func grade_of(score: float) -> int:
	var g := 0
	for i in 3: if score >= CUT[i]: g = i + 1
	return g


static func grade(id: String) -> int: return grade_of(best(id))
static func count(g: int) -> int: return LIST.filter(func(d: Dictionary) -> bool: return grade(d.id) >= g).size()


## La primera sin aprobar, que es la que se propone
static func next() -> Dictionary:
	for d in LIST: if grade(d.id) == 0: return d
	return {}


## Apunta la nota y paga lo que sea nuevo
static func settle(id: String, score: float) -> Dictionary:
	var d := by_id(id)
	var old := best(id)
	var had := grade_of(old)
	var g := grade_of(score)
	if not SaveGame.data.has("school"): SaveGame.data.school = {}
	var out := {"grade": g, "old": old, "best": score > old, "new": g > had, "lines": [], "total": 0, "diploma": false}
	if score > old: data()[id] = snappedf(score, 0.1)
	if g > had:
		var sum := 0
		var xp := 0
		for i in range(had, g):
			sum += int(PRIZE[d.g][i])
			xp += int(XP[i])
		Career.earn(sum, Loc.f("Autoescuela: %s", d.name))
		out.lines.append([Loc.f("%s en «%s»", [GRADES[g], d.name]), sum])
		out.lines += Career.add_xp(xp)
		if count(1) == LIST.size() and not data().has("_diploma"):
			data()._diploma = 1.0
			out.diploma = true
			out.lines.append(["Curso terminado: diploma de la autoescuela", 0])
			if not Career.has_licence("B"):
				SaveGame.data.licences.append("B")
				out.lines.append(["Licencia B", 0])
			out.lines += Cups._give(GIFT, "Autoescuela")
		if count(3) == LIST.size() and not data().has("_top"):
			data()._top = 1.0
			out.lines += Cups._give(GIFT_TOP, "Autoescuela, matrícula de honor")
		out.lines += Career.check_achievements()
	for l in out.lines: out.total += int(l[1])
	SaveGame.save_game()
	return out


static func config(id: String, demo := false) -> Dictionary:
	var d := by_id(id)
	var c := Game.default_config()
	var f := []
	for r: String in d.get("rivals", []): f.append({"id": r, "name": "Instructor 2", "look": Look.of({"paint": 9, "number": 7}), "ix": VehicleSpec.peek(d.car).index - int(d.get("weaker", 60)), "skill": 0.6, "aggr": 0.0, "cons": 1.0})
	c.merge({"mode": RaceSession.Mode.TIME_TRIAL, "track": d.track, "weather": int(d.weather), "hour": float(d.hour), "hour_speed": 0.0, "vehicle": d.car, "look": Look.of({"paint": VehicleSpec.peek(d.car).default_paint}),
		"uid": 0, "trial": true, "rivals": f.size(), "field": f, "order": range(f.size() + 1) if f.size() else [], "seed": 7, "skill": id, "demo": demo}, true)
	return c


static var _lines := {}


## Lo que dice el instructor con esa clave
static func line(k: String) -> String:
	if _lines.is_empty():
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/instructor.json"))
		if j is Dictionary: _lines = j
	return str(_lines.get(k, ""))
