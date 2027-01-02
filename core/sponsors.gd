class_name Sponsors
extends RefCounted
## Publicidad pagada en los coches. Todas las marcas son inventadas para el juego.
## Un contrato ocupa un sitio de un coche concreto, paga al firmar, por cada salida y por cumplir un objetivo, y romperlo cuesta dinero.

## nombre, a qué se dedica, nivel de piloto desde el que se interesa, lo generosa que es, qué le gusta
const BRANDS := [["Numaril", "Aceites de motor", 1, 1.05, "finish"], ["Zumbra", "Bebidas", 8, 1.35, "podium"], ["Vulkrona", "Neumáticos", 5, 1.25, "clean"], ["Pandrelo", "Pizzerías", 1, 0.85, "finish"],
	["Oskuna", "Herramientas", 2, 0.95, "podium"], ["Oculumbre", "Faros y lámparas", 3, 1.05, "rally"], ["Krumasa", "Galletas", 1, 0.80, "clean"], ["Nexarto", "Telefonía", 10, 1.45, "wins"],
	["Gladorum", "Helados", 1, 0.90, "podium"], ["Torventa", "Grúas y máquinas", 4, 1.10, "rally"], ["Mirlunada", "Colchones", 3, 1.00, "clean"], ["Solvigra", "Energía solar", 7, 1.20, "finish"],
	["Cardunia", "Estaciones de servicio", 6, 1.20, "rally"], ["Hipolana", "Ropa de montaña", 5, 1.10, "rally"], ["Bravolta", "Baterías", 9, 1.30, "wins"], ["Quindral", "Relojes", 14, 1.75, "wins"]]
## clave, nombre, parte del valor que se paga por ese sitio
const SLOTS := [["hood", "Capó", 1.0], ["roof", "Techo", 0.75], ["front", "Costados, delante", 0.65], ["rear", "Costados, detrás", 0.60]]
const GOALS := {"wins": ["Gana %d vez", "Gana %d veces"], "podium": ["Acaba %d vez entre los tres primeros", "Acaba %d veces entre los tres primeros"], "clean": ["Termina %d vez sin golpes ni sanciones", "Termina %d veces sin golpes ni sanciones"],
	"finish": ["Llega a la meta %d vez", "Llega a la meta %d veces"], "rally": ["Termina %d tramo de rally", "Termina %d tramos de rally"]}
const OFFERS := 4
const EVERY := 3                   ## salidas que tardan en cambiar las ofertas
const BREAK_K := 1.25              ## romper el contrato cuesta la prima de fichaje con recargo
static var _spots := {}


static func data() -> Dictionary:
	var d: Dictionary = SaveGame.data.sponsors
	for q in [["active", []], ["offers", []], ["seen", 0], ["n", 0], ["made", -99], ["day", ""], ["friend", {}], ["stats", {"signed": 0, "done": 0, "goals": 0, "broken": 0, "earned": 0}]]:
		if not d.has(q[0]): d[q[0]] = q[1].duplicate(true) if q[1] is Dictionary or q[1] is Array else q[1]
	return d


static func active() -> Array: return data().active
static func of_car(uid: int) -> Array: return active().filter(func(a: Dictionary) -> bool: return int(a.uid) == uid)


static func stickers(uid: int) -> Array:
	if uid == 0 or active().is_empty(): return []
	var o := [-1, -1, -1, -1]
	for a in active(): if int(a.uid) == uid: o[slot_ix(a.slot)] = int(a.brand)
	return o if int(o.max()) >= 0 else []


static func slot_ix(k: String) -> int:
	for i in SLOTS.size(): if SLOTS[i][0] == k: return i
	return 0


## Sitio y tamaño de cada pegatina en ese modelo: [centros z, anchos]. Ancho 0: ahí no cabe. Medido por tools/gen_ad_spots.py.
static func spots(sp: VehicleSpec) -> Array:
	if _spots.is_empty(): _spots = JSON.parse_string(FileAccess.get_file_as_string("res://data/ads.json"))
	var q: Array = _spots.get(sp.id, [0, 0, 0, 0, 0, 0, 0, 0])
	return [Vector4(q[0] if q[1] > 0.0 else -9.0, q[2] if q[3] > 0.0 else 9.0, q[4], q[6]), Vector4(q[1], q[3], q[5], q[7])]


static func free_slots(uid: int) -> Array:
	var c := Career.car(uid)
	if c.is_empty(): return []
	var w: Vector4 = spots(VehicleSpec.peek(c.id))[1]
	var used := of_car(uid).map(func(a: Dictionary) -> String: return a.slot)
	var o := []
	for i in SLOTS.size(): if w[i] > 0.0 and not SLOTS[i][0] in used: o.append(SLOTS[i][0])
	return o


# --- Ofertas -------------------------------------------------------------------------------------------------------------------
## Lo que vale un sitio por salida: crece con tu nivel, tus victorias y lo bien que hayas tratado a la marca
static func value(brand: int) -> float:
	var st: Dictionary = SaveGame.data.stats
	var l := Career.level()
	var fame := 1.0 + minf(0.35, 0.004 * (int(st.wins) + int(Rally.data().stats.wins) * 3)) + 0.05 * mini(4, int(st.titles) + int(Rally.data().stats.titles))
	return (130.0 + 70.0 * pow(l, 1.22)) * float(BRANDS[brand][3]) * fame * (1.0 + 0.10 * clampi(int(data().friend.get(str(brand), 0)), -2, 5))


static func refresh(force := false) -> void:
	var d := data()
	var day := Time.get_date_string_from_system()
	if not force and int(d.n) - int(d.made) < EVERY and d.day == day: return
	d.made = int(d.n)
	d.day = day
	d.offers = []
	var busy := active().map(func(a: Dictionary) -> int: return int(a.brand))
	var pool := []
	for i in BRANDS.size():
		if Career.level() >= int(BRANDS[i][2]) and not i in busy and int(d.friend.get(str(i), 0)) > -3 and (BRANDS[i][4] != "rally" or Rally.licence() > 0 or Career.level() >= 6): pool.append(i)
	pool.shuffle()
	for b: int in pool.slice(0, OFFERS):
		var total := randi_range(4, 10)
		var per := value(b) * randf_range(0.85, 1.15)
		var g: String = BRANDS[b][4] if randf() < 0.75 else "finish"
		if g == "rally" and Rally.licence() == 0: g = "finish"
		var n: int = {"wins": maxi(1, roundi(total * 0.25)), "podium": maxi(1, roundi(total * 0.45)), "clean": maxi(1, roundi(total * 0.5)), "finish": total - 1, "rally": maxi(2, roundi(total * 0.7))}[g]
		d.offers.append({"brand": b, "slot": SLOTS[randi() % SLOTS.size()][0], "per": _r(per), "sign": _r(per * randf_range(1.6, 2.8)), "bonus": _r(per * total * {"wins": 0.75, "podium": 0.55, "clean": 0.5, "finish": 0.3, "rally": 0.4}[g]), "goal": g, "n": n, "total": total})


static func _r(x: float) -> int: return int(roundf(x / 10.0) * 10.0)


## Lo que paga esa oferta en un sitio concreto: [firma, por salida, objetivo]
static func terms(o: Dictionary, slot: String) -> Array:
	var k := float(SLOTS[slot_ix(slot)][2])
	return [_r(float(o.sign) * k), _r(float(o.per) * k), _r(float(o.bonus) * k)]


static func goal_text(a: Dictionary) -> String:
	return Loc.f(GOALS[a.goal][0 if int(a.n) == 1 else 1], int(a.n))


static func sign_deal(i: int, uid: int, slot: String) -> bool:
	var d := data()
	if i < 0 or i >= d.offers.size() or not slot in free_slots(uid): return false
	var o: Dictionary = d.offers[i]
	var t := terms(o, slot)
	d.offers.remove_at(i)
	d.active.append({"brand": int(o.brand), "uid": uid, "slot": slot, "sign": t[0], "per": t[1], "bonus": t[2], "goal": o.goal, "n": int(o.n), "have": 0, "left": int(o.total), "total": int(o.total), "paid": false})
	Career.earn(t[0], Loc.f("Patrocinio: firma con %s", BRANDS[int(o.brand)][0]))
	d.stats.signed = int(d.stats.signed) + 1
	d.stats.earned = int(d.stats.earned) + int(t[0])
	Career.check_achievements()
	SaveGame.save_game()
	return true


static func break_cost(a: Dictionary) -> int: return _r(float(a.sign) * BREAK_K)


static func break_deal(a: Dictionary) -> bool:
	if not Career.spend(break_cost(a), Loc.f("Patrocinio: contrato roto con %s", BRANDS[int(a.brand)][0])): return false
	var d := data()
	d.active.erase(a)
	d.friend[str(int(a.brand))] = int(d.friend.get(str(int(a.brand)), 0)) - 1
	d.stats.broken = int(d.stats.broken) + 1
	SaveGame.save_game()
	return true


# --- Cobros ---------------------------------------------------------------------------------------------------------------------
## Se llama al acabar una carrera o un tramo del campeonato. info: pos, cars, finished, clean, rally. Devuelve [[texto, dinero], …] ya cobrados.
static func event_done(uid: int, info: Dictionary) -> Array:
	var d := data()
	d.n = int(d.n) + 1
	var out := []
	for a in of_car(uid):
		var nm: String = BRANDS[int(a.brand)][0]
		if info.finished: out.append([Loc.f("%s te paga la salida", nm), int(a.per)])
		var ok: bool = info.finished and {"wins": int(info.pos) == 1 and int(info.cars) > 1, "podium": int(info.pos) <= 3 and int(info.cars) > 3, "clean": info.clean, "finish": true, "rally": info.rally}[a.goal]
		if ok: a.have = int(a.have) + 1
		if not a.paid and int(a.have) >= int(a.n):
			a.paid = true
			out.append([Loc.f("%s: objetivo cumplido", nm), int(a.bonus)])
			d.stats.goals = int(d.stats.goals) + 1
		a.left = int(a.left) - 1
		if int(a.left) <= 0:
			d.active.erase(a)
			d.stats.done = int(d.stats.done) + 1
			d.friend[str(int(a.brand))] = int(d.friend.get(str(int(a.brand)), 0)) + (1 if a.paid else 0)
	for l in out:
		Career.earn(l[1], Loc.t("Patrocinio: ") + String(l[0]))
		d.stats.earned = int(d.stats.earned) + int(l[1])
	return out
