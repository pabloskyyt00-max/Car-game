class_name Outlaw
extends RefCounted
## Carreras ilegales: apuestas, respeto, riesgo de que aparezca la policía y depósito municipal con los coches incautados.
## Funciones puras sobre SaveGame.data: la carrera la monta Roam (ver race/outlaw_session.gd) y las páginas están en ui/outlaw_pages.gd.
const FEE := 50000                 ## lo que cuesta sacar un coche del depósito
## apuesta, nivel de los rivales (StreetSession.LEVELS), rango que hay que tener, con quién corres, cómo son
const STAKES := [
	[1000, 0, 0, "Los del barrio", "Coches honrados y conductores con más ganas que manos."],
	[5000, 1, 1, "Los habituales", "Se saben las calles. No regalan ni un semáforo."],
	[20000, 2, 2, "Gente seria", "Viven de esto."],
	[50000, 2, 3, "Sin ley", "Los mejores de la comarca. No fallan ni una frenada."],
]
const RANKS := [["Nadie te conoce", 0], ["Tu nombre suena", 30], ["Con respeto", 110], ["Te temen", 300], ["Leyenda de la noche", 700]]
const WIN := [8, 20, 45, 90]       ## respeto por ganar, según la apuesta
const XP := [60, 120, 220, 350]
const RUN := 25                    ## respeto por escapar
const SHAME := 20                  ## lo que se pierde si te cogen
const RISK := 0.12                 ## «una baja posibilidad»: una de cada ocho
const HEAT := 0.04                 ## más por cada carrera reciente
const TOP_RISK := 0.30
const COOL := 2400                 ## segundos que tarda en olvidarse una carrera
const FOR_ME := 0.7                ## si viene, casi siempre va a por ti; si no, a por otro
const SEIZE := [0.0, 0.55, 0.62, 0.70, 0.80, 0.90]      ## probabilidad de que te quiten el coche, según el nivel de la persecución
static var _index: Array = []
static var rng := RandomNumberGenerator.new()
static var rig := {}               ## solo para pruebas: {cop, at, seize}


static func index() -> Array:
	if _index.is_empty(): _index = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/ilegales.json"))
	return _index


static func find(rid: String) -> Dictionary:
	for r in index(): if r.id == rid: return r
	return {}


static func data() -> Dictionary:
	if not SaveGame.data.get("outlaw") is Dictionary: SaveGame.data.outlaw = {}
	var d: Dictionary = SaveGame.data.outlaw
	for q in [["rep", 0], ["races", 0], ["wins", 0], ["won", 0], ["lost", 0], ["runs", 0], ["caught", 0], ["back", 0], ["debt", 0], ["hot", []], ["best", {}], ["times", {}], ["cars", []]]:
		if not d.has(q[0]) or (q[1] is Array) != (d[q[0]] is Array) or (q[1] is Dictionary) != (d[q[0]] is Dictionary): d[q[0]] = q[1]
	return d


# --- Respeto ---------------------------------------------------------------------------------------------------------------
static func rank() -> int:
	var k := 0
	for i in RANKS.size(): if int(data().rep) >= int(RANKS[i][1]): k = i
	return k


static func rank_name() -> String: return RANKS[rank()][0]


## Lo que falta para el siguiente rango, de 0 a 1 (1 si ya no hay más)
static func rank_share() -> float:
	var k := rank()
	if k == RANKS.size() - 1: return 1.0
	return (float(data().rep) - float(RANKS[k][1])) / (float(RANKS[k + 1][1]) - float(RANKS[k][1]))


static func _respect(n: int) -> void: data().rep = maxi(0, int(data().rep) + n)


# --- Antes de correr ---------------------------------------------------------------------------------------------------------
## Probabilidad de que aparezca la policía: baja, y algo mayor si llevas unas cuantas seguidas
static func risk(now := Time.get_unix_time_from_system()) -> float:
	var n := 0
	for t in data().hot: if now - float(t) < COOL and now >= float(t) - 60.0: n += 1
	return minf(TOP_RISK, RISK + HEAT * n)


static func duel(r: Dictionary) -> bool: return int(r.rivals) == 1


## Lo que se lleva el ganador, con su apuesta dentro
static func pot(r: Dictionary, k: int) -> int:
	return int(STAKES[k][0]) * 2 if duel(r) else int(STAKES[k][0] * (2.0 + 0.2 * (int(r.rivals) - 1)))


## Por qué no se puede correr con esa apuesta ("" si se puede)
static func cannot(k: int, uid: int, trial := false) -> String:
	if trial: return "Hace falta un vehículo tuyo"
	if Career.car(uid).is_empty(): return "Hace falta un vehículo tuyo"
	if Rally.locked(uid): return "Está en parque cerrado de un rally"
	if int(data().debt) > 0: return Loc.f("Aún debes %s al depósito", Career.fmt(int(data().debt)))
	if rank() < int(STAKES[k][2]): return Loc.f("Hace falta «%s»", RANKS[int(STAKES[k][2])][0])
	if Career.money() < int(STAKES[k][0]): return Loc.f("Te faltan %s", Career.fmt(int(STAKES[k][0]) - Career.money()))
	return ""


## Pone la apuesta y echa a suertes si vendrá la policía. {} si no se puede.
static func enter(rid: String, k: int, uid: int) -> Dictionary:
	var r := find(rid)
	if r.is_empty() or cannot(k, uid) != "" or not Career.spend(int(STAKES[k][0]), Loc.f("Apuesta · %s", r.name)): return {}
	var d := data()
	var now := int(Time.get_unix_time_from_system())
	var p := risk(now)
	d.hot = (d.hot as Array).filter(func(t: Variant) -> bool: return now - float(t) < COOL) + [now]
	d.races = int(d.races) + 1
	d.lost = int(d.lost) + int(STAKES[k][0])
	if rng.seed == 0 or not rng.has_meta("on"):
		rng.randomize()
		rng.set_meta("on", true)
	var cop := ""
	if rng.randf() < p: cop = "me" if rng.randf() < FOR_ME else "rival"
	var b := {"id": rid, "k": k, "uid": uid, "put": int(STAKES[k][0]), "pot": pot(r, k), "cop": rig.get("cop", cop), "at": rig.get("at", rng.randf_range(0.22, 0.70))}
	SaveGame.save_game()
	return b


# --- Después -----------------------------------------------------------------------------------------------------------------
## Liquida la apuesta. pos 0 = no has llegado. Devuelve lo mismo que Career.race_done: {lines, done, total, xp, level}
static func settle(b: Dictionary, pos: int, time := 0.0, field := 2) -> Dictionary:
	var r := find(b.id)
	var d := data()
	var k := int(b.k)
	var put := int(b.put)
	var out := {"lines": [], "done": [], "total": 0, "xp": 0, "win": 0}
	var c := Career.car(int(b.uid))
	if not c.is_empty(): c.races = int(c.races) + 1
	SaveGame.data.stats.races = int(SaveGame.data.stats.races) + 1
	if pos > 0 and time > 0.0 and (not d.times.has(b.id) or time < float(d.times[b.id])): d.times[b.id] = snappedf(time, 0.001)
	if pos == 1:
		out.win = int(b.pot)
		out.xp = XP[k]
		d.lost = int(d.lost) - put
		d.wins = int(d.wins) + 1
		d.won = int(d.won) + int(b.pot) - put
		d.best[b.id] = maxi(int(d.best.get(b.id, 0)), k + 1)
		SaveGame.data.stats.wins = int(SaveGame.data.stats.wins) + 1
		SaveGame.data.stats.night_wins = int(SaveGame.data.stats.night_wins) + 1
		if not c.is_empty(): c.wins = int(c.wins) + 1
		_respect(WIN[k])
		Career.earn_sale(put, "Apuesta recuperada")
		Career.earn(int(b.pot) - put, Loc.f("Bote · %s", r.name))
		out.lines.append([Loc.f("El bote · %s", r.name), int(b.pot)])
	elif pos == 2 and field > 2:
		out.win = put
		out.xp = int(XP[k] * 0.5)
		d.lost = int(d.lost) - put
		_respect(int(WIN[k] / 4.0))
		Career.earn_sale(put, "Apuesta recuperada")
		out.lines.append(["Segundo: te devuelven lo tuyo", put])
	else:
		out.xp = int(XP[k] * 0.25)
		out.lines.append([Loc.f("%dº: el bote es de otro", pos) if pos > 0 else "No has llegado a la meta", 0])
	out.lines.append(["Tu apuesta", -put])
	out.done = Career.add_xp(out.xp) + Career.check_achievements()
	for l in out.lines + out.done: out.total += int(l[1])
	out.level = Career.level()
	SaveGame.save_game()
	return out


## Les has dado esquinazo. Devuelve los logros que completa.
static func shaken() -> Array:
	data().runs = int(data().runs) + 1
	_respect(RUN)
	var out := Career.check_achievements()
	SaveGame.save_game()
	return out


## Te han cogido: la apuesta se pierde y, muchas veces, el coche también. Quien llama ya ha guardado cómo está el coche.
static func nabbed(b: Dictionary, level: int) -> Dictionary:
	var d := data()
	d.caught = int(d.caught) + 1
	_respect(-SHAME)
	SaveGame.data.stats.races = int(SaveGame.data.stats.races) + 1
	var out := {"race": find(b.id).name, "put": int(b.put), "seized": false}
	var c := Career.car(int(b.uid))
	if not c.is_empty() and not Rally.locked(int(b.uid), true) and rng.randf() < float(rig.get("seize", SEIZE[clampi(level, 0, 5)])):
		out.seized = true
		out.car = VehicleSpec.peek(c.id).display_name()
		c.races = int(c.races) + 1
		Career.garage().erase(c)
		d.cars.append({"car": c, "date": Time.get_date_string_from_system(), "race": out.race})
		if int(SaveGame.data.current) == int(c.uid): SaveGame.data.current = int(Career.garage()[0].uid) if Career.garage().size() else 0
	SaveGame.save_game()
	return out


# --- Depósito municipal --------------------------------------------------------------------------------------------------------
static func held() -> Array: return data().cars


static func held_car(uid: int) -> Dictionary:
	for q in held(): if int(q.car.uid) == uid: return q
	return {}


static func debt() -> int: return int(data().debt)


static func _give_back(q: Dictionary) -> void:
	held().erase(q)
	Career.garage().append(q.car)
	SaveGame.data.current = int(q.car.uid)
	data().back = int(data().back) + 1
	Career.check_achievements()
	SaveGame.save_game()


static func cannot_redeem() -> String:
	return "" if Career.money() >= FEE else Loc.f("Te faltan %s", Career.fmt(FEE - Career.money()))


## Paga los 50.000 y el coche vuelve al garaje, tal como estaba
static func redeem(uid: int) -> bool:
	var q := held_car(uid)
	if q.is_empty() or cannot_redeem() != "" or not Career.spend(FEE, Loc.t("Depósito: ") + VehicleSpec.peek(q.car.id).model): return false
	_give_back(q)
	return true


## A plazos, solo para quien no llega: el coche ya, y la mitad de todo lo que ganes hasta saldar la deuda
static func cannot_owe() -> String:
	if debt() > 0: return "Ya estás pagando otro a plazos"
	if Career.money() >= FEE: return "Puedes pagarlo entero"
	return ""


static func owe(uid: int) -> bool:
	var q := held_car(uid)
	if q.is_empty() or cannot_owe() != "": return false
	data().debt = FEE
	_give_back(q)
	return true


## La mitad de lo que se gana se va a la deuda (lo llama Career.earn)
static func garnish(n: int) -> void:
	var o: Variant = SaveGame.data.get("outlaw")
	if not o is Dictionary or int(o.get("debt", 0)) <= 0: return
	var k := mini(int(o.debt), int(n / 2.0))
	if k > 0 and Career.spend(k, "Plazo del depósito"): o.debt = int(o.debt) - k


## Salda de golpe lo que quede
static func settle_debt() -> bool:
	var n := debt()
	if n <= 0 or not Career.spend(n, "Deuda del depósito"): return false
	data().debt = 0
	SaveGame.save_game()
	return true


## Renunciar: el ayuntamiento lo subasta y la plaza queda libre
static func give_up(uid: int) -> bool:
	var q := held_car(uid)
	if q.is_empty() or not Sponsors.of_car(uid).is_empty(): return false
	held().erase(q)
	SaveGame.save_game()
	return true
