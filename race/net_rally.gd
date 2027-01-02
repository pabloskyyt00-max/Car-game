class_name NetRally
extends RallySession
## Un tramo con amigos: salen de uno en uno, se ven pero no se tocan, y los parciales se comparan en directo.
var slots: Array = []          ## orden de salida (identificadores)
var mates := {}                ## id -> RemoteCar
var marks := {}                ## id -> [parciales y meta], con sanciones en la meta
var _go := {}


func start(m: int, t: Track, a: Atmosphere, list: Array, pl: Car, n_laps: int, difficulty: int, seed_ := 0) -> void:
	super(m, t, a, list, pl, n_laps, difficulty, seed_)
	for c: Car in cars:      # todos salen del mismo sitio, cada uno a su hora
		c.place(sd.grid_frame(0))
		c.track_s = sd.project(c.global_position).x
		timers[c].reset(c.track_s)
	for id in slots: marks[id] = []
	for id in mates:
		mates[id].veiled = true
		(timers[mates[id]] as StageTimer).split.connect(func(i: int, x: float) -> void: _mate_split(id, i, x))
	best_splits = [0.0, 0.0]
	start_pos = slots.find(Net.me) + 1
	Net.game_msg.connect(_on_net)


func at(id: int) -> float: return float(_go.go) + Net.stagger(id)


func _countdown(_dt: float) -> void:
	if _go.is_empty(): return
	var t: float = Net.now()
	for id in mates:      # los demás van saliendo a su hora
		var c: RemoteCar = mates[id]
		if not c.veiled or t < at(id): continue
		c.veiled = false
		timers[c].go()
		timers[c].time = t - at(id)
	if state != State.GRID and state != State.LIGHTS: return
	var left := at(Net.me) - t
	if state == State.GRID and left <= 5.0:
		_set_state(State.LIGHTS)
		_count = 6
		_call_notes(true)
	if state == State.LIGHTS and left > 0.0 and ceili(left) < _count:
		_count = ceili(left)
		(track as Stage).set_clock(str(_count))
		lights.emit(_count)
	elif state == State.LIGHTS and left <= 0.0:
		(track as Stage).set_clock("YA", Color(0.15, 1.0, 0.35))
		lights.emit(0)
		player.frozen_controls = false
		timers[player].go()
		if not autopilot.is_empty(): _give_ai(player, float(autopilot.skill), 0.3, 1.0, 7)
		_set_state(State.RUNNING)


## Segundos que faltan para mi salida
func waiting() -> float: return maxf(0.0, at(Net.me) - Net.now()) if not _go.is_empty() else -1.0


func _physics_process(dt: float) -> void:
	if state == State.RUNNING and track and not timers[player].done: timers[player].time = maxf(0.0, Net.now() - at(Net.me) - dt)      # manda el reloj de la sala, no lo que corra este aparato
	for id in mates:
		var c: RemoteCar = mates[id]
		c.ground = sd.surf_at(c.track_s)
	super(dt)


func _mate_split(id: int, i: int, t: float) -> void:
	if i > 1: return
	marks[id].append(t)
	var lt: StageTimer = timers[player]
	var ref := float(lt.splits[i]) + float(penalties[player]) if lt.splits.size() > i else 0.0
	message.emit(Loc.f("%s · parcial %d · %s", [mates[id].driver_name, i + 1, LapTimer.fmt(t) if ref <= 0.0 else LapTimer.fmt_delta(t - ref)]), "info")
	if float(best_splits[i]) <= 0.0 or t < float(best_splits[i]): best_splits[i] = t


func _on_split(i: int, t: float) -> void:
	super(i, t)
	marks[Net.me].append(t + float(penalties[player]))


func _on_finish(t: float, ok: bool, sp: Array) -> void:
	super(t, ok, sp)
	Net.send_finish({"time": t, "pen": float(penalties[player]), "best": t})


func _on_net(_from: int, kind: int, d: Dictionary) -> void:
	match kind:
		Net.GO: _go = d
		Net.FIN:
			var id := int(d.id)
			if not marks.has(id): return
			while marks[id].size() < 2: marks[id].append(0.0)
			marks[id].append(float(d.time) + float(d.pen))
			if id != Net.me and mates.has(id): message.emit(Loc.f("%s termina en %s", [mates[id].driver_name, LapTimer.fmt(float(d.time) + float(d.pen))]), "info")
		Net.RESULTS:
			if state == State.FINISHED: return
			var res := NetSession.table(d.list, func(id: int) -> int: return 0 if not marks.has(id) or marks[id].size() < 3 else 1, 1)
			for r in res: r.splits = marks[int(r.who)].slice(0, 2) if marks.has(int(r.who)) else []
			_set_state(State.FINISHED)
			finished.emit(res)


## La tabla la reparte el anfitrión cuando han llegado todos
func _close() -> void:
	pass


## Los demás no estorban al que va por el camino, así que solo hay que olvidarlos
func drop(id: int) -> void:
	var c: Car = mates.get(id)
	mates.erase(id)
	cars.erase(c)
	order.erase(c)


## Para el marcador: [nombre, texto, si soy yo]
func board() -> Array:
	var l := []
	for id in slots:
		var c: Car = player if id == Net.me else mates.get(id)
		var k: Array = marks[id]
		if c == null and k.size() < 3: continue
		var lt: StageTimer = timers.get(c)
		var txt := LapTimer.fmt(k[2]) if k.size() > 2 else "en salida" if lt == null or lt.lap == 0 else Loc.f("%.1f km", (maxf(0.0, c.track_s - sd.start_s) / 1000.0))
		l.append([Net.ride(id).name if id != Net.me else "Tú", txt, id == Net.me, float(k[2]) if k.size() > 2 else 1e6 - (lt.progress if lt else 0.0)])
	l.sort_custom(func(a: Array, b: Array) -> bool: return a[3] < b[3])
	return l
