class_name Engines
extends RefCounted
## Cambio de motor: qué motores se venden sueltos, cuáles caben en cada coche y qué le pasa al coche al montarlos.
## Los motores y el hueco de cada coche están en data/motores.json (tools/gen_swaps.py). Un motor cambia el par, el régimen, el peso
## y su reparto, la altura del centro de gravedad, la caja, el desarrollo, la inercia y el sonido: todo lo demás lo hace la física.

## lo que se admite de más, en metros: hasta ahí se hace sitio cortando y soldando
const WORK := 0.05
## caballos por tonelada por debajo de los cuales el coche no se movería con soltura
const WEAK := 24.0
const STORE := 12
## clave, nombre del filtro, tipos de despiece
const FAMILIES := [["", "Todos los que caben", []], ["corto", "2 y 3 cilindros", ["i2", "i3"]], ["i4", "4 en línea", ["i4"]], ["v4", "V4", ["v4"]], ["i5", "5 en línea", ["i5"]], ["i6", "6 en línea", ["i6"]], ["v6", "V6", ["v6"]],
	["h", "Bóxer", ["h4", "h6"]], ["rot", "Rotativo", ["rot"]], ["v8", "V8", ["v8"]], ["v10", "V10", ["v10"]], ["v12", "V12", ["v12"]]]
const DIM := ["largo", "ancho", "alto"]
const PLACE := {"delante": "Delante, a lo largo", "atravesado": "Delante, atravesado", "central": "En el centro", "detras": "Detrás del eje"}
## altura del centro de gravedad de cada tipo de motor
const LOW := {"h4": 0.32, "h6": 0.32, "rot": 0.33, "v12": 0.42, "v10": 0.42, "v8": 0.42, "v6": 0.42, "v4": 0.38}
const FULL := "Almacén lleno: vende antes algún motor"
static var _d := {}


static func data() -> Dictionary:
	if _d.is_empty():
		VehicleSpec.lock.lock()
		if _d.is_empty(): _d = JSON.parse_string(FileAccess.get_file_as_string("res://data/motores.json"))
		VehicleSpec.lock.unlock()
	return _d


static func ids() -> Array: return data().engines.keys()
static func exists(e: String) -> bool: return e != "" and data().engines.has(e)
static func of(e: String) -> Dictionary: return data().engines[e]
static func bay(car: String) -> Dictionary: return data().cars.get(car, {"no": "Este coche no admite otro motor"})
static func name_of(e: String) -> String: return Loc.f("%s %s", [of(e).maker, of(e).name])


static func power(e: String) -> int:
	var best := 0.0
	for q in of(e).torque: best = maxf(best, float(q[0]) * float(q[1]) / 7023.5)
	return roundi(best)


static var _b := {}
## Ficha del coche con ese motor y sin más preparación. Compartida: solo para leer.
static func base(car: String, e := "") -> VehicleSpec:
	if not exists(e) or closed(car) != "": return VehicleSpec.peek(car)
	var k := car + "+" + e
	VehicleSpec.lock.lock()
	if not _b.has(k):
		_b[k] = VehicleSpec.load_id(car)
		apply(_b[k], e)
	var s: VehicleSpec = _b[k]
	VehicleSpec.lock.unlock()
	return s


static func base_of(c: Dictionary) -> VehicleSpec: return base(c.id, mounted(c))


# --- ¿Cabe? ------------------------------------------------------------------------------------------------------------------
## Por qué este coche no admite ningún otro motor, o nada
static func closed(car: String) -> String: return String(bay(car).get("no", ""))


## Lo que sobra (o falta, en negativo) en cada medida, en centímetros
static func gaps(car: String, e: String) -> Array:
	var b: Array = bay(car).bay
	var s: Array = of(e).size
	return range(3).map(func(i: int) -> int: return floori((float(b[i]) - float(s[i])) * 100.0 + 0.01))


## Lo que le falta al hueco: «3 cm de largo y 4 cm de alto» ("" si hay sitio)
static func lack(car: String, e: String) -> String:
	if closed(car) != "": return ""
	var g := gaps(car, e)
	var bad := range(3).filter(func(i: int) -> bool: return int(g[i]) < -roundi(WORK * 100.0)).map(func(i: int) -> String: return Loc.f("%d cm de %s", [-int(g[i]), DIM[i]]))
	return "" if bad.is_empty() else (Loc.list(bad, Loc.t(" y ")) if bad.size() < 3 else Loc.f("%s, %s y %s", bad))


## Por qué no se le puede montar ("" si se puede)
static func why_not(car: String, e: String) -> String:
	if closed(car) != "": return closed(car)
	var l := lack(car, e)
	if l != "": return Loc.f("No cabe: le faltan %s", l)
	var m := VehicleSpec.peek(car).mass - float(bay(car).kg) + float(of(e).kg)
	if power(e) / (m / 1000.0) < WEAK: return Loc.f("Con %d CV no podría ni con las cuestas", power(e))
	return ""


static func fits(car: String, e: String) -> bool: return why_not(car, e) == ""


## Centímetros que hay que ganar cortando chapa (0 si entra tal cual)
static func work(car: String, e: String) -> int:
	var t := 0
	for g in gaps(car, e): t += maxi(0, -int(g))
	return t


static func list_for(car: String) -> Array: return ids().filter(func(e: String) -> bool: return fits(car, e))


# --- Montarlo en la ficha ------------------------------------------------------------------------------------------------------
## Velocidad (m/s) a la que esos caballos ya no pueden más
static func _top(cv: float, sp: VehicleSpec) -> float:
	var p := cv * 735.5 * sp.efficiency
	var v := 40.0
	for i in 12: v = maxf(5.0, v - (0.6 * sp.cda * v * v * v + sp.mass * 9.81 * 0.013 * v - p) / (1.8 * sp.cda * v * v + sp.mass * 9.81 * 0.013))
	return v


static func apply(sp: VehicleSpec, e: String) -> void:
	if not exists(e) or closed(sp.id) != "": return
	var d := of(e)
	var b := bay(sp.id)
	var red0 := sp.redline
	var top0 := _top(sp.peak_power().x, sp)
	var first0 := red0 / (sp.ratios[0] * sp.final_drive)
	var long0 := red0 * TAU / 60.0 * sp.wheel_radius / (sp.ratios[-1] * sp.final_drive) / top0      # desarrollo del coche: cuánto se pasa o se queda corto en la última
	# peso, dónde cae y a qué altura
	var a := float(b.kg)
	var n := float(d.kg)
	var m := sp.mass - a + n
	var at := clampf((sp.rear_z - float(sp.vis.engine_z)) / (sp.rear_z - sp.front_z), -0.25, 1.15)
	var f0 := sp.weight_front
	sp.weight_front = clampf((sp.mass * f0 + (n - a) * at) / m, 0.25, 0.72)
	var low := func(k: String) -> float: return float(LOW.get(k, 0.45))
	sp.cg_height = clampf((sp.mass * sp.cg_height - a * low.call(b.k) + n * low.call(d.kind)) / m, 0.18, 1.2)
	# los muelles son los de antes: con más peso encima, el eje queda más blando
	sp.freq_front *= clampf(sqrt(sp.mass * f0 / (m * sp.weight_front)), 0.82, 1.15)
	sp.freq_rear *= clampf(sqrt(sp.mass * (1.0 - f0) / (m * (1.0 - sp.weight_front))), 0.82, 1.15)
	sp.travel = maxf(sp.travel, 9.81 / pow(TAU * minf(sp.freq_front, sp.freq_rear), 2.0) + 0.075)
	sp.mass = m
	# el motor
	sp.idle_rpm = d.idle
	sp.redline = d.redline
	sp.limiter = d.limiter
	sp.engine_inertia = d.inertia
	sp.torque_curve = (d.torque as Array).duplicate(true)
	sp.turbo_share = d.turbo[0]
	sp.turbo_lag = d.turbo[1]
	var nm := sp.peak_torque().x
	sp.friction_base = nm * 0.033
	sp.friction_rpm = nm * 1.15e-5
	sp.clutch_torque = nm * 1.55
	# la caja: la del motor si tiene más marchas; si no, la del coche
	if int(d.gears) > sp.ratios.size(): sp.ratios = _ratios(sp.ratios[0], sp.ratios[-1], int(d.gears))
	sp.shift_time = minf(sp.shift_time, float(d.shift))
	sp.final_drive = sp.redline * TAU / 60.0 * sp.wheel_radius / (sp.ratios[-1] * clampf(long0, 0.98, 1.35) * _top(sp.peak_power().x, sp))
	# con un desarrollo tan largo, la primera se estira: se acorta para poder salir sin quemar el embrague
	var first := sp.redline / (sp.ratios[0] * sp.final_drive)
	var most := maxf(first0 * 1.25, 60.0 / 3.6 / sp.wheel_radius * 60.0 / TAU)
	if first > most: sp.ratios = _ratios(sp.ratios[0] * first / most, sp.ratios[-1], sp.ratios.size())
	# lo que se ve y lo que se oye
	sp.sound_bank = d.bank
	sp.tone = d.tone
	sp.tech = sp.tech.duplicate()
	sp.tech.engine = d.tech
	sp.tech.aspiration = d.asp
	sp.tech.gearbox = Loc.f("%d marchas", sp.ratios.size())
	sp.swapped = e
	sp.index = _index(sp)


static var _ix := {}
## Índice con el motor nuevo: el de serie más lo que cambia la vuelta calculada. Se hace una vez por pareja.
static func _index(sp: VehicleSpec) -> int:
	var k := sp.id + "+" + sp.swapped
	if not _ix.has(k):
		var td := Cups._home().coarse()
		_ix[k] = clampi(VehicleSpec.peek(sp.id).index + Perf.index(sp, td) - Perf.index(VehicleSpec.load_id(sp.id), td), 50, 999)
	return _ix[k]


static var _sp := {}
## [0-100 en segundos (0 si no llega), velocidad máxima en km/h] de una ficha, ajustado con lo que hizo ese coche de serie en el banco de pruebas
static func figures(sp: VehicleSpec) -> Array:
	var s := VehicleSpec.peek(sp.id)
	if not _sp.has(sp.id):
		var a := Perf.sprint(s)
		_sp[sp.id] = [s.t_0_100 / a[0] if a[0] > 0.0 and s.t_0_100 > 0.0 else 1.1, s.v_max / a[2]]
	var q := Perf.sprint(sp)
	return [q[0] * _sp[sp.id][0], q[2] * _sp[sp.id][1]]


## Escalonamiento progresivo entre la primera y la última: los saltos se acortan al subir
static func _ratios(first: float, last: float, n: int) -> PackedFloat64Array:
	var w := []
	var s := 0.0
	for i in n - 1:
		w.append(1.0 + 0.7 * (1.0 - float(i) / maxi(1, n - 2)))
		s += w[i]
	var r := PackedFloat64Array([first])
	for i in n - 1: r.append(r[-1] * pow(last / first, w[i] / s))
	return r


# --- Dinero y almacén ------------------------------------------------------------------------------------------------------------
## Motores que has sacado de tus coches: [{"id", "up": {engine, turbo}, "dmg"}]
static func store() -> Array:
	if not SaveGame.data.has("engines"): SaveGame.data.engines = []
	return SaveGame.data.engines


## El motor que lleva un coche del garaje ("" si es el suyo)
static func mounted(c: Dictionary) -> String:
	var e: Variant = c.get("eng", "")
	return e if e is String and exists(e) and closed(c.id) == "" else ""


## Mano de obra: soportes, caja, cableado… y, si no entra tal cual, la chapa
static func labour(car: String, e: String) -> int:
	if e == "": return 600
	var t := 700.0 + 0.03 * float(of(e).price)
	if of(e).kind != bay(car).k: t += 600.0
	var w := work(car, e)
	if w > 0: t += 900.0 + 300.0 * w
	return int(roundf(t / 50.0) * 50.0)


static func used_price(q: Dictionary) -> int:
	return int(roundf(float(of(q.id).price) * 0.5 * (1.0 - 0.5 * clampf(float(q.get("dmg", 0.0)), 0.0, 1.0)) / 10.0) * 10.0) + int(roundf(0.3 * prep({"id": "", "eng": q.id, "up": q.get("up", {})}) / 10.0) * 10.0)


## Lo que hay metido en mejoras del motor
static func prep(c: Dictionary) -> int:
	var t := 0
	for k in VehicleSpec.IN_ENGINE:
		var lv := int(c.get("up", {}).get(k, 0))
		if lv > 0: t += Career.upgrade_price({"id": c.id, "eng": c.get("eng", "")}, k, lv)
	return t


## Lo que aporta el motor al precio de venta del coche
static func value(c: Dictionary) -> float:
	return float(of(mounted(c)).price) * 0.42 if mounted(c) != "" else 0.0


## Valor con el que se calculan reparaciones y mejoras del motor: a un coche barato con un V12 se le cobra como lo que lleva
static func worth(c: Dictionary) -> float:
	var v := float(VehicleSpec.peek(c.id).price) if c.id != "" else 0.0
	var e: String = c.get("eng", "")
	return maxf(v, float(of(e).price) * 2.2) if exists(e) else v


## Por qué no se puede tocar el motor de este coche ahora mismo
static func busy(c: Dictionary) -> String:
	if closed(c.id) != "": return closed(c.id)
	if Rally.locked(int(c.uid)): return "Está en parque cerrado"
	if mounted(c) != "" and store().size() >= STORE: return FULL
	return ""


## from: puesto del almacén, o -1 para comprarlo nuevo. e = "" es volver al motor de serie.
static func cost(c: Dictionary, e: String, from := -1) -> int:
	return labour(c.id, e) + (int(of(e).price) if e != "" and from < 0 else 0)


static func cannot_fit(c: Dictionary, e: String, from := -1) -> String:
	var w := busy(c)
	if w != "" and not (from >= 0 and w == FULL): return w
	if e == "": return "Ya lleva su motor" if mounted(c) == "" else ("" if Career.money() >= cost(c, e) else Loc.f("Te faltan %s", Career.fmt(cost(c, e) - Career.money())))
	w = why_not(c.id, e)
	if w != "": return w
	if from < 0 and mounted(c) == e: return "Es el que lleva"
	return "" if Career.money() >= cost(c, e, from) else Loc.f("Te faltan %s", Career.fmt(cost(c, e, from) - Career.money()))


## Saca el motor que lleva (con sus mejoras y sus daños) y monta otro. El de serie siempre se queda guardado con el coche.
static func fit(uid: int, e: String, from := -1) -> bool:
	var c := Career.car(uid)
	if c.is_empty() or (from >= 0 and (from >= store().size() or store()[from].id != e)) or cannot_fit(c, e, from) != "": return false
	if not Career.spend(cost(c, e, from), Loc.f("Motor: %s en el %s", [name_of(e), VehicleSpec.peek(c.id).model]) if e != "" else Loc.f("Motor de serie: %s", VehicleSpec.peek(c.id).model)): return false
	var old := {"up": {}, "dmg": float(c.dmg.engine)}
	var up: Dictionary = c.get("up", {})
	var inv := prep(c)
	for k in VehicleSpec.IN_ENGINE:
		if up.has(k): old.up[k] = up[k]
		up.erase(k)
	var new: Dictionary = {}
	if e == "":
		new = c.get("stock", {})
		c.erase("stock")
	elif from >= 0:
		new = store()[from]
		store().remove_at(from)
	if mounted(c) == "": c.stock = old
	else:
		old.id = mounted(c)
		store().append(old)
	for k in new.get("up", {}): up[k] = int(new.up[k])
	if up.is_empty(): c.erase("up")
	else: c.up = up
	c.dmg.engine = float(new.get("dmg", 0.0))
	if e == "": c.erase("eng")
	else: c.eng = e
	c.invested = maxi(0, int(c.get("invested", 0)) - inv + prep(c))
	if e != "":
		var st: Dictionary = SaveGame.data.stats
		st.swaps = int(st.get("swaps", 0)) + 1
		st.swap_cv = maxi(int(st.get("swap_cv", 0)), power(e) - roundi(VehicleSpec.peek(c.id).peak_power().x))
	Career.check_achievements()
	SaveGame.save_game()
	return true


static func sell(i: int) -> bool:
	if i < 0 or i >= store().size(): return false
	var q: Dictionary = store()[i]
	Career.earn_sale(used_price(q), Loc.t("Motor vendido: ") + name_of(q.id))
	store().remove_at(i)
	SaveGame.save_game()
	return true


## Al abrir una partida: fuera los motores que ya no existan
static func clean(d: Dictionary) -> void:
	if not d.get("engines") is Array: d.engines = []
	d.engines = (d.engines as Array).filter(func(q: Variant) -> bool: return q is Dictionary and q.get("id") is String and exists(q.id)).slice(0, STORE)
	for c in d.garage + Outlaw.held().map(func(q: Dictionary) -> Dictionary: return q.car):
		if not c.has("eng") or (c.eng is String and exists(c.eng) and closed(c.id) == ""): continue
		c.erase("eng")
		var s: Dictionary = c.get("stock", {})
		for k in s.get("up", {}):
			if not c.has("up"): c.up = {}
			c.up[k] = s.up[k]
		c.erase("stock")
