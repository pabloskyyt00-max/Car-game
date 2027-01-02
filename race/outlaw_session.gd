class_name OutlawSession
extends StreetSession
## Carrera ilegal: se corre con el tráfico de la noche y una apuesta en juego. Si aparece la policía y va a por ti, la carrera sigue con ellos detrás;
## si va a por otro, ese se queda en el arcén.
signal run(pos: int, time: float)      ## has acabado (o ya no llegas) con la policía detrás: hay que seguir huyendo
var bet := {}
var roam: Roam
var stopped := {}          ## el rival al que han parado: {car, t, cop}
var loose := false         ## la carrera se ha deshecho: los rivales se pierden en la noche
var _came := false
var _try := 0.0
var _ran := false


func hunted() -> bool: return roam != null and roam.wanted()


func _physics_process(dt: float) -> void:
	super(dt)
	if track == null or loose or state != State.RUNNING: return
	if not _came and String(bet.cop) != "" and not finish_order.has(player):
		var f: float = timers[player].progress / maxf(1.0, road.lap_len() * laps)
		if f > float(bet.at): _raid(dt, f)
	if not stopped.is_empty(): _parked_by(dt)


## Ha llegado la hora: aparece la policía
func _raid(dt: float, f: float) -> void:
	if bet.cop == "me":
		_came = true
		message.emit("¡La policía! Vienen a por ti", "warn")
		roam.police.hunt(2.0, "Carrera ilegal")
		return
	_try -= dt
	if _try > 0.0: return
	_try = 0.8
	if f > 0.90: _came = true      # no ha habido ocasión
	var len_ := road.lap_len() * laps
	var best: Car = null
	for c: Car in cars:
		if c == player or finish_order.has(c) or timers[c].progress > len_ - 420.0: continue      # a punto de llegar, ya no
		var d := c.global_position.distance_to(player.global_position)
		if d < 25.0 or (f < float(bet.at) + 0.12 and (d < 70.0 or _seen_by_me(c.global_position, d))): continue      # mejor uno que no tengas a la vista; si no lo hay, el que sea
		if best == null or timers[c].progress > timers[best].progress: best = c      # mejor el que va delante: te lo encontrarás
	if best == null: return
	_came = true
	var dr: AIDriver = ai[best]
	var s: float = asleep[best].s if asleep.has(best) else best.track_s
	var v := maxf(best.speed, 0.0)
	dr.stop_at = s + 50.0 + v * v / 6.5
	if road.loop: dr.stop_at = INF      # en un circuito se para donde esté, sin contar metros
	stopped = {"car": best, "t": 0.0, "cop": null, "lat": 0.0}
	message.emit(Loc.f("La policía ha dado el alto a %s", best.driver_name), "warn")
	roam.police.say("alto", true)


func _seen_by_me(p: Vector3, d: float) -> bool:
	var cam := get_viewport().get_camera_3d()
	return cam != null and d < 260.0 and cam.is_position_in_frustum(p + Vector3.UP)


## El rival se arrima y se detiene; cuando no miras, llega el coche patrulla y se queda detrás con las luces puestas
func _parked_by(dt: float) -> void:
	var c: Car = stopped.car
	stopped.t = float(stopped.t) + dt
	if stopped.cop != null or c.speed > 0.8: return
	var s := c.track_s
	var at := road.frame(fposmod(s - 9.5, road.length) if road.loop else maxf(s - 9.5, 2.0), c.track_lat * 0.92, 0.05)
	if _seen_by_me(at.origin, at.origin.distance_to(player.global_position)) and at.origin.distance_to(player.global_position) < 200.0: return
	if not world.solid_at(at.origin): return
	stopped.cop = roam.police.park()
	roam.add_child(stopped.cop)
	(stopped.cop as Node3D).global_transform = ground(at)
	(stopped.cop as Node3D).reset_physics_interpolation()


func _skip(o: Car) -> bool: return not stopped.is_empty() and o == stopped.car


func _run_ai(c: Car, dt: float, live: Array) -> void:
	if not stopped.is_empty():
		if c == stopped.car:
			_pull_over(c, dt)
			return
		live = live.filter(func(o: Car) -> bool: return o != stopped.car)      # los demás lo rodean como a cualquier coche parado
	super(c, dt, live)


## Frena con ganas y se arrima a la derecha
func _pull_over(c: Car, dt: float) -> void:
	var dr: AIDriver = ai[c]
	var hw := road.sample(road.half_width, c.track_s)
	if asleep.has(c):
		var a: Dictionary = asleep[c]
		a.off = move_toward(float(a.off), hw - 1.4 - road.sample(road.line, float(a.s)), dt * 2.2)
		var v := maxf(0.0, float(a.v) - 5.5 * dt)
		a.v = v
		a.s = fposmod(float(a.s) + v * dt, road.length) if road.loop else minf(float(a.s) + v * dt, road.length - 10.0)
		c.speed = v
		c.track_s = a.s
		c.global_transform = road.frame(a.s, road.sample(road.line, a.s) + float(a.off), 0.05)
		if v <= 0.0 and world.solid_at(c.global_position): c.global_transform = ground(c.global_transform)
		return
	c.freeze = c.speed < 0.6 and float(stopped.t) > 3.0 and c.global_position.distance_to(player.global_position) > 160.0      # lejos de ti no hay suelo cargado debajo
	if c.freeze: return
	var edge := hw - 1.3
	var ahead := c.track_s + 7.0 + maxf(c.speed, 0.0) * 0.7
	var l := c.to_local(road.frame(fposmod(ahead, road.length) if road.loop else minf(ahead, road.length - 1.0), edge, 0.0).origin)
	var aside := c.track_lat > edge - 0.5 or float(stopped.t) > 20.0      # hasta que no está en el borde sigue rodando despacio
	var want := 0.0 if aside else 7.0
	dr.stop_at = INF
	c.input = DriverInput.new()
	c.input.analog_steer = true
	c.input.steer = clampf(atan2(l.x, -l.z) * 1.6, -1.0, 1.0)
	c.input.throttle = 0.3 if c.speed < want - 1.0 else 0.0
	c.input.brake = clampf((c.speed - want) * 0.2, 0.0, 0.55) if c.speed > want + 0.4 else 0.0
	c.input.handbrake = 1.0 if aside and c.speed <= 0.6 else 0.0


## Además del tráfico, los rivales esquivan los coches de policía y al que está parado
func _scan() -> void:
	super()
	var l: Array = []
	if roam.police: for u in roam.police.units: l.append(u.car)
	if not stopped.is_empty():
		l.append(stopped.car)
		if stopped.cop != null: l.append(stopped.cop)
	for c: Node3D in l:
		var p := c.global_position
		var q := road.project(p)
		var hw := road.sample(road.half_width, q.x)
		if absf(q.y) > hw + 4.0 or absf(road.sample(road.y, q.x) - p.y) > 5.0: continue
		var f := road.forward(q.x)
		var v := (c as RigidBody3D).linear_velocity
		haz.append([q.x, q.y, v.x * f.x + v.z * f.z, 2.4, 1.0, v.z * f.x - v.x * f.z])


func _cross_finish(c: Car) -> void:
	if c != player or not hunted():
		super(c)
		return
	finish_order.append(c)
	_fin[c] = [laps, clock]
	_sort()
	_ran = true
	run.emit(position_of(c), clock)


func _finish_race() -> void:
	if loose: return
	if not stopped.is_empty() and not gone.has(stopped.car): gone.append(stopped.car)
	if hunted():      # la carrera se acaba sin ti: te has ido por otro lado con la policía detrás
		if not _ran:
			_ran = true
			run.emit(0, 0.0)
		return
	super()


func _settle(res: Array) -> Dictionary:
	var pos := 0
	var t := 0.0
	for i in res.size():
		if not stopped.is_empty() and res[i].car == stopped.car: res[i].note = "En manos de la policía"
		if res[i].player and res[i].finished:
			pos = i + 1
			t = res[i].time
	return Outlaw.settle(bet, pos, t, cars.size())


## Con la policía encima nadie se queda a hablar: cada uno tira por su lado y tú sales de la carrera
func disband() -> void:
	loose = true
	_set_state(State.FINISHED)
	cars.erase(player)
	order.erase(player)
	for c: Car in cars:
		if not ai.has(c) or not stopped.is_empty() and c == stopped.car: continue
		if not road.loop: (ai[c] as AIDriver).stop_at = minf((ai[c] as AIDriver).stop_at, road.length - 25.0)


func reset_to_track(c: Car) -> void:
	super(c)
	if c == player and roam.police: roam.police.crumbs.clear()
