class_name Replay
extends Node
## Graba la partida en una cinta y la vuelve a poner en el mismo sitio: los coches se mueven por lo grabado, con su sonido, su humo y sus
## marcas, hacia delante, hacia atrás o a cámara lenta. Al salir, todo sigue donde estaba.
signal changed
const RATES := [0.125, 0.25, 0.5, 1.0, 2.0, 4.0]
const EXTRA := 6.0            ## segundos que se siguen grabando tras la llegada
var game: Game
var tape := Tape.new()
var cam: ReplayCam
var on := false               ## se está viendo
var alone := false            ## partida abierta solo para ver una repetición guardada
var t := 0.0
var rate := 1.0               ## 1 normal, 0 parada, negativo hacia atrás
var speed := 1.0              ## la velocidad elegida
var a := 0.0                  ## tramo que se ve
var b := 0.0
var who := 0                  ## coche al que se sigue
var reel: Array = []          ## mejores momentos: [[desde, hasta, a cámara lenta desde, hasta]…]
var clock := 0.0
var _k := 0
var _tick := 0
var _dk := 0                  ## golpes de la cinta que ya se ven
var _ids := {}                ## coche -> número
var _small := {}              ## coche del tráfico -> número
var _next := 1
var _nx := 1
var _stop := INF
var _pos := 0
var _air := 0.0
var _side := 0.0
var _peak := 0.0
var _hit_t := {}
var _nodes := {}              ## número -> coche que lo representa
var _mine := {}               ## los que se han hecho para la repetición
var _was := {}                ## cómo estaba cada coche al empezar a verla
var _lit := {}
var _puppets := {}            ## tráfico: número -> CarLite
var _wails := {}              ## patrulla -> [luces, sirena suya, número, sirena de la repetición]
var _chunk: Dictionary
var _sky0: Array = []
var _state := {}
var _paused := false
var _db := 0.0
var _ui := true


func setup(g: Game) -> void:
	game = g
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -10      # antes que la cámara, los sonidos y el humo
	tape.keep = 300.0 if g is Roam else 1800.0
	if g is Roam and Settings.is_mobile(): tape.keep = 180.0


# --- Grabar --------------------------------------------------------------------------------------------------------------------
func _id(c: Car) -> int:
	if _ids.has(c): return _ids[c]
	var n := _next
	_next += 1
	_ids[c] = n
	tape.actors[n] = {"car": c.spec.id, "look": c.visual.look.duplicate(true), "name": c.driver_name, "tune": c.get_meta("tune", {}), "me": c == game.player, "cop": -1}
	tape.actors[n].look.hits = c.hits().duplicate(true)
	c.collided.connect(func(dv: float, p: Vector3) -> void: _bump(n, dv, p))
	c.dented.connect(func(h: Array) -> void: if not on and not alone and clock <= _stop: tape.dents.append([clock, n, h.duplicate()]))
	c.tree_exited.connect(func() -> void: _ids.erase(c), CONNECT_ONE_SHOT)
	return n


func _bump(n: int, dv: float, _p: Vector3) -> void:
	if on or dv < 0.6 or clock - float(_hit_t.get(n, -9.0)) < 0.25: return
	_hit_t[n] = clock
	tape.note(clock, "golpe", "Golpe" if dv > 2.5 else "", n, dv)


func _physics_process(dt: float) -> void:
	if on or alone or not game.ready_to_run or get_tree().paused: return
	clock += dt
	_tick += 1      # contando pasos y no segundos, que se redondean
	if _tick < roundi(float(Engine.physics_ticks_per_second) / Tape.HZ): return
	_tick = 0
	if clock > _stop: return
	var list := []
	var had := {}
	for c: Car in game.cars: if is_instance_valid(c) and not had.has(c):
		had[c] = list.size()
		list.append([_id(c), c, false])
	for c: Car in game.mates.values(): if is_instance_valid(c) and not had.has(c):
		had[c] = list.size()
		list.append([_id(c), c, false])
	var small := []
	if game is Roam:
		var g := game as Roam
		if g.police: for u: PoliceUnit in g.police.units:
			var n := _id(u.car)
			tape.actors[n].cop = u.ix
			if had.has(u.car): list[had[u.car]][2] = u.siren.playing
			else: list.append([n, u.car, u.siren.playing])
		var at := g.player.global_position
		if _k % 3 == 0: for c: TrafficCar in g.traffic.cars:
			if c.global_position.distance_squared_to(at) > 90000.0: continue
			if not _small.has(c):
				_small[c] = _nx
				tape.extras[_nx] = {"car": c.spec.id, "look": c.get_meta("look", {}), "cop": c.patrol}
				_nx = _nx % 65535 + 1
				c.tree_exited.connect(func() -> void: _small.erase(c), CONNECT_ONE_SHOT)
			small.append([_small[c], c])
	_k += 1
	_feats(1.0 / Tape.HZ)
	var w := game.atmo
	tape.add(clock, list, small, [w.hour, w.cover, w.dark, w.rain, w.fog, w.wetness, w.shelter] + ([w.road_snow] if w.season == Season.WINTER else []))
	if game.session and game.session.state == RaceSession.State.RUNNING and game.session.mode == RaceSession.Mode.RACE and _k % 6 == 0:
		var p := game.session.position_of(game.player)
		if _pos > 0 and p != _pos and game.session.clock > 3.0: tape.note(clock, "sube" if p < _pos else "baja", Loc.f("Subes a %dº", p) if p < _pos else Loc.f("Bajas a %dº", p), _id(game.player), float(p))
		_pos = p


## Lo que merece volver a verse aunque no haya carrera: saltos y derrapes largos
func _feats(dt: float) -> void:
	var c := game.player
	if not c.wheels.any(func(w: WheelState) -> bool: return w.contact) and c.speed > 8.0: _air += dt
	else:
		if _air > 0.4: tape.note(clock, "salto", Loc.f("Salto de %.1f s", _air), _id(c), _air)
		_air = 0.0
	var v := c.linear_velocity
	var slip := absf(v.dot(c.global_basis.x)) / maxf(v.length(), 1.0)
	if v.length() > 10.0 and slip > 0.2 and c.speed > 5.0:
		_side += dt
		_peak = maxf(_peak, rad_to_deg(asin(minf(slip, 1.0))))
	elif _side > 0.0:
		if _side > 0.9: tape.note(clock - _side * 0.5, "derrape", Loc.f("Derrape de %d°", int(_peak)), _id(c), _peak)
		_side = 0.0
		_peak = 0.0


## Avisos de la partida: salida, vueltas y llegada
func mark(kind: String, text: String, c: Car = null) -> void:
	if on or alone: return
	tape.note(clock, kind, text, _id(c if c else game.player))
	if kind == "salida": _pos = 0
	if kind == "meta" and not game is Roam: _stop = clock + EXTRA


func can() -> bool: return alone or tape.length() > 3.0 and (not game.online or game.session != null and game.session.state == RaceSession.State.FINISHED)


# --- Ver -----------------------------------------------------------------------------------------------------------------------
## Desde dónde: "todo", o "carrera" para lo último que se ha corrido
func open(what := "todo") -> void:
	if on: return
	on = true
	_paused = get_tree().paused
	a = tape.start()
	b = tape.end()
	if what == "carrera":
		for e in tape.events: if e[1] == "salida": a = maxf(tape.start(), float(e[0]) - 4.0)
	t = a
	speed = 1.0
	rate = 1.0
	reel = []
	_freeze()
	for n in tape.actors: if tape.actors[n].me: who = n
	if who == 0 or not _nodes.has(who): who = _nodes.keys()[0]
	cam = ReplayCam.new()
	add_child(cam)
	cam.setup(self)
	get_tree().paused = false
	_db = AudioServer.get_bus_volume_db(0)
	seek(a)


func _freeze() -> void:
	var g := game
	for x: Node in [g.session, g.touch, g.talker, g.skill] + ([(g as Roam).traffic, (g as Roam).police, (g as Roam).goals, (g as Roam).jobs, (g as Roam).props] if g is Roam else []):
		if x == null or not is_instance_valid(x): continue
		_state[x] = [x.process_mode, x.get("visible")]
		x.process_mode = Node.PROCESS_MODE_DISABLED
	if g is Roam: (g as Roam).traffic.visible = false
	_ui = g.ui.visible
	g.ui.visible = false
	g.rig.process_mode = Node.PROCESS_MODE_DISABLED
	if g.ghost: g.ghost.visible = false
	g.fx.clear()
	var w := g.atmo
	_sky0 = [w.hour, w.cover, w.dark, w.rain, w.fog, w.wetness, w.shelter, w.road_snow]
	w.set_process(false)
	if alone:      # la cinta viene de un archivo: tu coche es el tuyo y los demás se hacen
		for n in tape.actors: if tape.actors[n].me: _nodes[n] = g.player
		for c: Car in g.cars: if c != g.player:
			_hold(c, true)
			c.visible = false
	for c in _ids: if is_instance_valid(c) and not alone: _nodes[_ids[c]] = c
	for n in _nodes: _hold(_nodes[n], true)
	if g is Roam and (g as Roam).police: for u: PoliceUnit in (g as Roam).police.units:
		_wails[u.car] = [u.kit, u.siren, u.ix]
		_lit[u.kit] = u.kit.on
		u.siren.stream_paused = true
	for n in tape.actors: if not _nodes.has(n): _summon(n)


## Luces y sirena de una patrulla. La que tenía de verdad se queda callada: aquí manda lo grabado.
func _wail(c: Car, v: bool) -> void:
	var q: Array = _wails[c]
	(q[0] as PoliceKit).set_on(v)
	if q.size() < 4:
		if not v: return
		var s := AudioStreamPlayer3D.new()
		s.bus = "Efectos"
		s.unit_size = 11.0
		s.max_distance = 420.0
		s.volume_db = 3.0
		s.stream = Police.siren_of(int(q[2]))
		c.add_child(s)
		q.append(s)
		s.play()
	var p: AudioStreamPlayer3D = q[3]
	p.stream_paused = not v
	p.pitch_scale = (0.97 + 0.02 * (int(q[2]) % 4)) * CarAudio.slow


## Un coche que ya no está (o de una repetición guardada) se vuelve a hacer
func _summon(n: int) -> void:
	var q: Dictionary = tape.actors[n]
	var c := Car.create(q.car, q.look, false, q.name, q.tune)
	game.add_child(c)
	if int(q.cop) >= 0:
		PoliceKit.paint([c.visual.paint_mat, c.visual.far.mat if c.visual.far else null])
		_wails[c] = [PoliceKit.fit(c, c.spec, false), null, int(q.cop)]
	game.fx.add_car(c)
	_nodes[n] = c
	_mine[n] = c
	_hold(c, false)
	c.visible = false


## Deja un coche en manos de la cinta, recordando cómo estaba
func _hold(c: Car, back: bool) -> void:
	if back:
		var ws := []
		for w in c.wheels: ws.append([w.omega, w.angle, w.steer, w.compression, w.contact, w.slip, w.slide_v, w.surface])
		_was[c] = {"xf": c.global_transform, "v": c.linear_velocity, "w": c.angular_velocity, "frz": c.freeze, "mode": c.freeze_mode, "lay": c.collision_layer, "msk": c.collision_mask, "vis": c.visible,
			"lights": c.visual.lights_on, "gear": c.gear, "om": c.engine_omega, "thr": c.throttle_eff, "brk": c.input.brake, "st": c.steer_state, "fc": c.frozen_controls, "cut": c.fuel_cut, "nos": c.nos_on, "boost": c.boost,
			"eng": c.damage.engine, "ws": ws, "pp": c.is_physics_processing(), "p": c.is_processing(), "int": c.physics_interpolation_mode, "dirt": c.visual.dirt, "speed": c.speed, "hits": c.hits().duplicate(true)}
	if c is Moto: (c as Moto).ghostly = true
	c.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	c.freeze = true
	c.collision_layer = 0
	c.collision_mask = 0
	c.set_physics_process(false)
	c.set_process(false)
	c.visual.set_physics_process(false)
	c.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func close() -> void:
	if not on: return
	Engine.time_scale = 1.0
	CarAudio.slow = 1.0
	AudioServer.set_bus_volume_db(0, _db)
	cam.queue_free()
	cam = null
	for n in _mine:
		game.fx.remove_car(_mine[n])
		_mine[n].queue_free()
	for n in _puppets: _puppets[n].queue_free()
	for c in _wails:
		if _wails[c].size() > 3 and is_instance_valid(_wails[c][3]): _wails[c][3].queue_free()
		if _wails[c][1] and is_instance_valid(_wails[c][1]): _wails[c][1].stream_paused = false
	_wails.clear()
	for k in _lit: if is_instance_valid(k): k.set_on(_lit[k])
	_lit.clear()
	_mine.clear()
	_puppets.clear()
	for c: Car in _was:
		if not is_instance_valid(c): continue
		var q: Dictionary = _was[c]
		if c is Moto: (c as Moto).ghostly = false
		c.physics_interpolation_mode = q.int
		c.global_transform = q.xf
		c.freeze = q.frz
		c.freeze_mode = q.mode
		c.linear_velocity = q.v
		c.angular_velocity = q.w
		c.collision_layer = q.lay
		c.collision_mask = q.msk
		c.visible = q.vis
		c.gear = q.gear
		c.engine_omega = q.om
		c.throttle_eff = q.thr
		c.input.brake = q.brk
		c.steer_state = q.st
		c.frozen_controls = q.fc
		c.fuel_cut = q.cut
		c.nos_on = q.nos
		c.boost = q.boost
		c.speed = q.speed
		c.damage.engine = q.eng
		c.visual.dirt = q.dirt
		if CrashVisual.on() and c.hits() != q.hits: CrashVisual.of(c.visual).restore(q.hits)
		if c.visual.lights_on != q.lights: c.visual.set_lights(q.lights)
		for i in 4:
			var w := c.wheels[i]
			var s: Array = q.ws[i]
			w.omega = s[0]; w.angle = s[1]; w.steer = s[2]; w.compression = s[3]; w.contact = s[4]; w.slip = s[5]; w.slide_v = s[6]; w.surface = s[7]
		c.set_physics_process(q.pp)
		c.set_process(q.p)
		c.visual.set_physics_process(true)
		c.reset_physics_interpolation()
	_was.clear()
	_nodes.clear()
	for x in _state:
		if not is_instance_valid(x): continue
		x.process_mode = _state[x][0]
		if _state[x][1] != null: x.visible = _state[x][1]
	_state.clear()
	var g := game
	var w := g.atmo
	_paint(_sky0)
	w.set_process(true)
	g.ui.visible = _ui
	g.fx.clear()
	g.fx.set_physics_process(true)
	g.rig.process_mode = Node.PROCESS_MODE_INHERIT
	g.rig.cam.make_current()
	g.rig.set_mode(g.rig.mode)
	on = false
	get_tree().paused = _paused


func _paint(s: Array) -> void:
	var w := game.atmo
	w.hour = s[0]; w.cover = s[1]; w.dark = s[2]; w.rain = s[3]; w.fog = s[4]; w.wetness = s[5]
	w.shelter = s[6]
	if s.size() > 7: w.road_snow = s[7]
	w._apply(0.0)


# --- Mandos ----------------------------------------------------------------------------------------------------------------------
func play(v: bool) -> void:
	if v and t >= b - 0.05: seek(a)
	rate = speed if v else 0.0
	changed.emit()


func set_speed(v: float) -> void:
	speed = v
	reel = []
	if rate != 0.0: rate = v
	changed.emit()


func rewind(v: bool) -> void:
	reel = []
	rate = -maxf(1.0, speed) * 2.0 if v else speed
	changed.emit()


func seek(v: float) -> void:
	t = clampf(v, a, b)
	_chunk = {}
	game.fx.clear()
	if is_instance_valid(Bits._now): Bits._now.sweep()
	_dent()
	_past()
	_pose(0.0)
	for n in _nodes: (_nodes[n] as Car).reset_physics_interpolation()
	if cam: cam.cut()


## Las marcas de goma de los últimos segundos ya están en el suelo cuando se salta a un punto
func _past() -> void:
	var from := maxf(a, t - 10.0)
	var u := from
	var fx := game.fx
	while u < t:
		var q := tape.pair(u)
		var c: Dictionary = q[0]
		for i in (c.ids as PackedInt32Array).size():
			var car: Car = _nodes.get(c.ids[i])
			if car: _read(car, c.d, int(q[1]) + i * Tape.R, c.d, int(q[1]) + i * Tape.R, 0.0, 0.0, false)
			if car: fx.trace(car)
		u += 1.0 / Tape.HZ


## Pasa a seguir a otro coche
func follow(n: int) -> void:
	who = n
	cam.cut()
	changed.emit()


func cast() -> Array:
	var out := []
	for n in (tape.chunks[tape.find(t)].ids as PackedInt32Array): if _nodes.has(n): out.append(n)
	return out


func car_of(n: int) -> Car: return _nodes.get(n)


## Los mejores momentos: la salida, los adelantamientos, los golpes fuertes y la llegada
func highlights() -> Array:
	var l := []
	for e in tape.events:
		var u: float = e[0]
		if u < a or u > b: continue
		match String(e[1]):
			"salida": l.append([u - 2.0, u + 7.0, INF, INF])
			"sube", "adelanta": l.append([u - 3.5, u + 2.0, INF, INF])
			"golpe": if float(e[4]) > 2.5: l.append([u - 2.5, u + 2.5, u - 0.35, u + 0.9])
			"salto": l.append([u - 1.8, u + 1.5, u - 1.0, u + 0.4])
			"meta": l.append([u - 5.0, u + 3.0, u - 0.5, u + 0.9])
			"derrape": l.append([u - 2.5, u + 2.5, INF, INF])
			"vuelta": l.append([u - 4.0, u + 1.5, INF, INF])
	if l.is_empty(): l.append(_fastest())
	l.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var out := []
	for q in l:      # los que se pisan se juntan
		q[0] = maxf(q[0], a)
		q[1] = minf(q[1], b)
		if out.size() and float(q[0]) <= float(out[-1][1]) + 0.5:
			out[-1][1] = maxf(out[-1][1], q[1])
			if q[2] != INF:
				out[-1][2] = minf(out[-1][2], q[2]) if out[-1][2] != INF else q[2]
				out[-1][3] = q[3]
		else: out.append(q)
	return out


## Sin nada más que contar, el momento en que más se corrió
func _fastest() -> Array:
	var top := -1.0
	var at := a
	var u := a
	while u < b:
		var w := tape.where(who, u)
		if w.size() and (w[1] as Vector3).length() > top:
			top = (w[1] as Vector3).length()
			at = u
		u += 0.5
	return [at - 4.0, at + 4.0, INF, INF]


func best() -> void:
	reel = highlights()
	if reel.is_empty(): return
	speed = 1.0
	rate = 1.0
	seek(reel[0][0])
	changed.emit()


# --- Cada fotograma --------------------------------------------------------------------------------------------------------------
func _process(dt: float) -> void:
	if not on: return
	var real := dt / maxf(Engine.time_scale, 0.001)
	var r := rate
	if reel.size() and rate > 0.0:
		var q: Array = reel[0]
		r = 0.3 if t > float(q[2]) and t < float(q[3]) else 1.0
		if t >= float(q[1]):
			reel.pop_front()
			if reel.is_empty():
				rate = 0.0
				r = 0.0
				changed.emit()
			else: seek(reel[0][0])
	Engine.time_scale = clampf(absf(r), 0.02, 1.0)
	CarAudio.slow = clampf(sqrt(r), 0.3, 1.0) if r > 0.0 else 1.0
	AudioServer.set_bus_volume_db(0, _db + (0.0 if r > 0.0 and r <= 1.0 else (-9.0 if r > 1.0 else -80.0)))
	var step := minf(real, 0.1) * r
	var was := t
	t = clampf(t + step, a, b)
	if (t >= b and r > 0.0) or (t <= a and r < 0.0):
		rate = 0.0
		reel = []
		changed.emit()
	game.fx.set_physics_process(r > 0.0)
	if r <= 0.0: game.fx.quiet()
	_pose(t - was)
	if _dk < tape.dents.size() and float(tape.dents[_dk][0]) <= t or _dk > 0 and float(tape.dents[_dk - 1][0]) > t: _dent(r > 0.0 and r <= 1.0)
	if r > 0.0 and r <= 1.0: for e in tape.events: if e[1] == "golpe" and float(e[0]) > was and float(e[0]) <= t and _nodes.has(int(e[3])):
		(_nodes[int(e[3])] as Car).audio._on_hit(float(e[4]), Vector3.ZERO)


## La chapa de cada coche, como estaba en el segundo t. live: ha pasado ahora mismo, así que saltan trozos.
func _dent(live := false) -> void:
	if not CrashVisual.on(): return
	var k := 0
	while k < tape.dents.size() and float(tape.dents[k][0]) <= t: k += 1
	if live and k > _dk and k - _dk < 6:
		for i in range(_dk, k):
			var c: Car = _nodes.get(tape.dents[i][1])
			if c: CrashVisual.of(c.visual).strike((tape.dents[i][2] as Array).duplicate())
		_dk = k
		return
	_dk = k
	var now := {}
	for n in _nodes: now[n] = (tape.actors[n].look.get("hits", []) as Array).duplicate(true) if tape.actors.has(n) else []
	for i in k: if now.has(tape.dents[i][1]): Crash.add(now[tape.dents[i][1]], (tape.dents[i][2] as Array).duplicate())
	for n in _nodes:
		var c: Car = _nodes[n]
		if c.hits() != now[n]: CrashVisual.of(c.visual).restore(now[n])


## Pone a cada coche donde estaba en el segundo t
func _pose(step: float) -> void:
	var q := tape.pair(t)
	var c: Dictionary = q[0]
	if not is_same(c, _chunk):
		_chunk = c
		for n in _nodes: if not (c.ids as PackedInt32Array).has(n): _hide(_nodes[n])
		if (c.sky as Array).size() == 7: _paint(c.sky)
		if not (c.ids as PackedInt32Array).has(who): _other(c.ids)
	var other: PackedInt32Array = q[2].ids
	for i in (c.ids as PackedInt32Array).size():
		var n: int = c.ids[i]
		var car: Car = _nodes.get(n)
		if car == null: continue
		var j := i if is_same(c, q[2]) else other.find(n)
		var from := int(q[1]) + i * Tape.R
		if j < 0: _read(car, c.d, from, c.d, from, 0.0, step, true)
		else: _read(car, c.d, from, q[2].d, int(q[3]) + j * Tape.R, q[4], step, true)
	if game is Roam: _pose_small(step)


## El que se seguía ya no está: se vuelve a ti o, si tampoco, al primero que haya
func _other(ids: PackedInt32Array) -> void:
	var to := 0
	for n in ids: if _nodes.has(n) and (to == 0 or tape.actors[n].me): to = n
	if to == 0: return
	who = to
	if cam: cam.cut()


static func _hide(c: Car) -> void:
	c.visible = false
	c.throttle_eff = 0.0
	c.engine_omega = 0.0
	c.linear_velocity = Vector3.ZERO
	c.speed = 0.0
	for w in c.wheels: w.contact = false


func _read(car: Car, d: PackedByteArray, i: int, e: PackedByteArray, j: int, k: float, step: float, full: bool) -> void:
	var p := Vector3(d.decode_float(i), d.decode_float(i + 4), d.decode_float(i + 8))
	var v := Vector3(d.decode_half(i + 20), d.decode_half(i + 22), d.decode_half(i + 24))
	var r := Quaternion(d.decode_s16(i + 12), d.decode_s16(i + 14), d.decode_s16(i + 16), d.decode_s16(i + 18)).normalized()
	if k > 0.0:
		var p1 := Vector3(e.decode_float(j), e.decode_float(j + 4), e.decode_float(j + 8))
		if p1.distance_squared_to(p) < 36.0:      # de golpe en otro sitio: sin arrastre entre medias
			var v1 := Vector3(e.decode_half(j + 20), e.decode_half(j + 22), e.decode_half(j + 24))
			var h := 1.0 / Tape.HZ
			var k2 := k * k
			var k3 := k2 * k
			p = p * (2.0 * k3 - 3.0 * k2 + 1.0) + v * h * (k3 - 2.0 * k2 + k) + p1 * (3.0 * k2 - 2.0 * k3) + v1 * h * (k3 - k2)
			v = v.lerp(v1, k)
			r = r.slerp(Quaternion(e.decode_s16(j + 12), e.decode_s16(j + 14), e.decode_s16(j + 16), e.decode_s16(j + 18)).normalized(), k)
	var xf := Transform3D(Basis(r), p)
	car.global_transform = xf
	car.linear_velocity = v
	car.speed = v.dot(-xf.basis.z)
	for n in 4:
		var w := car.wheels[n]
		var at := i + 34 + n * 6
		var af := j + 34 + n * 6
		w.compression = lerpf(d.decode_u8(at), e.decode_u8(af), k) / 500.0
		w.slip = d.decode_u8(at + 1) / 60.0
		w.slide_v = d.decode_u8(at + 2) / 8.0
		var s := d.decode_u8(at + 3)
		w.surface = s & 63
		w.load_n = 4000.0
		w.contact = s & 128 != 0
		w.normal = xf.basis.y
		w.point = xf * Vector3(w.anchor.x, w.anchor.y + w.compression - car.spec.wheel_radius, w.anchor.z)
		if full:
			w.omega = lerpf(d.decode_half(at + 4), e.decode_half(af + 4), k)
			w.angle = fposmod(w.angle + w.omega * step, TAU)
	if not full: return
	car.steer_state = lerpf(d.decode_s8(i + 26), e.decode_s8(j + 26), k) / 127.0
	for n in 4: car.wheels[n].steer = car.steer_state * car.spec.steer_lock if car.wheels[n].front else 0.0
	car.throttle_eff = lerpf(d.decode_u8(i + 27), e.decode_u8(j + 27), k) / 255.0
	car.input.brake = d.decode_u8(i + 28) / 255.0
	car.engine_omega = lerpf(d.decode_u16(i + 29), e.decode_u16(j + 29), k) * TAU / 60.0
	var g := d.decode_s8(i + 31)
	if g != car.gear:
		car.gear = g
		if step > 0.0: car.gear_changed.emit(g)
	var f := d.decode_u8(i + 32)
	car.visible = f & Tape.HID == 0
	if car.visual.lights_on != (f & Tape.LIGHTS != 0): car.visual.set_lights(f & Tape.LIGHTS != 0)
	car.frozen_controls = f & Tape.FROZEN != 0
	car.fuel_cut = f & Tape.CUT != 0
	car.nos_on = f & Tape.NOS != 0
	car.boost = d.decode_u8(i + 33) / 255.0
	car.wetness = game.atmo.wetness
	car.snow_road = game.atmo.road_snow
	if car.blown() != (f & Tape.BLOWN != 0): car.damage.engine = 1.0 if f & Tape.BLOWN else minf(float(car.damage.engine), 0.99)
	if _wails.has(car): _wail(car, f & Tape.SIREN != 0)
	car.visual._physics_process(absf(step))


func _pose_small(step: float) -> void:
	var l := tape.small_at(t)
	for n in _puppets: if not l.has(n): _puppets[n].visible = false
	for n in l:
		if not _puppets.has(n):
			var q: Dictionary = tape.extras.get(n, {})
			if q.is_empty(): continue
			var sp := VehicleSpec.load_id(q.car)
			var x := CarLite.new()
			game.add_child(x)
			var wr := sp.wheel_radius
			x.setup(sp, q.look, [Vector3(-sp.track_half, wr, sp.front_z), Vector3(sp.track_half, wr, sp.front_z), Vector3(-sp.track_half, wr, sp.rear_z), Vector3(sp.track_half, wr, sp.rear_z)])
			if q.get("cop", false): PoliceKit.paint([x.mat])
			x.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			x.set_meta("r", wr)
			x.set_meta("roll", 0.0)
			_puppets[n] = x
		var y: CarLite = _puppets[n]
		y.visible = true
		y.global_transform = l[n][0]
		var roll := fposmod(float(y.get_meta("roll")) - float(l[n][1]) * step / float(y.get_meta("r")), TAU)
		y.set_meta("roll", roll)
		for i in 4: y.pose_wheel(i, float(y.get_meta("r")), 0.0, roll)
		y.set_lights(game.atmo.night, float(l[n][2]))


func _exit_tree() -> void:
	if not on: return
	Engine.time_scale = 1.0
	CarAudio.slow = 1.0
	AudioServer.set_bus_volume_db(0, _db)
