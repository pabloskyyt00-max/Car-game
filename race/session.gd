class_name RaceSession
extends Node
## Lógica de una sesión: salida, vueltas, clasificación, boxes, sanciones, fantasma y final.

enum Mode { PRACTICE, TIME_TRIAL, RACE }
enum State { GRID, LIGHTS, RUNNING, FINISHED }
const DIFF := [ # nombre, habilidad media, dispersión, agresividad, constancia
	["Aficionado", 0.52, 0.10, 0.25, 0.45], ["Intermedio", 0.72, 0.09, 0.45, 0.65],
	["Profesional", 0.88, 0.06, 0.65, 0.85], ["Élite", 0.97, 0.03, 0.80, 0.95],
]
const NAMES := ["A. Ferrán", "L. Okoro", "M. Lindqvist", "T. Bassani", "R. Vidal", "H. Kaneda", "S. Moreau", "J. Whitlock", "D. Petrov", "I. Salgado", "C. Amaral"]

const KNOCK := [Cups.ELIM, Cups.CLOCK]      ## reglas en las que se va quedando gente fuera

signal message(text: String, kind: String)
signal state_changed(st: int)
signal finished(results: Array)
signal lights(count: int)

var mode := Mode.TIME_TRIAL
var state := State.GRID
var track: Track
var atmo: Atmosphere
var cars: Array = []
var player: Car
var timers := {}
var ai := {}
var order: Array = []
var laps := 3
var difficulty_ := 1
var clock := 0.0
var finish_order: Array = []
var penalties := {}
var pit := {}                ## coche -> {"in": bool, "t": float, "done": bool, "speeding": bool}
var ghost_rec: Array = []
var ghost_ref: Array = []
var record := {}
var wet_session := false
var new_record := false
var official := true         ## false en una prueba de concesionario: ni récords, ni premios, ni desgaste guardado
var uid := 0                 ## coche del garaje con el que se corre
var gap := 0.0               ## índice medio de los rivales menos el del jugador
var ref_lap := 0.0           ## vuelta de referencia calculada para el coche del jugador
var hits := 0
var pit_bill := 0
var free_pit := false       ## los neumáticos y los arreglos los pone la organización
var reward := {}
var start_pos := 0
var rule := 0                ## regla especial: Cups.NORMAL, ELIM, CHASE, DUEL, TEAM, LEAD o CLOCK
var book: RaceRules          ## las cuentas de las tres últimas
var cup := ""                ## competición a la que pertenece la carrera
var min_stops := 0           ## paradas obligatorias
var gone: Array = []         ## eliminados, por orden
var hold := {}               ## coche -> segundo en el que puede salir
var _leaving := {}           ## eliminados que aún no se han apartado
var _phase_t := 0.0
var _go_t := 0.0
var _lit := 0
var _ghost_t := 0.1          ## la primera muestra, nada más empezar la vuelta
var world_cls := ""          ## clase con la que cuenta en la tabla mundial
var _blown := false          ## ha tirado de nitro en esta vuelta: no cuenta en la tabla mundial
var chased := {}                ## vuelta de otra persona contra la que se corre: {name, ms, car, look, ghost}
var _jump := false
var _cut_strikes := 0
var _over_t := -1.0          ## segundos desde que llegó el primero
var _over_end := 45.0        ## a los cuántos se cierra la carrera
var _flag := {}              ## bandera a cuadros: coche -> vuelta en la que estaba; acaba la próxima vez que pase por meta
var _fin := {}               ## coche -> [vueltas completadas, segundo en que cruzó la meta]
var _parked := 0.0
var _mark := {}              ## coche de la máquina -> [metros recorridos, segundos sin avanzar de verdad]


func start(m: int, t: Track, a: Atmosphere, list: Array, pl: Car, n_laps: int, difficulty: int, seed_ := 0) -> void:
	mode = m as Mode
	track = t
	atmo = a
	cars = list
	player = pl
	laps = n_laps
	difficulty_ = clampi(difficulty, 0, 3)
	wet_session = a != null and a.wetness > 0.25
	var d: Array = DIFF[clampi(difficulty, 0, 3)]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_ if seed_ != 0 else randi()
	if rule == Cups.CHASE: _stagger()
	for i in cars.size():
		var c: Car = cars[i]
		# entrenando, los demás ya están repartidos por la pista
		c.place(t.data.grid_frame(i) if mode == Mode.RACE else t.data.frame(fposmod(t.data.start_s - 230.0 - (t.data.length * i / cars.size() if mode == Mode.PRACTICE else 0.0), t.data.length), 0.0, 0.02))
		var pr := t.data.project(c.global_position)
		c.track_s = pr.x
		c.track_lat = pr.y
		var lt := _new_timer()
		lt.reset(pr.x)
		timers[c] = lt
		penalties[c] = 0.0
		pit[c] = {"in": false, "t": 0.0, "done": false, "speeding": false, "stops": 0}
		if c != pl and c.has_meta("drv"):
			var e: Dictionary = c.get_meta("drv")
			_give_ai(c, float(e.skill), float(e.aggr), float(e.cons), rng.randi())
		elif c != pl: _give_ai(c, clampf(d[1] + rng.randf_range(-1, 1) * d[2], 0.3, 1.0), clampf(d[3] + rng.randf_range(-0.15, 0.15), 0.1, 1.0), d[4], rng.randi())
	if pl:
		var lt: LapTimer = timers[pl]
		lt.lap_completed.connect(_on_player_lap)
		lt.cut_detected.connect(_on_cut)
		pl.collided.connect(func(dv: float, _p: Vector3) -> void: if dv > 1.0 and state == State.RUNNING: hits += 1)
		start_pos = cars.find(pl) + 1
		ref_lap = Perf.lap(pl.spec, t.data, 1.0 if wet_session else 0.0)
		if official: record = SaveGame.get_record(t.data.id, pl.spec.id, wet_session)
		ghost_ref = record.get("ghost", []) if chased.is_empty() else chased.ghost
		if official and mode == Mode.TIME_TRIAL: world_cls = WorldTimes.class_of(pl.spec, t.data, uid)
	if rule in [Cups.TEAM, Cups.LEAD, Cups.CLOCK] and pl:
		book = RaceRules.make(self)
		book.begin()
	if min_stops > 0:
		for i in cars.size(): if cars[i] != pl and ai.has(cars[i]): _plan_stops(cars[i], i, rng)
	order = cars.duplicate()
	if mode == Mode.RACE:
		for c in cars: c.frozen_controls = true
		_set_state(State.GRID)
		_phase_t = 2.5
		track.set_start_lights(0)
	else:
		_set_state(State.RUNNING)


func _new_timer() -> LapTimer:
	return LapTimer.new(track.data)


## Metros de carrera que tiene cada vuelta
func _lap_len() -> float:
	return track.data.length


func _give_ai(c: Car, skill: float, aggr: float, cons: float, seed_: int) -> void:
	var dr := AIDriver.new()
	dr.setup(c, track.data, skill, aggr, cons, seed_)
	ai[c] = dr


func _set_state(s: int) -> void:
	state = s as State
	state_changed.emit(s)


func _physics_process(dt: float) -> void:
	if track == null: return
	if state != State.GRID and state != State.LIGHTS: clock += dt
	_update_start(dt)
	if not hold.is_empty() and state == State.RUNNING: _release()
	var live := cars if gone.is_empty() else cars.filter(func(c: Car) -> bool: return not gone.has(c))
	for c: Car in cars:
		if gone.has(c) and not _leaving.has(c): continue
		var pr := track.data.project(c.global_position, c.track_s)
		if absf(pr.y) > 80.0: pr = track.data.project(c.global_position)
		c.track_s = pr.x
		c.track_lat = pr.y
		if atmo:
			c.wetness = atmo.wetness
			c.snow_road = 0.0 if self is DragSession else atmo.road_snow * (1.0 - atmo.shelter)      # la pista de aceleración se limpia entre pasada y pasada
			c.ambient_temp = atmo.ambient_temp()
		var lt: LapTimer = timers[c]
		if state == State.RUNNING or state == State.FINISHED:
			lt.update(dt, pr.x, pr.y, c.speed, c.on_track_wheels)
		if ai.has(c): _run_ai(c, dt, live)
		elif state == State.RUNNING:
			_player_slipstream(c)
		if state == State.RUNNING or state == State.FINISHED: _update_pit(c, dt)
		if mode == Mode.RACE and state == State.RUNNING and not finish_order.has(c) and not gone.has(c) and (lt.lap > laps or _flag.has(c) and lt.lap > int(_flag[c])):
			_cross_finish(c)
	if rule in KNOCK and state == State.RUNNING: _leave(dt)
	if rule == Cups.ELIM and state == State.RUNNING: _knock_out(live)
	_sort()
	if book and state == State.RUNNING: book.step(dt)
	if player and mode != Mode.RACE: _ghost(dt)
	if _over_t >= 0.0:
		_over_t += dt
		var all_done := finish_order.size() + gone.size() == cars.size()
		if player: _parked = _parked + dt if absf(player.speed) < 2.0 else 0.0
		if (_over_t > _over_end or (all_done and _over_t > 2.5) or (_parked > 20.0 and _over_t > 45.0)) and state == State.RUNNING: _finish_race()


func _run_ai(c: Car, dt: float, live: Array) -> void:
	if min_stops > 0: _call_to_box(c)
	# En la edición Baja los rivales deciden 60 veces por segundo en vez de 120, la mitad en cada paso. Su física es la misma.
	if not Settings.lite: ai[c].drive(dt, live)
	elif (Engine.get_physics_frames() + cars.find(c)) % 2 == 0: ai[c].drive(dt * 2.0, live)
	if ai[c].stuck_count >= 3 or _going_nowhere(c, dt):   # atrapado: los comisarios lo devuelven a la pista
		ai[c].stuck_count = 0
		reset_to_track(c)
		ai[c].fresh()
	if finish_order.has(c): c.input.throttle = minf(c.input.throttle, 0.35)


## Doce segundos sin avanzar veinte metros (dando vueltas o contra un muro). En boxes se espera más: puede haber cola y reparación.
func _going_nowhere(c: Car, dt: float) -> bool:
	if state != State.RUNNING or finish_order.has(c) or c.frozen_controls: return false
	var m: Array = _mark.get_or_add(c, [timers[c].progress, 0.0])
	if absf(timers[c].progress - float(m[0])) > 20.0:
		m[0] = timers[c].progress
		m[1] = 0.0
		return false
	m[1] = float(m[1]) + dt
	if float(m[1]) < (60.0 if ai[c].pit_call else 12.0): return false
	m[1] = 0.0
	return true


## Rebufo de 0 a 1 según la distancia al coche de delante y lo desalineado que se va.
static func tow(ds: float, dl: float) -> float:
	if ds < 2.0 or ds > 60.0: return 0.0
	return (1.0 - ds / 60.0) * clampf((3.0 - absf(dl)) / 1.6, 0.0, 1.0)


func _player_slipstream(c: Car) -> void:
	c.slipstream = 0.0
	for o: Car in cars:
		if o == c or not o.visible: continue
		var ds := wrapf(o.track_s - c.track_s, -track.data.length * 0.5, track.data.length * 0.5)
		c.slipstream = maxf(c.slipstream, tow(ds, o.track_lat - c.track_lat))


func _update_start(dt: float) -> void:
	if state == State.GRID:
		_phase_t -= dt
		if _phase_t <= 0.0:
			_set_state(State.LIGHTS)
			_phase_t = 1.0
			_lit = 0
	elif state == State.LIGHTS:
		_phase_t -= dt
		if _phase_t <= 0.0:
			if _lit < 5:
				_lit += 1
				track.set_start_lights(_lit)
				lights.emit(_lit)
				_phase_t = 1.0 if _lit < 5 else randf_range(0.7, 2.6)
			else:
				track.set_start_lights(0)
				lights.emit(0)
				for c in cars: c.frozen_controls = float(hold.get(c, 0.0)) > 0.0
				_go_t = clock
				_set_state(State.RUNNING)
				message.emit("¡SALIDA!", "go")


func _sort() -> void:
	if mode != Mode.RACE: return
	order.sort_custom(func(a: Car, b: Car) -> bool:
		var ga := gone.find(a)
		var gb := gone.find(b)
		if ga >= 0 or gb >= 0: return ga > gb if ga >= 0 and gb >= 0 else gb >= 0      # el último eliminado es el mejor de los eliminados
		var fa := finish_order.find(a)
		var fb := finish_order.find(b)
		if fa >= 0 or fb >= 0:      # quien ya ha visto la bandera cuenta con las vueltas que llevaba; los demás, con la que están acabando
			var la: int = _fin.get(a, [laps])[0] if fa >= 0 else mini(laps, timers[a].lap)
			var lb: int = _fin.get(b, [laps])[0] if fb >= 0 else mini(laps, timers[b].lap)
			if la != lb: return la > lb
			if fa >= 0 and fb >= 0: return fa < fb
			return fa >= 0
		return timers[a].progress > timers[b].progress)


## Mejores vueltas de un entrenamiento: [nombre, tiempo, si soy yo, segundos]
func board() -> Array:
	if mode != Mode.PRACTICE or cars.size() < 2: return []
	var l := []
	for c: Car in cars: if timers[c].best > 0.0: l.append([c.driver_name, LapTimer.fmt(timers[c].best), c == player, float(timers[c].best)])
	l.sort_custom(func(a: Array, b: Array) -> bool: return a[3] < b[3])
	return l


func position_of(c: Car) -> int:
	return order.find(c) + 1


## Diferencia en segundos con otro coche, a partir de la distancia y la velocidad local de la trazada.
func gap_between(a: Car, b: Car) -> float:
	var d: float = timers[a].progress - timers[b].progress
	return d / maxf(12.0, (absf(a.speed) + absf(b.speed)) * 0.5)


func _cross_finish(c: Car) -> void:
	finish_order.append(c)
	_fin[c] = [mini(laps, maxi(0, timers[c].lap - 1)), clock]
	var missing := min_stops - int(pit[c].stops)
	if missing > 0:
		penalties[c] = float(penalties[c]) + 60.0 * missing
		if c == player: message.emit(Loc.f("Te faltaba parar en boxes: +%d s", (60 * missing)), "warn")
	if _over_t < 0.0:
		_over_t = 0.0
		if not rule in KNOCK:
			for o: Car in cars: _flag[o] = int(timers[o].lap)
			_over_end = maxf(45.0, 1.8 * clock / laps)      # tiempo de sobra para que un doblado termine su vuelta
		if c != player: message.emit(Loc.f("%s gana la carrera%s", [c.driver_name, " · termina esta vuelta" if player and not rule in KNOCK and timers[player].lap < laps else ""]), "info")
	if c == player:
		_sort()
		message.emit(Loc.f("META · posición %d", position_of(c)), "go")
		_give_ai(c, 0.4, 0.2, 1.0, 1)   # tras la bandera, el coche sigue solo hasta parar
	if c == player or finish_order.size() + gone.size() == cars.size(): _over_end = minf(_over_end, _over_t + 4.0)


func _finish_race() -> void:
	var res := []
	var rest := order.filter(func(c: Car) -> bool: return not finish_order.has(c))
	for c: Car in finish_order + rest:
		var done := finish_order.has(c)
		var lt: LapTimer = timers[c]
		var total: float = _fin[c][1] if done else 0.0
		var n: int = _fin[c][0] if done else maxi(0, lt.lap - 1)
		if not done and c != player and not finish_order.is_empty() and lt.progress > 200.0 and not gone.has(c):
			# La carrera se cierra con rivales aún en pista: se estima con su propio ritmo medio cuándo acabarán su vuelta.
			n = clampi(lt.lap, 1, laps)
			total = clock + maxf(0.0, n * _lap_len() - lt.progress) / maxf(8.0, lt.progress / clock)
			done = true
		if n < ceili(laps * 0.6) and not rule in KNOCK: done = false      # para clasificarse hay que completar más de la mitad
		res.append({"car": c, "name": c.driver_name, "model": c.spec.display_name(), "player": c == player, "finished": done,
			"time": total + float(penalties[c]) if done else 0.0, "penalty": penalties[c], "best": lt.best, "laps": n, "who": 0 if c == player else int(c.get_meta("who", -1))})
	var fin := res.filter(func(r: Dictionary) -> bool: return r.finished)
	fin.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.time < b.time if a.laps == b.laps else a.laps > b.laps)
	res = fin + res.filter(func(r: Dictionary) -> bool: return not r.finished)
	if rule == Cups.ELIM:      # aquí manda quién aguanta más, no el tiempo
		res.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return order.find(a.car) < order.find(b.car))
		for r in res:
			r.finished = true
			if gone.has(r.car): r.note = Loc.f("Fuera en la vuelta %d", (gone.find(r.car) + 1))
			elif not finish_order.has(r.car): r.note = "Sigue en pista"
	elif rule == Cups.CLOCK:      # gana el que más aguanta con tiempo
		res.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return order.find(a.car) < order.find(b.car))
		for r in res:
			r.finished = true
			r.laps = maxi(1, r.laps)
			r.note = Loc.f("%.1f km", (maxf(0.0, timers[r.car].progress) / 1000.0))
	elif rule == Cups.LEAD:      # y aquí, el que más tiempo ha ido primero; si nadie más ha ido en cabeza, el orden de llegada
		var at := res.duplicate()
		res.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var x: float = book.lead[a.car] if a.finished else -1.0
			var y: float = book.lead[b.car] if b.finished else -1.0
			return x > y if absf(x - y) > 0.05 else at.find(a) < at.find(b))
		for r in res: if r.finished: r.note = Loc.f("%s en cabeza", LapTimer.fmt(maxf(0.001, book.lead[r.car])).left(-2))
	elif rule == Cups.TEAM:
		for r in res: r.team = book.team[r.car]
	_set_state(State.FINISHED)
	if player and (official or cup != ""): reward = _settle(res)
	finished.emit(res)


## Datos de la carrera que necesita la economía para liquidarla
func race_info() -> Dictionary:
	return {"laps": laps, "lap_km": track.data.length / 1000.0, "cars": cars.size(), "difficulty": difficulty_, "class": VehicleSpec.class_of(player.spec.index), "gap": gap, "wet": wet_session,
		"night": atmo != null and atmo.night > 0.5, "spec": player.spec, "start": start_pos, "damage_on": player.damage_enabled}


func _settle(res: Array) -> Dictionary:
	var info := race_info()
	var best := INF
	for i in res.size():
		if res[i].player:
			info.position = i + 1
			info.finished = res[i].finished
			info.penalty = res[i].penalty
			info.best = res[i].best
			if res[i].finished and rule != Cups.ELIM: info.laps = res[i].laps      # se cobra por las vueltas completadas
			if rule == Cups.TEAM: info.merge(_team_info(res, i + 1), true)
		if float(res[i].best) > 0.0: best = minf(best, float(res[i].best))
	info.fastest = float(info.best) > 0.0 and float(info.best) <= best
	info.hits = hits
	info.pit = pit_bill
	pit_bill = 0
	if not official: info.merge({"class": "D", "damage_on": false}, true)      # con coche prestado solo cuenta el premio del evento
	var out := Career.race_done(info, uid)
	if cup == "": return out
	var fast := -1
	var retired := []
	for r in res:
		if float(r.best) > 0.0 and float(r.best) <= best: fast = r.who
		if not r.finished: retired.append(r.who)
	var c := Cups.round_done(cup, res.map(func(r: Dictionary) -> int: return r.who), fast, retired, int(info.get("place", 0)))
	out.cup = c
	out.done = c.lines + out.done + Career.check_achievements()
	out.total = 0
	for l in out.lines + out.done: out.total += int(l[1])
	SaveGame.save_game()
	return out


# --- Reglas especiales -------------------------------------------------------------------------------------------------
## Persecución: cada uno sale con la ventaja que le corresponde por lo que tarda su coche, y si todos fueran perfectos llegarían juntos
func _stagger() -> void:
	var total := {}
	for c: Car in cars: total[c] = laps * (float(c.get_meta("ref", 0.0)) if c.has_meta("ref") else Perf.lap(c.spec, track.data.coarse(), 1.0 if wet_session else 0.0))
	var slow: float = total.values().max()
	cars.sort_custom(func(a: Car, b: Car) -> bool: return total[a] > total[b])
	for c: Car in cars: hold[c] = slow - float(total[c])


func _release() -> void:
	for c: Car in hold.keys():
		if clock < float(hold[c]): continue
		c.frozen_controls = false
		if c == player and float(hold[c]) > 0.0: message.emit("¡A POR ELLOS!", "go")
		hold.erase(c)


## Por equipos se cobra lo que consigue el equipo
func _team_info(res: Array, pos: int) -> Dictionary:
	var l := res.filter(func(r: Dictionary) -> bool: return r.finished).map(func(r: Dictionary) -> Car: return r.car)
	var p := book.points(l)
	var won := book.winner(l) == 0
	return {"position": 1 if won else maxi(2, pos), "place": 1 if won else 2, "start": 0, "label": Loc.f("%s tu equipo, %d a %d · has sido %dº", ["Gana" if won else "Pierde", p[0], p[1], pos])}


## Los eliminados levantan el pie, se apartan y desaparecen
func _leave(dt: float) -> void:
	for c: Car in _leaving.keys():
		c.input.throttle = 0.0
		c.input.brake = 0.5 if c.speed > 4.0 else 0.0
		_leaving[c] = float(_leaving[c]) - dt
		if float(_leaving[c]) > 0.0 or c == player: continue
		_leaving.erase(c)
		c.visible = false
		c.freeze = true
		for w in c.wheels:
			w.contact = false
			w.slip = 0.0
		for a: AudioStreamPlayer3D in c.find_children("*", "AudioStreamPlayer3D", true, false): a.stop()
		c.process_mode = Node.PROCESS_MODE_DISABLED


## Saca a un coche de la carrera sin que estorbe a los que siguen
func drop_out(c: Car) -> void:
	gone.append(c)
	_leaving[c] = 2.5
	c.collision_layer = 0
	c.collision_mask = 1
	if c != player: return
	_give_ai(c, 0.4, 0.2, 1.0, 1)
	_over_t = maxf(_over_t, 0.0)
	_over_end = _over_t + 2.5


## Eliminación: cuando todos menos uno han completado la vuelta, el que falta se va a casa
func _knock_out(live: Array) -> void:
	if live.size() < 2 or finish_order.has(player) and live.size() < 2: return
	var k := gone.size() + 1
	var done := live.filter(func(c: Car) -> bool: return timers[c].lap > k)
	if done.size() < live.size() - 1: return
	var out: Car = null
	for c in live: if not done.has(c): out = c
	if out == null: out = order.filter(func(c: Car) -> bool: return not gone.has(c))[-1]
	drop_out(out)
	if out == player: message.emit(Loc.f("ELIMINADO · posición %d", live.size()), "warn")
	else: message.emit(Loc.f("%s, fuera", out.driver_name) if live.size() > 2 else "¡Eres el último en pie!", "info" if live.size() > 2 else "go")


# --- Estrategia de los rivales -----------------------------------------------------------------------------------------
## Reparte las paradas obligatorias por la carrera, con una vuelta arriba o abajo, y asigna a cada uno su hueco
func _plan_stops(c: Car, i: int, rng: RandomNumberGenerator) -> void:
	var dr: AIDriver = ai[c]
	dr.pit = pit[c]
	dr.box_s = float(track.data.pit.lane[0]) + 40.0 + 25.0 * (i % 12)
	var plan := []
	for k in min_stops: plan.append(clampi(roundi(float(laps) * (k + 1) / (min_stops + 1)) + rng.randi_range(-1, 1), 1, laps - 1))
	pit[c].plan = plan
	pit[c].asked = 0


## Unos metros antes de la entrada decide si para: porque toca, porque no le quedan neumáticos o porque lleva el coche roto
func _call_to_box(c: Car) -> void:
	var p: Dictionary = pit[c]
	var dr: AIDriver = ai[c]
	if not p.has("plan") or dr.pit_call or finish_order.has(c): return
	var d := fposmod(float(track.data.pit.entry[0]) - c.track_s, track.data.length)
	var lap: int = timers[c].lap
	if d > 330.0 or d < 260.0 or int(p.asked) == lap or lap < 1: return
	p.asked = lap
	if lap >= laps: return
	var worn := 0.0
	for w in c.wheels: worn = maxf(worn, w.wear)
	var due: bool = p.plan.any(func(x: int) -> bool: return x <= lap)
	if due or worn > 0.82 or c.total_damage() > 0.5:
		dr.pit_call = true
		p.plan.pop_front()


func _on_player_lap(time: float, valid: bool, sectors: Array) -> void:
	new_record = false
	var extra := ""
	if valid:
		var old := float(record.get("time", 0.0))
		new_record = old <= 0.0 or time < old
		if official:
			SaveGame.submit_lap(track.data.id, player.spec.id, wet_session, time, sectors, ghost_rec.duplicate(), "" if _blown else world_cls)
			if mode == Mode.TIME_TRIAL and not _blown: WorldTimes.ran(track.data.id, wet_session, world_cls, time, player.spec.id, player.visual.look, ghost_rec)
			var w := Career.lap_done(SaveGame.key(track.data.id, player.spec.id, wet_session), time, old, ref_lap, player.spec, mode == Mode.TIME_TRIAL)
			if w.medal > 0: extra = Loc.f("  ·  medalla de %s", Loc.low(Career.MEDALS[w.medal - 1][0]))
			if w.total > 0: extra += "  ·  +" + Career.fmt(w.total)
			record = SaveGame.get_record(track.data.id, player.spec.id, wet_session)
		elif new_record:
			record = {"time": time, "sectors": sectors, "ghost": ghost_rec.duplicate()}
		if new_record and chased.is_empty(): ghost_ref = record.ghost
		extra += _beat(time)
	message.emit(Loc.f("%s  %s%s", [LapTimer.fmt(time), ("¡NUEVO RÉCORD!" if official else "tu mejor vuelta") if new_record else ("" if valid else "vuelta anulada"), extra]), "record" if new_record else "info")
	ghost_rec = []
	_ghost_t = 0.1
	_blown = false


func _on_cut() -> void:
	if state != State.RUNNING: return
	if mode == Mode.RACE:
		_cut_strikes += 1
		if rule == Cups.CLOCK:
			book.cut()
			message.emit(Loc.f("LÍMITES DE PISTA: −%d s", int(RaceRules.CUT)), "warn")
		elif _cut_strikes % 3 == 0:
			penalties[player] = float(penalties[player]) + 5.0
			message.emit("LÍMITES DE PISTA: +5 s", "warn")
		else:
			message.emit(Loc.f("Límites de pista (aviso %d de 3)", (_cut_strikes % 3)), "warn")
	else:
		message.emit("Vuelta anulada: límites de pista", "warn")


## Boxes: limitador, parada en el hueco propio, neumáticos nuevos y reparación. El tiempo depende del trabajo.
func _update_pit(c: Car, dt: float) -> void:
	var p: Dictionary = pit[c]
	var inside := track.data.in_pit(c.track_s, c.track_lat)
	if inside and not p["in"]:
		p.t = 0.0
		p.done = false
		p.speeding = false
		if c == player: message.emit(Loc.f("CALLE DE BOXES · límite %d km/h", int(track.data.pit.speed_limit)), "info")
	p["in"] = inside
	if not inside: return
	if c.speed * 3.6 > float(track.data.pit.speed_limit) + 4.0 and not p.speeding:
		p.speeding = true
		if mode == Mode.RACE: penalties[c] = float(penalties[c]) + 5.0
		if c == player: message.emit(Loc.f("Exceso de velocidad en boxes%s", (": +5 s" if mode == Mode.RACE else "")), "warn")
	if p.done: return
	if absf(c.speed) < 0.4 and c.input.throttle < 0.1:
		var need := pit_time(c)
		p.t = float(p.t) + dt
		if p.t >= need:
			p.done = true
			p.stops = int(p.stops) + 1
			var bill := Career.pit_cost(c) if c == player and official and not free_pit else 0
			pit_bill += bill
			c.fit_new_tyres()
			c.repair()
			if c == player: message.emit(Loc.f("LISTO: neumáticos nuevos y coche reparado%s", ("  ·  -" + Career.fmt(bill) if bill > 0 else "")), "go")
			if mode != Mode.RACE: pay_pit()
	else:
		p.t = 0.0


## Cobra la parada pendiente (en carrera se descuenta del premio; si se abandona, al salir)
func pay_pit() -> void:
	if pit_bill <= 0 or not official: return
	Career.spend(mini(pit_bill, Career.money()), "Servicio en boxes")
	pit_bill = 0
	SaveGame.save_game()


func pit_time(c: Car) -> float:
	return 3.2 + 14.0 * c.total_damage()


func _ghost(dt: float) -> void:
	var lt: LapTimer = timers[player]
	if lt.lap < 1: return
	_blown = _blown or player.nos_on
	_ghost_t += dt
	while _ghost_t >= 0.1:
		_ghost_t -= 0.1
		var p := player.global_position
		var q := player.global_basis.get_rotation_quaternion()
		ghost_rec.append_array([snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01), snappedf(q.x, 0.001), snappedf(q.y, 0.001), snappedf(q.z, 0.001), snappedf(q.w, 0.001)])


## Si se ha mejorado la vuelta de la persona a la que se retaba
func _beat(time: float) -> String:
	return Loc.f("  ·  ¡superas a %s!", chased.name) if chased.size() and roundi(time * 1000.0) < int(chased.ms) else ""


## Transformación del fantasma del récord en el instante t de la vuelta (o null si no hay)
func ghost_at(t: float) -> Variant:
	var n := ghost_ref.size() / 7
	if n < 3: return null
	var f := clampf(t / 0.1, 0.0, n - 1.001)
	var i := int(f) * 7
	var j := i + 7
	var k := f - int(f)
	var g := ghost_ref
	var a := Quaternion(g[i + 3], g[i + 4], g[i + 5], g[i + 6]).normalized()
	var b := Quaternion(g[j + 3], g[j + 4], g[j + 5], g[j + 6]).normalized()
	return Transform3D(Basis(a.slerp(b, k)), Vector3(g[i], g[i + 1], g[i + 2]).lerp(Vector3(g[j], g[j + 1], g[j + 2]), k))


## Recoloca el coche en la pista (anula la vuelta en curso)
func reset_to_track(c: Car) -> void:
	var s := c.track_s
	c.place(track.data.frame(s, clampf(c.track_lat, -3.0, 3.0), 0.15), 0.0)
	var lt: LapTimer = timers[c]
	if lt.lap > 0: lt.valid = false
