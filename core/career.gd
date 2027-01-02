class_name Career
extends RefCounted
## Economía y progresión: garaje, compras, taller, premios, licencias, medallas, logros y desafíos.
## Todo son funciones sobre SaveGame.data, sin interfaz, para poder probarlas solas.

const START_MONEY := 25000
const START_SLOTS := 3
const MAX_SLOTS := 24
const CLASSES := ["D", "C", "B", "A", "S", "R"]
## premio al ganador por vuelta, según la clase del coche con el que corres
const LAP_PRIZE := {"D": 900, "C": 1200, "B": 1700, "A": 2500, "S": 4200, "R": 6500}
const POS_FACTOR := [1.0, 0.72, 0.55, 0.44, 0.36, 0.30, 0.25, 0.21, 0.18, 0.15, 0.13, 0.11]
const DIFF_FACTOR := [0.70, 1.0, 1.35, 1.75]
## licencia: precio y nivel de piloto necesario
const LICENCES := {"D": [0, 1], "C": [0, 1], "B": [4000, 3], "A": [10000, 6], "S": [35000, 12], "R": [90000, 18]}
## medalla: nombre, tiempo máximo respecto a la vuelta de referencia calculada para tu coche, premio en vueltas de premio
const MEDALS := [["Bronce", 1.26, 1.0], ["Plata", 1.16, 2.0], ["Oro", 1.09, 4.0]]
const TYRE_PRICE := {"Económico": 320, "Clásico": 420, "Todoterreno": 480, "Deportivo": 640, "Altas prestaciones": 980, "Semislick": 1500, "Slick": 2600, "Lluvia": 1200, "Invierno": 760, "Drag": 2900, "Moto calle": 260, "Moto deportiva": 420, "Moto slick": 1100, "Moto lluvia": 640, "Moto mixta": 300, "Moto tacos": 280, "Moto custom": 340, "Rally asfalto": 1450, "Tierra blanda": 1150, "Tierra dura": 1250, "Nieve con clavos": 1350}
const PARTS := [["engine", "Motor", 900, 0.10], ["gearbox", "Cambio", 600, 0.06], ["aero", "Carrocería", 400, 0.05], ["suspension", "Dirección y suspensión", 350, 0.035]]


# --- Dinero ------------------------------------------------------------------------------------
static func money() -> int:
	return int(SaveGame.data.money)


static func earn(n: int, what: String) -> void:
	if n <= 0: return
	SaveGame.data.money = money() + n
	SaveGame.data.stats.earned = int(SaveGame.data.stats.earned) + n
	_note(n, what)
	Outlaw.garnish(n)


## Paga si hay saldo. No guarda: lo hace quien completa la operación, para que cobro y compra vayan juntos.
static func spend(n: int, what: String) -> bool:
	if n < 0 or money() < n: return false
	SaveGame.data.money = money() - n
	SaveGame.data.stats.spent = int(SaveGame.data.stats.spent) + n
	if n > 0: _note(-n, what)
	return true


## Gastos que no son un coche: sin ninguno en el garaje hay que reservar lo que cuesta el más barato.
static func spend_extra(n: int, what: String) -> bool:
	if garage().is_empty() and money() - n < cheapest(): return false
	return spend(n, what)


## Lo que se puede gastar en cosas que no son un coche que ande
static func free_money() -> int:
	return maxi(0, money() - (cheapest() if garage().is_empty() else 0))


static func _note(n: int, what: String) -> void:
	var l: Array = SaveGame.data.ledger
	l.push_front([Time.get_date_string_from_system(), what, n])
	if l.size() > 40: l.resize(40)


## «1 vuelta», «3 vueltas»
static func n_of(n: int, one: String, many: String) -> String:
	return Loc.n_of(n, one, many)


static func fmt(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = Loc.dot + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("-" if n < 0 else "") + s + out + " Cr"


# --- Garaje --------------------------------------------------------------------------------------
static func new_car(id: String, paint: int) -> Dictionary:
	var sp := VehicleSpec.load_id(id) if VehicleSpec.exists(id) else null
	var comp := sp.stock_compound if sp else "Deportivo"
	var n := {"uid": 0, "id": id, "paint": paint, "km": 0.0, "races": 0, "wins": 0, "paid": 0,
		"dmg": {"engine": 0.0, "gearbox": 0.0, "aero": 0.0, "suspension": 0.0, "wheels": [0.0, 0.0, 0.0, 0.0]},
		"compound": comp, "sets": {comp: [0.0, 0.0, 0.0, 0.0]}, "setups": [{}, {}, {}], "setup": -1}
	if sp and RallyKit.factory(sp): n.rally = {"kit": 1, "own": {"kit": [1]}, "on": false}
	return n


static func garage() -> Array:
	return SaveGame.data.garage


## Plazas ocupadas: un coche en el depósito municipal sigue teniendo la suya
static func taken() -> int:
	return garage().size() + Outlaw.held().size()


static func full() -> bool:
	return taken() >= int(SaveGame.data.slots)


static func car(uid: int) -> Dictionary:
	for c in garage():
		if int(c.uid) == uid: return c
	return {}


static func current() -> Dictionary:
	return car(int(SaveGame.data.current))


## Apunta un caballito; true si es el más largo hasta ahora
static func wheelie(m: float) -> bool:
	var s: Dictionary = SaveGame.data.stats
	if m <= float(s.get("wheelie", 0.0)): return false
	s.wheelie = snappedf(m, 0.1)
	return true


static func is_bike(c: Dictionary) -> bool: return VehicleSpec.is_bike(str(c.get("id", "")))


static func owns(id: String) -> bool:
	return garage().any(func(c: Dictionary) -> bool: return c.id == id)


static func select(uid: int) -> void:
	if car(uid).is_empty(): return
	SaveGame.data.current = uid
	SaveGame.save_game()


## Ajustes con los que sale a pista un coche del garaje
## rally: en un tramo se monta siempre lo de rally; fuera, solo si se ha pedido llevarlo puesto
static func tune_of(c: Dictionary, rally := false) -> Dictionary:
	var t := {"compound": c.compound, "wear": c.sets.get(c.compound, [0, 0, 0, 0]), "damage": c.dmg}
	if Engines.mounted(c) != "": t.eng = c.eng
	if not c.get("up", {}).is_empty(): t.up = c.up
	if not c.get("look", {}).is_empty(): t.look = c.look
	if not c.get("map", {}).is_empty(): t.map = c.map
	if c.has("nos"): t.nos = c.nos
	if int(c.setup) >= 0: t.setup = c.setups[int(c.setup)]
	if RallyKit.has_kit(c) and (rally or bool(c.rally.get("on", false))): t.rally = RallyKit.worn(c)
	return t


static func spec_of(c: Dictionary) -> VehicleSpec:
	return Perf.tuned(c.id, tune_of(c))


## Por qué no se puede comprar ahora mismo ("" si se puede)
static func cannot_buy(id: String, extra := 0) -> String:
	var sp := VehicleSpec.load_id(id)
	if full(): return "Garaje lleno"
	if money() < sp.price + extra: return Loc.f("Te faltan %s", fmt(sp.price + extra - money()))
	return ""


static func buy(id: String, paint: int) -> int:
	if not VehicleSpec.exists(id): return 0
	var sp := VehicleSpec.load_id(id)
	var extra := paint_surcharge(paint)
	if cannot_buy(id, extra) != "" or not spend(sp.price + extra, Loc.t("Compra: ") + sp.display_name()): return 0
	var c := new_car(id, paint)
	c.uid = int(SaveGame.data.next_uid)
	c.paid = sp.price + extra
	SaveGame.data.next_uid = c.uid + 1
	garage().append(c)
	SaveGame.data.current = c.uid
	SaveGame.data.stats.bought = int(SaveGame.data.stats.bought) + 1
	check_achievements()
	SaveGame.save_game()
	return c.uid


static func sell_value(c: Dictionary) -> int:
	var sp := VehicleSpec.load_id(c.id)
	var base := sp.price * 0.65
	if c.has("rest"): base = sp.price * (0.30 + 0.60 * float(c.rest.q)) * (1.12 if c.rest.story == "granero" else 1.0) * 0.85      # restaurado en el taller: algo menos que en la subasta
	var v := (base + Engines.value(c) + 0.30 * float(c.get("invested", 0))) * (1.0 - 0.25 * clampf(float(c.km) / 3000.0, 0.0, 1.0)) - repair_cost(c)
	if c.has("gift"): return int(roundf(maxf(v * 0.25, 100.0) / 10.0) * 10.0)      # un coche ganado es un trofeo: se revende por la cuarta parte
	return int(roundf(maxf(v, sp.price * 0.10) / 10.0) * 10.0)


static var _cheapest := 0
static func cheapest() -> int:
	if _cheapest == 0:
		_cheapest = 1 << 40
		for id in VehicleSpec.list_ids(): _cheapest = mini(_cheapest, VehicleSpec.peek(id).price)
	return _cheapest


## Vender el último coche solo se permite si con lo que queda se puede comprar otro: nadie se queda sin poder jugar.
static func cannot_sell(c: Dictionary) -> String:
	if Rally.locked(int(c.uid), true): return "Está inscrito en un rally"
	if not Sponsors.of_car(int(c.uid)).is_empty(): return "Lleva publicidad contratada"
	if not is_bike(c) and garage().filter(func(q: Dictionary) -> bool: return not is_bike(q)).size() <= 1 and money() + sell_value(c) < cheapest(): return "Es tu único coche y no podrías comprar otro"
	return ""


static func sell(uid: int) -> bool:
	var c := car(uid)
	if c.is_empty() or cannot_sell(c) != "": return false
	earn_sale(sell_value(c), Loc.t("Venta: ") + VehicleSpec.peek(c.id).display_name())
	garage().erase(c)
	if int(SaveGame.data.current) == uid: SaveGame.data.current = int(garage()[0].uid) if garage().size() else 0
	SaveGame.data.stats.sold = int(SaveGame.data.stats.sold) + 1
	SaveGame.save_game()
	return true


## Una venta suma dinero pero no cuenta como ganancia de piloto
static func earn_sale(n: int, what: String) -> void:
	SaveGame.data.money = money() + n
	_note(n, what)


static func slot_price() -> int:
	var k := int(SaveGame.data.slots) - START_SLOTS + 1
	return int(roundf(5000.0 * pow(k, 1.3) / 500.0) * 500.0)


static func buy_slot() -> bool:
	if int(SaveGame.data.slots) >= MAX_SLOTS or not spend_extra(slot_price(), "Plaza de garaje"): return false
	SaveGame.data.slots = int(SaveGame.data.slots) + 1
	SaveGame.save_game()
	return true


# --- Taller ------------------------------------------------------------------------------------------
static func price_scale(sp: VehicleSpec) -> float:
	return clampf(0.85 + sp.price / 250000.0, 0.85, 2.2)


## Cuánto le falta a una parte, de 0 a 1. La carrocería cuenta también las abolladuras y los arañazos.
static func part_level(c: Dictionary, part: String) -> float:
	var d := 0.0
	if part == "wheels": for w in c.dmg.wheels: d = maxf(d, float(w))
	else: d = absf(float(c.dmg[part]))
	return maxf(d, Crash.level(Crash.checked(c.get("hits", [])))) if part == "aero" else d


static func part_cost(c: Dictionary, part: String) -> int:
	var sp := VehicleSpec.load_id(c.id)
	if part == "wheels":
		var t := 0.0
		for w in c.dmg.wheels: t += (150.0 + sp.price * 0.008) * float(w)
		return int(ceilf(t / 5.0) * 5.0)
	for p in PARTS:
		if p[0] == part: return int(ceilf((p[2] + (Engines.worth(c) if part == "engine" else float(sp.price)) * p[3]) * part_level(c, part) / 5.0) * 5.0)
	return 0


static func repair_cost(c: Dictionary) -> int:
	var t := part_cost(c, "wheels")
	for p in PARTS: t += part_cost(c, p[0])
	return t


static func damage_level(c: Dictionary) -> float:
	var m := 0.0
	for p in PARTS + [["wheels"]]: m = maxf(m, part_level(c, p[0]))
	return m


## part = "all" repara todo
static func repair(uid: int, part := "all") -> bool:
	var c := car(uid)
	if c.is_empty() or Rally.locked(uid): return false
	var n := repair_cost(c) if part == "all" else part_cost(c, part)
	if n <= 0 or not spend(n, Loc.t("Reparación: ") + VehicleSpec.peek(c.id).model): return false
	for p in PARTS:
		if part in ["all", p[0]]: c.dmg[p[0]] = 0.0
	if part in ["all", "aero"]: c.erase("hits")
	if part in ["all", "wheels"]: c.dmg.wheels = [0.0, 0.0, 0.0, 0.0]
	SaveGame.save_game()
	return true


# --- Personalización y mejoras -----------------------------------------------------------------------
static func look_cost(uid: int, l: Dictionary) -> int:
	var c := car(uid)
	return Look.cost(Look.of_car(c), l, VehicleSpec.load_id(c.id))


static func apply_look(uid: int, l: Dictionary) -> bool:
	var c := car(uid)
	if c.is_empty(): return false
	var n := look_cost(uid, l)
	if not spend(n, Loc.t("Personalización: ") + VehicleSpec.peek(c.id).model): return false
	c.paint = int(l.paint)
	var keep := {}
	for k in l:
		if not k in ["paint", "rally", "ads", "eng"] and l[k] != Look.DEF[k]: keep[k] = l[k]
	c.look = keep
	c.invested = int(c.get("invested", 0)) + n
	SaveGame.save_game()
	return true


static func upgrade_level(c: Dictionary, k: String) -> int:
	return int(c.get("up", {}).get(k, 0))


## Precio del siguiente nivel (o de uno concreto, sumando los que faltan)
static func upgrade_price(c: Dictionary, k: String, to := -1) -> int:
	var worth: float = Engines.worth(c) if k in VehicleSpec.IN_ENGINE else float(VehicleSpec.peek(c.id).price)
	var ls: Array = VehicleSpec.upgrade(k)[2]
	if is_bike(c): for u in VehicleSpec.peek(c.id).upgrades(): if u[0] == k: ls = u[2]
	var from := upgrade_level(c, k)
	var t := 0.0
	for i in range(from, clampi(to if to >= 0 else from + 1, from, ls.size())): t += ls[i][1] + worth * ls[i][2]
	return int(roundf(t / 10.0) * 10.0)


## Bajar de nivel es gratis pero no devuelve el dinero
static func set_upgrade(uid: int, k: String, to: int) -> bool:
	var c := car(uid)
	var u := VehicleSpec.upgrade(k)
	if c.is_empty() or Rally.locked(uid) or u.is_empty() or to < 0 or to > u[2].size(): return false
	if to > 0 and VehicleSpec.load_id(c.id).upgrades().filter(func(q: Array) -> bool: return q[0] == k).is_empty(): return false
	var n := upgrade_price(c, k, to)
	if to == upgrade_level(c, k) or not spend(n, Loc.t("Mejora: ") + String(u[1])): return false
	if not c.has("up"): c.up = {}
	if to == 0: c.up.erase(k)
	else: c.up[k] = to
	c.invested = int(c.get("invested", 0)) + n
	check_achievements()
	SaveGame.save_game()
	return true


static func tyre_price(sp: VehicleSpec, compound: String) -> int:
	return int(roundf(TYRE_PRICE[compound] * price_scale(sp) / 10.0) * 10.0)


static func buy_tyres(uid: int, compound: String) -> bool:
	var c := car(uid)
	if c.is_empty() or not TYRE_PRICE.has(compound) or VehicleSpec.BIKE_TYRES.has(compound) != is_bike(c) or (VehicleSpec.RALLY_TYRES.has(compound) and not RallyKit.has_kit(c)): return false
	if not spend(tyre_price(VehicleSpec.load_id(c.id), compound), Loc.t("Neumáticos: ") + compound): return false
	c.sets[compound] = [0.0, 0.0, 0.0, 0.0]
	c.compound = compound
	SaveGame.save_game()
	return true


static func fit_tyres(uid: int, compound: String) -> bool:
	var c := car(uid)
	if c.is_empty() or not c.sets.has(compound): return false
	c.compound = compound
	SaveGame.save_game()
	return true


static func wear_of(c: Dictionary, compound: String) -> float:
	var m := 0.0
	for w in c.sets.get(compound, []): m = maxf(m, float(w))
	return m


## Los acabados especiales cuestan más que un color liso
static func paint_price(i: int) -> int:
	var p: Array = CarVisual.PAINTS[i]
	if p[4] > 0.6: return 1300
	if "perlado" in p[0]: return 1600
	return 950 if p[3] >= 0.3 else 380


## Al comprar un coche los colores lisos van incluidos
static func paint_surcharge(i: int) -> int:
	return maxi(0, paint_price(i) - 380)


static func set_setup(uid: int, slot: int, values := {}) -> void:
	var c := car(uid)
	if c.is_empty(): return
	c.setup = slot
	if slot >= 0 and not values.is_empty(): c.setups[slot] = values
	SaveGame.save_game()


## Guarda cómo vuelve el coche de la pista
static func add_km(uid: int, km: float) -> void:
	if not car(uid).is_empty(): car(uid).km = float(car(uid).km) + km


static func store_condition(uid: int, v: VehicleBody, km: float) -> void:
	var c := car(uid)
	if c.is_empty(): return
	c.km = float(c.km) + km
	if v.spec.nos_cv > 0.0: c.nos = snappedf(v.nos, 0.001)
	if v.damage_enabled:
		for k in v.damage: c.dmg[k] = snappedf(float(v.damage[k]), 0.001)
		c.dmg.wheels = v.wheels.map(func(w: WheelState) -> float: return snappedf(w.damage, 0.001))
		if v is Car and CrashVisual.on():
			if (v as Car).hits().size(): c.hits = (v as Car).hits().duplicate(true)
			else: c.erase("hits")
	if v.wear_enabled or v.rough: c.sets[c.compound] = v.wheels.map(func(w: WheelState) -> float: return 1.0 if w.flat else snappedf(w.wear, 0.001))


## Coste de una parada en boxes: juego nuevo del mismo compuesto y reparación
static func pit_cost(v: VehicleBody) -> int:
	var tmp := {"id": v.spec.id, "dmg": v.damage.duplicate(), "hits": (v as Car).hits() if v is Car and v.damage_enabled else []}
	tmp.dmg.wheels = v.wheels.map(func(w: WheelState) -> float: return w.damage)
	return repair_cost(tmp) + tyre_price(v.spec, v.spec.compound)


# --- Piloto -----------------------------------------------------------------------------------------------
static func xp_for(level: int) -> int:
	return int(250.0 * pow(maxi(0, level - 1), 1.6))


static func level() -> int:
	return level_of(int(SaveGame.data.xp))


static func level_of(xp: int) -> int:
	var l := 1
	while xp >= xp_for(l + 1): l += 1
	return l


static func has_licence(k: String) -> bool:
	return k in SaveGame.data.licences


static func cannot_licence(k: String) -> String:
	if has_licence(k): return "La tienes"
	var i := CLASSES.find(k)
	if i > 0 and not has_licence(CLASSES[i - 1]): return Loc.f("Antes necesitas la licencia %s", CLASSES[i - 1])
	if level() < LICENCES[k][1]: return Loc.f("Necesitas nivel %d", LICENCES[k][1])
	if garage().is_empty(): return "Primero compra un coche"
	if money() < LICENCES[k][0]: return Loc.f("Te faltan %s", fmt(LICENCES[k][0] - money()))
	return ""


static func buy_licence(k: String) -> bool:
	if cannot_licence(k) != "" or not spend_extra(LICENCES[k][0], Loc.t("Licencia ") + k): return false
	SaveGame.data.licences.append(k)
	SaveGame.save_game()
	return true


## Suma experiencia y paga la prima de cada nivel que se sube. Devuelve [[texto, dinero], ...]
static func add_xp(n: int) -> Array:
	var a := level()
	SaveGame.data.xp = int(SaveGame.data.xp) + n
	var out := []
	for l in range(a + 1, level() + 1):
		earn(400 * l, Loc.f("Nivel %d", l))
		out.append([Loc.f("Subes al nivel %d", l), 400 * l])
	return out


# --- Premios de carrera --------------------------------------------------------------------------------------
## Premio previsto por terminar en una posición. info: laps, lap_km, cars, difficulty, class, gap (índice medio rival - tuyo), wet, night
static func prize(info: Dictionary, pos: int) -> int:
	var field := 0.35 + 0.65 * clampf((float(info.cars) - 1.0) / 7.0, 0.0, 1.0)
	var gap := 1.0 + clampf(float(info.get("gap", 0.0)) / 150.0, -0.6, 0.6)
	return int(LAP_PRIZE[info.class] * int(info.laps) * float(info.get("lap_km", 4.688)) / 4.688 * POS_FACTOR[clampi(pos - 1, 0, 11)] * DIFF_FACTOR[int(info.difficulty)] * field * gap)


## Liquida una carrera. info añade: position, start, finished, hits, penalty, fastest, pit, spec, damage_on, wear_on.
## Devuelve {lines: [[texto, dinero]], total, xp, level, done: [[texto, dinero]]}
static func race_done(info: Dictionary, uid: int) -> Dictionary:
	var st: Dictionary = SaveGame.data.stats
	var pos := int(info.position)
	var out := {"lines": [], "total": 0, "xp": 0, "done": []}
	st.races = int(st.races) + 1
	var c := car(uid)
	if not c.is_empty(): c.races = int(c.races) + 1
	var clean: bool = info.finished and int(info.hits) == 0 and float(info.penalty) == 0.0
	if info.finished:
		var base := prize(info, pos)
		out.lines.append([info.get("label", Loc.f("%dº de %d · %s", [pos, info.cars, info.get("what", n_of(int(info.laps), "vuelta", "vueltas"))])), base])
		if clean: out.lines.append(["Carrera limpia", int(base * 0.10)])
		if info.fastest and int(info.laps) >= 2: out.lines.append(["Vuelta rápida", int(base * 0.08)])
		if info.wet: out.lines.append(["Pista mojada", int(base * 0.15)])
		if info.night: out.lines.append(["De noche", int(base * 0.05)])
		if info.damage_on: out.lines.append(["Daños activados", int(base * 0.10)])
		var won := pos == 1 and int(info.cars) > 1
		if won:
			st.wins = int(st.wins) + 1
			if not c.is_empty(): c.wins = int(c.wins) + 1
			if clean: st.clean_wins = int(st.clean_wins) + 1
			if info.wet: st.wet_wins = int(st.wet_wins) + 1
			if info.night: st.night_wins = int(st.night_wins) + 1
			if int(info.difficulty) >= 3: st.elite_wins = int(st.elite_wins) + 1
			if int(info.start) == int(info.cars) and int(info.cars) >= 8: st.last_to_first = int(st.last_to_first) + 1
		if pos <= 3 and int(info.cars) > 3: st.podiums = int(st.podiums) + 1
		if info.fastest and int(info.laps) >= 2: st.fastest = int(st.fastest) + 1
		if int(info.laps) >= 8: st.long_races = int(st.long_races) + 1
		st.gained = int(st.gained) + maxi(0, int(info.start) - pos)
		out.xp = int(40 + 90.0 * int(info.laps) * (0.35 + 0.65 * POS_FACTOR[clampi(pos - 1, 0, 11)]) * DIFF_FACTOR[int(info.difficulty)])
	else:
		out.lines.append(["No has llegado a la meta", 0])
		out.xp = 15
	var gain := 0
	for l in out.lines: gain += l[1]
	earn(gain, Loc.f("Carrera · %s", (Loc.f("%dº", pos) if info.finished else "sin terminar")))
	if int(info.pit) > 0:
		var bill := mini(int(info.pit), money())
		spend(bill, "Servicio en boxes")
		out.lines.append(["Servicio en boxes", -bill])
		gain -= bill
	for l in Sponsors.event_done(uid, {"pos": pos, "cars": int(info.cars), "finished": info.finished, "clean": clean, "rally": false}):
		out.lines.append(l)
		gain += l[1]
	out.done += _challenge_event("race", info)
	_wrap(out)
	for l in out.done: gain += l[1]
	out.total = gain
	SaveGame.save_game()
	return out


static func _wrap(out: Dictionary) -> void:
	out.done += add_xp(out.xp)
	out.done += check_achievements()
	out.level = level()


# --- Contrarreloj -----------------------------------------------------------------------------------------------
## Dinero acumulado que vale un tiempo: solo se paga la mejora, así que repetir vueltas lentas no da nada.
static func lap_value(t: float, ref: float, klass: String) -> int:
	return int(LAP_PRIZE[klass] * 3.0 * clampf((1.36 - t / ref) / 0.30, 0.0, 1.0))


static func medal_for(t: float, ref: float) -> int:
	var m := 0
	for i in MEDALS.size():
		if t <= ref * MEDALS[i][1]: m = i + 1
	return m


## Vuelta válida en contrarreloj. best: récord anterior (0 si no había). Devuelve {total, medal, xp, done}
static func lap_done(key: String, t: float, best: float, ref: float, sp: VehicleSpec, trial := true) -> Dictionary:
	var out := {"total": 0, "medal": 0, "xp": 8, "done": []}
	var klass := VehicleSpec.class_of(sp.index)
	var gain := 0
	var better := best <= 0.0 or t < best
	if better:
		gain = lap_value(t, ref, klass) - (lap_value(best, ref, klass) if best > 0.0 else 0)
		gain = maxi(0, gain)
		earn(gain, Loc.t("Mejor vuelta · ") + sp.model)
		out.xp += 20
	var m := medal_for(t, ref)
	var had := int(SaveGame.data.medals.get(key, 0))
	if m > had:
		var p := 0
		for i in range(had, m): p += int(LAP_PRIZE[klass] * MEDALS[i][2])
		earn(p, Loc.f("Medalla de %s · %s", [Loc.low(MEDALS[m - 1][0]), sp.model]))
		SaveGame.data.medals[key] = m
		gain += p
		out.medal = m
		out.xp += 120 * m
	if trial: out.done = _challenge_event("lap", {"spec": sp, "record": better and best > 0.0, "medal": m})
	_wrap(out)
	for l in out.done: gain += l[1]
	out.total = gain
	SaveGame.save_game()
	return out


## Kilómetros recorridos en una salida. Devuelve los desafíos y logros que completa.
static func drove(km: float, sp: VehicleSpec) -> Array:
	SaveGame.data.stats.km = float(SaveGame.data.stats.km) + km
	return _challenge_event("km", {"km": km, "spec": sp}) + check_achievements()


# --- Logros -------------------------------------------------------------------------------------------------------
static func medal_count(m: int) -> int:
	return SaveGame.data.medals.values().filter(func(x: Variant) -> bool: return int(x) >= m).size()


## [id, nombre, qué hay que hacer, objetivo, premio, valor actual]
static func achievements() -> Array:
	var st: Dictionary = SaveGame.data.stats
	var sc := Scrap.data()
	var ra: Dictionary = Rally.data().stats
	var sp0: Dictionary = Sponsors.data().stats
	var me := Meets.st()
	var po := Police.st()
	var ou := Outlaw.data()
	var jo := Jobs.state()
	var au := Auction.state()
	var dr := Drag.data()
	var bz := Business.data()
	var brands := {}
	var bikes := {}
	var top := 0
	for c in garage():
		if is_bike(c):
			bikes[c.id] = true
			continue
		var sp := Engines.base_of(c)
		brands[sp.manufacturer] = true
		top = maxi(top, CLASSES.find(VehicleSpec.class_of(sp.index)))
	return [
		["primera", "Bandera a cuadros", "Disputa tu primera carrera", 1, 1000, st.races],
		["victoria", "Lo más alto", "Gana una carrera", 1, 2500, st.wins],
		["victorias10", "Costumbre", "Gana 10 carreras", 10, 12000, st.wins],
		["victorias50", "Dominio", "Gana 50 carreras", 50, 80000, st.wins],
		["podios5", "Habitual del podio", "Sube 5 veces al podio", 5, 5000, st.podiums],
		["remontada", "De último a primero", "Gana saliendo el último contra 7 rivales o más", 1, 10000, st.last_to_first],
		["limpio", "Guante blanco", "Gana 3 carreras sin golpes ni sanciones", 3, 7500, st.clean_wins],
		["lluvia", "Bajo el agua", "Gana con la pista mojada", 1, 5000, st.wet_wins],
		["noche", "Luces largas", "Gana una carrera de noche", 1, 5000, st.night_wins],
		["elite", "Entre los mejores", "Gana contra rivales de nivel Élite", 1, 20000, st.elite_wins],
		["rapida", "La más rápida", "Marca 5 vueltas rápidas de carrera", 5, 6000, st.fastest],
		["posiciones", "Adelantador", "Gana 50 posiciones respecto a la salida", 50, 10000, st.gained],
		["larga", "Fondo físico", "Termina una carrera de 8 vueltas o más", 1, 6000, st.long_races],
		["km100", "Rodaje", "Recorre 100 km", 100, 2000, st.km],
		["km1000", "Mil kilómetros", "Recorre 1.000 km", 1000, 25000, st.km],
		["oro", "Vuelta perfecta", "Consigue una medalla de oro en contrarreloj", 1, 6000, medal_count(3)],
		["oros6", "Colección de oros", "Consigue 6 medallas de oro con coches o pistas distintos", 6, 40000, medal_count(3)],
		["garaje3", "Coleccionista", "Compra 3 coches", 3, 6000, st.bought],
		["garaje8", "Nave llena", "Compra 8 coches", 8, 35000, st.bought],
		["marcas", "Todas las casas", "Ten a la vez un coche de cada marca", _brands(), 60000, brands.size()],
		["claseS", "Otra liga", "Ten en el garaje un coche de clase S o superior", 1, 15000, 1 if top >= 4 else 0],
		["desafios10", "Siempre a más", "Completa 10 desafíos", 10, 15000, st.challenges],
		["nivel10", "Piloto formado", "Llega al nivel 10", 10, 15000, level()],
		["campeon", "Campeón", "Gana un campeonato", 1, 12000, st.titles],
		["vitrina", "Vitrina llena", "Gana 5 campeonatos distintos", 5, 75000, Cups.titles()],
		["casa", "Piloto de la casa", "Gana 3 copas de un modelo, de una marca o por caballos", 3, 15000, st.get("group_titles", 0)],
		["gremio", "De todos los colores", "Gana 15 copas de un modelo, de una marca o por caballos", 15, 120000, st.get("group_titles", 0)],
		["resistente", "Hasta el final", "Sube al podio en una prueba de resistencia", 1, 15000, st.endurance],
		["aplicado", "Aplicado", "Consigue bronce o mejor en 6 pruebas de habilidad", 6, 12000, Skill.count(1)],
		["de_lado", "De lado", "Consigue bronce o mejor en 3 pruebas de derrape", 3, 8000, Drift.count(1)],
		["humo", "Todo humo", "Cierra una cadena de derrape de 15.000 puntos", 15000, 15000, Drift.chain()],
		["rey_derrape", "El que manda de lado", "Consigue el oro en las nueve pruebas de derrape", Drift.LIST.size(), 90000, Drift.count(3)],
		["maestro", "Maestría", "Consigue el oro en todas las pruebas de habilidad", Skill.LIST.size(), 80000, Skill.count(3)],
		["calle", "Dueño de la calle", "Gana una carrera urbana", 1, 4000, st.get("street_wins", 0)],
		["calles", "Rey de Aldamar", "Gana todas las carreras urbanas", StreetData.index().size(), 60000, Goals.races_won(1)],
		["leyenda", "Leyenda urbana", "Gana todas las carreras urbanas en el nivel Leyendas", StreetData.index().size(), 200000, Goals.races_won(3)],
		["dos_ruedas", "Dos ruedas", "Ten una moto en el garaje", 1, 2000, bikes.size()],
		["moto_garaje", "Olor a cuero", "Ten a la vez 6 motos distintas", 6, 30000, bikes.size()],
		["caballito", "Mirando al cielo", "Haz un caballito de 100 metros", 100, 6000, int(st.get("wheelie", 0.0))],
		["caballito_300", "Se le olvidó bajarla", "Haz un caballito de 300 metros", 300, 40000, int(st.get("wheelie", 0.0))],
		["trasplante", "Trasplante", "Cambia el motor de un coche", 1, 2500, st.get("swaps", 0)],
		["cirujano", "Cirujano de motores", "Haz 10 cambios de motor", 10, 25000, st.get("swaps", 0)],
		["corazon", "Corazón demasiado grande", "Monta un motor con 300 CV más que el de serie", 300, 20000, st.get("swap_cv", 0)],
		["chatarra", "Del desguace a la calle", "Termina tu primera restauración", 1, 3000, sc.done],
		["manitas", "Manos de oro", "Termina 10 restauraciones", 10, 30000, sc.done],
		["buenojo", "Buen ojo", "Gana 10.000 Cr con una sola restauración", 10000, 10000, sc.best],
		["historias", "Cada coche, una historia", "Compra en el desguace coches de 8 historias distintas", 8, 12000, sc.stories.size()],
		["completo", "Taller completo", "Ten todas las herramientas del taller", Scrap.TOOLS.size(), 10000, sc.tools.size()],
		["persiana", "Persiana arriba", "Entrega el coche de un cliente de tu taller", 1, 2000, bz.done],
		["boca", "Boca a boca", "Consigue 10 reseñas de cinco estrellas en tu taller", 10, 15000, bz.five],
		["preparador", "Preparador", "Entrega 10 preparaciones de competición a tus clientes", 10, 25000, bz.prep],
		["escuela", "Taller escuela", "Ten 3 mecánicos en nómina", 3, 10000, bz.staff.size()],
		["famoso", "Leyenda del motor", "Lleva tu taller a lo más alto de la fama", int(Business.FAME[-1][1]), 120000, bz.rep],
		["copiloto", "Notas del copiloto", "Termina 3 tramos del campeonato de rally", 3, 4000, ra.stages],
		["barro", "El más rápido del valle", "Gana 5 tramos del campeonato de rally", 5, 12000, ra.stage_wins],
		["rallista", "A lo más alto", "Gana un rally", 1, 15000, ra.wins],
		["mundialista", "Campeón del mundo", "Gana la Copa del Mundo de rally", 1, 250000, int(Rally.data().titles.get("2", 0))],
		["firma", "Firma aquí", "Firma tu primer patrocinio", 1, 2000, sp0.signed],
		["escaparate", "Escaparate con ruedas", "Cobra 100.000 Cr de tus patrocinadores", 100000, 15000, sp0.earned],
		["quedada", "Una más de la pandilla", "Habla con 10 personas en las quedadas", 10, 3000, me.get("met", 0)],
		["guapo", "El coche de la noche", "Gana un concurso de estilo", 1, 8000, me.get("wins", 0)],
		["piques", "Luz verde", "Gana 5 piques de las quedadas", 5, 12000, me.get("duels", 0)],
		["trueque", "Trueque", "Cambia un coche por otro en una quedada", 1, 4000, me.get("swaps", 0)],
		["pandilla", "Leyenda local", "Consigue 700 de fama en las quedadas", 700, 60000, me.get("fame", 0)],
		["fugitivo", "Humo", "Escapa de la policía", 1, 2500, po.away],
		["escurridizo", "Escurridizo", "Escapa de la policía 10 veces", 10, 15000, po.away],
		["enemigo", "Enemigo público", "Escapa de una persecución de nivel 5", 5, 25000, po.best],
		["recta", "Línea recta", "Haz una pasada en la pista de aceleración", 1, 1500, dr.runs],
		["doce", "Bajo los doce", "Baja de 12 segundos en 402 metros", 1, 12000, 1 if dr.best.has("4") and float(dr.best["4"][0]) < 12.0 else 0],
		["arbol", "El rey del semáforo", "Gana un torneo de aceleración", 1, 8000, dr.wins.size()],
		["categorias", "En todas las clases", "Gana el torneo de las nueve categorías de aceleración", Drag.CLASSES.size(), 120000, dr.wins.size()],
		["clandestino", "Fuera de la ley", "Gana una carrera ilegal", 1, 3000, ou.wins],
		["clandestino20", "El dueño de la noche", "Gana 20 carreras ilegales", 20, 40000, ou.wins],
		["rutas", "De memoria", "Gana en todas las rutas ilegales", Outlaw.index().size(), 60000, ou.best.size()],
		["sin_ley", "Sin ley", "Gana una carrera ilegal con la apuesta más alta", Outlaw.STAKES.size(), 30000, ou.best.values().reduce(func(a: Variant, b: Variant) -> int: return maxi(int(a), int(b)), 0)],
		["esquinazo", "Por los pelos", "Escapa de la policía en una carrera ilegal", 1, 8000, ou.runs],
		["deposito", "De vuelta a casa", "Saca un coche del depósito municipal", 1, 2000, ou.back],
		["recadero", "Recadero", "Completa un encargo", 1, 1500, jo.done],
		["incansable", "Incansable", "Completa 50 encargos", 50, 40000, jo.done],
		["cinco", "Cinco estrellas", "Deja 10 encargos perfectos", 10, 15000, jo.five],
		["sabueso", "Sabueso", "Detén a 5 fugitivos", 5, 15000, jo.kinds.get("captura", 0)],
		["temporada", "De temporada", "Completa un reto de la semana", 1, 2000, st.get("weekly", 0)],
		["cuatro_estaciones", "Las cuatro estaciones", "Completa los seis retos de cuatro semanas", 4, 60000, st.get("weeks", 0)],
		["martillo", "A la de tres", "Llévate un coche de la subasta", 1, 2500, au.bought],
		["postor", "El mejor postor", "Llévate 10 coches de la subasta", 10, 20000, au.bought],
		["vendedor", "Vendedor nato", "Vende 5 coches en la subasta", 5, 12000, au.sold],
		["millon", "Primer millón", "Gana 1.000.000 Cr en total", 1000000, 50000, st.earned],
	]


static var _n_brands := 0
static func _brands() -> int:
	if _n_brands == 0:
		var d := {}
		for id in VehicleSpec.list_ids(): d[VehicleSpec.peek(id).manufacturer] = true
		_n_brands = d.size()
	return _n_brands


static func check_achievements() -> Array:
	var out := []
	for i in 3:      # un premio puede completar otro logro
		var k := out.size()
		for a in achievements():
			if SaveGame.data.achievements.has(a[0]) or float(a[5]) < float(a[3]): continue
			SaveGame.data.achievements[a[0]] = Time.get_date_string_from_system()
			earn(a[4], Loc.t("Logro: ") + Loc.t(a[1]))
			out.append([Loc.t("Logro: ") + Loc.t(a[1]), a[4]])
		if out.size() == k: break
	return out


# --- Desafíos ------------------------------------------------------------------------------------------------------
## tipo, objetivo, premio base, texto (%s = objetivo o parámetro)
const CHALLENGES := [
	["podium", 2, 2200, "Termina %d carreras en el podio"],
	["win_class", 1, 2800, "Gana una carrera con un coche de clase %s"],
	["clean", 1, 1500, "Termina una carrera sin golpes fuertes ni sanciones"],
	["gain", 8, 2000, "Gana %d posiciones respecto a la salida, en las carreras que quieras"],
	["wet", 1, 2600, "Haz podio con la pista mojada"],
	["night", 1, 2200, "Haz podio en una carrera nocturna"],
	["laps", 5, 1500, "Completa %d vueltas válidas en contrarreloj"],
	["fastest", 1, 2000, "Marca la vuelta rápida en una carrera de 3 vueltas o más"],
	["record", 1, 1200, "Mejora un récord tuyo en contrarreloj"],
	["silver", 1, 2400, "Haz un tiempo de medalla de plata o mejor"],
	["km", 30, 1800, "Recorre %d km con tus coches"],
	["long", 1, 3600, "Termina entre los cinco primeros una carrera de 6 vueltas o más"],
	["pro", 1, 3200, "Haz podio contra rivales de nivel Profesional o superior"],
	["drive", 1, 2000, "Haz podio con un coche de tracción %s"],
	["brand", 1, 2000, "Termina entre los cinco primeros con un %s"],
]
const DRIVES := {"FWD": "delantera", "RWD": "trasera", "AWD": "total"}


static func challenge_text(c: Dictionary) -> String:
	for q in CHALLENGES:
		if q[0] == c.type:
			if "%d" in q[3]: return Loc.f(q[3], int(c.goal))
			if "%s" in q[3]: return Loc.f(q[3], DRIVES.get(c.arg, c.arg))
			return q[3]
	return ""


## Mantiene tres desafíos activos, siempre posibles con los coches que tienes
static func fill_challenges() -> void:
	var l: Array = SaveGame.data.challenges
	if garage().is_empty(): return
	while l.size() < 3:
		SaveGame.data.challenge_n = int(SaveGame.data.challenge_n) + 1
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([SaveGame.data.id, SaveGame.data.challenge_n])
		var used := l.map(func(c: Dictionary) -> String: return c.type)
		var pool := CHALLENGES.filter(func(q: Array) -> bool: return not q[0] in used)
		var q: Array = pool[rng.randi_range(0, pool.size() - 1)]
		var sp := Engines.base_of(garage()[rng.randi_range(0, garage().size() - 1)])
		var klass := VehicleSpec.class_of(sp.index)
		var arg: String = {"win_class": klass, "drive": sp.drivetrain, "brand": sp.manufacturer}.get(q[0], "")
		l.append({"type": q[0], "goal": q[1], "arg": arg, "have": 0.0, "prize": int(roundf(q[2] * (1.0 + 0.45 * CLASSES.find(klass)) / 100.0) * 100.0)})


static func swap_price() -> int:
	return 300


static func swap_challenge(i: int) -> bool:
	if i >= SaveGame.data.challenges.size() or not spend_extra(swap_price(), "Cambio de desafío"): return false
	SaveGame.data.challenges.remove_at(i)
	fill_challenges()
	SaveGame.save_game()
	return true


static func _challenge_event(ev: String, x: Dictionary) -> Array:
	fill_challenges()
	var out := []
	for c in SaveGame.data.challenges.duplicate():
		c.have = minf(float(c.have) + _step(c, ev, x), float(c.goal))
		if float(c.have) < float(c.goal): continue
		earn(int(c.prize), Loc.t("Desafío: ") + challenge_text(c))
		out.append([Loc.t("Desafío: ") + challenge_text(c), int(c.prize)])
		SaveGame.data.stats.challenges = int(SaveGame.data.stats.challenges) + 1
		SaveGame.data.challenges.erase(c)
	fill_challenges()
	return out


static func _step(c: Dictionary, ev: String, x: Dictionary) -> float:
	if ev == "km": return float(x.km) if c.type == "km" else 0.0
	if ev == "lap":
		match c.type:
			"laps": return 1.0
			"record": return 1.0 if x.record else 0.0
			"silver": return 1.0 if int(x.medal) >= 2 else 0.0
		return 0.0
	if not x.finished: return 0.0
	var pos := int(x.position)
	var pod := pos <= 3 and int(x.cars) > 3
	var ok := false
	match c.type:
		"podium": ok = pod
		"win_class": ok = pos == 1 and int(x.cars) > 1 and x.class == c.arg
		"clean": ok = int(x.hits) == 0 and float(x.penalty) == 0.0
		"gain": return maxf(0.0, float(x.start) - pos)
		"wet": ok = pod and x.wet
		"night": ok = pod and x.night
		"fastest": ok = x.fastest and int(x.laps) >= 3
		"long": ok = pos <= 5 and int(x.laps) >= 6
		"pro": ok = pod and int(x.difficulty) >= 2
		"drive": ok = pod and x.spec.drivetrain == c.arg
		"brand": ok = pos <= 5 and x.spec.manufacturer == c.arg
	return 1.0 if ok else 0.0
