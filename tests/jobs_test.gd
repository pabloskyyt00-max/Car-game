extends Node
## Encargos: tanda | reparto | viaje mood=calma modo=suave|bruto | captura | traslado | lista
var g: Roam
var fails := 0
var o := {"i": "", "mood": "calma", "modo": "suave", "seg": "150", "coche": "hoshiro_ronin", "ed": "", "en": "0", "nivel": "0"}
var drv: Chauffeur
var info := {}
var goal: Callable
var cap := 1.0           ## parte del límite a la que conduce
var top := 0.0
var trail := []
var was_y := 0.0


class Driver extends Chauffeur:
	var g: Roam
	var to := Vector3.INF
	var cap := 99.0
	var ram: Car
	func _around() -> Array: return g.traffic.cars.filter(func(c: Node3D) -> bool: return c.global_position.distance_squared_to(car.global_position) < 40000.0)
	func _think() -> void:
		var p := car.global_position
		var v := maxf(car.speed, 0.0)
		if ram and p.distance_to(ram.global_position) < 60.0:
			mode = AIM
			_by = TRAIL
			_path = PackedVector3Array()
			_aim = ram.global_position + ram.linear_velocity * 0.35
			_want = ram.linear_velocity.length() + 6.0 + p.distance_to(ram.global_position) * 0.2
			_dodge(p, v)
			return
		if to == Vector3.INF:
			_want = 0.0
			_aim = p - car.global_basis.z * 10.0
			return
		var d := Vector2(to.x - p.x, to.z - p.z).length()
		if d < 34.0:
			mode = AIM
			_by = TRAIL
			_path = PackedVector3Array()
			_aim = to
			_want = clampf((d - 2.5) * 0.42, 0.0, 8.0) if d > 3.4 else 0.0
			return
		_by_road(to, v)
		if ram: _want = minf(_want, 70.0)
		else:
			_want = minf(_want, cap)
			_want = minf(_want, sqrt(9.0 + 5.0 * maxf(0.0, d - 25.0)))
		_dodge(p, v)


func ok(v: bool, t: String) -> void:
	print("  %s  %s" % ["bien" if v else "FALLO", t])
	if not v: fails += 1


func step(n: int) -> void: for i in n: await get_tree().physics_frame


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	for q in a: if "=" in q: o[q.get_slice("=", 0)] = q.get_slice("=", 1)
	SaveGame.set_block_signals(true)
	SaveGame.data = SaveGame._defaults()
	Settings.data.quality = 0
	match a[0]:
		"tanda": _batch()
		"reparto": await _parcel()
		"viaje": await _ride()
		"captura": await _hunt()
		"traslado": await _loan()
	print("RESULTADO ", "TODO CORRECTO" if fails == 0 else "%d FALLOS" % fails)
	get_tree().quit(1 if fails else 0)


func world(extra := {}) -> void:
	g = Roam.new()
	add_child(g)
	var cfg := Roam.default_roam()
	cfg.merge({"vehicle": o.coche, "trial": true, "uid": 0, "start": int(o.en), "seed": 7, "traffic": 0.6, "weather": 0, "hour": 12.0, "hour_speed": 0.0, "police": 0}, true)
	cfg.merge(extra, true)
	Jobs.state().rep = Jobs.STEP[int(o.nivel)]
	await g.build(cfg)
	g.jobs.ended.connect(func(q: Dictionary) -> void: info = q)
	if o.has("ver"): g.player.collided.connect(func(dv: float, _p: Vector3) -> void: if dv > 0.35: print("      golpe %.2f a %.0f km/h · %s · cerca %s · cuidado %.0f" % [dv, g.player.speed * 3.6, g.place, g.traffic.cars.map(func(c: Node3D) -> String: return "%.0f" % c.global_position.distance_to(g.player.global_position)).filter(func(x: String) -> bool: return float(x) < 8.0), g.jobs.care]))
	if g.player is Moto: (g.player as Moto).fell.connect(_fell)
	drv = Driver.new()
	drv.g = g
	drv.net = g.net
	drv.car = g.player
	drv.nerve = 0.0
	g.pilot = true
	g.pilot_input = [0.0, 0.0, 0.0]
	g.player.steer_assist = 0.6 if g.player is Moto else 0.0
	g.player.auto_gears = true


func _fell(k: String) -> void:
	var m := g.player as Moto
	print("      CAÍDA (%s) a %.0f km/h, tumbada %.0f°, pendiente %.0f %%" % [k, m.speed * 3.6, rad_to_deg(m.lean), m.global_basis.z.y * 100.0])
	for i in range(0, trail.size(), 10): print(trail[i])


## Conduce de verdad hasta que se cumpla algo o pase el tiempo; devuelve los segundos
func drive(until: Callable, secs: float, style := "suave") -> float:
	var t := 0.0
	drv.nerve = -16.0 if style == "suave" else (0.0 if style == "normal" else 4.0)
	var seen := 0.0
	while t < secs and not until.call():
		var to: Variant = g.jobs.target()
		drv.to = to if to != null else Vector3.INF
		var lim: float = g.goals.here[0].limit if g.goals.on_road else 14.0
		drv.cap = lim * (0.98 if style == "suave" else 1.3 if style == "normal" else 1.75 if style == "alegre" else 2.4)
		drv.ram = g.jobs.man.car if g.jobs.man and g.jobs.phase in [JobKeeper.FETCH, JobKeeper.HUNT] and g.jobs.man.state != Runaway.WAIT else null
		g.player.input.handbrake = 0.0
		var keep := g.player.input
		drv.tick(1.0 / 120.0)
		g.pilot_input = [keep.steer, keep.throttle, keep.brake]
		if style == "suave":      # pie de seda
			g.pilot_input[1] = minf(g.pilot_input[1], 0.75 if g.player.speed < 4.0 else 0.38)
			g.pilot_input[2] = minf(g.pilot_input[2], 0.32) if g.player.speed > 2.0 else g.pilot_input[2]
		top = maxf(top, g.player.speed * 3.6)
		await get_tree().physics_frame
		t += 1.0 / 120.0
		if o.has("ver") and g.player is Moto:
			var m := g.player as Moto
			var f := m.wheels[0]
			var r := m.wheels[2]
			var ty := 0.0
			for w in m.wheels:
				if not w.contact: continue
				var fw := (-m.global_basis.z).rotated(m.global_basis.y, -w.steer)
				fw = (fw - w.normal * fw.dot(w.normal)).normalized()
				ty += (w.point - m.global_position - m.global_basis * m.center_of_mass).cross(fw * w.fx + fw.cross(w.normal) * w.fy + w.normal * w.load_n).y
			var wy := m.angular_velocity.y
			trail.append("          par %.0f  acel %.1f  w %s  fy %s" % [ty, (wy - was_y) * 120.0, m.angular_velocity * m.global_basis, m.wheels.map(func(w: WheelState) -> int: return roundi(w.fy))])
			was_y = wy
			trail.append("        v %.1f lean %.0f° a %.0f° pide %.1f freno %.2f | del: ang %.2f cae %.2f lon %.2f carga %.0f fy %.0f fx %.0f agarre %.2f | tras: ang %.2f cae %.2f lon %.2f carga %.0f fy %.0f | giro %.2f manillar %.2f suelo %d/%d toca %s sitio %.1f %.1f" % [m.speed, rad_to_deg(m.lean), rad_to_deg(m.lean_to), m.lat_ask, m.input.brake, f.alpha / f.ap, f.camber, f.kappa / f.kp, f.load_n, f.fy, f.fx, f.grip, r.alpha / r.ap, r.camber, r.kappa / r.kp, r.load_n, r.fy, m.angular_velocity.y, f.steer, f.surface, r.surface, m.get_colliding_bodies().map(func(q: Node) -> String: return str(q.name)), m.global_position.x, m.global_position.z])
			while trail.size() > 220: trail.pop_front()
		if o.has("ver") and t - seen >= 4.0:
			seen = t
			print("   %3d s · fase %d · %3.0f km/h (quiere %3.0f, atasco %.0f) · a %4.0f m · cuidado %3.0f · reloj %.0f/%.0f%s" % [t, g.jobs.phase, g.player.speed * 3.6, drv._want * 3.6, drv._jam, g.player.global_position.distance_to(drv.to) if drv.to != Vector3.INF else 0.0, g.jobs.care, g.jobs.t, g.jobs.limit, "" if g.jobs.man == null else " · fugitivo a %.0f m, %.0f km/h, aguante %.2f, encierro %.1f, modo %d" % [g.jobs.man.dist, g.jobs.man.car.speed * 3.6, g.jobs.man.hp, g.jobs.man.box, g.jobs.man.mode]])
	return t


## Un encargo de ese tipo entre las próximas tandas
func find(kind: String, test := Callable()) -> Dictionary:
	for ed in range(int(o.ed) if o.ed != "" else 1000, 4000):
		for q in Jobs.list(g.net, ed): if q.kind == kind and (not test.is_valid() or test.call(q)): return q
	return {}


func put(q: Dictionary, back := 60.0) -> void:
	var e := g.net.edges[int(q.e)]
	await g.travel(g.net.behind(e, float(q.s), float(q.way), back))
	await step(30)


# ------------------------------------------------------------------------------------------------------------------------------
func _batch() -> void:
	var net := RoadNet.load_id("aldamar")
	var t0 := Time.get_ticks_msec()
	var n := 0
	var kms := []
	var bad := []
	var names := {}
	var near := 1e9
	var pays := {}
	for ed in 60:
		var l := Jobs.list(net, 500 + ed)
		if Jobs.list(net, int(Time.get_unix_time_from_system() / Jobs.PERIOD) + ed).size() != Jobs.PLAN.size(): ok(false, "la tanda de verdad %d sale entera" % ed)
		if l.size() != Jobs.PLAN.size(): bad.append("tanda corta")
		for q in l:
			n += 1
			names[q.name if q.kind == "carga" else q.kind] = true
			if q.kind != "captura":
				kms.append(q.km)
				if q.km < 0.5 or q.km > 9.0: bad.append("%s: %.1f km" % [q.name, q.km])
			for s in [q.from] + q.to:
				var h := net.locate(s.pos, 30.0)
				if h.is_empty() or h[0].type == RoadNet.HIGHWAY or absf(h[2]) > h[0].hw or net.shelter(s.pos) > 0.0: bad.append("sitio raro en %s" % s.at)
			for r in l: if r != q: near = minf(near, (r.from.pos as Vector3).distance_to(q.from.pos))
			pays[q.kind] = pays.get(q.kind, []) + [Jobs.pay(q, 0)]
	kms.sort()
	print("  %d encargos en %d ms · de %.1f a %.1f km, mediana %.1f · dos recogidas nunca a menos de %.0f m · %d cargas y tipos distintos" % [n, Time.get_ticks_msec() - t0, kms[0], kms[-1], kms[kms.size() / 2], near, names.size()])
	for k in pays:
		pays[k].sort()
		print("  %s: de %d a %d Cr, mediana %d (rango 0); mediana con rango máximo %d" % [Jobs.KIND[k], pays[k][0], pays[k][-1], pays[k][pays[k].size() / 2], pays[k][pays[k].size() / 2] * 1.48])
	ok(bad.is_empty(), "todos se pueden hacer %s" % [bad.slice(0, 6)])
	ok(near > 200.0, "las recogidas no se pisan")
	ok(var_to_str(Jobs.list(net, 77)) == var_to_str(Jobs.list(net, 77)), "la misma tanda sale igual siempre")
	ok(var_to_str(Jobs.list(net, 77)) != var_to_str(Jobs.list(net, 78)), "y cambia con la siguiente")
	var seen := {}
	for ed in 400: for q in Jobs.list(net, ed) if ed < 40 else []: if q.kind == "traslado": seen[q.car] = true
	ok(seen.size() > 15, "traslados con %d coches distintos en 40 tandas" % seen.size())


func _parcel() -> void:
	await world()
	var q := find("carga", func(x: Dictionary) -> bool: return x.cargo.name == o.get("carga", "Flores para el teatro").replace("_", " ") and x.km < 2.4)
	await put(q.from)
	g.jobs.offers = [q]
	g.jobs.ed = Jobs.edition()
	var m0 := Career.money()
	var asked := []
	g.job_wanted.connect(func(x: Dictionary) -> void: asked.append(x))
	var there := func() -> bool: return g.jobs._folk.any(func(f: Array) -> bool: return f[2] == q.from and f[1] != null)
	await drive(there, 6.0)
	ok(there.call(), "alguien espera en la acera con la caja")
	g.jobs.accept(q)
	ok(g.jobs.phase == JobKeeper.FETCH and g.dest != null and g.engaged() != "", "aceptado: te guía a la recogida")
	await drive(func() -> bool: return g.jobs.phase == JobKeeper.CARRY, 60.0)
	ok(g.jobs.phase == JobKeeper.CARRY, "se carga al pararte")
	if g.jobs.phase != JobKeeper.CARRY: return
	ok(g.player.mass > g.player.spec.mass + 10.0, "pesa: +%d kg" % roundi(g.player.mass - g.player.spec.mass))
	ok(g.jobs.limit > 20.0, "margen de %d s para %.1f km" % [g.jobs.limit, q.km])
	var t := await drive(func() -> bool: return not g.jobs.on(), g.jobs.limit * 2.0, o.modo)
	print("  %.0f s de %.0f · cuidado %.0f · punta %.0f km/h · %s" % [t, info.get("limit", 0.0), info.get("care", 0.0), top, info.get("why", "")])
	ok(info.get("ok", false), "entregado con %d estrellas: %d Cr y %d de propina" % [info.get("stars", 0), info.get("pay", 0), info.get("tip", 0)])
	ok(Career.money() - m0 >= int(info.get("pay", 0)) + int(info.get("tip", 0)) and int(info.get("pay", 0)) > 0, "cobrado")
	ok(absf(g.player.mass - g.player.spec.mass) < 0.1, "el coche vuelve a pesar lo suyo")
	ok(Jobs.taken(q) and g.jobs.list().is_empty(), "ese ya no se ofrece")
	# golpes
	info = {}
	var r := find("carga", func(x: Dictionary) -> bool: return x.cargo.name == "Caja de vajilla antigua")
	g.jobs.accept(r)
	g.jobs._load_up()
	g.player.collided.emit(1.5, Vector3.ZERO)
	g.player.collided.emit(1.2, Vector3.ZERO)      # el mismo golpe
	var c := g.jobs.care
	ok(c < 90.0 and c > 60.0, "un golpe de 1,5 m/s la deja al %d %%" % c)
	var rep0 := int(Jobs.state().rep)
	for i in 6:
		g.player.collided.emit(2.0, Vector3.ZERO)
		await step(220)
	await step(20)
	ok(not g.jobs.on() and not info.get("ok", true) and int(Jobs.state().rep) <= rep0, "a golpes se pierde: %s" % info.get("why", ""))
	g.jobs.accept(find("carga", func(x: Dictionary) -> bool: return x.ed > 1200))
	await g.travel(g.goals.start_pose(0))
	ok(not g.jobs.on() and g.jobs._folk.is_empty(), "al viajar se deja")


func _ride() -> void:
	await world()
	var q := find("viaje", func(x: Dictionary) -> bool: return x.mood == o.mood and x.km > 1.2 and x.km < 2.8)
	await put(q.from, 45.0)
	g.jobs.offers = [q]
	g.jobs.ed = Jobs.edition()
	var lines := []
	g.jobs.said.connect(func(w: String, t: String) -> void: lines.append(t))
	g.jobs.accept(q)
	var walked := [false]
	await drive(func() -> bool:
		if g.jobs._folk.size() and g.jobs._folk[0][0].walk != Vector3.INF: walked[0] = true
		return g.jobs.phase == JobKeeper.CARRY, 45.0)
	ok(walked[0], "se acerca andando al coche")
	ok(g.jobs.phase == JobKeeper.CARRY and g.jobs._folk.is_empty(), "y se sube")
	if g.jobs.phase != JobKeeper.CARRY: return
	var a := g.jobs.care
	var t := await drive(func() -> bool: return not g.jobs.on(), g.jobs.limit * 2.0, o.modo)
	print("  %s conduciendo %s: %.0f s de %.0f · contento de %.0f a %.0f · %d estrellas · %s · dijo %s" % [o.mood, o.modo, t, info.get("limit", 0.0), a, info.get("care", 0.0), info.get("stars", 0), info.get("why", ""), lines])
	if o.mood in ["calma", "mareo"]: ok(int(info.get("stars", 0)) >= 4 if o.modo == "suave" else int(info.get("stars", 0)) <= 3, "conducir así le %s" % ("gusta" if o.modo == "suave" else "disgusta"))
	else: ok(int(info.get("stars", 0)) <= 3 if o.modo == "suave" else int(info.get("stars", 0)) >= 3, "conducir así le %s" % ("aburre" if o.modo == "suave" else "gusta"))
	if info.get("ok", false):
		await step(240)
		ok(g.jobs._folk.size() > 0 and g.jobs._folk[-1][0].home.distance_to(g.player.global_position) > 1.8, "se baja y se va a la acera")


func _hunt() -> void:
	o.nivel = "1"
	await world()
	var q := find("captura", func(x: Dictionary) -> bool: return x.ed > int(o.get("ed", "0") if o.ed != "" else "1000"))
	await put(q.from, 230.0)
	g.jobs.offers = [q]
	g.jobs.ed = Jobs.edition()
	g.jobs.accept(q)
	await drive(func() -> bool: return g.jobs.man != null, 20.0, "bruto")
	ok(g.jobs.man != null and g.jobs.man.state == Runaway.WAIT, "el fugitivo está donde decían")
	await drive(func() -> bool: return g.jobs.phase == JobKeeper.HUNT, 40.0, "bruto")
	ok(g.jobs.phase == JobKeeper.HUNT, "huye al verte llegar")
	if o.modo == "suave":      # quieto: se escapa
		drv.ram = null
		var t0 := 0.0
		while g.jobs.on() and t0 < 90.0:
			g.pilot_input = [0.0, 0.0, 1.0]
			await get_tree().physics_frame
			t0 += 1.0 / 120.0
		ok(not info.get("ok", true), "si no lo sigues se escapa a los %.0f s: %s" % [t0, info.get("why", "")])
		return
	var far := [0.0]
	var t := await drive(func() -> bool:
		if g.jobs.man: far[0] = maxf(far[0], g.jobs.man.car.speed * 3.6)
		return not g.jobs.on(), float(o.seg), "bruto")
	if o.has("ver"): print("  golpes: %s" % str(Jobs.state().kinds))
	print("  %s · %.0f s · fugitivo %s a %.0f km/h de punta · %s" % [info.get("ok", "sigue huyendo"), t, g.jobs.man.car.spec.id if g.jobs.man else "", far[0], info.get("why", "")])
	ok(far[0] > 60.0, "corre")
	ok(info.get("ok", false), "detenido: %d Cr, %d estrellas" % [info.get("pay", 0), info.get("stars", 0)])


func _loan() -> void:
	var net := RoadNet.load_id("aldamar")
	var q := {}
	for ed in range(1000, 1200): for x in Jobs.list(net, ed): if q.is_empty() and x.kind == "traslado" and x.km < 3.0 and x.rank == 0: q = x
	await world({"vehicle": q.car, "look": Look.of(VehicleSpec.peek(q.car).default_paint), "job": q, "at": Jobs.pose(net, q.from)})
	ok(g.player.spec.id == q.car and g.jobs.phase == JobKeeper.CARRY and g.jobs.loan, "sales con el coche del cliente: %s" % q.name)
	ok(g.player.global_position.distance_to(q.from.pos) < 5.0, "desde donde se recoge")
	var got := []
	g.loan_ended.connect(func(x: Dictionary) -> void: got.append(x))
	var t := await drive(func() -> bool: return not g.jobs.on(), g.jobs.limit * 2.0)
	print("  %.0f s de %.0f · estado %.0f · %d estrellas" % [t, info.get("limit", 0.0), info.get("care", 0.0), info.get("stars", 0)])
	ok(info.get("ok", false) and got.size() == 1 and int(info.pay) > 0, "entregado y cobrado: %d Cr" % info.get("pay", 0))
