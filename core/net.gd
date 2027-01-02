extends Node
## Multijugador: salas de hasta ocho personas. Una crea la sala y las demás entran con su código; se conectan entre ellas por
## WebRTC, igual en navegador, PC y móvil. Cada cual simula su coche y manda su estado; quien creó la sala lo reparte.
signal changed                                    ## jugadores, opciones o conexión
signal closed(why: String)                        ## fin de la sala ("" si sales tú)
signal started(cfg: Dictionary)                   ## empieza una partida
signal ended                                      ## el anfitrión devuelve a todos a la sala
signal state(id: int, data: PackedByteArray, at: int)
signal game_msg(from: int, kind: int, data: Dictionary)

enum { STATE, HELLO, WELCOME, REFUSE, LIST, ROOM, ME, START, READY, GO, PING, PONG, FINISH, FIN, RESULTS, KICK, END, AWAY, LAP, VOTE, DENT }      ## tipos de mensaje
enum Play { ROAM, RACE, FREE, STAGE }            ## paseo por el mundo abierto, carrera, entrenamiento libre y tramo de rally
enum Phase { OFF, CONNECTING, LOBBY }
const MAX := 8
const ABC := "ABCDEFGHJKMNPQRSTUVWXYZ23456789"      ## sin letras que se confundan
const CODE_LEN := 5
const SERVER := "wss://0.peerjs.com/peerjs?key=peerjs"
const PAGE := "https://pabloskyyt00-max.github.io/Car-game/"
const ICE := {"iceServers": [{"urls": ["stun:stun.l.google.com:19302", "stun:stun1.l.google.com:19302"]},
	{"urls": ["turn:eu-0.turn.peerjs.com:3478", "turn:us-0.turn.peerjs.com:3478"], "username": "peerjs", "credential": "peerjsp"}]}
const STAGGER := 6.0                              ## segundos entre salidas en un tramo
const SILENCE := 25.0                             ## segundos sin noticias para dar a alguien por perdido

const CARD := ["car", "look", "ix", "rcar", "rlook", "rloan", "ava"]      ## lo que cambia al elegir otro coche

var phase := Phase.OFF
var code := ""
var me := 0
var players := {}                                 ## id -> {id, name, car, look, ix, slot, game, ping}; game: partida en la que está (0, ninguna)
## mode: Play. car: modelo prestado e igual para todos ("" = cada cual el que quiera)
var room := {"mode": 1, "track": "valdoria", "laps": 3, "weather": 0, "hour": 12.0, "contact": true, "car": "", "start": 0, "stage": "cortijo", "open": false, "auto": 0.0}      ## open: sale en la lista pública; auto: hora a la que empieza sola, o 0
var pick := ""                                    ## modelo prestado con el que juego en las salas ("" = mi coche)
var cfg := {}                                     ## partida en marcha
var running := false                              ## hay una partida en marcha en la sala
var note := ""                                    ## en qué anda la conexión
var lag := 0.0                                    ## solo para pruebas: retraso añadido al recibir
var loss := 0.0                                   ## solo para pruebas: parte de los estados que se pierden
var sent := 0
var received := 0
var _sig := Signaling.new()
var _rtc: WebRTCMultiplayerPeer
var _no := {}                                     ## a quién no se deja entrar -> motivo
var _links := {}                                  ## buzón -> {pc, id, t} mientras se conecta
var _heard := {}                                  ## id -> segundos desde el último paquete
var _fresh := {}                                  ## id -> último estado sin repartir
var _loaded := {}
var _off := 0.0
var _pings: Array = []
var _ping_t := 0.0
var _ping_n := 0
var _relay_t := 0.0
var _tries := 0
var _late: Array = []
var _bye: Array = []
var _url := SERVER
var _go := {}
var votes := {}                                   ## el coche más votado en una quedada: quién -> a quién
var _dents := {}                                  ## golpes que lleva cada coche en esta partida, en el anfitrión
var _laps := {}                                   ## mejores vueltas de un entrenamiento, en el anfitrión
var _times := {}                                  ## llegadas que ha recibido el anfitrión
var _end_at := INF
var _tick := 0.0                                  ## reloj común al paso de la física
var _again := -1.0
var open: OpenRooms                               ## salas públicas y partida rápida
var _via := false                                 ## entro desde la lista pública
var _meet := false                                ## sala con código fijo (la de un equipo): si ya está abierta se entra, y si no, se abre



func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("senal=ws://127.0.0.1"): _url = a.trim_prefix("senal=")      # servidor local, para las pruebas
	_sig.opened.connect(_on_open)
	_sig.failed.connect(_on_sig_failed)
	_sig.message.connect(_on_signal)
	changed.connect(_keep_alive)
	open = OpenRooms.new()
	add_child(open)


func active() -> bool:
	return phase == Phase.LOBBY


func is_host() -> bool:
	return me == 1


## Reloj común de la sala, en segundos
func now() -> float:
	return Time.get_ticks_usec() / 1e6 + _off


## El mismo reloj, avanzando con cada paso de física: varios pasos seguidos en un fotograma no caen en el mismo instante
func tick() -> float:
	return _tick


func _physics_process(dt: float) -> void:
	_tick += dt
	var e := now() - _tick
	if absf(e) > 0.2: _tick += e
	else: _tick += e * 0.02


func in_game(id: int) -> bool:
	return players.has(id) and cfg.has("seed") and int(players[id].game) == int(cfg.seed)


# --- Entrar y salir ------------------------------------------------------------------------------------------------------
func card() -> Dictionary:
	var a := Practice.ride(pick)
	var b := Practice.ride(pick, String(room.stage))      # con qué correría un tramo
	return {"pid": Safety.pid(), "name": clean_name(String(Settings.data.net_name)), "car": a.vehicle, "look": a.look, "ix": Engines.base(a.vehicle, Look.of(a.look).eng).index, "rcar": b.vehicle, "rlook": b.look, "rloan": b.loan, "ava": Avatar.mine()}


static func clean_name(t: String) -> String:
	var o := ""
	for ch in t.strip_edges():
		if ch.unicode_at(0) >= 32 and ch.unicode_at(0) != 127: o += ch
	return o.left(14) if o != "" and not Safety.rude(o.left(14)) else "Piloto"


func _clean(d: Dictionary, id: int) -> Dictionary:
	var car := String(d.get("car", ""))
	if not VehicleSpec.exists(car): car = Practice.BASIC
	var rc := String(d.get("rcar", ""))
	if not rc in RallyKit.eligible(): rc = Rally.SCHOOL
	var pid := str(d.get("pid", ""))
	var p := {"id": id, "pid": pid if Safety.is_pid(pid) else "", "name": clean_name(String(d.get("name", ""))), "car": car, "look": _clean_look(d.get("look")), "ix": clampi(int(d.get("ix", 0)), 0, 999), "rcar": rc, "rlook": _clean_look(d.get("rlook")), "rloan": d.get("rloan") == true, "ava": Avatar.checked(d.get("ava")), "slot": 0, "game": 0, "ping": 0}
	if id != me and Safety.blocked("p:" + pid): _veil(p)
	return p


static func _clean_look(raw: Variant) -> Dictionary:
	var l := Look.of({})
	if not raw is Dictionary: return l
	for k in l: if typeof(raw.get(k)) == typeof(l[k]): l[k] = raw[k]
	return Safety.clean_look(Look.checked(l))


## Lo que llega de otro ordenador nunca se usa tal cual: tipos, límites y nombres conocidos
func _clean_room(d: Dictionary) -> Dictionary:
	var r := {"mode": 1, "track": Circuits.HOME, "laps": 3, "weather": 0, "hour": 12.0, "contact": true, "car": "", "start": 0, "stage": "cortijo", "open": false, "auto": 0.0}
	for k in r: if typeof(d.get(k)) == typeof(r[k]): r[k] = d[k]
	if not StageData.exists_id(r.stage): r.stage = "cortijo"
	if not Circuits.exists(r.track): r.track = Circuits.HOME
	if not VehicleSpec.exists(str(r.car)): r.car = ""
	r.mode = clampi(r.mode, 0, Play.size() - 1)
	r.laps = clampi(r.laps, 1, 20)
	r.weather = clampi(r.weather, 0, Atmosphere.W_NAMES.size() - 1)
	r.hour = clampf(r.hour, 0.0, 24.0)
	r.start = clampi(r.start, 0, 7)
	return r


## La partida viaja con «play»; el limpiador mira «mode», como en la sala
static func _room_cfg(d: Dictionary) -> Dictionary:
	var c := d.duplicate()
	if c.get("play") is int: c.mode = c.play
	return c


func _clean_cfg(d: Dictionary) -> Dictionary:
	if d.is_empty(): return {}
	var r := _clean_room(d)
	r.play = r.mode
	r.erase("mode")
	if r.play != Play.STAGE: r.erase("stage")
	r.merge({"net": true, "roam": r.play == Play.ROAM, "seed": int(d.get("seed", 1)), "t0": float(d.get("t0", now())), "order": [], "people": {}})
	r.people = _clean_people(d.get("people"))
	if d.get("order") is Array: for id in d.order: if r.people.has(id) and not r.order.has(id): r.order.append(id)
	return r


func _clean_people(d: Variant) -> Dictionary:
	var o := {}
	if d is Dictionary: for id in d: if id is int and d[id] is Dictionary and o.size() < MAX:
		o[id] = _clean(d[id], id)
		for k in ["slot", "game", "ping"]: o[id][k] = int(d[id].get(k, 0))
		o[id].slot = clampi(o[id].slot, 0, MAX - 1)
	return o


func create() -> void:
	leave()
	me = 1
	_off = 0.0
	_tries = 0
	phase = Phase.CONNECTING
	note = "Abriendo la sala…"
	changed.emit()
	_new_code()


## Se encuentra con otros en una sala de código conocido, sin saber quién llega primero
func meet(c: String) -> void:
	leave()
	code = c
	_tries = 0
	_meet = true
	phase = Phase.CONNECTING
	_meet_as(true)


func _meet_as(host: bool) -> void:
	for k in _links: _links[k].pc.close()
	_links.clear()
	if _rtc: _rtc.close()
	_rtc = null
	_again = -1.0
	me = 1 if host else randi_range(2, 2000000000)
	note = "Buscando a tu equipo…"
	changed.emit()
	_sig.close()
	_sig.open(_url, "vertice-" + code.to_lower() if host else "vertice-c%x%x" % [randi(), randi()])


func _new_code() -> void:
	code = ""
	for i in CODE_LEN: code += ABC[randi() % ABC.length()]
	_sig.open(_url, "vertice-" + code.to_lower())


static func clean_code(t: String) -> String:
	var o := ""
	for ch in t.to_upper().replace("O", "").replace("0", "").replace("I", "").replace("1", "").replace("L", ""): if ch in ABC: o += ch
	return o.left(CODE_LEN)


func join(c: String, listed := false) -> void:
	leave()
	_via = listed
	code = clean_code(c)
	me = randi_range(2, 2000000000)
	_tries = 0
	_again = -1.0
	phase = Phase.CONNECTING
	note = Loc.f("Buscando la sala %s…", code)
	changed.emit()
	_sig.open(_url, "vertice-c%x%x" % [randi(), randi()])


## Sale de la sala. Con motivo, avisa al juego.
func leave(why := "") -> void:
	var was := phase
	if _rtc and was == Phase.LOBBY and why == "":
		_send(0 if is_host() else 1, AWAY, {"bye": true})
	_sig.close()
	for k in _links: _links[k].pc.close()
	_links.clear()
	if _rtc:
		_bye.append([_rtc, 0.6])      # la despedida tiene que llegar antes de cortar
		_rtc = null
	phase = Phase.OFF
	players.clear()
	_heard.clear()
	_no.clear()
	_fresh.clear()
	_late.clear()
	running = false
	cfg = {}
	_go = {}
	_end_at = INF
	_again = -1.0
	_meet = false
	_via = false
	room.open = false
	room.auto = 0.0
	me = 0
	note = ""
	if was != Phase.OFF:
		closed.emit(why)
		changed.emit()


func _on_open() -> void:
	if is_host():
		if phase == Phase.LOBBY: return      # el buzón se había caído y ha vuelto
		_make_peer()
		_rtc.create_server()
		players[1] = _clean(card(), 1)
		phase = Phase.LOBBY
		note = ""
		changed.emit()
		return
	note = "Conectando con el anfitrión…"
	changed.emit()
	_call_host()


func _call_host() -> void:
	for k in _links: _links[k].pc.close()
	_links.clear()
	_make_peer()
	_rtc.create_client(me)
	var pc := _link("vertice-" + code.to_lower(), 1)
	if pc: pc.create_offer()


func _make_peer() -> void:
	_rtc = WebRTCMultiplayerPeer.new()
	var p := _rtc
	_rtc.peer_connected.connect(func(id: int) -> void: if p == _rtc: _on_peer(id))
	_rtc.peer_disconnected.connect(func(id: int) -> void: if p == _rtc: _on_gone(id))


func _link(box: String, id: int, call_id := "dc_%x%x" % [randi(), randi()]) -> WebRTCPeerConnection:
	var pc := WebRTCPeerConnection.new()
	if pc.initialize(ICE) != OK:
		leave("Este dispositivo no admite el multijugador (WebRTC)")
		return null
	# El servidor público solo reparte mensajes con el formato exacto de PeerJS; lo nuestro va en «metadata»
	pc.session_description_created.connect(func(type: String, sdp: String) -> void:
		pc.set_local_description(type, sdp)
		var p := {"sdp": {"type": type, "sdp": sdp}, "type": "data", "connectionId": call_id}
		if type == "offer": p.merge({"label": call_id, "reliable": true, "serialization": "binary", "metadata": {"id": me, "ver": version()}})
		_sig.send(type.to_upper(), box, p))
	pc.ice_candidate_created.connect(func(media: String, index: int, cand: String) -> void:
		_sig.send("CANDIDATE", box, {"candidate": {"candidate": cand, "sdpMid": media, "sdpMLineIndex": index}, "type": "data", "connectionId": call_id}))
	_links[box] = {"pc": pc, "id": id, "t": 0.0, "met": false}
	_rtc.add_peer(pc, id)
	return pc


static func version() -> String:
	return String(ProjectSettings.get_setting("application/config/version"))


func _on_sig_failed(why: String) -> void:
	if _meet and is_host() and why == "ocupado" and phase == Phase.CONNECTING: _meet_as(false)      # alguien la tiene abierta
	elif is_host() and why == "ocupado" and _tries < 5 and not _meet:
		_tries += 1
		_new_code()
	elif phase == Phase.CONNECTING and _links.values().any(func(l: Dictionary) -> bool: return l.met): return      # ya se conocen: el buzón sobra
	elif phase == Phase.CONNECTING: leave("No se ha podido llegar al servidor de salas. Comprueba la conexión.")
	elif is_host() and phase == Phase.LOBBY:      # la partida sigue; solo hace falta el buzón para que entre más gente
		await get_tree().create_timer(4.0, true, false, true).timeout
		if is_host() and phase == Phase.LOBBY and not _sig.is_open(): _sig.open(_url, "vertice-" + code.to_lower())


func _on_signal(type: String, src: String, p: Dictionary) -> void:
	match type:
		"OFFER":
			if not is_host() or _rtc == null: return
			var meta := _dict(p, "metadata")
			var id := int(meta.get("id", 0))
			# A quien no puede entrar también se le contesta, para decirle el motivo; el margen evita que lo haga una multitud
			if id < 2 or players.has(id) or _rtc.has_peer(id) or _links.has(src) or players.size() + _links.size() >= MAX + 4: return
			if String(meta.get("ver", "")) != version(): _no[id] = Loc.f("El anfitrión tiene otra versión del juego (%s). Recargad los dos la página.", version())
			var pc := _link(src, id, String(p.get("connectionId", "")).left(64))
			if pc: pc.set_remote_description("offer", String(_dict(p, "sdp").get("sdp", "")))
		"ANSWER":
			if is_host() or not _links.has(src): return
			_links[src].met = true
			_links[src].pc.set_remote_description("answer", String(_dict(p, "sdp").get("sdp", "")))
		"CANDIDATE":
			var c := _dict(p, "candidate")
			if _links.has(src) and String(c.get("candidate", "")) != "": _links[src].pc.add_ice_candidate(str(c.get("sdpMid", "0")), int(c.get("sdpMLineIndex", 0)), String(c.candidate))
		"EXPIRE":
			if phase == Phase.CONNECTING and _via:      # la lista iba con retraso
				leave("Esa sala ya se ha cerrado")
			elif phase == Phase.CONNECTING and not is_host() and _again < 0.0:      # código equivocado, o el anfitrión con el juego en segundo plano
				_tries += 1
				if _meet and _tries < 12:      # quien la tenía acaba de irse: se abre otra vez
					get_tree().create_timer(2.5).timeout.connect(func() -> void: if _meet and phase == Phase.CONNECTING and not is_host(): _meet_as(true))
					return
				_again = 4.0
				note = Loc.f("Nadie contesta en la sala %s. ¿Está bien el código? Sigo intentándolo…", code)
				changed.emit()
				if _tries > 14: leave(Loc.f("No hay ninguna sala abierta con el código %s", code))


static func _dict(d: Dictionary, k: String) -> Dictionary:
	var v: Variant = d.get(k)
	return v if v is Dictionary else {}


func _on_peer(id: int) -> void:
	_heard[id] = 0.0
	for k in _links.keys(): if _links[k].id == id: _links.erase(k)
	if is_host(): return
	_sig.close()
	note = "Entrando en la sala…"
	_ping_n = 0
	_ping_t = 0.0
	_pings.clear()
	var c := card()
	if _via: c.via = true
	_send(1, HELLO, c)
	changed.emit()


func _on_gone(id: int) -> void:
	if is_host(): _drop(id)
	elif id == 1 and phase != Phase.OFF: leave("Se ha perdido la conexión con el anfitrión")


func _drop(id: int) -> void:
	_heard.erase(id)
	_no.erase(id)
	_fresh.erase(id)
	if not players.has(id): return
	players.erase(id)
	_laps.erase(id)
	votes.erase(id)
	_check_end()
	_share()


# --- Mensajes ------------------------------------------------------------------------------------------------------------
func _send(to: int, kind: int, d: Dictionary) -> void:
	if _rtc == null: return
	var b := PackedByteArray([kind])
	b.append_array(var_to_bytes(d))
	_put(to, b, true)


func _put(to: int, b: PackedByteArray, sure: bool) -> void:
	if to == 0:      # a toda la sala, sin contar a quien aún se está conectando
		for id in players: if id != me: _put(id, b, sure)
		return
	if _rtc.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED or not _rtc.has_peer(to) or not _rtc.get_peer(to).connected: return
	_rtc.set_target_peer(to)
	_rtc.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE if sure else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE
	_rtc.put_packet(b)
	sent += b.size()


func _process(dt: float) -> void:
	_sig.poll(dt)
	for i in range(_bye.size() - 1, -1, -1):
		_bye[i][0].poll()
		_bye[i][1] -= dt
		if _bye[i][1] < 0.0:
			_bye[i][0].close()
			_bye.remove_at(i)
	if _again >= 0.0 and phase == Phase.CONNECTING:
		_again -= dt
		if _again < 0.0 and _sig.ready: _call_host()
	if _rtc == null: return
	_rtc.poll()
	while _rtc and _rtc.get_available_packet_count() > 0:
		var from := _rtc.get_packet_peer()
		var b := _rtc.get_packet()
		received += b.size()
		_heard[from] = 0.0
		if b.size() < 1: continue
		if lag > 0.0 or loss > 0.0:
			if b[0] == STATE and randf() < loss: continue
			_late.append([Time.get_ticks_usec() / 1e6 + lag * randf_range(0.8, 1.2) * (1.0 if b[0] == STATE else 0.8), from, b])
		else: _take(from, b)
	while _late.size() > 0 and float(_late[0][0]) < Time.get_ticks_usec() / 1e6:
		var q: Array = _late.pop_front()
		_take(q[1], q[2])
	if _rtc == null: return
	for k in _links.keys():
		_links[k].t += dt
		if _links[k].t > (12.0 if open.quick >= 0 else 25.0):      # buscando partida hay más salas que probar
			if not is_host():
				leave("No se ha podido conectar con el anfitrión. Puede que una de las dos redes no permita la conexión directa.")
				return
			var id: int = _links[k].id
			_links.erase(k)
			if _rtc.has_peer(id): _rtc.remove_peer(id)
	for id in _heard.keys():
		_heard[id] += minf(dt, 0.25)      # tras un parón propio no se culpa a los demás
		if _heard[id] > SILENCE:
			if is_host():
				if _rtc.has_peer(id): _rtc.remove_peer(id)
				_drop(id)
			else:
				leave("El anfitrión ha dejado de responder")
				return
	if is_host():
		_relay(dt)
		if now() > _end_at: _send_results()
	elif phase != Phase.OFF: _ping(dt)


func _take(from: int, b: PackedByteArray) -> void:
	if b[0] == STATE:
		if is_host():
			if b.size() != 1 + RemoteCar.BYTES or not players.has(from): return
			var s := b.slice(1)
			_fresh[from] = s
			state.emit(from, s, 0)
		elif (b.size() - 1) % (1 + RemoteCar.BYTES) == 0:
			for i in range(1, b.size(), 1 + RemoteCar.BYTES):
				for id in players: if int(players[id].slot) == b[i] and id != me: state.emit(id, b, i + 1)
		return
	var v: Variant = bytes_to_var(b.slice(1))
	if not v is Dictionary: return
	var d: Dictionary = v
	if is_host(): _host_got(from, b[0], d)
	elif from == 1: _guest_got(b[0], d)


func _host_got(from: int, kind: int, d: Dictionary) -> void:
	if kind != HELLO and not players.has(from): return
	match kind:
		HELLO:
			if players.has(from): return
			if players.size() >= MAX and not _no.has(from): _no[from] = "La sala está llena"
			if Safety.blocked("p:" + str(d.get("pid", ""))): _no[from] = "No puedes entrar en esta sala"
			if d.has("via") and not room.open and not _no.has(from): _no[from] = "Esa sala ya no es pública"
			if _no.has(from):
				_send(from, REFUSE, {"why": _no[from]})
				return      # se va él; si no lo hace, se le corta por silencio
			var p := _clean(d, from)
			for s in MAX: if not players.values().any(func(q: Dictionary) -> bool: return int(q.slot) == s):
				p.slot = s
				break
			var same := 1
			var base: String = p.name
			while players.values().any(func(q: Dictionary) -> bool: return q.name == p.name):      # dos nombres iguales se distinguen
				same += 1
				p.name = Loc.f("%s %d", [base.left(12), same])
			players[from] = p
			_send(from, WELCOME, {"room": room, "players": players, "running": running, "cfg": cfg if running else {}, "t": now()})
			_share()
		ME:
			var p := _clean(d, from)
			for k in CARD: players[from][k] = p[k]
			_share()
		PING:
			players[from].ping = clampi(int(d.get("rtt", 0)), 0, 9999)
			_send(from, PONG, {"t": float(d.get("t", 0.0)), "h": now()})
		READY:
			if not running or int(d.get("n", 0)) != int(cfg.seed): return
			_loaded[from] = true
			_mark(from, int(cfg.seed))
			if _go.is_empty(): _try_go()
			else: _send(from, GO, _go)
			for id in _laps: _send(from, LAP, _laps[id])
			if votes.size(): _send(from, VOTE, {"votes": votes})
			for id in _dents: _send(from, DENT, {"id": id, "all": _dents[id]})
		AWAY:
			if d.has("bye"): _drop(from)
			else: _mark(from, 0)
		FINISH: _arrival(from, d)
		LAP: _lap_in(from, d)
		VOTE: _vote_in(from, d)
		DENT: _dent_in(from, d)


func _guest_got(kind: int, d: Dictionary) -> void:
	match kind:
		REFUSE: leave(String(d.get("why", "No se ha podido entrar")).left(120))
		WELCOME:
			room = _clean_room(d.room)
			players = _clean_people(d.players)
			running = d.running == true
			cfg = _clean_cfg(_room_cfg(d.cfg))
			if not players.has(me): return
			_off = float(d.t) - Time.get_ticks_usec() / 1e6
			phase = Phase.LOBBY
			note = ""
			changed.emit()
		LIST:
			players = _clean_people(d.players)
			running = d.running == true
			if not players.has(me): return
			changed.emit()
		ROOM:
			room = _clean_room(d)
			changed.emit()
		START:
			cfg = _clean_cfg(_room_cfg(d))
			running = true
			if cfg.order.has(me): started.emit(cfg)
		GO, FIN, RESULTS, LAP, DENT: game_msg.emit(1, kind, d)
		VOTE:
			votes = _clean_votes(d.get("votes"))
			game_msg.emit(1, VOTE, {})
		PONG:
			var t := Time.get_ticks_usec() / 1e6
			var rtt := t - float(d.t)
			_pings.append([rtt, float(d.h) + rtt * 0.5 - t])
			if _pings.size() > 12: _pings.pop_front()
			var best: Array = _pings[0]
			for q in _pings: if q[0] < best[0]: best = q
			_off = best[1] if _pings.size() < 4 or absf(best[1] - _off) > 0.1 else lerpf(_off, best[1], 0.3)
			if players.has(me): players[me].ping = int(best[0] * 1000.0)
		KICK: leave("El anfitrión te ha sacado de la sala")
		END: ended.emit()
		AWAY: leave("El anfitrión ha cerrado la sala")


func _ping(dt: float) -> void:
	_ping_t -= dt
	if _ping_t > 0.0 or phase != Phase.LOBBY: return
	_ping_n += 1
	_ping_t = 0.15 if _ping_n < 8 else 2.0
	_send(1, PING, {"t": Time.get_ticks_usec() / 1e6, "rtt": players[me].ping if players.has(me) else 0})


## El anfitrión reparte los estados nuevos en un solo paquete, unas 30 veces por segundo
func _relay(dt: float) -> void:
	_relay_t -= dt
	if _relay_t > 0.0 or _fresh.is_empty(): return
	_relay_t = 0.028
	for to in players:
		if to == 1 or not in_game(to): continue
		var b := PackedByteArray([STATE])
		for id in _fresh:
			if id == to or not players.has(id): continue
			b.append(int(players[id].slot))
			b.append_array(_fresh[id])
		if b.size() > 1: _put(to, b, false)
	_fresh.clear()


func send_state(b: PackedByteArray) -> void:
	if is_host(): _fresh[1] = b
	else:
		var o := PackedByteArray([STATE])
		o.append_array(b)
		_put(1, o, false)


# --- Sala ----------------------------------------------------------------------------------------------------------------
func _share() -> void:
	_send(0, LIST, {"players": players, "running": running})
	changed.emit()


## Cambia una opción de la sala (solo el anfitrión)
func set_room(k: String, v: Variant) -> void:
	room[k] = v
	_send(0, ROOM, room)


## He cambiado de coche o de aspecto
func update_me() -> void:
	if not active() or not players.has(me): return
	var c := card()
	var p := _clean(c, me)
	if CARD.all(func(k: String) -> bool: return p[k] == players[me][k]): return
	if is_host():
		for k in CARD: players[1][k] = p[k]
		_share()
	else: _send(1, ME, c)


## Acabo de bloquear a alguien: si la sala es mía, fuera; si no, deja de verse lo suyo
func shut(id: int) -> void:
	if is_host(): kick(id)
	elif players.has(id):
		_veil(players[id])
		changed.emit()


static func _veil(p: Dictionary) -> void:
	p.name = Safety.HIDDEN
	p.look = _clean_look({})
	p.rlook = _clean_look({})


func kick(id: int) -> void:
	_send(id, KICK, {})
	await get_tree().create_timer(0.3, true, false, true).timeout
	if _rtc and _rtc.has_peer(id): _rtc.remove_peer(id)
	_drop(id)


## Sin principio ni final común: se entra y se sale cuando se quiere
func open_ended() -> bool:
	return int(cfg.get("play", Play.RACE)) in [Play.ROAM, Play.FREE]


## Segundos que espera cada uno en la salida de un tramo
func stagger(id: int) -> float:
	return STAGGER * maxi(0, cfg.order.find(id)) if int(cfg.get("play", Play.RACE)) == Play.STAGE else 0.0


## Coche con el que corre cada uno, contando el modelo prestado si la sala lo pide
func ride(id: int) -> Dictionary:
	var fixed: bool = cfg.get("people", {}).has(id) and not (open_ended() and players.has(id))      # en un paseo se puede volver con otro coche
	var p: Dictionary = (cfg.people[id] if fixed else players[id]).duplicate(true)
	var same := String(cfg.get("car", ""))
	if int(cfg.get("play", Play.RACE)) == Play.STAGE:
		p.car = p.rcar
		p.look = p.rlook
		var loan: bool = p.rloan or same != ""
		if same != "": p.car = same if same in RallyKit.eligible() else Rally.SCHOOL
		if loan: p.look.rally = Practice.kit(String(StageData.info(cfg.stage).surface))
	elif same != "": p.car = same
	return p


## Mi coche en la partida, con su preparación
func my_ride() -> Dictionary:
	var stage := String(cfg.get("stage", ""))
	var same := String(cfg.get("car", ""))
	var r := Practice.ride(same if same != "" else pick, stage)
	var q := ride(me)
	if q.car != r.vehicle: r = Practice.ride(q.car, stage)      # he cambiado de coche en el garaje con la partida ya convocada
	r.look = q.look
	return r


func _mark(id: int, n: int) -> void:
	if n == 0: _dents.erase(id)
	if not players.has(id) or int(players[id].game) == n: return
	players[id].game = n
	if n == 0:
		_laps.erase(id)
		votes.erase(id)
	if running and n == 0 and not _go.is_empty() and not players.keys().any(in_game): running = false
	_check_end()
	_share()


func start_game() -> void:
	if not is_host() or running: return
	var ids := players.keys()
	ids.shuffle()
	var people := {}
	for id in ids: people[id] = players[id].duplicate(true)
	cfg = {"net": true, "play": int(room.mode), "roam": int(room.mode) == Play.ROAM, "track": room.track, "laps": int(room.laps), "weather": int(room.weather), "hour": float(room.hour), "contact": bool(room.contact), "car": String(room.car),
		"start": int(room.start), "seed": randi_range(1, 1 << 30), "order": ids, "people": people, "t0": now()}
	if cfg.play == Play.STAGE: cfg.stage = String(room.stage)
	_loaded.clear()
	_laps.clear()
	_dents.clear()
	votes.clear()
	_times.clear()
	_go = {}
	_end_at = INF
	for id in players: players[id].game = 0
	running = true
	_send(0, START, cfg)
	_share()
	started.emit(cfg)


## Entrar en un paseo o en un entrenamiento que ya está en marcha
func enter_game() -> void:
	if running and open_ended(): started.emit(cfg)


## Este jugador ya tiene la partida cargada
func ready_in_game() -> void:
	if not is_host():
		_send(1, READY, {"n": cfg.get("seed", 0)})
		return
	var n := int(cfg.get("seed", 0))
	if not running: return
	_loaded[1] = true
	_mark(1, n)
	if not _go.is_empty():
		game_msg.emit(1, GO, _go)
		return
	_try_go()
	if open_ended() or not _go.is_empty(): return
	await get_tree().create_timer(45.0, true, false, true).timeout      # quien siga cargando entrará con la carrera empezada
	if running and _go.is_empty() and int(cfg.get("seed", 0)) == n: _launch()


func _try_go() -> void:
	if not is_host() or not _go.is_empty() or _loaded.is_empty(): return
	if open_ended():
		_go = {"go": now()}
		return
	for id in cfg.get("order", []): if players.has(id) and not _loaded.has(id): return
	_launch()


## Semáforo: a la misma hora para todos
func _launch() -> void:
	var t := now() + 2.5
	_go = {"lights": t, "go": t + (5.5 if cfg.play == Play.STAGE else 5.0 + randf_range(0.7, 2.6))}
	_send(0, GO, _go)
	game_msg.emit(1, GO, _go)


func send_finish(d: Dictionary) -> void:
	if is_host(): _arrival(1, d)
	else: _send(1, FINISH, d)


## Vuelta buena en un entrenamiento: el anfitrión lleva la tabla
func send_lap(t: float) -> void:
	if is_host(): _lap_in(1, {"time": t})
	else: _send(1, LAP, {"time": t})


## Voto en una quedada: uno por persona, a otro jugador. Se puede cambiar; votarse a uno mismo no vale.
func send_vote(to: int) -> void:
	if is_host(): _vote_in(1, {"to": to})
	else: _send(1, VOTE, {"to": to})


## Un golpe en mi coche, para que los demás lo vean igual. Sin golpe: lo acabo de reparar.
func send_dent(h: Array) -> void:
	if is_host(): _dent_in(1, {"h": h})
	else: _send(1, DENT, {"h": h})


func _dent_in(id: int, d: Dictionary) -> void:
	if not running or not in_game(id) or not d.get("h") is Array: return
	var o := {"id": id}
	if (d.h as Array).is_empty():
		_dents[id] = []
		o.all = []
	else:
		var l := Crash.checked([d.h])
		if l.is_empty(): return
		if not _dents.has(id): _dents[id] = Look.of(ride(id).look).hits.duplicate(true)
		Crash.add(_dents[id], l[0].duplicate())
		o.h = l[0]
	_send(0, DENT, o)
	game_msg.emit(1, DENT, o)


func _vote_in(id: int, d: Dictionary) -> void:
	var to: Variant = d.get("to")
	if not running or not to is int or to == id or not players.has(to) or not in_game(id): return
	votes[id] = to
	_send(0, VOTE, {"votes": votes})
	game_msg.emit(1, VOTE, {})


func _clean_votes(v: Variant) -> Dictionary:
	var o := {}
	if v is Dictionary: for k in v: if k is int and v[k] is int and k != v[k] and players.has(k) and players.has(v[k]): o[k] = v[k]
	return o


## Votos que lleva cada uno
func tally() -> Dictionary:
	var o := {}
	for id in players: o[id] = 0
	for k in votes: if o.has(votes[k]) and players.has(k): o[votes[k]] += 1
	return o


func _lap_in(id: int, d: Dictionary) -> void:
	var t: Variant = d.get("time")
	if not running or int(cfg.play) != Play.FREE or not in_game(id) or not t is float or not is_finite(t) or t < 5.0 or t > 3600.0: return
	var q: Dictionary = _laps.get(id, {"id": id, "best": t})
	q.best = minf(q.best, t)
	q.last = t
	_laps[id] = q
	_send(0, LAP, q)
	game_msg.emit(1, LAP, q)


## Llegada a meta que comunica cada jugador. El anfitrión la contrasta con su reloj.
func _arrival(id: int, d: Dictionary) -> void:
	if not running or _go.is_empty() or _times.has(id) or not cfg.order.has(id): return
	var el := now() - float(_go.go) - stagger(id)
	var f := {"id": id, "time": clampf(float(d.get("time", el)), el - 3.0, el + 0.25), "pen": clampf(float(d.get("pen", 0.0)), 0.0, 600.0), "best": maxf(0.0, float(d.get("best", 0.0)))}
	_times[id] = f
	if _times.size() == 1: _end_at = now() + (150.0 if cfg.play == Play.STAGE else 60.0)
	_send(0, FIN, f)
	game_msg.emit(1, FIN, f)
	_check_end()


## Cuando han llegado todos los que siguen en pista, la carrera se cierra
func _check_end() -> void:
	if not is_host() or not running or open_ended() or _times.is_empty(): return
	if players.keys().all(func(id: int) -> bool: return not in_game(id) or _times.has(id)): _end_at = minf(_end_at, now() + 2.5)


func _send_results() -> void:
	_end_at = INF
	var fin := _times.values()
	fin.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.time + a.pen < b.time + b.pen)
	var l := []
	for f in fin: l.append({"id": f.id, "time": f.time + f.pen, "pen": f.pen, "best": f.best, "ok": true, "out": false})
	for id in cfg.order: if not _times.has(id): l.append({"id": id, "time": 0.0, "pen": 0.0, "best": 0.0, "ok": false, "out": not in_game(id)})
	running = false
	_send(0, RESULTS, {"list": l})
	game_msg.emit(1, RESULTS, {"list": l})
	_share()


## Vuelvo a la sala; la partida puede seguir para los demás
func away() -> void:
	if not active(): return
	if is_host(): _mark(1, 0)
	else: _send(1, AWAY, {})


## El anfitrión termina la partida para todos
func end_game() -> void:
	if not is_host(): return
	running = false
	_end_at = INF
	for id in players: players[id].game = 0
	_send(0, END, {})
	_share()
	ended.emit()


func link() -> String:
	var base := PAGE
	if Settings.is_web():
		var u: Variant = JavaScriptBridge.eval("location.origin+location.pathname")
		if u is String and u.begins_with("http"): base = u
	return "%s?sala=%s" % [base, code]


## Con la pestaña detrás, el navegador para el juego; con una sala abierta tiene que seguir (web/index.html)
func _keep_alive() -> void:
	if Settings.is_web(): JavaScriptBridge.eval("window.VTX&&VTX.enSala&&VTX.enSala(%s)" % ("true" if phase != Phase.OFF else "false"))
