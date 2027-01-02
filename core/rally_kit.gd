class_name RallyKit
extends RefCounted
## Preparación de rally: qué coches la admiten, qué piezas hay, cuánto cuestan y qué cambian de verdad en la física.
## Lo montado se guarda en el coche como c.rally = {kit, susp, guard, hb, pods, flaps, scoop, spare, own: {pieza: [opciones compradas]}, on}

const MAX_MASS := 1750
const MIN_MASS := 600
const MAX_WIDTH := 1.97
## pieza, nombre, opciones [nombre, precio fijo, parte del precio del coche, qué hace]
const PARTS := [
	["kit", "Jaula y seguridad", [["Jaula, baquets y arneses", 5200, 0.06, "Obligatoria para correr. +95 kg con el copiloto; los golpes hacen un 30 % menos de daño"]]],
	["susp", "Suspensión de rally", [["De asfalto", 3600, 0.05, "Firme y con más recorrido que la de circuito"], ["De tierra", 4800, 0.065, "Sube el coche 4 cm, traga baches y agarra más en lo suelto"], ["De largo recorrido", 8600, 0.11, "Sube el coche 6 cm: los saltos dejan de romper cosas"]]],
	["guard", "Cubrecárter", [["De aluminio", 850, 0.01, "Los bajos sufren la mitad con piedras y saltos"], ["De acero y kevlar", 2400, 0.03, "Los bajos sufren la quinta parte. +13 kg"]]],
	["hb", "Freno de mano hidráulico", [["Hidráulico", 1300, 0.015, "Bloquea atrás al instante: para girar en las horquillas"]]],
	["pods", "Focos", [["Dos en el paragolpes", 620, 0.0, "Alargan la luz en los tramos de noche"], ["Cuatro sobre el capó", 1850, 0.0, "Mucha más luz de lejos, algo de freno al aire"], ["Rampa de seis", 3300, 0.0, "Para los tramos de noche a fondo"]]],
	["spare", "Rueda de repuesto", [["Repuesto, gato y pistola", 700, 0.0, "Si pinchas en un tramo, para y pulsa el botón de volver al camino: se cambia en 25 s"]]],
	["flaps", "Faldillas", [["Tras las cuatro ruedas", 260, 0.0, "Solo estética: menos piedras a la carrocería"]]],
	["scoop", "Toma de aire en el techo", [["Con trampilla", 390, 0.0, "Solo estética: aire fresco para el piloto"]]],
]
const TRACK_ONLY := ["Monoplaza", "Monoplaza clásico", "Prototipo", "Prototipo de montaña", "GT3", "GT de carreras", "Turismo de carreras", "Stock car", "Time attack", "Ligero de circuito", "Track day", "Clásico de carreras"]
const TOO_LOW := ["Superdeportivo", "Hiperdeportivo"]
const NO_RULES := ["Clásico de preguerra", "Hot rod", "Camión de raid", "Furgoneta", "Monovolumen", "Servicio público", "Lujo", "Clásico de lujo", "Pick-up", "Pick-up deportiva", "Buggy"]
## Clase de rally: nombre y hasta qué índice llega
const GROUPS := [["R4", 480], ["R3", 680], ["R2", 800], ["R1", 9999]]


## Los coches de rally de catálogo ya vienen con la jaula puesta
static func factory(sp: VehicleSpec) -> bool: return sp.category in ["Rally", "Rallycross"]


## Por qué un coche no sirve para rally ("" si sirve)
static func why_not(sp: VehicleSpec) -> String:
	if sp.bike: return "Es una moto, y los rallies son de coches"
	if sp.is_electric(): return "El reglamento de rally solo admite motores de combustión"
	if sp.category in TRACK_ONLY: return "Es un coche de circuito: va a ras de suelo y sin recorrido de suspensión"
	if sp.category in TOO_LOW: return "Va demasiado bajo: se dejaría la panza en la primera piedra"
	if sp.category in NO_RULES: return "No hay reglamento de rally para este tipo de carrocería"
	if not sp.body_roof(): return "Es descapotable: sin techo no se puede montar la jaula"
	if sp.mass > MAX_MASS: return Loc.f("Pesa %d kg y el máximo son %d", [roundi(sp.mass), MAX_MASS])
	if sp.mass < MIN_MASS: return "Es demasiado ligero para llevar la jaula y a dos personas"
	if sp.dimensions.x > MAX_WIDTH: return Loc.f("Mide %.2f m de ancho: no cabe por los tramos", sp.dimensions.x)
	return ""


static var _ok := PackedStringArray()
static func eligible() -> PackedStringArray:
	if _ok.is_empty():
		for id in VehicleSpec.list_ids(): if why_not(VehicleSpec.peek(id)) == "": _ok.append(id)
	return _ok


static func part(k: String) -> Array:
	for p in PARTS: if p[0] == k: return p
	return []


static func has_kit(c: Dictionary) -> bool:
	return int(c.get("rally", {}).get("kit", 0)) > 0


static func fitted(c: Dictionary, k: String) -> int:
	return int(c.get("rally", {}).get(k, 0))


static func owned(c: Dictionary, k: String, opt: int) -> bool:
	for o in c.get("rally", {}).get("own", {}).get(k, []): if int(o) == opt: return true
	return false


static func price(sp: VehicleSpec, k: String, opt: int) -> int:
	var o: Array = part(k)[2][opt - 1]
	if k == "kit" and factory(sp): return 0
	return int(roundf((o[1] + minf(sp.price, 400000.0) * o[2]) / 10.0) * 10.0)


## Compra una pieza y la deja montada (si ya es tuya, solo la monta). opt = 0 la quita, y se queda en el almacén.
static func fit(uid: int, k: String, opt: int) -> bool:
	var c := Career.car(uid)
	var p := part(k)
	if c.is_empty() or Rally.locked(uid) or p.is_empty() or opt < 0 or opt > p[2].size(): return false
	var sp := VehicleSpec.peek(c.id)
	if why_not(sp) != "" or (k != "kit" and opt > 0 and not has_kit(c)): return false
	if opt > 0 and not owned(c, k, opt):
		var n := price(sp, k, opt)
		if not Career.spend(n, Loc.f("Rally: %s", p[2][opt - 1][0])): return false
		if not c.has("rally"): c.rally = {"own": {}, "on": false}
		if not c.rally.own.has(k): c.rally.own[k] = []
		c.rally.own[k].append(opt)
		c.invested = int(c.get("invested", 0)) + n
	if not c.has("rally"): return false
	if opt == 0: c.rally.erase(k)
	else: c.rally[k] = opt
	Career.check_achievements()
	SaveGame.save_game()
	return true


## Un equipo completo y sensato para el piso, para los rivales y para las pruebas
static func standard(surface: String, level := 1) -> Dictionary:
	return {"kit": 1, "susp": 1 if surface == "asfalto" else 3 if level >= 2 else 2, "guard": 1 if level < 2 else 2, "hb": 1, "flaps": 1, "pods": 0, "scoop": 1, "spare": 1}


## Neumático que pide cada tramo
static func tyre_for(sd: StageData) -> String:
	return tyre_on(sd.surface)


static func tyre_on(surface: String) -> String:
	return "Nieve con clavos" if surface == "nieve" else "Rally asfalto" if surface == "asfalto" else "Tierra blanda"


## Solo lo que cambia algo: lo que va a la ficha del coche y a su aspecto
static func worn(c: Dictionary) -> Dictionary:
	var r := {}
	for p in PARTS:
		var v := fitted(c, p[0])
		if v > 0: r[p[0]] = v
	if c.get("rally", {}).has("flapc"): r.flapc = int(c.rally.flapc)
	return r


## Cambia la ficha: peso, altura, recorridos, resistencia a los golpes, freno de mano…
static func apply(sp: VehicleSpec, r: Dictionary) -> void:
	var g := func(k: String) -> int: return int(r.get(k, 0))
	if g.call("kit") > 0:
		sp.mass += 95.0
		sp.armour = 0.70
	var s: int = g.call("susp")
	if s > 0:
		var mm: float = [0.0, -0.006, 0.038, 0.058][s]
		sp.freq_front *= [1.0, 1.10, 0.98, 0.94][s]
		sp.freq_rear *= [1.0, 1.10, 0.98, 0.94][s]
		sp.arb_front *= [1.0, 1.18, 0.82, 0.72][s]
		sp.arb_rear *= [1.0, 1.18, 0.82, 0.72][s]
		sp.damp_bump *= [1.0, 1.08, 1.20, 1.30][s]
		sp.damp_rebound *= [1.0, 1.08, 1.06, 1.10][s]
		sp.cg_height += mm
		sp.wheel_y -= mm
		sp.load_sens *= [1.0, 0.95, 1.0, 1.0][s]
		sp.travel = maxf(sp.travel + [0.0, 0.015, 0.060, 0.095][s], 9.81 / pow(TAU * minf(sp.freq_front, sp.freq_rear), 2.0) + 0.09)
		sp.loose_k *= [1.0, 1.0, 1.035, 1.05][s]
		sp.land_k = [1.0, 0.8, 0.45, 0.2][s]
	var gd: int = g.call("guard")
	sp.sump_k = [1.0, 0.5, 0.2][gd]
	sp.mass += [0.0, 7.0, 13.0][gd]
	if g.call("hb") > 0: sp.handbrake_torque *= 1.7
	sp.mass += [0.0, 3.0, 5.0, 7.0][g.call("pods")]
	sp.cda += [0.0, 0.003, 0.012, 0.016][g.call("pods")]
	if g.call("spare") > 0: sp.mass += 17.0


static var _ix := {}
static var _ref := {}
## Índice de rally: lo que tardaría en un tramo de tierra y en otro de asfalto, con las ruedas de cada piso
static func index(id: String, tune: Dictionary) -> int:
	var key := hash([id, tune.get("eng", ""), tune.get("up", {}), tune.get("rally", {}), tune.get("setup", {}), tune.get("look", {})])
	if _ix.has(key): return _ix[key]
	var t := tune.duplicate()
	var k := 0.0
	for q in [["cortijo", "Tierra blanda", 139.0], ["cala", "Rally asfalto", 154.0]]:
		t.compound = q[1]
		var sp := VehicleSpec.load_id(id)
		sp.apply_tune(t)
		if not _ref.has(q[0]): _ref[q[0]] = StageData.load_stage(q[0], false)
		k += 0.5 * Perf.stage(sp, _ref[q[0]])[-1] / q[2]
	_ix[key] = clampi(roundi(100.0 + 850.0 * (1.23 - k) / 0.28), 20, 999)
	return _ix[key]


static var _stock := {}
## Índices ya calculados con el equipo normal y cuatro niveles de preparación (data/rally/cars.json)
static func table() -> Dictionary:
	if _stock.is_empty():
		VehicleSpec.lock.lock()
		if _stock.is_empty(): _stock = JSON.parse_string(FileAccess.get_file_as_string("res://data/rally/cars.json"))
		VehicleSpec.lock.unlock()
	return _stock


const UP_LEVELS := [{}, {"engine": 1, "brakes": 1, "gear": 1, "weight": 1}, {"engine": 2, "brakes": 2, "gear": 2, "weight": 2, "lsd": 1}, {"engine": 3, "turbo": 1, "brakes": 3, "gear": 3, "weight": 3, "lsd": 1}]


static func group_of(i: int) -> String:
	for g in GROUPS: if i < g[1]: return g[0]
	return "R1"
