extends Node
## Progreso del jugador. Se guarda en JSON con escritura atómica, copia de seguridad y número de versión,
## de forma que el mismo archivo sirva en PC y móvil y pueda sincronizarse con una cuenta más adelante.

signal changed

const PATH := "user://partida.json"
const VERSION := 2

var data := {}
var fresh := true                           ## al abrir no había ninguna partida que se pudiera leer


func _ready() -> void:
	load_game()


func _defaults() -> Dictionary:
	return {
		"version": VERSION, "id": _new_id(), "updated": 0,
		"money": Career.START_MONEY, "xp": 0, "ledger": [],
		"garage": [], "current": 0, "next_uid": 1, "slots": Career.START_SLOTS,
		"licences": ["D", "C"], "medals": {}, "achievements": {}, "challenges": [], "challenge_n": 0,
		"records": {}, "stats": _default_stats(), "world": {}, "cups": {}, "scrap": {}, "rally": {}, "sponsors": {}, "team": {}, "engines": [], "outlaw": {}, "drag": {}, "business": {}, "vinyls": [], "board": {}, "market": {}, "school": {},
	}


func _default_stats() -> Dictionary:
	return {"km": 0.0, "races": 0, "wins": 0, "podiums": 0, "laps": 0, "time": 0.0, "earned": 0, "spent": 0,
		"bought": 0, "sold": 0, "gained": 0, "fastest": 0, "clean_wins": 0, "wet_wins": 0, "night_wins": 0, "elite_wins": 0,
		"last_to_first": 0, "long_races": 0, "challenges": 0, "titles": 0, "group_titles": 0, "endurance": 0, "street_wins": 0}


func _new_id() -> String:
	return Crypto.new().generate_random_bytes(12).hex_encode()


func new_game() -> void:
	data = _defaults()
	save_game()


func load_game() -> void:
	data = _defaults()
	fresh = true
	for p in [PATH, PATH + ".bak"]:
		if not FileAccess.file_exists(p): continue
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
		if valid(d):
			_adopt(d)
			fresh = false
			return
		push_warning("Partida ilegible en %s; se prueba la copia de seguridad" % p)


func valid(d: Variant) -> bool:
	return d is Dictionary and typeof(d.get("version")) in [TYPE_INT, TYPE_FLOAT] and int(d.version) >= 1 and int(d.version) <= VERSION


func _adopt(d: Dictionary) -> void:
	data = _defaults()
	if int(d.version) < 2: d = _from_v1(d)
	for k in d:
		if data.has(k) and typeof(d[k]) != typeof(data[k]) and not (typeof(d[k]) in [TYPE_INT, TYPE_FLOAT] and typeof(data[k]) in [TYPE_INT, TYPE_FLOAT]): continue
		data[k] = d[k]
	var st := _default_stats()
	for k in st:
		if not data.stats.has(k): data.stats[k] = st[k]
	_clean_garage()


## Cambia la partida por otra que viene de fuera. La de ahora queda apartada y se puede recuperar.
func replace(d: Dictionary) -> bool:
	if not valid(d): return false
	d = d.duplicate(true)
	keep_previous()
	_adopt(d)
	save_game()
	return true


## Pone una partida más nueva de la misma cuenta, sin apartar la que había
func adopt(d: Dictionary) -> void:
	_adopt(d.duplicate(true))
	save_game()


## Aparta la partida de ahora, para poder volver a ella
func keep_previous(d := data) -> void:
	var f := FileAccess.open(PATH + ".antes", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))
		f.close()


func has_previous() -> bool: return FileAccess.file_exists(PATH + ".antes")


func previous() -> Dictionary:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH + ".antes")) if has_previous() else null
	return d if valid(d) else {}


## Lo que se enseña de una partida para reconocerla
static func summary(d: Dictionary) -> String:
	var g: Variant = d.get("garage")
	var st: Variant = d.get("stats")
	var t := int(d.get("updated", 0))
	var when := "Sin estrenar"
	if t > 0:
		var z := Time.get_datetime_dict_from_unix_time(t + int(Time.get_time_zone_from_system().bias) * 60)
		when = Loc.f("Guardada el %02d/%02d/%d a las %02d:%02d", [z.day, z.month, z.year, z.hour, z.minute])
	return Loc.f("Nivel %d · %s · %s · %s\n%s", [Career.level_of(int(d.get("xp", 0))), Career.fmt(int(d.get("money", 0))), Career.n_of(g.size() if g is Array else 0, "coche", "coches"), Career.n_of(int(st.get("races", 0)) if st is Dictionary else 0, "carrera", "carreras"), when])


## La versión 0.3 no tenía garaje: se conserva el coche que conducías, tu pintura, tus récords y tus estadísticas.
func _from_v1(d: Dictionary) -> Dictionary:
	var out := {"version": VERSION, "records": d.get("records", {}), "stats": d.get("stats", {}), "licences": ["D", "C", "B", "A", "S"]}
	if d.has("id"): out.id = d.id
	var id := str(d.get("vehicle", "tarvos_seren_gt"))
	var paint: Variant = d.get("paint", {})
	var car := Career.new_car(id, int(paint.get(id, 0)) if typeof(paint) == TYPE_DICTIONARY else 0)
	car.uid = 1
	out.garage = [car]
	out.current = 1
	out.next_uid = 2
	return out


## Descarta coches que ya no existan en el catálogo y completa los campos que falten
func _clean_garage() -> void:
	var ids := VehicleSpec.list_all()
	var ok := []
	for c in data.garage: if _whole(c, ids, ok): ok.append(c)
	data.garage = ok
	var away := []      # los del depósito municipal
	for q in Outlaw.held(): if q is Dictionary and _whole(q.get("car"), ids, ok): away.append(q)
	Outlaw.data().cars = away
	Engines.clean(data)
	for c in ok + away.map(func(q: Dictionary) -> Dictionary: return q.car): data.next_uid = maxi(int(data.next_uid), int(c.uid) + 1)
	if ok.filter(func(c: Dictionary) -> bool: return int(c.uid) == int(data.current)).is_empty():
		data.current = int(ok[0].uid) if ok.size() else 0


func _whole(c: Variant, ids: Array, ok: Array) -> bool:
	if typeof(c) != TYPE_DICTIONARY or not str(c.get("id", "")) in ids: return false
	var base := Career.new_car(c.id, 0)
	for k in base:
		if not c.has(k): c[k] = base[k]
	c.uid = int(c.uid)
	if c.uid <= 0: c.uid = _next_free(ok)
	return true


func _next_free(l: Array) -> int:
	var m := int(data.next_uid)
	for c in l: m = maxi(m, int(c.uid) + 1)
	return m


var hold := false              ## varias operaciones seguidas: se guarda una vez al final

func save_game() -> void:
	if hold: return
	data.version = VERSION
	data.updated = int(Time.get_unix_time_from_system())
	var tmp := PATH + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("No se puede guardar la partida: %s" % error_string(FileAccess.get_open_error()))
		return
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	var d := DirAccess.open("user://")
	if d.file_exists(PATH.get_file()): d.rename(PATH.get_file(), PATH.get_file() + ".bak")
	d.rename(tmp.get_file(), PATH.get_file())
	changed.emit()


static func key(track: String, vehicle: String, wet: bool) -> String:
	return "%s|%s|%s" % [track, vehicle, "mojado" if wet else "seco"]


func get_record(track: String, vehicle: String, wet: bool) -> Dictionary:
	return data.records.get(key(track, vehicle, wet), {})


## Guarda la vuelta si mejora el récord. Devuelve true si lo es.
func submit_lap(track: String, vehicle: String, wet: bool, time: float, sectors: Array, ghost: Array, cls := "") -> bool:
	data.stats.laps = int(data.stats.laps) + 1
	var k := key(track, vehicle, wet)
	var old: Dictionary = data.records.get(k, {})
	var better := old.is_empty() or time < float(old.time)
	if better:
		data.records[k] = {"time": time, "sectors": sectors, "date": Time.get_date_string_from_system(), "ghost": ghost, "cls": cls}
	save_game()
	return better
