class_name StreetSession
extends RaceSession
## Carrera por las calles del mundo abierto: controles de paso, tráfico que esquivar y rivales que siguen corriendo aunque
## estén lejos, donde el suelo no está cargado. Al ganar un nivel se abre el siguiente.
const LEVELS := [["Aficionados", 0], ["Expertos", 2], ["Leyendas", 3]]      ## nombre y dificultad de los rivales
const FIRST := [4000, 9000, 20000]
const XP := [80, 160, 320]
static var FAR := 250.0         ## más lejos, un rival sigue su trazada sin física
static var NEAR := 210.0
var def := {}
var level := 0
var road: StreetData
var world: OpenWorld
var traffic: Traffic
var asleep := {}           ## rival lejano -> {v}
var haz: Array = []        ## tráfico sobre el recorrido: [avance, lateral, velocidad, medio largo, medio ancho, velocidad lateral]
var medal_now := false     ## con esta victoria se ha abierto un nivel
var _seen := {}            ## coche del tráfico -> [avance, tic de la última búsqueda completa]
var _tick := 0
var _parked_n := 0


static func key(rid: String) -> String:
	return Goals.key("race", String(StreetData.find(rid).name))


static func won(rid: String) -> int:
	return int(Goals.state().medals.get(key(rid), 0))


func begin(d: Dictionary, lv: int, t: Track, a: Atmosphere, list: Array, pl: Car, w: OpenWorld, tr: Traffic, seed_ := 0) -> void:
	def = d
	level = lv
	road = t.data
	world = w
	traffic = tr
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_ if seed_ != 0 else randi()
	start(Mode.RACE, t, a, list, pl, int(d.laps), LEVELS[lv][1], rng.randi())
	for i in cars.size():
		var c: Car = cars[i]
		c.place(ground(c.global_transform))
		if ai.has(c):
			hold[c] = rng.randf_range(0.12, 0.30) + 0.35 * (1.0 - ai[c].skill)      # lo que tarda en reaccionar al semáforo
			ai[c].fresh()
			ai[c].home_bias = c.track_lat - road.sample(road.line, c.track_s)
	(timers[pl] as StreetTimer).gate_passed.connect(func(k: int) -> void: if k < road.gates.size() - 1: message.emit("", "gate"))


## Lo que pisa el jugador, antes de llegar al coche (ver DragSession)
func filter_input(_inp: DriverInput) -> void: pass


func _new_timer() -> LapTimer:
	return StreetTimer.new(track.data)


func _lap_len() -> float:
	return road.lap_len()


## Apoya la posición en el suelo de verdad, que no coincide al centímetro con la línea calculada
func ground(xf: Transform3D) -> Transform3D:
	var q := PhysicsRayQueryParameters3D.create(xf.origin + Vector3(0, 4, 0), xf.origin - Vector3(0, 6, 0), 1)
	var h := world.get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty(): return xf
	var up: Vector3 = h.normal
	var f := -xf.basis.z
	return Transform3D(Basis.looking_at((f - up * f.dot(up)).normalized(), up), h.position + up * 0.04)


func _physics_process(dt: float) -> void:
	if track == null: return
	_tick += 1
	if _tick % 4 == 0 and state != State.GRID: _scan()
	super(dt)


## Dónde está cada coche del tráfico respecto al recorrido
func _scan() -> void:
	haz.clear()
	for c: TrafficCar in traffic.cars:
		var p := c.global_position
		var m: Array = _seen.get_or_add(c.get_instance_id(), [-1.0, _tick - c.tag * 4])
		var q := Vector2.INF
		if float(m[0]) >= 0.0: q = road.project(p, m[0])
		if (float(m[0]) < 0.0 or absf(q.y) > 40.0) and _tick - int(m[1]) >= 48:
			m[1] = _tick
			q = road.project(p)
		m[0] = q.x if q != Vector2.INF and absf(q.y) <= 40.0 else -1.0
		if float(m[0]) < 0.0: continue
		var hw := road.sample(road.half_width, q.x)
		if absf(q.y) > hw + 9.0 or absf(road.sample(road.y, q.x) - p.y) > 5.0: continue
		var f := road.forward(q.x)
		var d := c.forward()
		var v := c.v if c.driving else c.linear_velocity.length()
		var a := clampf(d.x * f.x + d.z * f.z, -1.0, 1.0)
		var b := d.z * f.x - d.x * f.z
		var k := sqrt(1.0 - a * a)
		if absf(q.y) > hw + 1.5 and absf(v * b) < 1.0: continue      # aparcado o por otra calle
		haz.append([q.x, q.y, v * a, absf(a) * c.half_len + k * c.half_wid, absf(a) * c.half_wid + k * c.half_len, v * b])


func _run_ai(c: Car, dt: float, live: Array) -> void:
	var dr: AIDriver = ai[c]
	if asleep.has(c):
		_glide(c, dr, dt)
		return
	if c != player and _tick % 5 == 0:
		var far := c.global_position.distance_to(player.global_position)
		if far > FAR or not world.solid_at(c.global_position):
			if state == State.RUNNING:
				asleep[c] = {"v": maxf(c.speed, 0.0), "s": c.track_s, "off": c.track_lat - road.sample(road.line, c.track_s)}
				c.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
				c.freeze = true
				c.set_physics_process(false)
			return
	dr.hazards = haz
	dr.street = true
	if clock > 3.0 and road.kind != "drag": dr.home_bias = 0.0      # en la salida cada uno va por su fila
	super(c, dt, live)


## Ritmo de un coche sin física, ajustado para que tarde lo mismo que con ella (tests/street_test.gd ritmo=1)
static var PACE := {"v": 0.98, "p": 0.85, "a": 8.0, "b": 8.0}


static func far_target(d: TrackData, c: Car, dr: AIDriver, s: float) -> float:
	return d.sample(dr.prof, s) * sqrt(c.spec.road_k(c.wetness, c.snow_road)) * lerpf(0.84, 1.0, dr.skill) * float(PACE.v)


static func far_speed(sp: VehicleSpec, v: float, tv: float, dt: float) -> float:
	var push := minf(float(PACE.a), sp.peak_power().x * 735.5 * float(PACE.p) / sp.mass / maxf(v, 4.0)) - 0.6 * sp.cda * v * v / sp.mass
	return clampf(tv, v - float(PACE.b) * dt, v + push * dt)


## Rival lejano: recorre su trazada al ritmo que calcula su perfil de velocidad, sin adelantar por encima de nadie
func _glide(c: Car, dr: AIDriver, dt: float) -> void:
	var a: Dictionary = asleep[c]
	var s: float = a.s      # el suyo: al volver a proyectar la posición se pierden centímetros en las horquillas
	var v: float = a.v
	var to := 0.0
	var risky := false      # con tráfico encima no se le devuelve la física
	var line := road.sample(road.line, s)
	var tv := far_target(road, c, dr, s)
	if c.frozen_controls: tv = 0.0
	if dr.stop_at < INF: tv = minf(tv, sqrt(7.0 * maxf(0.0, dr.stop_at - s)))
	for o: Car in cars:
		if o == c or _skip(o): continue
		var ds := wrapf((float(asleep[o].s) if asleep.has(o) else o.track_s) - s, -road.length * 0.5, road.length * 0.5)
		if (ds > 0.0 or ds == 0.0 and cars.find(o) < cars.find(c)) and ds < 150.0: tv = minf(tv, maxf(0.0, o.speed) * (0.97 if ds < 9.0 else 1.0) + sqrt(9.0 * maxf(0.0, ds - 10.0)))
	for h in haz:
		var ds := wrapf(float(h[0]) - s, -road.length * 0.5, road.length * 0.5)
		if ds < -9.0 or ds > 25.0 + 3.0 * maxf(0.0, v - float(h[2])): continue
		var room := float(h[4]) + c.spec.dimensions.x * 0.5 + 0.5
		if absf(line - float(h[1])) < room: to = float(h[1]) + (room if float(h[1]) < 0.0 else -room) - line
		if absf(line + float(a.off) - float(h[1])) < room:
			risky = true
			if ds > 0.0: tv = minf(tv, maxf(5.0, float(h[2])) + sqrt(9.0 * maxf(0.0, ds - 14.0)))
	v = far_speed(c.spec, v, tv, dt)
	a.v = v
	a.off = move_toward(float(a.off), to, dt * (3.5 if risky or to != 0.0 else 1.0))
	s = fposmod(s + v * dt, road.length) if road.loop else minf(s + v * dt, road.length - 10.0)
	a.s = s
	c.speed = v
	c.track_s = s
	c.global_transform = road.frame(s, clampf(road.sample(road.line, s) + float(a.off), -road.sample(road.half_width, s), road.sample(road.half_width, s)), 0.05)
	if _tick % 5 != 0: return
	var far := c.global_position.distance_to(player.global_position)
	if far > NEAR or risky and far > 110.0 or NEAR < 0.0: return
	var f := road.forward(s)
	if not world.solid_at(c.global_position) or not world.solid_at(c.global_position + f * 40.0): return
	for o: Car in cars: if o != c and not asleep.has(o) and o.global_position.distance_squared_to(c.global_position) < 64.0: return
	asleep.erase(c)
	c.freeze = false
	c.set_physics_process(true)
	c.place(ground(c.global_transform), v)
	dr.fresh()


## Un coche apartado en el arcén, que no hace cola
func _skip(_o: Car) -> bool: return false


func _going_nowhere(c: Car, dt: float) -> bool:
	return false if asleep.has(c) or ai[c].stop_at < INF else super(c, dt)


## Pasada la meta, cada uno se aparta y se detiene
func _cross_finish(c: Car) -> void:
	super(c)
	if road.loop: return
	var dr: AIDriver = ai[c]
	dr.stop_at = minf(road.length - 30.0, road.finish + maxf(120.0, c.speed * c.speed / 7.0 + 60.0)) - 9.0 * _parked_n
	_parked_n += 1


func _on_player_lap(time_: float, _valid: bool, _sectors: Array) -> void:
	if laps > 1 and timers[player].lap <= laps: message.emit(Loc.f("Vuelta en %s", LapTimer.fmt(time_)), "info")


func _on_cut() -> void:
	pass


## Vuelve a la calle: si se ha saltado un control, justo antes de él; si no, donde estaba, sin adelantar nada
func reset_to_track(c: Car) -> void:
	var lt: StreetTimer = timers[c]
	var s := c.track_s
	if lt.next >= 0:
		var r := lt.rel(s, lt.next)
		var span := lt.dist(lt.next) - lt.dist(lt.next - 1)
		if r > -3.0: s = lt.gate_s(lt.next) - 25.0
		elif r < -span - 5.0: s = lt.gate_s(lt.next - 1) + 2.0
	else: s = road.start_s - 8.0
	if road.loop: s = fposmod(s, road.length)
	c.track_s = s
	c.place(ground(road.frame(s, clampf(c.track_lat, -2.0, 2.0) if absf(c.track_lat) < 12.0 else road.sample(road.line, s), 0.1)))
	lt._s = s
	lt._rel = lt.rel(s, lt.next)


func race_info() -> Dictionary:
	var i := super()
	i.lap_km = maxf(road.lap_len() / 1000.0, 2.2 / laps)      # las carreras muy cortas tienen un premio mínimo
	i.what = def.name
	return i


func _settle(res: Array) -> Dictionary:
	var out := super(res)
	var me := {}
	for r in res: if r.player: me = r
	if not me.finished: return out
	var st := Goals.state()
	var k := key(def.id)
	var old := float(st.best.get(k, 0.0))
	if old == 0.0 or float(me.time) < old: st.best[k] = snappedf(float(me.time), 0.001)
	if res[0].player:
		SaveGame.data.stats.street_wins = int(SaveGame.data.stats.get("street_wins", 0)) + 1
		if int(st.medals.get(k, 0)) <= level:
			st.medals[k] = level + 1
			medal_now = true
			Career.earn(FIRST[level], Loc.f("Primera victoria · %s", def.name))
			var more: Array = [[Loc.f("Primera victoria · nivel %s", LEVELS[level][0]), FIRST[level]]] + Career.add_xp(XP[level])
			for l in more: out.total += int(l[1])
			out.xp += XP[level]
			out.done = more + out.done
		var a := Weekly.hit("race", def.name, level + 1, player.spec) + Career.check_achievements()
		for l in a: out.total += int(l[1])
		out.done += a
		out.level = Career.level()
	SaveGame.save_game()
	return out
