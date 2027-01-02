class_name Team
extends RefCounted
## Equipo de rally: hasta cuatro personas con una caja común, mejoras que valen para todas y un rally cada semana contra otros equipos.
## Vive en el servidor de la nube. En la partida queda lo justo para jugar sin conexión y lo que falte por enviar.
const PRICE := 1500000
const CREW := 4
const UP := [180000, 420000, 900000]
## clave, nombre, qué hace, valor en cada nivel
const PERKS := [["service", "Mecánicos", "Las reparaciones de la asistencia, un %d %% más rápidas", [0.0, 0.25, 0.5, 0.8]],
	["entry", "Oficina", "Las inscripciones a los rallies, un %d %% más baratas", [0.0, 0.2, 0.4, 0.6]],
	["parts", "Almacén", "Los recambios de la asistencia, un %d %% más baratos", [0.0, 0.15, 0.25, 0.35]]]
const GIFTS := [10000, 50000, 100000, 250000, 500000, 1000000]

static var live := {}              ## última respuesta del servidor: {equipo, semana}
static var seen := -1e9            ## cuándo llegó
static var busy := false
static var note := ""              ## por qué no hay datos
static var _key := ""              ## cuenta a la que pertenecen


static func data() -> Dictionary:
	var d: Dictionary = SaveGame.data.team
	for q in [["name", ""], ["code", ""], ["c1", 0], ["c2", 1], ["perks", {}], ["pend", []], ["times", []]]: if not d.has(q[0]): d[q[0]] = q[1]
	return d


static func mine() -> bool: return Cloud.on() and String(data().name) != ""
static func level(k: String) -> int: return clampi(int(data().perks.get(k, 0)), 0, 3) if mine() else 0


static func perk(k: String) -> float:
	for q in PERKS: if q[0] == k: return q[3][level(k)]
	return 0.0


static func team() -> Dictionary:
	var t: Variant = live.get("equipo")
	return t if t is Dictionary else {}


static func week() -> Dictionary:
	var w: Variant = live.get("semana")
	return w if w is Dictionary else {}


static func boss() -> bool: return bool(team().get("jefe", false))
static func waiting() -> bool: return data().pend.size() + data().times.size() > 0


static func pilot(slot: int) -> String:
	for p in team().get("pilotos", []): if int(p.hueco) == slot: return String(p.apodo)
	return "Piloto"


# --- Con el servidor ------------------------------------------------------------------------------------------------------
static func refresh() -> void:
	if busy or not Cloud.on(): return
	busy = true
	if _key != Cloud.key:
		_key = Cloud.key
		live = {}
	for p in data().pend.duplicate(): await _send(p)
	for t in data().times.duplicate(): await _send_time(t)
	var r: Dictionary = await Cloud._ask(HTTPClient.METHOD_GET, "/equipo")
	if r.code == 200: _take(r.body)
	else: note = Cloud._why(r)
	seen = Time.get_ticks_msec() / 1000.0
	busy = false
	Cloud.team_changed.emit()


static func age() -> float: return Time.get_ticks_msec() / 1000.0 - seen if _key == Cloud.key else INF


static func _take(b: Dictionary) -> void:
	if not b.get("semana") is Dictionary: return
	live = b
	note = ""
	var d := data()
	var was := JSON.stringify(d)
	var t := team()
	d.name = String(t.get("nombre", ""))
	d.code = String(t.get("codigo", ""))
	d.c1 = clampi(int(t.get("c1", 0)), 0, Look.COLORS.size() - 1)
	d.c2 = clampi(int(t.get("c2", 1)), 0, Look.COLORS.size() - 1)
	var u: Variant = t.get("mejoras")
	d.perks = {}
	if u is Dictionary: for q in PERKS: d.perks[q[0]] = clampi(int(u.get(q[0], 0)), 0, 3)
	if JSON.stringify(d) != was: SaveGame.save_game()


## Pide algo al servidor. Lo que cuesta créditos se cobra antes y queda apuntado: si se corta la conexión se vuelve a enviar con el mismo
## número, que el servidor no repite; si contesta que no, se devuelve. Devuelve "" o por qué no se ha podido.
static func ask(que: String, x := {}, cost := 0, what := "") -> String:
	if busy: return "Espera un momento: hay otra operación en marcha"
	busy = true
	var p := {"body": x.merged({"que": que}), "cost": cost, "what": what}
	if cost > 0:
		if not Career.spend(cost, what):
			busy = false
			return Loc.f("Te faltan %s", Career.fmt(cost - Career.money()))
		p.body.op = Crypto.new().generate_random_bytes(8).hex_encode()
		data().pend.append(p)
		SaveGame.save_game()
	Cloud.team_changed.emit()
	var why := await _send(p)
	busy = false
	Cloud.team_changed.emit()
	return why


static func _send(p: Dictionary) -> String:
	var r: Dictionary = await Cloud._ask(HTTPClient.METHOD_POST, "/equipo", p.body)
	var sure: bool = r.code == 200 or (r.code >= 400 and r.code < 500 and r.code != 429 and r.code != 408)      # contestación definitiva
	if sure and int(p.cost) > 0:
		var l: Array = data().pend
		for i in range(l.size() - 1, -1, -1): if String(l[i].body.op) == String(p.body.op): l.remove_at(i)
		if r.code != 200:
			SaveGame.data.money = Career.money() + int(p.cost)
			SaveGame.data.stats.spent = maxi(0, int(SaveGame.data.stats.spent) - int(p.cost))
			Career._note(int(p.cost), Loc.t("Devuelto: ") + Loc.low(String(p.what)))
		SaveGame.save_game()
	if r.code == 200:
		_take(r.body)
		_key = Cloud.key
		seen = Time.get_ticks_msec() / 1000.0
		return ""
	return Cloud._why(r) if sure or int(p.cost) == 0 else "Sin conexión con el equipo. Está pagado y se enviará en cuanto vuelva."


# --- Rally de la semana ---------------------------------------------------------------------------------------------------
static func paint(c1: int, c2: int, number := 1) -> Dictionary:
	var c: Color = (Look.COLORS[c1][1] as Color).linear_to_srgb()
	return {"paint": 0, "hsv": [snappedf(c.h, 0.01), snappedf(c.s, 0.01), snappedf(c.v, 0.01)], "finish": 1 if c1 in [2, 3, 7, 19] else 0, "pattern": 6, "c2": c2, "c3": 0 if c1 != 0 else 1, "number": number}


## El coche de esta semana, prestado y con los colores del equipo; los tiempos de los compañeros hacen de rivales
static func stage_cfg(i: int) -> Dictionary:
	var w := week()
	var s: Dictionary = w.tramos[i]
	var c := Practice.cfg({"pick": String(w.coche), "stage": String(s.id), "weather": int(s.clima), "hour": float(s.hora)})
	c.look.merge(paint(int(data().c1), int(data().c2), int(team().get("yo", 0)) + 1), true)
	c.look = Look.of(c.look)
	c.erase("practice")
	var t := []
	for x in times_of(i): if int(x.hueco) != int(team().yo): t.append({"name": pilot(int(x.hueco)), "car": VehicleSpec.peek(String(w.coche)).display_name(), "times": [x.p1 / 1000.0, x.p2 / 1000.0, x.ms / 1000.0], "out": false, "who": int(x.hueco) + 1, "note": ""})
	c.merge({"team_stage": i, "team_week": int(w.n), "times": t, "best_splits": Rally._lead(t) if t.size() else []}, true)
	return c


static func times_of(i: int) -> Array: return week().get("tiempos", []).filter(func(x: Dictionary) -> bool: return int(x.tramo) == i)


static func my_time(i: int) -> int:
	var b := 0
	for x in times_of(i): if int(x.hueco) == int(team().get("yo", -1)): b = int(x.ms)
	for t in data().times: if int(t.semana) == int(week().get("n", 0)) and int(t.tramo) == i and (b == 0 or int(t.ms) < b): b = int(t.ms)
	return b


## Llegada en un tramo de la semana. Devuelve si mejora lo que ya tenía.
static func ran(cfg: Dictionary, t: float, splits: Array) -> bool:
	var ms := roundi(t * 1000.0)
	var old := my_time(int(cfg.team_stage)) if int(cfg.team_week) == int(week().get("n", -1)) else 0
	if (old > 0 and ms >= old) or splits.size() < 2: return false
	data().times.append({"semana": int(cfg.team_week), "tramo": int(cfg.team_stage), "ms": ms, "p1": roundi(float(splits[0]) * 1000.0), "p2": roundi(float(splits[1]) * 1000.0)})
	SaveGame.save_game()
	refresh()
	return true


static func _send_time(t: Dictionary) -> void:
	var r: Dictionary = await Cloud._ask(HTTPClient.METHOD_PUT, "/equipo/tiempo", {"semana": int(t.semana), "tramo": int(t.tramo), "ms": int(t.ms), "p1": int(t.p1), "p2": int(t.p2)})      # al leer la partida llegan como decimales
	if r.code == 200 or (r.code >= 400 and r.code < 500 and r.code != 429 and r.code != 408):
		data().times.erase(t)
		SaveGame.save_game()
		if r.code == 200: _take(r.body)
		else: Cloud.team_said.emit(Cloud._why(r))


# --- Sala del equipo ------------------------------------------------------------------------------------------------------
## Código de sala que sale del código del equipo: todos llegan a la misma sin pasárselo
static func room_code() -> String:
	var h := ("sala:" + String(data().code)).sha256_buffer()
	var o := ""
	for i in Net.CODE_LEN: o += Net.ABC[h[i] % Net.ABC.length()]
	return o
