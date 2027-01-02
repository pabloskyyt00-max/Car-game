class_name RallySession
extends RaceSession
## Un tramo contra el crono: salida parado con cuenta atrás, parciales, notas del copiloto, sanciones y meta lanzada.
signal called(i: int)              ## el copiloto canta la nota i
signal split_done(i: int, t: float)
signal rescued
const RESET := 10.0                ## segundos que cuesta que te devuelvan al camino
const CUT := 10.0
const CHANGE := 25.0               ## segundos que se pierden cambiando una rueda en mitad del tramo
const WHEEL_NAMES := ["delantera izquierda", "delantera derecha", "trasera izquierda", "trasera derecha"]
const PACE := {"asfalto": 1.03, "tierra": 1.08, "nieve": 1.09}      ## margen sobre el tiempo calculado para dar las medallas de un tramo suelto
static var LEAD := 0.3
var sd: StageData
var team := {}                     ## configuración, si es un tramo del rally de la semana de un equipo
var rivals: Array = []             ## [{name, car, times:[parciales…, meta]}] ya decididos antes de salir
var best_splits: Array = []        ## con quién se compara en cada parcial
var note := 0                      ## próxima nota por cantar
var resets := 0
var cuts := 0
var pre := 0.0                     ## segundos de ventaja o de sanción con los que se sale (los pone el rally)
var autopilot := {}                ## pruebas: el coche del jugador lo lleva la máquina con esta habilidad
var _off_t := 0.0
var _flip_t := 0.0
var _far_t := 0.0
var _walk := 0.0                   ## metros recorridos fuera del camino
var _out_s := -1.0
var _end_t := -1.0
var _count := 6
var rally := false                 ## tramo de un campeonato: cuenta para la general y no se puede repetir
var spares := 0                    ## ruedas de repuesto que quedan
var flats := 0
var changes := 0
var medal := 0
var _rng := RandomNumberGenerator.new()


func start(_m: int, t: Track, a: Atmosphere, list: Array, pl: Car, _laps: int, difficulty: int, _seed := 0) -> void:
	mode = Mode.TIME_TRIAL
	track = t
	sd = t.data
	atmo = a
	cars = list
	player = pl
	laps = 1
	difficulty_ = clampi(difficulty, 0, 3)
	wet_session = a != null and a.wetness > 0.25 and sd.surface != "nieve"
	sd.wet = 0.0 if a == null or sd.surface == "nieve" else a.wetness
	for i in cars.size():
		var c: Car = cars[i]
		c.place(sd.grid_frame(i))
		var pr := sd.project(c.global_position)
		c.track_s = pr.x
		c.track_lat = pr.y
		var lt := StageTimer.new(sd)
		lt.reset(pr.x)
		timers[c] = lt
		penalties[c] = 0.0
		pit[c] = {"in": false, "t": 0.0, "done": false, "speeding": false, "stops": 0}
		c.frozen_controls = true
	order = cars.duplicate()
	var lt: StageTimer = timers[pl]
	lt.split.connect(_on_split)
	lt.lap_completed.connect(_on_finish)
	pl.collided.connect(_on_hit)
	pl.landed.connect(_on_landed)
	pl.rough = true
	_rng.randomize()
	ref_lap = Perf.stage(pl.spec, sd)[-1] * float(PACE.get(sd.surface, 1.06))
	if official: record = SaveGame.get_record(sd.id, pl.spec.id, wet_session)
	ghost_ref = record.get("ghost", []) if chased.is_empty() else chased.ghost
	if official and not rally and team.is_empty(): world_cls = WorldTimes.class_of(pl.spec, sd, uid)
	_set_state(State.GRID)
	_phase_t = 3.0
	(track as Stage).set_clock("")


func _physics_process(dt: float) -> void:
	if track == null: return
	if state == State.RUNNING or state == State.FINISHED: clock += dt
	_countdown(dt)
	for c: Car in cars:
		var pr := sd.project(c.global_position, c.track_s)
		if absf(pr.y) > sd.sample(sd.half_width, pr.x) + 7.0 and Engine.get_physics_frames() % 10 == 0:
			var g := sd.project(c.global_position)
			if absf(g.y) < absf(pr.y) - 3.0: pr = g      # ha bajado al siguiente trozo de camino
		c.track_s = pr.x
		c.track_lat = pr.y
		if atmo:
			c.wetness = atmo.wetness if sd.surface != "nieve" else 0.0
			c.ambient_temp = atmo.ambient_temp() - (14.0 if sd.surface == "nieve" else 0.0)
		timers[c].update(dt, pr.x, pr.y, c.speed, c.on_track_wheels)
		if ai.has(c):
			ai[c].drive(dt, cars)
			if state == State.RUNNING and (ai[c].stuck_count >= 3 or _going_nowhere(c, dt)):
				ai[c].stuck_count = 0
				rescue()
	if state != State.RUNNING and state != State.FINISHED:
		return
	_ghost(dt)
	_call_notes()
	if not timers[player].done: _watch(dt)
	elif state == State.RUNNING:
		_end_t += dt
		player.input.throttle = minf(player.input.throttle, 0.3)
		if _end_t > 3.2: _close()


func _countdown(dt: float) -> void:
	if state == State.GRID:
		_phase_t -= dt
		if _phase_t <= 0.0:
			_set_state(State.LIGHTS)
			_phase_t = 0.0
			_count = 6
	elif state == State.LIGHTS:
		_phase_t -= dt
		if _phase_t > 0.0: return
		_count -= 1
		_phase_t += 1.0
		if _count > 0:
			(track as Stage).set_clock(str(_count))
			lights.emit(_count)
			if _count == 5: _call_notes(true)
		else:
			(track as Stage).set_clock("YA", Color(0.15, 1.0, 0.35))
			lights.emit(0)
			for c in cars:
				c.frozen_controls = false
				timers[c].go()
			if not autopilot.is_empty(): _give_ai(player, float(autopilot.skill), 0.3, float(autopilot.get("cons", 1.0)), 7)
			_set_state(State.RUNNING)


## El copiloto lee con unos tres segundos y medio de adelanto; las notas encadenadas van seguidas
func _call_notes(first := false) -> void:
	var v := maxf(player.speed, 0.0)
	var lead := clampf(v * 3.3 + 28.0, 60.0, 185.0)
	var s := player.track_s
	while note < sd.notes.size():
		var n: Array = sd.notes[note]
		var chained: bool = note > 0 and int(sd.notes[note - 1][6]) < 25 and float(n[0]) - s < lead + 45.0
		if float(n[0]) - s > (130.0 if first else lead) and not chained: return
		if float(n[1]) > s - 5.0: called.emit(note)
		note += 1


func _on_split(i: int, t: float) -> void:
	split_done.emit(i, t)
	var total := t + float(penalties[player])
	var ref := float(best_splits[i]) if best_splits.size() > i else float(record.get("sectors", [])[i]) if record.get("sectors", []).size() > i else 0.0
	message.emit(Loc.f("PARCIAL %d  ·  %s", [i + 1, LapTimer.fmt_delta(total - ref) if ref > 0.0 else LapTimer.fmt(t)]), "go" if ref <= 0.0 or total < ref else "warn")


func _on_hit(dv: float, p: Vector3) -> void:
	if state != State.RUNNING: return
	if dv > 1.0: hits += 1
	if dv < 1.7 or not player.damage_enabled or not autopilot.is_empty(): return
	var k := 0      # el golpe da en la rueda si cae cerca de ella
	for i in 4: if p.distance_to(player.wheels[i].anchor) < p.distance_to(player.wheels[k].anchor): k = i
	if p.distance_to(player.wheels[k].anchor) < 1.0 and _rng.randf() < clampf((dv - 1.7) * 0.16, 0.0, 0.7): puncture(k)


func _on_landed(dv: float) -> void:
	if state == State.RUNNING and player.damage_enabled and autopilot.is_empty() and dv > 4.2 and _rng.randf() < (dv - 4.2) * 0.12: puncture(_rng.randi() % 4)


func puncture(k: int) -> void:
	if player.wheels[k].flat: return
	player.wheels[k].flat = true
	flats += 1
	message.emit(Loc.f("PINCHAZO: rueda %s%s", [WHEEL_NAMES[k], Loc.f(". Para y pulsa «volver a la pista» para cambiarla (+%d s)", int(CHANGE)) if spares > 0 else ". No llevas repuesto: aguanta hasta la meta"]), "warn")


func has_flat() -> bool:
	for w in player.wheels: if w.flat: return true
	return false


## Con el coche parado y repuesto a bordo, se cambia la rueda pinchada. Devuelve si se ha cambiado.
func change_wheel() -> bool:
	if spares <= 0 or not has_flat() or absf(player.speed) > 1.5 or state != State.RUNNING: return false
	for w: WheelState in player.wheels:
		if not w.flat: continue
		w.flat = false
		w.damage = 0.0
		w.wear = 0.0
		break
	spares -= 1
	changes += 1
	_punish(CHANGE, "RUEDA CAMBIADA")
	return true


## Coche fuera, volcado o atajando
func _watch(dt: float) -> void:
	var c := player
	var hw := sd.sample(sd.half_width, c.track_s)
	var off := absf(c.track_lat) - hw
	var lt: StageTimer = timers[c]
	# atajos: salir del camino por un sitio y volver mucho más adelante de lo que se ha andado
	if off > 2.2 and c.on_track_wheels == 0:
		if _out_s < 0.0:
			_out_s = c.track_s
			_walk = 0.0
		_walk += c.linear_velocity.length() * dt
	elif _out_s >= 0.0:
		var gain := c.track_s - _out_s - _walk
		if gain > 12.0:
			cuts += 1
			_punish(CUT, "ATAJO")
		_out_s = -1.0
	_flip_t = _flip_t + dt if c.global_basis.y.y < 0.35 and absf(c.speed) < 4.0 else 0.0
	_far_t = _far_t + dt if off > 26.0 or c.global_position.y < sd.sample(sd.y, c.track_s) - 22.0 else 0.0
	_off_t = _off_t + dt if off > 3.0 and absf(c.speed) < 1.0 and c.input.throttle > 0.5 else 0.0
	if _flip_t > 2.0 or _far_t > 2.5 or _off_t > 6.0: rescue()
	elif lt.wrong_way > 6.0: message.emit("La meta está hacia el otro lado", "warn")


func _give_ai(c: Car, skill: float, aggr: float, cons: float, seed_: int) -> void:
	super(c, skill, aggr, cons, seed_)
	ai[c].lead = LEAD


func _punish(sec: float, why: String) -> void:
	penalties[player] = float(penalties[player]) + sec
	message.emit(Loc.f("%s  ·  +%d s", [why, int(sec)]), "warn")


## El público empuja el coche al camino: vuelve donde salió, con sanción
func rescue() -> void:
	if state != State.RUNNING or timers[player].done: return
	resets += 1
	reset_to_track(player)
	rescued.emit()
	_punish(RESET, "DE VUELTA AL CAMINO")
	if ai.has(player): ai[player].fresh()


func reset_to_track(c: Car) -> void:
	var s := c.track_s if _out_s < 0.0 else minf(c.track_s, _out_s + _walk)
	s = clampf(s, sd.start_s, sd.finish - 5.0)
	c.place(sd.frame(s, 0.0, 0.12), 0.0)
	c.track_s = s
	c.track_lat = 0.0
	_flip_t = 0.0
	_far_t = 0.0
	_off_t = 0.0
	_out_s = -1.0
	timers[c].moved(s)
	timers[c].next = sd.gates.size() - 1 if s >= sd.gates[-2] and timers[c].next >= sd.gates.size() - 1 else timers[c].next


func _on_finish(t: float, _ok: bool, sp: Array) -> void:
	_end_t = 0.0
	finish_order.append(player)
	_fin[player] = [1, t]
	var total := t + float(penalties[player])
	var old := float(record.get("time", 0.0))
	new_record = old <= 0.0 or total < old
	if official:
		SaveGame.submit_lap(sd.id, player.spec.id, wet_session, total, sp, _thin(ghost_rec) if new_record else [], world_cls if penalties[player] == 0.0 and not _blown else "")
		if penalties[player] == 0.0 and not _blown: WorldTimes.ran(sd.id, wet_session, world_cls, total, player.spec.id, player.visual.look, ghost_rec)      # con sanción el fantasma no dura lo que dice el tiempo
		if not rally:
			reward = Career.lap_done(SaveGame.key(sd.id, player.spec.id, wet_session), total, old, ref_lap, player.spec)
			medal = int(reward.medal)
	message.emit(Loc.f("META  ·  %s%s", [LapTimer.fmt(total), ("  ·  ¡RÉCORD!" if new_record and old > 0.0 else "") + _beat(total)]), "record" if new_record and old > 0.0 else "go")
	_give_ai(player, 0.3, 0.2, 1.0, 1)      # el coche sigue solo hasta el punto de parada
	ai[player].stop_at = minf(sd.finish + 118.0, sd.length - 24.0)


## El fantasma se guarda entero: un tramo dura tres o cuatro minutos
func _thin(g: Array) -> Array:
	return g.duplicate()


func _close() -> void:
	var t: float = _fin[player][1]
	var p := float(penalties[player])
	var res := [{"car": player, "name": player.driver_name, "model": player.spec.display_name(), "player": true, "finished": true, "time": t + p, "penalty": p, "best": t, "laps": 1, "who": 0, "splits": timers[player].splits.duplicate()}]
	for r in rivals: res.append({"car": null, "name": r.name, "model": r.get("car", ""), "player": false, "finished": not r.get("out", false), "time": r.times[-1], "penalty": 0.0, "best": r.times[-1], "laps": 1, "who": r.get("who", 1), "splits": r.times.slice(0, 2)})
	res.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.time < b.time if a.finished == b.finished else a.finished)
	_set_state(State.FINISHED)
	if team.size(): team.team_better = Team.ran(team, t + p, res.filter(func(r: Dictionary) -> bool: return r.player)[0].splits)
	if rally and official: reward = Rally.stage_done(t + p, rivals, {"clean": hits == 0 and p == 0.0})
	finished.emit(res)
