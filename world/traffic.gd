class_name Traffic
extends Node3D
signal patrol_made(c: TrafficCar)
## Tráfico alrededor del jugador: aparece y desaparece fuera de su vista, guarda distancias, obedece semáforos y cede el paso
## en las glorietas. El número de coches depende de la calidad y de lo elegido al empezar.
const KEEP := 560.0          ## más lejos se retiran
const FAR := 130.0           ## más lejos van sin física
const COLORS := [0, 1, 2, 3, 4, 5, 6, 7]
## Modelos de calle y su frecuencia
const FLEET := {"solenne_pico": 9, "solenne_porter": 6, "norrland_skog": 7, "norrland_fjell": 6, "norrland_nord_e": 5, "hoshiro_tabi": 7, "hoshiro_kumo": 5,
	"hoshiro_yama": 4, "hoshiro_kanna": 3, "hoshiro_aoi": 2, "kessin_540": 5, "kessin_tourer": 4, "kessin_x7": 3, "kessin_340c": 2, "solenne_midi": 4, "dunmore_bison": 2,
	"brennard_monarch": 1, "brennard_imp": 1, "kessin_e1": 2, "dunmore_talon": 1, "solenne_brise": 1, "solenne_famille": 4, "solenne_athis": 3, "solenne_eclair": 3,
	"solenne_fourgon": 2, "haneul_nari": 5, "haneul_baram": 3, "haneul_sanmaek": 4, "baiyan_dou": 3, "baiyan_xing": 3, "baiyan_shan": 1, "kessin_130h": 4, "hoshiro_kazoku": 3,
	"hoshiro_sazanami": 3, "hoshiro_ronin": 1, "brennard_braemar": 2, "brennard_hackney": 3, "brennard_moorland": 1, "norrland_trast": 1, "norrland_vind": 1, "dunmore_current": 1,
	"dunmore_marshal": 1, "tarvos_passero": 1, "tarvos_ponente": 2, "tarvos_rondo": 1, "moravik_los": 1, "kessin_wanderer": 1, "rourke_drover": 1, "arrizu_galerna": 2}
var world: OpenWorld
var net: RoadNet
var player: VehicleBody
var cars: Array[TrafficCar] = []
var density := 1.0
var goal := 20
var others: Array = []       ## más vehículos que esquivar (otros jugadores)
var racing := false          ## hay una carrera: los conductores se arriman y levantan el pie
var crashes := 0
var patrols := 0             ## coches de policía que debe haber entre el tráfico
var patrol_ids: Array = []
var rush := {}               ## hora punta en marcha: {e, dir, far, at: coche -> [salida, sentido]}
var _rng := RandomNumberGenerator.new()
var _specs := {}
var _bag: Array = []
static var _today: Array = []
var _tick := 0
var _spawn_t := 0.0
var _voices: Array = []
var _horn: AudioStreamPlayer3D
var _horn_t := 0.0
var me: Node3D               ## tú, a pie (nada si vas al volante)
var _obs: Array = []         ## vehículos en la decisión actual: [nodo, posición, avance (vector), velocidad, medio largo, medio ancho]


func setup(w: OpenWorld, p: VehicleBody, dens: float, seed_ := 0) -> void:
	world = w
	net = w.net
	player = p
	density = dens
	if seed_ != 0: _rng.seed = seed_
	else: _rng.randomize()
	for id in models():
		for i in FLEET[id]: _bag.append(id)
	p.collision_mask |= TrafficCar.LAYER
	apply_quality()
	Settings.changed.connect(apply_quality)
	for i in 3:
		var a := AudioStreamPlayer3D.new()
		a.stream = CarAudio.looped(CarAudio.D + ["i4_16v_2700_on.wav", "i4_diesel_1800_on.wav", "road.wav"][i])
		a.bus = "Efectos"
		a.unit_size = 6.0
		a.max_distance = 120.0
		a.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP
		add_child(a)
		_voices.append([a, null])
	_horn = AudioStreamPlayer3D.new()
	_horn.stream = load(CarAudio.D + "horn.wav")
	_horn.bus = "Efectos"
	_horn.unit_size = 14.0
	_horn.max_distance = 200.0
	add_child(_horn)


## Modelos que circulan. En el navegador hay que descargarlos: veinte distintos por sesión, no los cuarenta y nueve.
static func models() -> Array:
	if Packs.index.is_empty(): return FLEET.keys()
	if _today.is_empty():
		_today = FLEET.keys()
		_today.shuffle()
		_today.sort_custom(func(a: String, b: String) -> bool: return (FLEET[a] > 3) and FLEET[b] <= 3)      # los más corrientes están siempre
		_today = _today.slice(0, 20)
	return _today


func apply_quality() -> void:
	var n := 8 if Lite.on() else (14 if Settings.is_mobile() or Settings.is_web() else 24)
	goal = int(n * density)


# --- Hora punta ----------------------------------------------------------------------------------------------------------
## En un tramo de autovía, una fila continua por delante del jugador en su sentido y unos cuantos de frente
func rush_on(e: RoadNet.Edge, dir: int) -> void:
	for c in cars: c.queue_free()
	cars.clear()
	var far: float = 320.0 if Lite.on() else 410.0 if Settings.is_mobile() or Settings.is_web() else 500.0
	rush = {"e": e, "dir": dir, "far": far, "at": {}}
	_rush(true)


func rush_off() -> void: rush = {}


func _rush(first := false) -> void:
	var e: RoadNet.Edge = rush.e
	var at: Dictionary = rush.at
	var h := net.locate(player.global_position, 60.0)
	if h.is_empty() or h[0] != e: return
	var d: int = rush.dir
	var lead := {d: 46.0, -d: 90.0}      # hasta dónde llega la fila de cada sentido, desde el jugador
	for i in range(cars.size() - 1, -1, -1):
		var c := cars[i]
		if not at.has(c): continue
		var u: float = (at[c][0] + at[c][1] * c.s - h[1]) * d
		if u < -75.0 or (c.stuck > 20.0 and u < 0.0):
			at.erase(c)
			cars.remove_at(i)
			c.queue_free()
		elif c.driving: lead[at[c][1]] = maxf(lead[at[c][1]], u)
	for way: int in [d, -d]:
		while true:
			var u: float = lead[way] + (_rng.randf_range(32.0, 54.0) if way == d else _rng.randf_range(70.0, 120.0))
			if u > float(rush.far): break
			lead[way] = u
			var s: float = h[1] + u * d
			if s < e.ia + 20.0 or s > e.length - e.ib - 20.0: break
			if not first and u < 200.0: continue      # no aparece nadie delante de las narices
			var lane := _rng.randi() % e.lanes.size()      # por la izquierda se va más deprisa: así no se quedan dos en paralelo cortando el paso
			at[_put(e, way, lane, s, _rng.randf_range(0.72, 0.80) if lane == 0 else _rng.randf_range(0.54, 0.62))] = [s, way]


func _put(e: RoadNet.Edge, dir: int, lane: int, s: float, temper: float) -> TrafficCar:
	var sp := _spec(_bag[_rng.randi() % _bag.size()])
	var look := Look.of({})
	look.paint = _rng.randi() % CarVisual.PAINTS.size() if _rng.randf() < 0.35 else sp.default_paint
	var c := TrafficCar.new()
	c.setup(sp, look, net)
	_enter(c, e, dir, lane, s, temper)
	return c


func _enter(c: TrafficCar, e: RoadNet.Edge, dir: int, lane: int, s: float, temper: float) -> void:
	c.temper = temper
	c.tag = _tick % 12
	_tick += 5
	c.begin(e, dir, lane, s)
	add_child(c)
	c.global_transform = c.pose_at(0.0)
	c.reset_physics_interpolation()
	c.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	c.freeze = true
	c.set_near(c.global_position.distance_to(center()) < FAR)
	cars.append(c)


## Llena los alrededores de golpe (al empezar y al viajar)
func fill() -> void:
	for c in cars: c.queue_free()
	cars.clear()
	for i in goal * 6:
		if cars.size() >= goal: break
		_spawn(true)


func _spec(id: String) -> VehicleSpec:
	if not _specs.has(id): _specs[id] = VehicleSpec.load_id(id)
	return _specs[id]


func center() -> Vector3: return me.global_position if me else player.global_position


func _spawn(anywhere := false) -> void:
	var p := center()
	var a := _rng.randf() * TAU
	var r := _rng.randf_range(70.0 if anywhere else 170.0, 430.0)
	if not anywhere and player.speed > 15.0 and _rng.randf() < 0.65:      # en carretera, sobre todo por delante
		var f := player.linear_velocity.normalized()
		a = atan2(f.z, f.x) + _rng.randf_range(-0.6, 0.6)
		r = _rng.randf_range(300.0, 500.0)
	var h := net.locate(p + Vector3(cos(a) * r, 0, sin(a) * r), 60.0)
	if h.is_empty(): return
	var e: RoadNet.Edge = h[0]
	if e.quiet or e.lanes.is_empty(): return
	if e.type >= RoadNet.RURAL and _rng.randf() < 0.45: return      # menos coches fuera de la ciudad
	var lane := _rng.randi() % e.lanes.size()
	if e.type == RoadNet.HIGHWAY and _rng.randf() < 0.4: lane = 1
	var dir := 1 if _rng.randf() < 0.5 else -1
	var s: float = h[1]
	if s < e.ia + 14.0 or s > e.length - e.ib - 14.0: return
	var q := e.side(s, float(e.lanes[lane]) * dir)
	var d := q.distance_to(p)
	if d < 60.0: return
	if not anywhere and d < (330.0 if e.type >= RoadNet.HIGHWAY else 240.0):
		var cam := get_viewport().get_camera_3d()
		if cam and cam.is_position_in_frustum(q + Vector3.UP): return
	for c in cars: if c.global_position.distance_squared_to(q) < 484.0: return
	for o in others:      # ni encima de un rival ni delante de sus narices
		var to: Vector3 = q - o.global_position
		var v: Vector3 = o.linear_velocity
		if to.length() < (280.0 if v.dot(to) > 0.6 * v.length() * to.length() else 50.0): return
	var id: String = _bag[_rng.randi() % _bag.size()]
	var cop := patrols > 0 and not racing and goal > 0 and cars.filter(func(t: TrafficCar) -> bool: return t.patrol).size() < patrols
	if cop: id = patrol_ids[_rng.randi() % patrol_ids.size()]
	var c := TrafficCar.new()
	c.patrol = cop
	var sp := _spec(id)
	var look := Look.of({})
	look.paint = _rng.randi() % CarVisual.PAINTS.size() if _rng.randf() < 0.35 else sp.default_paint
	c.setup(sp, PoliceKit.look(_tick) if cop else look, net)
	_enter(c, e, dir, lane, s, _rng.randf_range(0.80, 1.06))
	if cop: patrol_made.emit(c)


func _physics_process(dt: float) -> void:
	_tick += 1
	var p := center()
	_spawn_t -= dt
	if _spawn_t < 0.0:
		_spawn_t = 0.22
		if not rush.is_empty(): _rush()
		elif cars.size() < goal: _spawn()
		_retire(p)
	_gather()
	for c in cars:
		if not c.driving:
			c.crashed += dt
			continue
		if (_tick + c.tag) % 12 == 0: _think(c, 12.0 * dt)
		c.polite -= dt
		if c.reply > 0.0:
			c.reply -= dt
			if c.reply <= 0.0: _honk(c, 0.6)
		if c._near: c.advance(dt)
		elif (_tick + c.tag) % 2 == 0: c.advance(dt * 2.0)
	_horn_t = maxf(0.0, _horn_t - dt)


func _process(dt: float) -> void:
	for c in cars: if c.driving or c.crashed < 40.0: c.dress(dt, world.night)
	_sound()


func _retire(p: Vector3) -> void:
	var cam := get_viewport().get_camera_3d()
	for i in range(cars.size() - 1, -1, -1):
		var c := cars[i]
		var d := c.global_position.distance_to(p)
		var seen := cam != null and cam.is_position_in_frustum(c.global_position + Vector3.UP)
		var out := d > KEEP or c.global_position.y < -40.0 or (c.ended and c.left() < 6.0)
		if not c.driving: out = out or (c.crashed > 12.0 and d > 90.0 and not seen) or (c.crashed > 45.0 and not seen)
		elif c.stuck > 25.0: out = out or not seen or d > 200.0
		if out:
			cars.remove_at(i)
			c.queue_free()
		elif c.driving: c.set_near(d < FAR)


func _gather() -> void:
	_obs.clear()
	for c in cars: _obs.append([c, c.global_position, c.forward(), c.v if c.driving else c.linear_velocity.length(), c.half_len, c.half_wid])
	for o in [player] + others:
		var vv: Vector3 = o.linear_velocity
		_obs.append([o, o.global_position, -o.global_basis.z, vv.length() * signf(vv.dot(-o.global_basis.z) + 0.01), 2.3, 0.95])
	if me:
		var mv: Vector3 = me.velocity if me is CharacterBody3D else Vector3.ZERO
		var md := Vector3(mv.x, 0, mv.z).normalized() if mv.length() > 0.3 else Vector3.FORWARD
		_obs.append([me, me.global_position + Vector3(mv.x, 0, mv.z) * 0.6, md, mv.length(), 0.45, 0.45])


## Decisión de un conductor: velocidad libre, coche de delante, semáforo y ceda el paso
func _think(c: TrafficCar, dt: float) -> void:
	if c.left() < 110.0 and not c.ended: c.extend(_rng)
	c.trim()
	while c.stops.size() > 0 and float(c.stops[0][0]) < c.s + c.half_len - 1.5: c.stops.pop_front()
	var want := maxf(2.0, c.limit_at(c.s + c.v * 0.6) * c.temper * (0.88 if world.wet > 0.4 else 1.0) * (1.0 - 0.38 * world.road_snow))
	c.shy_to = 0.0
	if racing and _race_near(c):      # se aparta y levanta el pie
		c.shy_to = 0.85
		want *= 0.6
	elif c.polite > 0.0:
		c.shy_to = 0.85
		want *= 0.72
	if c.ended: want = minf(want, sqrt(3.0 * maxf(0.2, c.left() - 6.0)))
	var a := 1.9 * (1.0 - pow(c.v / want, 4.0)) if c.v <= want else maxf(-4.0, (want - c.v) * 1.4)
	var f := _ahead(c)
	var gap: float = f[0]
	c.waiting = false
	if gap < 1e8:
		var lead: float = f[1]
		var need := 2.4 + maxf(0.0, c.v * 1.15 + c.v * (c.v - lead) / 4.8)
		a = minf(a, 1.9 * (1.0 - pow(need / maxf(gap, 0.3), 2.0)))
		if gap < 6.0: c.waiting = true
		if me and f[2] == me and gap < 9.0 and c.v < 1.5: _honk(c, 4.0)
		if f[2] == player and gap < 9.0 and c.v < 1.0 and absf(player.speed) < 1.0: _honk(c, 5.0)
	if c.stops.size() > 0:
		var st: Array = c.stops[0]
		var g := float(st[0]) - c.s - c.half_len
		if g < 70.0 and _must_stop(c, st, g):
			var need := 0.6 + maxf(0.0, c.v * 0.9 + c.v * c.v / 5.0)
			a = minf(a, 1.9 * (1.0 - pow(need / maxf(g, 0.25), 2.0)))
			if g < 4.0: c.waiting = true
	a = clampf(a, -8.5, 2.2)
	c.acc = a if c.v > 0.05 or a > 0.0 else 0.0
	c.braking = a < -0.7 or c.v < 0.3
	c.stuck = c.stuck + dt if c.v < 0.4 and not (c.stops.size() > 0 and int(c.stops[0][1]) == 0) else 0.0


## Un coche de la carrera se acerca de frente o por detrás a menos de cinco segundos
func _race_near(c: TrafficCar) -> bool:
	var p := c.global_position
	for o in [player] + others:
		var d: Vector3 = p - o.global_position
		var l := d.length()
		if l < 260.0 and l < 25.0 + 5.0 * ((o.linear_velocity as Vector3).dot(d / maxf(l, 0.1)) + c.v): return true
	return false


## Primer vehículo que ocupa el camino: [hueco, su velocidad en mi sentido, quién]
func _ahead(c: TrafficCar) -> Array:
	var look := 14.0 + c.v * 1.6 + c.v * c.v / 5.0
	var best := 1e9
	var bv := 0.0
	var who: Object = null
	var me := c.global_position
	for o in _obs:
		if o[0] == c: continue
		var op: Vector3 = o[1]
		var to := op - me
		if to.x * to.x + to.z * to.z > (look + 8.0) * (look + 8.0) or absf(to.y) > 6.0: continue
		if c.stuck > 6.0 and o[0] is TrafficCar and o[0].driving and o[0].stuck > 0.0 and o[0].get_instance_id() > c.get_instance_id(): continue      # desempate en un bloqueo mutuo
		var k := c._k
		while k < c.pts.size() - 1 and c.cum[k] < c.s + look:
			var pa := c.pts[k]
			var ab := c.pts[k + 1] - pa
			var l2 := ab.x * ab.x + ab.z * ab.z
			var t := ((op.x - pa.x) * ab.x + (op.z - pa.z) * ab.z) / maxf(l2, 0.01)
			if t >= -0.05 and t <= 1.05:
				var l := sqrt(l2)
				var side := absf((op.z - pa.z) * ab.x - (op.x - pa.x) * ab.z) / l
				var od: Vector3 = o[2]
				var along := (od.x * ab.x + od.z * ab.z) / l
				var wide := absf(along) * float(o[5]) + sqrt(maxf(0.0, 1.0 - along * along)) * float(o[4])      # cuánto invade según cómo esté cruzado
				if side < c.half_wid + wide + 0.25:
					var long := absf(along) * float(o[4]) + sqrt(maxf(0.0, 1.0 - along * along)) * float(o[5])
					var gap := c.cum[k] + t * l - c.s - c.half_len - long
					if gap > -c.half_len * 1.5 and gap < best:
						best = gap
						bv = float(o[3]) * along
						who = o[0]
					break
			k += 1
	return [best, bv, who]


func _must_stop(c: TrafficCar, st: Array, g: float) -> bool:
	if int(st[1]) == 0:
		var q := net.signal_state(st[2], st[3], world.clock)
		if q == 0: return true
		if q == 1: return g > c.v * c.v / 7.0
		if st[4] and g < 12.0 and c.stuck < 5.0: return _oncoming(c, net.nodes[st[2]])
		return false
	if g > 26.0: return false
	# glorieta: tienen preferencia los que ya circulan y llegan por la izquierda; de los que entran a la vez, el que va delante
	var ctr: Vector3 = net.nodes[st[2]]
	var mine := atan2(c.global_position.z - ctr.z, c.global_position.x - ctr.x)
	var rc := Vector2(c.global_position.x - ctr.x, c.global_position.z - ctr.z).length()
	for o in _obs:
		if o[0] == c: continue
		var d: Vector3 = o[1] - ctr
		var r := sqrt(d.x * d.x + d.z * d.z)
		if g < 16.0 and r < rc + 0.5 and r > 28.0 and r < 60.0 and o[0] is TrafficCar and o[0].driving and o[0].stops.size() > 0 and o[0].stops[0][2] == st[2] and absf(wrapf(atan2(d.z, d.x) - mine, -PI, PI)) < 0.3:
			if r < rc - 0.5 or o[0].get_instance_id() < c.get_instance_id(): return true
		if r > 31.0 or r < 12.0 or absf(d.y) > 6.0: continue
		var diff := wrapf(atan2(d.z, d.x) - mine, -PI, PI)
		if diff > -0.25 and diff < 0.35 + 0.075 * absf(float(o[3])): return true
	return false


## Alguien de frente al que habría que cortar el paso para girar a la izquierda
func _oncoming(c: TrafficCar, ctr: Vector3) -> bool:
	var f := c.forward()
	for o in _obs:
		var d: Vector3 = o[1] - ctr
		if o[0] == c or absf(d.x) + absf(d.z) > 55.0 or (o[2] as Vector3).dot(f) > -0.8 or absf(float(o[3])) < 1.5: continue
		var along := d.dot(f)
		if along > -6.0 and along < float(o[3]) * 3.6 + 6.0:
			if o[0] is TrafficCar and o[0].stops.size() > 0 and o[0].stops[0][4]: continue
			return true
	return false


## Le pitan a quien va delante en el mismo sentido: se echa a un lado un momento. Alguno contesta.
func hear(who: Node3D) -> int:
	var f := -who.global_basis.z
	var n := 0
	for c in cars:
		if not c.driving: continue
		var d := c.global_position - who.global_position
		if d.length_squared() > 2500.0 or d.dot(f) < 2.0 or c.forward().dot(f) < 0.6 or absf(d.dot(f.cross(Vector3.UP))) > 5.0: continue
		c.polite = 4.5
		if _rng.randf() < 0.25: c.reply = _rng.randf_range(0.5, 1.3)
		n += 1
	return n


func _honk(c: TrafficCar, wait: float) -> void:
	if _horn_t > 0.0: return
	_horn_t = wait
	_horn.global_position = c.global_position + Vector3.UP
	_horn.pitch_scale = 0.88 + float(c.get_instance_id() % 7) * 0.04
	_horn.play()


## Quien venga de frente y vea al jugador en su carril le avisa
func warn_player() -> void:
	if _horn_t > 0.0 or player.speed < 8.0: return
	for c in cars:
		if not c.driving: continue
		var d := player.global_position - c.global_position
		if d.length_squared() < 3600.0 and c.forward().dot(-player.global_basis.z) < -0.8:
			var f := c.forward()
			if d.dot(f) > 10.0 and absf(d.dot(f.cross(Vector3.UP))) < 1.7:
				_honk(c, 4.0)
				return


## Tres voces de motor que se reparten entre los coches más cercanos
func _sound() -> void:
	for v in _voices: if is_instance_valid(v[1]): v[0].global_position = v[1].global_position + Vector3(0, 0.6, 0)
	if _tick % 10 != 0: return
	var p := center()
	var l := cars.filter(func(c: TrafficCar) -> bool: return c.driving and c.global_position.distance_squared_to(p) < 6400.0)
	l.sort_custom(func(a: TrafficCar, b: TrafficCar) -> bool: return a.global_position.distance_squared_to(p) < b.global_position.distance_squared_to(p))
	for i in _voices.size():
		var a: AudioStreamPlayer3D = _voices[i][0]
		if i >= l.size():
			a.stop()
			_voices[i][1] = null
			continue
		var c: TrafficCar = l[i]
		if not is_instance_valid(_voices[i][1]) or _voices[i][1] != c:
			_voices[i][1] = c
			a.global_position = c.global_position + Vector3(0, 0.6, 0)
			a.play(_rng.randf() * 0.5)
		a.pitch_scale = clampf(0.45 + c.v / 26.0, 0.45, 1.7)
		a.volume_db = lerpf(-16.0, -5.0, clampf(c.v / 20.0, 0.0, 1.0))
