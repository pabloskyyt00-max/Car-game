extends Node
## Modo libre sin dibujar: prueba=trafico | rutas | retos  [ruta=0,3] [coche=id] [seg=60]
## «rutas» conduce de verdad con las físicas del jugador y un piloto sencillo; «trafico» deja circular y cuenta golpes y atascos.
var o := {"prueba": "trafico", "ruta": "0", "coche": "kessin_340c", "seg": "60", "ritmo": "0.80", "en": "0", "trafico": "1.0", "clima": "0"}
var bad := 0
var _stuck := 0.0
var _back := 0.0


func check(ok: bool, what: String) -> void:
	print(("  bien  " if ok else "  FALLO ") + what)
	if not ok: bad += 1


func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if "=" in a: o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	SaveGame.set_block_signals(true)
	SaveGame.data = SaveGame._defaults()
	Settings.set_quality(1)
	var g := Roam.new()
	add_child(g)
	var cfg := Roam.default_roam()
	cfg.merge({"vehicle": o.coche, "trial": true, "uid": 0, "start": int(o.en), "seed": 7, "traffic": float(o.trafico), "weather": int(o.clima), "hour": 12.0, "hour_speed": 0.0}, true)
	await g.build(cfg)
	set_meta("g", g)
	match o.prueba:
		"trafico": await _traffic(g)
		"rutas": await _routes(g)
		"retos": await _goals(g)
		"obras": await _works(g)
		"limite": await _limit(g)
	print("RESULTADO ", "TODO CORRECTO" if bad == 0 else "%d FALLOS" % bad)
	get_tree().quit(1 if bad else 0)


func _wait(s: float) -> void:
	for i in int(s * 120.0): await get_tree().physics_frame


func _traffic(g: Roam) -> void:
	g.player.freeze = true
	g.player.global_position.y += 40.0      # que no estorbe
	var t := g.traffic
	t.goal = 24
	t.fill()
	check(t.cars.size() >= 14, "al empezar hay %d coches" % t.cars.size())
	var spots := {}
	var told := {}
	var red := 0
	var hits := 0
	var stuck := 0.0
	var far := 0.0
	var seen := {}
	var vsum := 0.0
	var vn := 0
	var secs := float(o.seg)
	var worst := 0.0
	var low := 0.0
	for i in int(secs * 120.0):
		await get_tree().physics_frame
		if i % 30 != 0: continue
		for c in t.cars:
			seen[c.get_instance_id()] = true
			if not c.driving:
				hits += 1
				continue
			vsum += c.v
			vn += 1
			worst = maxf(worst, c.stuck)
			if c.stuck > 12.0:
				stuck += 0.25
				if not told.has(c.get_instance_id()):
					told[c.get_instance_id()] = true
					var h2 := t._ahead(c)
					print("     parado en %s (%s) señal %s · hueco %.1f con %s v %.1f stuck %.0f · vel. libre %.1f · quedan %.0f m" % [c.global_position.round(), g.net.place_name(c.global_position), c.stops[0].slice(0, 5) if c.stops.size() else [], h2[0], (h2[2].global_position.round() if h2[2] else null), h2[1], (h2[2].stuck if h2[2] is TrafficCar else -1.0), c.limit_at(c.s), c.left()])
			var h := g.net.locate(c.global_position, 30.0)
			if not h.is_empty() and h[0].i >= 0: low = maxf(low, absf(RoadNet.level(h[0], c.global_position).y - c.global_position.y) if h[0].type <= 2 else 0.0)
		for a in t.cars.size():
			for b in range(a + 1, t.cars.size()):
				var p: TrafficCar = t.cars[a]
				var q: TrafficCar = t.cars[b]
				if p.driving and q.driving and p.global_position.distance_to(q.global_position) < 6.0 and _overlap(p, q):
					far += 0.25
					if spots.size() < 8: spots["%d,%d" % [p.global_position.x, p.global_position.z]] = "%.0f°" % rad_to_deg(p.forward().angle_to(q.forward()))
	print("  %d coches distintos · media %.1f km/h · peor espera %.0f s · solapes %.2f s · parados > 12 s: %.1f s · altura %.2f m" % [seen.size(), 3.6 * vsum / maxf(1, vn), worst, far, stuck, low], " ", spots)
	check(hits == 0, "ningún golpe entre ellos (%d)" % hits)
	check(far < secs * 0.02, "no se atraviesan (%.2f s de solape)" % far)
	check(vsum / maxf(1, vn) > 5.0, "circulan")
	check(stuck < secs * 0.5, "sin atascos (%.1f s)" % stuck)


func _overlap(a: TrafficCar, b: TrafficCar) -> bool:
	for k in 2:      # ejes separadores en planta
		for ax: Vector3 in [(a if k == 0 else b).global_basis.x, (a if k == 0 else b).global_basis.z]:
			var ra := absf(ax.dot(a.global_basis.x)) * a.half_wid + absf(ax.dot(a.global_basis.z)) * a.half_len
			var rb := absf(ax.dot(b.global_basis.x)) * b.half_wid + absf(ax.dot(b.global_basis.z)) * b.half_len
			if absf(ax.dot(a.global_position - b.global_position)) > ra + rb - 0.15: return false
	return true


## Cruza cada túnel y cada puente en los dos sentidos: sin golpes, por su sitio, a cubierto donde toca y con el cartel del lugar
func _works(g: Roam) -> void:
	g.set_physics_process(false)      # conduce la prueba, no el teclado
	for q in g.net.meta.spans:
		var e := g.net.edges[int(q.edge)]
		for dir in [1, -1]:
			var pts := PackedVector3Array()
			var a := maxf(e.ia + 5.0, q.s0 - 140.0)
			var b := minf(e.length - e.ib - 5.0, q.s1 + 140.0)
			var s := a
			while s < b:
				pts.append(e.point(s))
				s += 5.0
			if dir < 0: pts.reverse()
			var x := (pts[1] - pts[0]).normalized()
			var lane := 4.8 if e.type == RoadNet.HIGHWAY else 1.7
			await g.travel(Transform3D(Basis.looking_at(x, Vector3.UP), pts[0] + x.cross(Vector3.UP) * lane + Vector3.UP * 0.4))
			var prof := _profile(pts, g.player.spec, float(o.ritmo))
			var hits := [0]
			var f := func(_dv: float, _p: Vector3) -> void: hits[0] += 1
			g.player.collided.connect(f)
			var k := 0
			var t := 0.0
			var top := 0.0
			var roof := 0.0
			var out := 0.0
			var wet := 1.0
			var names := {}
			var sink := 0.0
			while k < pts.size() - 6 and t < 60.0:
				await get_tree().physics_frame
				t += 1.0 / 120.0
				while k < pts.size() - 2 and pts[k + 1].distance_squared_to(g.player.global_position) < pts[k].distance_squared_to(g.player.global_position): k += 1
				g.goals.on_road = true
				g.goals.here = [e, 0.0]
				_drive(g, pts, prof, k)
				top = maxf(top, g.player.speed)
				roof = maxf(roof, g.atmo.shelter)
				if absf(e.point(clampf(a + k * 5.0 if dir > 0 else b - k * 5.0, 0.0, e.length)).y - g.player.global_position.y) > 1.6: sink += 1.0 / 120.0
				if g.atmo.shelter > 0.9: wet = minf(wet, g.player.wetness)
				var h := g.net.locate(g.player.global_position, 20.0)
				if not h.is_empty() and h[0] == e and h[1] > q.s0 + 2.0 and h[1] < q.s1 - 2.0: names[g.net.place_name(g.player.global_position)] = true
				if g.player.on_track_wheels < 3: out += 1.0 / 120.0
			g.player.collided.disconnect(f)
			g.player.input.throttle = 0.0
			var ok: bool = k >= pts.size() - 6 and hits[0] == 0 and out < 0.2 and sink < 0.1 and names.keys() == [q.name] and (roof > 0.95 if q.kind == "tunnel" else roof == 0.0)
			check(ok, "%s sentido %d: %.0f km/h, golpes %d, fuera %.1f s, a cubierto %.2f, agua en el suelo %.2f, cartel %s" % [q.name, dir, top * 3.6, hits[0], out, roof, wet, names.keys()])
	await _wait(0.5)
	check(g.atmo.shelter == 0.0, "al salir vuelve el cielo")


## Piloto de prueba: persigue un punto por delante y frena según la velocidad calculada para el recorrido
func _routes(g: Roam) -> void:
	for x in String(o.ruta).split(","):
		var i := int(x)
		var name_: String = g.net.meta.routes[i].name
		await g.travel(g.goals.start_pose(i))
		g.goals.start_route(i)
		var pts := g.goals.trace_of(i)
		var prof := _profile(pts, g.player.spec, float(o.ritmo))
		var par := g.goals.par_of(i)
		var t := 0.0
		var off := 0.0
		var done := false
		var top := 0.0
		var hits := [0]
		var where := []
		var f := func(dv: float, p_: Vector3) -> void:
			hits[0] += 1
			if where.size() < 6: where.append("%.1f m/s en %d,%d a %.0f km/h (%.1f,%.1f,%.1f)" % [dv, g.player.global_position.x, g.player.global_position.z, g.player.speed * 3.6, p_.x, p_.y, p_.z])
		g.player.collided.connect(f)
		var result := []
		var f2 := func(m: String, k: String) -> void: result.append(m)
		g.goals.message.connect(f2)
		g.set_physics_process(false)
		while t < par * 2.2 + 10.0:
			await get_tree().physics_frame
			t += 1.0 / 120.0
			g.world.update(g.player.global_position + g.player.linear_velocity)
			if g.goals.route.is_empty():
				done = true
				break
			if g.goals.route.state == 2: _drive(g, pts, prof, int(g.goals.route.k))
			if not g.goals.on_road: off += 1.0 / 120.0
			top = maxf(top, g.player.speed)
		g.player.collided.disconnect(f)
		g.goals.message.disconnect(f2)
		var got := Goals.best("route", name_)
		print("  %-20s %5.0f m · ref %.1f s · real %.1f s (x%.2f) · punta %.0f km/h · fuera %.1f s · golpes %d · %s" % [name_, _len(pts), par, got, got / maxf(par, 0.1), top * 3.6, off, hits[0], result[-1] if result.size() else ""])
		if where.size() > 0: print("     golpes: ", where)
		check(done and got > 0.0, "la ruta %s se puede completar" % name_)
		g.set_physics_process(true)


func _len(p: PackedVector3Array) -> float:
	var s := 0.0
	for i in p.size() - 1: s += p[i].distance_to(p[i + 1])
	return s


func _profile(p: PackedVector3Array, sp: VehicleSpec, k: float) -> PackedFloat32Array:
	var v := PackedFloat32Array()
	v.resize(p.size())
	var mu := sp.mu_lat * (sp.grip_front + sp.grip_rear) * 0.5 * k * k
	for i in p.size():
		var a := p[maxi(i - 2, 0)]
		var c := p[mini(i + 2, p.size() - 1)]
		var u := Vector2(p[i].x - a.x, p[i].z - a.z)
		var w := Vector2(c.x - p[i].x, c.z - p[i].z)
		var q := absf(u.angle_to(w)) / maxf(1.0, (u.length() + w.length()) * 0.5)
		v[i] = minf(70.0, sqrt(mu * 9.81 / maxf(q, 1e-4)))
	for i in range(p.size() - 2, -1, -1): v[i] = minf(v[i], sqrt(v[i + 1] * v[i + 1] + 2.0 * 6.0 * k * p[i].distance_to(p[i + 1])))
	return v


func _drive(g: Roam, p: PackedVector3Array, v: PackedFloat32Array, k: int) -> void:
	var c := g.player
	_stuck = _stuck + 1.0 / 120.0 if absf(c.speed) < 1.0 else maxf(0.0, _stuck - 1.0 / 240.0)
	if _stuck > 1.5:
		_stuck = 0.0
		_back = 1.6
	if _back > 0.0:
		_back -= 1.0 / 120.0
		c.input.throttle = 0.0
		c.input.brake = 1.0
		c.input.steer = 0.0
		return
	var want := 4.5 + c.speed * 0.26
	var d := 0.0
	var j := k
	while j < p.size() - 1 and d < want:
		d += p[j].distance_to(p[j + 1])
		j += 1
	var dir := (p[mini(j + 1, p.size() - 1)] - p[maxi(j - 1, 0)]).normalized()
	var goal := p[j] + dir.cross(Vector3.UP) * (4.8 if g.goals.on_road and g.goals.here[0].type == RoadNet.HIGHWAY else 1.7)
	var l := c.global_transform.affine_inverse() * goal
	var a := atan2(l.x, -l.z)
	c.steer_assist = 0.0
	c.input.analog_steer = true
	var ld := maxf(3.0, l.length())
	var need := atan(2.0 * absf(c.spec.front_z - c.spec.rear_z) * sin(a) / ld)
	c.input.steer = clampf(need / c.spec.steer_lock * 1.1, -1.0, 1.0)
	var tv := v[mini(k + 1 + int(c.speed * 0.06), v.size() - 1)]
	c.input.throttle = clampf((tv - c.speed) * 0.5, 0.0, 1.0)
	c.input.brake = clampf((c.speed - tv) * 0.35, 0.0, 1.0)


func _goals(g: Roam) -> void:
	var gl := g.goals
	var m0 := Career.money()
	# radar: pasar lanzado
	for q in [[0, 60.0, 2], [8, 89.0, 3]]:
		var r: Dictionary = g.net.meta.radars[q[0]]
		var e: RoadNet.Edge = g.net.edges[int(r.edge)]
		var s := float(r.f) * e.length - 70.0
		await g.travel(Transform3D(Basis.looking_at(e.dir(s)), e.side(s, float(e.lanes[0]) if e.lanes.size() else 0.0)))
		g.traffic.goal = 0
		for c in g.traffic.cars: c.queue_free()
		g.traffic.cars.clear()
		g.player.place(g.player.global_transform, q[1])
		await _wait(2.2)
		check(Goals.medal("radar", r.name) == q[2], "radar %s: %s, medalla %d" % [r.name, Goals.show_value("radar", Goals.best("radar", r.name)), Goals.medal("radar", r.name)])
	check(Career.money() - m0 >= 400 + 900 + 3300, "se cobran las medallas (%d)" % (Career.money() - m0))
	# carteles
	for i in g.net.meta.boards.size():
		var b: Array = g.net.meta.boards[i]
		g.player.global_position = Vector3(b[0], b[1] + 0.3, b[2])
		g.player.freeze = true
		await _wait(0.12)
	check(gl.boards_left() == 0, "carteles rotos %d" % Goals.state().boards.size())
	g.player.freeze = false
	# tramo de velocidad media: 40 m/s simulados moviendo el coche por la carretera
	var z: Dictionary = g.net.meta.zones[4]
	var ez: RoadNet.Edge = g.net.edges[int(z.edge)]
	var sz := float(z.f0) * ez.length - 20.0
	g.player.freeze = true
	while sz < float(z.f1) * ez.length + 15.0:
		sz += 40.0 / 120.0
		g.player.global_position = ez.point(sz)
		await get_tree().physics_frame
	check(absf(Goals.best("zone", z.name) - 144.0) < 4.0 and Goals.medal("zone", z.name) == 3, "velocidad media %s" % Goals.show_value("zone", Goals.best("zone", z.name)))
	# derrape en la plataforma: trompos con el freno de mano
	g.player.freeze = false
	await g.travel(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-480, 24.0, 240)))
	g.set_physics_process(false)
	g.player.esc_on = false
	g.player.tc_level = 0.0
	g.player.place(g.player.global_transform, 22.0)
	for i in 8 * 120:
		await get_tree().physics_frame
		g.player.input.throttle = 1.0
		g.player.input.steer = 1.0
		g.player.input.handbrake = 1.0 if i < 90 else 0.0
	g.player.input.throttle = 0.0
	g.player.input.brake = 1.0
	await _wait(6.0)
	check(Goals.best("drift", g.net.meta.drifts[3].name) > 200.0, "derrape: %s" % Goals.show_value("drift", Goals.best("drift", g.net.meta.drifts[3].name)))
	# carreteras descubiertas y recolocación
	check(gl.road_share() > 0.02, "carreteras %.1f %%" % (gl.road_share() * 100.0))
	g.set_physics_process(true)
	g.player.global_position = Vector3(300, 40, 100)
	g.player.linear_velocity = Vector3.ZERO
	g._on_reset()
	await _wait(1.0)
	check(gl.on_road, "R devuelve a la carretera: %s" % g.net.place_name(g.player.global_position))
	# navegador
	g.set_dest(Vector3(945, 111, -1655))
	await _wait(2.0)
	for i in 30: await get_tree().process_frame
	check(g.gps.size() > 50 and g.gps_left > 1000.0, "el navegador marca %.1f km" % (g.gps_left / 1000.0))
	# un golpe al tráfico lo convierte en cuerpo suelto
	g.set_dest(null)
	await g.travel(Transform3D(Basis.looking_at(g.net.edges[208].dir(900.0)), g.net.edges[208].side(900.0, 3.1)))
	g.traffic.cars.clear()
	g.traffic.goal = 0
	var c := TrafficCar.new()
	c.setup(VehicleSpec.load_id("solenne_pico"), Look.of({}), g.net)
	c.begin(g.net.edges[208], 1, 0, 930.0)
	g.traffic.add_child(c)
	c.global_transform = c.pose_at(0.0)
	c.v = 10.0
	c.set_near(true)
	g.traffic.cars.append(c)
	g.player.place(g.player.global_transform, 32.0)
	for i in 4:
		await _wait(0.75)
		print("     tú %.0f km/h en %s · el otro %.0f km/h en %s · separación %.1f m" % [g.player.speed * 3.6, g.player.global_position.round(), c.linear_velocity.length() * 3.6, c.global_position.round(), g.player.global_position.distance_to(c.global_position)])
	check(not c.driving and c.by_player and c.global_position.y > 10.0, "alcance por detrás: el otro sale a %.0f km/h, tú a %.0f" % [c.linear_velocity.length() * 3.6, g.player.speed * 3.6])
	check(float(g.player.damage.aero) > 0.0, "tu coche se daña (%.0f %%)" % (float(g.player.damage.aero) * 100.0))


# --- Tráfico al límite -----------------------------------------------------------------------------------------------------
## Un piloto que busca hueco entre el tráfico. punta=km/h a los que va; cerca=metros que se arrima al otro carril; tramo=0..2 o todos
func _limit(g: Roam) -> void:
	const LANE := [3.1, 6.8]
	var lean := float(o.get("cerca", "0.2"))      # metros que se arrima al carril de al lado
	var top := float(o.get("punta", "140")) / 3.6
	var said := []
	g.goals.message.connect(func(m: String, _k: String) -> void: said.append(m))
	var n: int = g.net.meta.routes.size()
	for k in LimitRun.PLACES.size():
		if o.has("tramo") and int(o.tramo) != k: continue
		await g.travel(g.goals.start_pose(n + k))
		g.goals.start_route(n + k)
		var l: LimitRun = g.goals.route.limit
		var shape := 1e9
		for a in g.traffic.cars: for b in g.traffic.cars: if a != b and a.forward().dot(b.forward()) > 0.0: shape = minf(shape, a.global_position.distance_to(b.global_position))
		check(g.traffic.cars.size() >= 8 and shape > 15.0, "sale con tráfico delante: %d coches, el hueco menor %.0f m" % [g.traffic.cars.size(), shape])
		var t := 0.0
		g.set_physics_process(false)      # el volante lo lleva la prueba
		var goes := 6.8
		var aim := [6.8]
		var tell := func(dv: float, _q: Vector3) -> void:
			var c := g.player
			var h := g.net.locate(c.global_position, 40.0)
			if h.is_empty() or not o.has("detalle"): return
			var near := g.traffic.cars.filter(func(q: TrafficCar) -> bool: return q.global_position.distance_to(c.global_position) < 9.0).map(func(q: TrafficCar) -> String: return "%.1f m delante, a %.1f del eje, %.0f km/h%s" % [(q.global_position - c.global_position).dot(h[0].dir(h[1]) * l.dir), float(g.net.locate(q.global_position, 30.0)[2]) * l.dir, q.v * 3.6, "" if q.driving else " suelto"])
			print("       golpe de %.1f en el metro %.0f: voy a %.1f del eje (quería %.1f → %.1f), %.0f km/h · %s" % [dv, l.done, float(h[2]) * l.dir, aim[0], goes, c.speed * 3.6, near])
		g.player.collided.connect(tell)
		var few := 99
		var many := 0
		while t < 200.0 and not g.goals.route.is_empty():
			await get_tree().physics_frame
			t += 1.0 / 120.0
			g.world.update(g.player.global_position + g.player.linear_velocity)
			if g.goals.route.is_empty() or g.goals.route.state == 1: continue
			if l.done < l.length - 600.0:
				few = mini(few, g.traffic.cars.size())
				many = maxi(many, g.traffic.cars.size())
			var c := g.player
			var h := g.net.locate(c.global_position, 40.0)
			if h.is_empty(): continue
			# dos carriles, arrimado al otro: se queda en el que tenga más hueco y frena si no puede cambiarse
			var way: Vector3 = h[0].dir(h[1]) * l.dir
			var free := [400.0, 400.0]
			var lead := [99.0, 99.0]
			var shut := [false, false]
			for q in g.traffic.cars:
				if q.forward().dot(way) < 0.0: continue
				var hq := g.net.locate(q.global_position, 30.0)
				if hq.is_empty() or hq[0] != h[0]: continue
				var z := (q.global_position - c.global_position).dot(way)
				for k2 in 2:
					if absf(float(hq[2]) * l.dir - LANE[k2]) > 1.9: continue
					if z > -7.5 and z < 9.0 + maxf(0.0, c.speed - q.v) * 1.1: shut[k2] = true
					if z > 0.0 and z < free[k2]:
						free[k2] = z
						lead[k2] = q.v
			var mine := 0 if absf(float(aim[0]) - LANE[0]) < absf(float(aim[0]) - LANE[1]) else 1
			if free[1 - mine] > free[mine] + 15.0 and not shut[1 - mine]: mine = 1 - mine
			goes = LANE[mine] + lean * (1.0 if mine == 0 else -1.0)
			var v: float = minf(top, lead[mine] + sqrt(2.0 * 5.0 * maxf(0.0, free[mine] - 11.0 - c.speed * 0.15)))
			aim[0] = move_toward(float(aim[0]), goes, 3.6 / 120.0)
			var ahead: Vector3 = h[0].side(clampf(h[1] + l.dir * (12.0 + c.speed * 0.45), 0.0, h[0].length), float(aim[0]) * l.dir)
			var loc := c.to_local(ahead)
			c.steer_assist = 0.0
			c.input.analog_steer = true
			c.input.steer = clampf(atan(2.0 * absf(c.spec.front_z - c.spec.rear_z) * sin(atan2(loc.x, -loc.z)) / maxf(3.0, loc.length())) / c.spec.steer_lock * 1.1, -1.0, 1.0)
			c.input.throttle = clampf((v - c.speed) * 0.5, 0.0, 1.0)
			c.input.brake = clampf((c.speed - v) * 0.3, 0.0, 1.0)
		print("     %-26s %.0f s · %.0f m · %d puntos · adelantados %d, cerca %d · mejor ×%.1f · golpes %d · tráfico %d–%d · %s" % [l.place.name, l.t, l.done, l.pts, l.passed, l.close, l.best, l.hits, few, many, said.back()])
		g.player.collided.disconnect(tell)
		g.set_physics_process(true)
		check(l.over == "fin", "el tramo se completa")
		check(int(Goals.best("limit", l.place.name)) == int(l.pts) or l.pts == 0.0, "la marca queda guardada")
		check(g.traffic.rush.is_empty() and not g.player.collided.is_connected(l._hit), "al acabar vuelve el tráfico normal")
