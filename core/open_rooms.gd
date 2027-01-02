class_name OpenRooms
extends Node
## Salas públicas: el anfitrión anuncia la suya en el servicio, los demás las ven en una lista, y «Partida rápida» busca una o la abre.
## El servicio solo lleva el tablón; una vez dentro, los juegos hablan directamente entre ellos, como con un código.
const BEAT := 30.0             ## segundos entre avisos
const SOON := 3.0              ## y lo que se espera para contar un cambio
const TRIES := 4               ## salas que se prueban antes de abrir una
signal changed
var wait := 45.0               ## con gente, la partida de una sala pública empieza sola
var on := false                ## mi sala está en la lista
var why := ""                  ## por qué no se ha podido anunciar
var rooms: Array = []
var bad := ""                  ## por qué no se ha podido leer la lista
var busy := false
var at := -1000.0              ## cuándo se leyó
var quick := -1                ## modo que se está buscando, o -1
var told := ""                 ## en qué anda la búsqueda
var _t := 0.0
var _last := ""
var _sending := false
var _queue: Array = []


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	Net.changed.connect(_on_net)
	Net.closed.connect(_on_closed)


static func version() -> String: return String(ProjectSettings.get_setting("application/config/version"))


# --- Anunciar -------------------------------------------------------------------------------------------------------------
## Pone o quita mi sala de la lista. Solo el anfitrión.
func open(yes: bool) -> void:
	if not Net.is_host() or yes == on: return
	on = yes
	why = ""
	_last = ""
	_t = 0.0
	Net.set_room("open", yes)
	if not yes:
		Net.set_room("auto", 0.0)
		_take_down()
	changed.emit()


func _card() -> Dictionary:
	var r := Net.room
	var stage := int(r.mode) == Net.Play.STAGE
	return {"codigo": Net.code, "de": Safety._own(), "nombre": Net.clean_name(String(Settings.data.net_name)), "version": version(), "modo": int(r.mode), "trazado": String(r.stage if stage else r.track),
		"vueltas": int(r.laps), "clima": int(r.weather), "hora": int(r.hour), "coche": String(r.car), "n": Net.players.size(), "jugando": Net.running and not Net.open_ended()}


func _announce() -> void:
	if _sending: return
	_sending = true
	var d := _card()
	_last = str(d)
	_t = BEAT
	var r: Dictionary = await Cloud._ask(HTTPClient.METHOD_POST, "/salas", d)
	_sending = false
	if not on:
		_take_down()      # se ha quitado mientras contestaba
		return
	var was := why
	why = "" if r.code == 200 else Cloud._why(r)
	if r.code == 403:      # denunciado: con código sigue valiendo
		on = false
		Net.set_room("open", false)
		Net.set_room("auto", 0.0)
	if why != was or not on: changed.emit()


func _take_down() -> void: Cloud._ask(HTTPClient.METHOD_DELETE, "/salas", {"de": Safety._own()})


func _on_net() -> void:
	if on and not Net.is_host(): _off()


func _off() -> void:
	on = false
	why = ""
	_take_down()
	changed.emit()


func _process(dt: float) -> void:
	if not on: return
	_t -= dt
	if _t > SOON and _last != "" and str(_card()) != _last: _t = SOON
	if _t <= 0.0: _announce()
	_count()


## Con desconocidos nadie sabe quién tiene que darle a empezar: con dos o más sale sola a los 45 segundos, y llena, a los 5
func _count() -> void:
	var at_ := float(Net.room.auto)
	if Net.running or Net.players.size() < 2:
		if at_ > 0.0: _auto(0.0)
	elif at_ <= 0.0: _auto(Net.now() + wait)
	elif Net.now() >= at_:
		_auto(0.0)
		Net.start_game()
	elif Net.players.size() >= Net.MAX and at_ > Net.now() + 5.0: _auto(Net.now() + 5.0)


func _auto(t: float) -> void:
	Net.set_room("auto", t)
	changed.emit()


# --- Lista ----------------------------------------------------------------------------------------------------------------
func load_list() -> void:
	if busy: return
	busy = true
	changed.emit()
	var r: Dictionary = await Cloud._ask(HTTPClient.METHOD_GET, "/salas?version=" + version())
	busy = false
	at = Time.get_ticks_msec() / 1000.0
	bad = "" if r.code == 200 else Cloud._why(r)
	rooms = clean(r.body.get("salas")) if r.code == 200 else []
	changed.emit()


## Lo que llega de fuera no se usa tal cual, y las de quien tienes bloqueado no salen
static func clean(l: Variant) -> Array:
	var o := []
	if not l is Array: return o
	for q: Variant in l:
		if not q is Dictionary or o.size() >= 60: continue
		var code := Net.clean_code(str(q.get("codigo", "")))
		var who := str(q.get("quien", ""))
		if code.length() != Net.CODE_LEN or Safety.blocked("p:" + who) or who == Safety.pid(): continue
		var mode := clampi(int(q.get("modo", 1)), 0, Net.Play.size() - 1)
		var track := str(q.get("trazado", ""))
		if mode == Net.Play.STAGE and not StageData.exists_id(track) or mode in [Net.Play.RACE, Net.Play.FREE] and not Circuits.exists(track): continue
		var car := str(q.get("coche", ""))
		o.append({"code": code, "who": who, "name": Net.clean_name(str(q.get("nombre", ""))), "mode": mode, "track": track, "laps": clampi(int(q.get("vueltas", 1)), 1, 50),
			"weather": clampi(int(q.get("clima", 0)), 0, Atmosphere.W_NAMES.size() - 1), "hour": clampi(int(q.get("hora", 12)), 0, 24), "car": car if VehicleSpec.exists(car) else "",
			"n": clampi(int(q.get("n", 1)), 1, Net.MAX), "busy": q.get("jugando", false) == true})
	return o


# --- Partida rápida -------------------------------------------------------------------------------------------------------
## Busca una sala pública de ese tipo que no haya empezado; si no hay o no se puede entrar, abre una
func seek(mode: int) -> void:
	if quick >= 0: return
	quick = mode
	_tell("Buscando una sala…")
	await load_list()
	if quick < 0: return
	if bad != "":
		stop()
		return
	_queue = rooms.filter(func(q: Dictionary) -> bool: return q.mode == mode and not q.busy and q.n < Net.MAX).slice(0, TRIES)
	_next()


func stop() -> void:
	quick = -1
	told = ""
	_queue.clear()
	changed.emit()


func _tell(t: String) -> void:
	told = t
	changed.emit()


func _next() -> void:
	if _queue.is_empty():
		_tell("No hay ninguna con sitio: abro una para ti…")
		var mode := quick
		Net.create()
		while Net.phase == Net.Phase.CONNECTING: await get_tree().process_frame
		if quick < 0: return
		stop()
		if Net.is_host():
			Net.set_room("mode", mode)
			open(true)
		return
	var q: Dictionary = _queue.pop_front()
	_tell(Loc.f("Entrando en la sala de %s…", q.name))
	Net.join(q.code, true)
	while Net.phase == Net.Phase.CONNECTING: await get_tree().process_frame
	if quick < 0: return
	if Net.active():
		stop()
		if Net.running and Net.open_ended(): Net.enter_game()      # un paseo no espera a nadie
	else: _next()


func _on_closed(_why: String) -> void:
	if on: _off()
