extends Node
## Cuenta en la nube: la misma partida en todos los dispositivos. La cuenta es una clave que se genera sola: no pide nombre ni correo.
## Se sube sola al volver a un menú después de guardar y se trae sola al abrir el juego. Si dos dispositivos han avanzado
## cada uno por su lado, no se pisa nada: se pregunta cuál vale y la otra queda apartada.
signal changed
signal team_changed                         ## han cambiado los datos del equipo de rally
signal team_said(t: String)
signal market_changed                       ## han cambiado mis anuncios del mercado
signal market_said(t: String)
signal world_said(t: String)                ## algo de la tabla mundial
signal pulled(from: String)                 ## ha llegado una partida más nueva y ya está puesta
enum { OFF, IDLE, BUSY, CONFLICT, OFFLINE }

const SERVER := "https://vertice-nube.vertice-juego.workers.dev"      ## dirección del servicio; vacía: no existe y no se enseña
const PATH := "user://nube.json"
const LEN := 16
const LIMIT := 1390000                      ## letras de base64 que admite el servicio
const RAW := 24000000

var state := OFF
var note := ""
var url := SERVER
var key := ""
var rev := 0
var mark := ""                              ## huella de la partida tal como quedó en la última sincronización
var when := 0
var device := ""
var theirs := {}                            ## en un conflicto, la partida de la nube
var their := {}                             ## y su revisión, fecha y dispositivo
var google := ""                            ## identificador de Google con el que se puede entrar; vacío: el servicio no lo ofrece
var linked := false                         ## la cuenta está unida a una de Google
var _asked := -1e9                          ## cuándo se preguntó por él
var free := func() -> bool: return true     ## si se puede cambiar la partida ahora mismo (no a mitad de carrera)
var calm := func() -> bool: return true     ## si se puede parar un instante a guardar (también en pausa)
var _wait := -1.0
var _retry := 30.0
var _seen := 0.0                            ## segundos desde la última consulta
var _paused := false
var _lost := ""                            ## huella de la partida con que se abrió, si falta la que se sincronizó o es más vieja


func exists() -> bool: return url != ""
func on() -> bool: return key != ""


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("nube=http://127.0.0.1"): url = a.trim_prefix("nube=")      # servicio local, para las pruebas
	if not exists(): return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
	if d is Dictionary and clean(str(d.get("key", ""))).length() == LEN:
		key = clean(str(d.key))
		rev = int(d.get("rev", 0))
		mark = str(d.get("mark", ""))
		when = int(d.get("when", 0))
		device = str(d.get("device", ""))
		linked = bool(d.get("google", false))
		state = IDLE
		renew()
		_wait = 0.2
		# El navegador escribe cada archivo por su cuenta y un cierre puede dejar el de la cuenta al día y la partida sin guardar.
		# Entonces lo de aquí no vale más que lo de la nube, y subirlo la pisaría.
		if SaveGame.fresh or int(SaveGame.data.updated) < int(d.get("at", 0)):
			rev = 0
			mark = ""
			_lost = print_of(SaveGame.data)
	look.call_deferred()
	SaveGame.changed.connect(func() -> void: if on() and state != CONFLICT: _wait = maxf(_wait, 6.0) if _wait < 0.0 else _wait)


func _notification(w: int) -> void:
	if w == NOTIFICATION_APPLICATION_PAUSED: _paused = true
	elif (w == NOTIFICATION_APPLICATION_RESUMED or w == NOTIFICATION_APPLICATION_FOCUS_IN) and on() and _seen > 120.0 and state in [IDLE, OFFLINE]:
		_paused = false
		_seen = 0.0
		sync()


func _process(dt: float) -> void:
	_seen += dt
	if _wait < 0.0 or not on() or state == BUSY or state == CONFLICT: return
	_wait -= dt
	if _wait < 0.0:
		if calm.call(): sync()
		else: _wait = 1.0


static func clean(t: String) -> String:
	var out := ""
	for c in t.to_upper():
		if c in "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ": out += c
	return out


static func pretty(k: String) -> String:
	return "%s %s %s %s" % [k.left(4), k.substr(4, 4), k.substr(8, 4), k.substr(12)]


## Con qué nombre aparece este dispositivo
static func here() -> String:
	if Settings.is_web(): return "Navegador del móvil" if DisplayServer.is_touchscreen_available() else "Navegador"
	return {"Windows": "PC", "Linux": "PC", "macOS": "Mac", "Android": "Móvil Android", "iOS": "iPhone o iPad"}.get(OS.get_name(), OS.get_name())


## Quita lo que vale lo mismo que no estar: cada apartado se rellena con ceros y listas vacías al mirarlo por primera vez, y eso no es haber jugado
static func _bare(v: Variant) -> Variant:
	if v is Array: return v.map(func(x: Variant) -> Variant: return _bare(x))
	if not v is Dictionary: return v
	var o := {}
	for k in v:
		var x: Variant = _bare(v[k])
		if x == null or ((x is Dictionary or x is Array or x is String) and x.is_empty()) or ((x is int or x is float or x is bool) and not x): continue
		o[k] = x
	return o


## Sin lo que aparece solo con mirarlo: los desafíos sin empezar (salen de la identidad de la partida, y cumplirlos o cambiarlos mueve dinero),
## las ofertas de publicidad del día y los colores de un equipo que no existe
static func _calm(c: Dictionary) -> void:
	c.erase("challenge_n")
	if c.get("challenges") is Array: c.challenges = c.challenges.filter(func(q: Variant) -> bool: return q is Dictionary and float(q.get("have", 0.0)) > 0.0)
	if c.get("sponsors") is Dictionary:
		c.sponsors = c.sponsors.duplicate()
		for k in ["offers", "day", "made"]: c.sponsors.erase(k)
	if c.get("team") is Dictionary and String(c.team.get("name", "")) == "":
		c.team = c.team.duplicate()
		for k in ["c1", "c2"]: c.team.erase(k)


## Huella de lo que importa: ni la fecha de guardado ni los fantasmas (cada récord ya lleva su tiempo). Los números se igualan pasando por JSON.
static func print_of(d: Dictionary) -> String:
	var c := d.duplicate()
	c.erase("updated")
	var r := {}
	var all: Variant = d.get("records")
	if all is Dictionary:
		for k in all: r[k] = [all[k].get("time"), all[k].get("date")] if all[k] is Dictionary else all[k]
	c.records = r
	_calm(c)
	return JSON.stringify(_bare(JSON.parse_string(JSON.stringify(c)))).sha256_text()


## La huella que apuntaba la versión 0.15, para no confundir una actualización del juego con haber jugado
static func print_015(d: Dictionary) -> String:
	var c := d.duplicate()
	c.erase("updated")
	var r := {}
	var all: Variant = d.get("records")
	if all is Dictionary:
		for k in all: r[k] = [all[k].get("time"), all[k].get("date")] if all[k] is Dictionary else all[k]
	c.records = r
	for k in ["rally", "sponsors", "team"]: if c.get(k) is Dictionary and (_bare(c[k]) as Dictionary).is_empty(): c.erase(k)
	if c.get("stats") is Dictionary and not c.stats.get("group_titles", 0):
		c.stats = c.stats.duplicate()
		c.stats.erase("group_titles")
	return JSON.stringify(JSON.parse_string(JSON.stringify(c))).sha256_text()


## Pasa la huella de la 0.15 a la de ahora
func renew() -> void:
	if mark == "" or mark != print_015(SaveGame.data): return
	mark = print_of(SaveGame.data)
	_store()


func pending() -> bool: return print_of(SaveGame.data) != mark


## Partida sin estrenar: ni coches, ni un movimiento de dinero, ni un récord. No hay nada que perder al cambiarla.
func untouched() -> bool:
	var d := SaveGame.data
	return d.garage.is_empty() and d.ledger.is_empty() and d.records.is_empty() and int(d.money) == Career.START_MONEY


## Pregunta al servicio si se puede entrar con Google. Así el botón solo existe cuando funciona.
func look() -> void:
	if not exists() or google != "" or Time.get_ticks_msec() - _asked < 60000.0: return
	_asked = Time.get_ticks_msec()
	var r := await _ask(HTTPClient.METHOD_GET, "/")
	if r.code != 200:
		_asked = -1e9
		return
	google = str(r.body.get("google", "")).left(120)
	if google != "": changed.emit()


# --- Cuenta -------------------------------------------------------------------------------------
func create() -> void:
	_go(BUSY, "Creando la cuenta…")
	var r := await _ask(HTTPClient.METHOD_POST, "/cuenta")
	if r.code != 201 or clean(str(r.body.get("clave", ""))).length() != LEN:
		_go(OFF, _why(r))
		return
	key = clean(str(r.body.clave))
	rev = 0
	mark = ""
	_store()
	await _push(0)


## Entra con la clave de una cuenta que ya existe
func enter(k: String) -> void:
	k = clean(k)
	if k.length() != LEN:
		_go(OFF, Loc.f("La clave tiene %d letras y números", LEN))
		return
	_go(BUSY, "Entrando…")
	key = k
	var r := await _ask(HTTPClient.METHOD_GET, "/estado")
	if r.code != 200:
		key = ""
		_go(OFF, _why(r))
		return
	rev = 0
	mark = ""
	linked = bool(r.body.get("google", false))
	_store()
	if int(r.body.get("rev", 0)) == 0: await _push(0)
	elif untouched(): await _pull()      # recién instalado: no hay nada que decidir
	else: await _compare()


## Deja de usar la cuenta en este dispositivo. La partida se queda en los dos sitios.
func leave() -> void:
	key = ""
	rev = 0
	mark = ""
	linked = false
	theirs = {}
	_wait = -1.0
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH)) if not Settings.is_web() else DirAccess.open("user://").remove(PATH.get_file())
	_go(OFF, "")


func erase() -> void:
	_go(BUSY, "Borrando la cuenta…")
	var r := await _ask(HTTPClient.METHOD_DELETE, "/cuenta")
	if r.code == 200 or r.code == 401:
		leave()
		_go(OFF, "Cuenta borrada de la nube. Tu partida sigue en este dispositivo.")
	else: _go(IDLE, _why(r))


## Separa la cuenta de Google. La clave sigue valiendo.
func unlink() -> void:
	var r := await _ask(HTTPClient.METHOD_DELETE, "/google")
	if r.code == 200:
		linked = false
		_store()
	else: note = _why(r)
	changed.emit()


# --- Sincronizar --------------------------------------------------------------------------------
func sync() -> void:
	if not on() or state == BUSY or state == CONFLICT: return
	_wait = -1.0
	_seen = 0.0
	_go(BUSY, "Sincronizando…")
	var r := await _ask(HTTPClient.METHOD_GET, "/estado")
	if r.code != 200:
		_fail(r)
		return
	linked = bool(r.body.get("google", false))
	var there := int(r.body.get("rev", 0))
	if there > rev:
		if mark != "" and not pending(): await _pull()
		elif _lost != "" and (untouched() or print_of(SaveGame.data) == _lost):      # y aquí no se ha tocado nada desde entonces
			if not untouched(): SaveGame.keep_previous()
			await _pull()
		else: await _compare()
	elif pending() or there < rev: await _push(there)
	else:
		when = int(r.body.get("fecha", when))
		device = str(r.body.get("equipo", device))
		_done()


func _push(base: int) -> void:
	_go(BUSY, "Guardando en la nube…")
	var fp := print_of(SaveGame.data)
	var t := _wrap(SaveGame.data)
	if t == "":
		_go(OFFLINE, "La partida ocupa demasiado para la nube.")
		return
	var r := await _ask(HTTPClient.METHOD_PUT, "/partida", {"base": base, "datos": t, "suma": t.sha256_text(), "equipo": here()})
	if r.code == 200:
		rev = int(r.body.rev)
		mark = fp
		when = int(r.body.fecha)
		device = here()
		_done()
		if pending(): _wait = 6.0
	elif r.code == 409: await _compare()
	else: _fail(r)


func _fetch() -> Dictionary:
	var r := await _ask(HTTPClient.METHOD_GET, "/partida")
	if r.code != 200:
		_fail(r)
		return {}
	var d := _unwrap(str(r.body.get("datos", "")), str(r.body.get("suma", "")))
	if d.is_empty():
		_go(OFFLINE, "La partida de la nube no se puede leer. La de aquí no se ha tocado.")
		return {}
	their = r.body
	their.erase("datos")
	return d


func _pull() -> void:
	_go(BUSY, "Trayendo la partida de la nube…")
	var was := print_of(SaveGame.data)
	var d := await _fetch()
	if d.is_empty(): return
	while not free.call(): await get_tree().process_frame
	if print_of(SaveGame.data) != was and not untouched():      # mientras bajaba se ha jugado aquí
		theirs = d
		_go(CONFLICT, "")
		return
	_take(d)


## Las dos han cambiado: si en realidad son la misma no hay nada que preguntar
func _compare() -> void:
	_go(BUSY, "Comparando con la nube…")
	var d := await _fetch()
	if d.is_empty(): return
	if print_of(d) == print_of(SaveGame.data):
		rev = int(their.rev)
		mark = print_of(SaveGame.data)
		when = int(their.fecha)
		device = str(their.equipo)
		_done()
		return
	theirs = d
	_go(CONFLICT, "")


func _take(d: Dictionary) -> void:
	_keep_ghosts(d)
	SaveGame.adopt(d)
	rev = int(their.rev)
	mark = print_of(SaveGame.data)
	when = int(their.fecha)
	device = str(their.equipo)
	theirs = {}
	_done()
	pulled.emit(device)


## Resuelve un conflicto. La partida que no se elige queda como «anterior» en este dispositivo.
func choose(cloud: bool) -> void:
	if state != CONFLICT: return
	var d := theirs
	theirs = {}
	if cloud:
		SaveGame.keep_previous()
		_take(d)
	else:
		SaveGame.keep_previous(d)
		await _push(int(their.rev))


## Al cerrar el juego: sube lo que falte, sin hacer esperar más de tres segundos
func flush() -> void:
	if not on() or state == CONFLICT or (state != BUSY and not pending()): return
	if state != BUSY: sync()
	var t := Time.get_ticks_msec()
	while state == BUSY and Time.get_ticks_msec() - t < 3000: await get_tree().process_frame


# --- Por dentro ---------------------------------------------------------------------------------
func _go(s: int, n: String) -> void:
	state = s
	note = n
	changed.emit()


func _done() -> void:
	_lost = ""
	_retry = 30.0
	_store()
	_go(IDLE, "")
	if Team.waiting(): Team.refresh()
	if WorldTimes.waiting(): WorldTimes.flush()
	if Market.waiting(): Market.refresh()


func _fail(r: Dictionary) -> void:
	if r.code == 401:
		leave()
		_go(OFF, "Esta cuenta ya no existe. Tu partida sigue en este dispositivo.")
		return
	_wait = _retry
	_retry = minf(_retry * 2.0, 600.0)
	_go(OFFLINE, _why(r))


func _why(r: Dictionary) -> String:
	if r.body.has("error"): return Loc.t(str(r.body.error).left(160))
	return "No se ha podido llegar a la nube. Comprueba la conexión." if r.code == 0 else Loc.f("La nube ha respondido con un error (%d).", r.code)


func _store() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"key": key, "rev": rev, "mark": mark, "when": when, "device": device, "google": linked, "at": int(SaveGame.data.updated)}))
		f.close()


## Partida comprimida en base64. Si no cabe, se dejan fuera los fantasmas más antiguos (los tiempos van siempre).
static func _wrap(d: Dictionary) -> String:
	var c := d
	for i in 6:
		var raw := JSON.stringify(c).to_utf8_buffer()
		var t := Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_GZIP))
		if t.length() <= LIMIT: return t
		if c == d and i == 0: c = d.duplicate(true)
		var over := raw.size() * (1.0 - float(LIMIT) / t.length()) * 1.1
		var keys: Array = c.records.keys().filter(func(k: String) -> bool: return not c.records[k].get("ghost", []).is_empty())
		keys.sort_custom(func(a: String, b: String) -> bool: return str(c.records[a].get("date", "")) < str(c.records[b].get("date", "")))
		for k in keys:
			if over <= 0.0: break
			over -= JSON.stringify(c.records[k].ghost).length()
			c.records[k].ghost = []
	return ""


static func _unwrap(t: String, sum: String) -> Dictionary:
	if t == "" or t.sha256_text() != sum: return {}
	var raw := Marshalls.base64_to_raw(t)
	if raw.is_empty(): return {}
	raw = raw.decompress_dynamic(RAW, FileAccess.COMPRESSION_GZIP)
	var d: Variant = JSON.parse_string(raw.get_string_from_utf8()) if not raw.is_empty() else null
	return d if SaveGame.valid(d) else {}


## Si la nube no llevaba un fantasma por falta de sitio y aquí está el de esa misma vuelta, se conserva
static func _keep_ghosts(d: Dictionary) -> void:
	var mine: Dictionary = SaveGame.data.records
	if not d.get("records") is Dictionary: return
	for k in d.records:
		var r: Variant = d.records[k]
		if r is Dictionary and mine.has(k) and r.get("ghost", []).is_empty() and is_equal_approx(float(r.get("time", 0.0)), float(mine[k].time)): r.ghost = mine[k].get("ghost", [])


func _ask(method: int, path: String, body: Variant = null) -> Dictionary:
	var h := HTTPRequest.new()
	h.timeout = 25.0
	h.use_threads = not Settings.is_web()
	h.body_size_limit = 4000000
	add_child(h)
	var head := PackedStringArray()
	if key != "" and path != "/cuenta" or method == HTTPClient.METHOD_DELETE: head.append("Authorization: Bearer " + key)
	if body != null: head.append("Content-Type: application/json")
	var out := {"code": 0, "body": {}}
	if h.request(url + path, head, method, JSON.stringify(body) if body != null else "") == OK:
		var r: Array = await h.request_completed
		if r[0] == HTTPRequest.RESULT_SUCCESS:
			out.code = r[1]
			var j: Variant = JSON.parse_string((r[3] as PackedByteArray).get_string_from_utf8())
			if j is Dictionary: out.body = j
	h.queue_free()
	return out
