class_name WorldTimes
extends RefCounted
## Tabla mundial: las mejores vueltas de contrarreloj y los tramos sueltos sin sanción de quien se apunta, con su fantasma.
## Lo que falte por enviar espera en la partida. Lo que llega de otros se comprueba antes de usarlo.
const CLASSES := ["D", "C", "B", "A", "S", "R"]
const GROUPS := ["R4", "R3", "R2", "R1"]
const KEEP := 8            ## vueltas por enviar que se guardan como mucho
static var busy := false


static func data() -> Dictionary:
	var d: Dictionary = SaveGame.data.board
	for q in [["on", false], ["alias", ""], ["best", {}], ["pend", []]]: if not d.has(q[0]): d[q[0]] = q[1]
	return d


static func on() -> bool: return Cloud.on() and bool(data().on)
static func waiting() -> bool: return on() and data().pend.size() > 0
static func is_stage(track: String) -> bool: return track.begins_with("tramo_")
static func classes(track: String) -> Array: return GROUPS if is_stage(track) else CLASSES
static func board(track: String, wet: bool, cls: String) -> String: return "%s|%d|%s" % [track, int(wet), cls]


## Todos los trazados con tabla: [identificador, nombre]
static func tracks() -> Array:
	var o := Circuits.all().map(func(q: Dictionary) -> Array: return [q.id, q.name])
	for r in StageData.rallies(): for q in r.stages: for back in ["", "_r"]: o.append(["tramo_" + String(q.id) + back, Loc.f("Rally · %s%s", [q.name, " al revés" if back != "" else ""])])
	return o


static func track_name(id: String) -> String:
	for q in tracks(): if q[0] == id: return q[1]
	return id


## Clase con la que cuenta un coche tal como sale a pista
static func class_of(sp: VehicleSpec, track: TrackData, uid: int) -> String:
	if track is StageData: return RallyKit.group_of(RallyKit.index(sp.id, Career.tune_of(Career.car(uid), true))) if not Career.car(uid).is_empty() else ""
	return VehicleSpec.class_of(Perf.index(sp, track if track.id == Circuits.HOME else TrackData.load_id(Circuits.HOME)))


# --- Fantasmas ------------------------------------------------------------------------------------------------------------
## La grabación (x, y, z, giro cada décima) en 12 bytes por muestra: avance en centímetros y giro
static func pack(g: Array) -> String:
	var n := g.size() / 7
	var b := PackedByteArray()
	b.resize(12 + n * 12)
	var p := Vector3i.ZERO
	for i in n:
		var c := Vector3i(roundi(g[i * 7] * 100.0), roundi(g[i * 7 + 1] * 100.0), roundi(g[i * 7 + 2] * 100.0))
		if i == 0:
			for k in 3: b.encode_s32(k * 4, c[k])
			p = c
		var at := 12 + i * 12
		var q := Quaternion(g[i * 7 + 3], g[i * 7 + 4], g[i * 7 + 5], g[i * 7 + 6]).normalized()
		if q.w < 0.0: q = -q
		for k in 3:
			b.encode_s16(at + k * 2, clampi(c[k] - p[k], -32768, 32767))
			b.encode_s16(at + 6 + k * 2, roundi(clampf([q.x, q.y, q.z][k], -1.0, 1.0) * 32767.0))
		p = c
	return Marshalls.raw_to_base64(b)


## Vacía si no se entiende
static func unpack(t: String) -> Array:
	if t.length() > 90000: return []
	var b := Marshalls.base64_to_raw(t)
	if b.size() < 48 or b.size() % 12 != 0: return []
	var o := []
	var p := Vector3i(b.decode_s32(0), b.decode_s32(4), b.decode_s32(8))
	for i in b.size() / 12 - 1:
		var at := 12 + i * 12
		p += Vector3i(b.decode_s16(at), b.decode_s16(at + 2), b.decode_s16(at + 4))
		var r := Vector3(b.decode_s16(at + 6), b.decode_s16(at + 8), b.decode_s16(at + 10)) / 32767.0
		if r.length() > 1.0: r = r.normalized()
		o.append_array([p.x / 100.0, p.y / 100.0, p.z / 100.0, r.x, r.y, r.z, sqrt(maxf(0.0, 1.0 - r.length_squared()))])
	return o


## Del aspecto solo viajan números: ni la matrícula, ni los vinilos, ni la publicidad
static func look_text(l: Dictionary) -> String:
	var o := {}
	for k in l: if not k in ["plate", "art", "ads", "eng"] and Look.DEF.has(k) and l[k] != Look.DEF[k]: o[k] = l[k]
	var t := JSON.stringify(o)
	return t if t.length() <= 700 else ""


static func look_from(t: String) -> Dictionary:
	var v: Variant = JSON.parse_string(t) if t != "" and t.length() <= 700 else null
	var l := Look.checked(v if v is Dictionary else {})
	for k in ["plate", "art", "ads", "eng"]: l[k] = Look.DEF[k]
	return l


## Lo que ya se envió vale para la cuenta con la que se envió
static func _same_account() -> void:
	var w := Cloud.key.sha256_text().left(8)
	if data().get("who", w) != w: data().best = {}
	data().who = w


# --- Apuntar vueltas ------------------------------------------------------------------------------------------------------
## Una vuelta válida con coche propio. Se envía si mejora lo que hay en su clase.
static func ran(track: String, wet: bool, cls: String, time: float, car: String, look: Dictionary, ghost: Array) -> void:
	if not on() or cls == "": return
	_same_account()
	var k := board(track, wet, cls)
	var ms := roundi(time * 1000.0)
	if ms >= int(data().best.get(k, 1 << 40)): return
	var l: Array = data().pend
	for q in l:
		if q.k != k: continue
		if int(q.ms) <= ms: return
		l.erase(q)
		break
	l.append({"k": k, "ms": ms, "car": car, "look": look_text(look), "ghost": pack(ghost)})
	while l.size() > KEEP: l.pop_front()
	SaveGame.save_game()
	flush()


static func flush() -> void:
	if busy or not waiting(): return
	busy = true
	for q in data().pend.duplicate():
		var p: PackedStringArray = String(q.k).split("|")
		var r: Dictionary = await Cloud._ask(HTTPClient.METHOD_PUT, "/tiempos", {"pista": p[0], "agua": int(p[1]), "clase": p[2], "ms": int(q.ms), "coche": q.car, "apodo": data().alias, "aspecto": q.look, "fantasma": q.ghost})
		if r.code == 200:
			data().best[q.k] = int(r.body.get("ms", q.ms))
			data().pend.erase(q)
			SaveGame.save_game()
			if r.body.get("mejora", false): Cloud.world_said.emit(Loc.f("Tabla mundial, clase %s: puesto %d de %d", [p[2], int(r.body.get("puesto", 0)), int(r.body.get("total", 0))]))
		elif r.code >= 400 and r.code < 500 and not r.code in [401, 408, 429]:      # no lo va a admitir nunca
			data().pend.erase(q)
			SaveGame.save_game()
			Cloud.world_said.emit(Loc.t("Tabla mundial: ") + Cloud._why(r))
		else: break
	busy = false


## Se apunta con ese nombre y envía lo que ya tenía grabado. Devuelve "" o por qué no se ha podido.
static func join(alias: String) -> String:
	var r: Dictionary = await Cloud._ask(HTTPClient.METHOD_PUT, "/tiempos/apodo", {"apodo": alias})
	if r.code != 200: return Cloud._why(r)
	var first: bool = not data().on
	data().alias = str(r.body.get("apodo", alias)).left(14)
	data().on = true
	if first:
		data().best = {}
		data().pend = []
		_same_account()
		var top := {}
		for k: String in SaveGame.data.records:
			var q: Dictionary = SaveGame.data.records[k]
			var p := k.split("|")
			if p.size() != 3 or String(q.get("cls", "")) == "" or q.get("ghost", []).size() < 350: continue
			var b := board(p[0], p[2] == "mojado", q.cls)
			if not top.has(b) or float(q.time) < float(top[b][0].time): top[b] = [q, p[1]]
		for b in top: if data().pend.size() < KEEP: data().pend.append({"k": b, "ms": roundi(float(top[b][0].time) * 1000.0), "car": top[b][1], "look": "", "ghost": pack(top[b][0].ghost)})
	SaveGame.save_game()
	flush()
	return ""


## Se borra de todas las tablas
static func leave() -> String:
	var r: Dictionary = await Cloud._ask(HTTPClient.METHOD_DELETE, "/tiempos")
	if r.code != 200: return Cloud._why(r)
	SaveGame.data.board = {}
	SaveGame.save_game()
	return ""


# --- Mirar ----------------------------------------------------------------------------------------------------------------
static func fetch(track: String, wet: bool, cls: String) -> Dictionary:
	return await Cloud._ask(HTTPClient.METHOD_GET, "/tiempos?pista=%s&agua=%d&clase=%s" % [track, int(wet), cls])


## La vuelta de otra persona lista para correr contra ella, o {why}
static func rival(n: int) -> Dictionary:
	var r: Dictionary = await Cloud._ask(HTTPClient.METHOD_GET, "/tiempos/fantasma?n=%d" % n)
	if r.code != 200: return {"why": Cloud._why(r)}
	var g := unpack(str(r.body.get("fantasma", "")))
	var ms := int(r.body.get("ms", 0))
	if g.size() < 350 or ms < 1000: return {"why": "Ese fantasma no se puede leer."}
	var car := str(r.body.get("coche", ""))
	return {"name": Net.clean_name(str(r.body.get("apodo", ""))), "ms": ms, "car": car if VehicleSpec.exists(car) else "", "look": look_from(str(r.body.get("aspecto", ""))), "ghost": g}
