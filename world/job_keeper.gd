class_name JobKeeper
extends Node3D
## Lleva los encargos en el mundo: la tanda de ahora, los círculos donde se recogen, el que tienes en marcha, cómo va la carga o el viajero,
## y lo que se cobra al entregar.
signal message(text: String, kind: String)
signal said(who: String, text: String)
signal asked(o: Dictionary)          ## te has parado donde se recoge uno: el menú enseña su ficha
signal ended(info: Dictionary)       ## entregado o perdido
enum { NONE, FETCH, CARRY, HUNT }
const COL := Color(0.10, 0.90, 0.62)
const PERSON := 3                    ## marca de la gente de los encargos
const BAGS := 4
var roam: Roam
var offers: Array = []
var ed := -1
var phase := NONE
var job := {}
var k := 0                    ## parada por la que vas
var t := 0.0                  ## tiempo desde que se cargó
var limit := 0.0
var care := 100.0             ## estado de la carga, o lo contento que va el viajero
var hold := 0.0
var loan := false             ## el coche es del cliente
var man: Runaway
var _rings := {}
var _goal: MeshInstance3D
var _beam: MeshInstance3D
var _folk: Array = []         ## [persona, caja, sitio]
var _acc := 0.0
var _tell := 0.0
var _air := 0.0
var _near := {}
var _asked := ""
var _legs: Array = []
var _dent := 0.0              ## lo que ya ha costado el choque de ahora
var _dent_t := -9.0
var _late := false
var _boxes: BoxMesh


func setup(r: Roam) -> void:
	roam = r
	r.player.collided.connect(_bump)
	_goal = Goals.ring_mesh(COL, 6.0, 3.0)
	_beam = Goals.ring_mesh(COL, 0.7, 60.0)
	(_beam.mesh.material as StandardMaterial3D).albedo_color.a = 0.35
	for q in [_goal, _beam]:
		q.visible = false
		add_child(q)
	refresh()
	if r.cfg.has("job"):
		job = r.cfg.job
		loan = true
		_load_up()


func on() -> bool: return phase != NONE


func refresh() -> void:
	ed = Jobs.edition()
	offers = Jobs.list(roam.net, ed)
	for q in _rings.values(): q.queue_free()
	_rings.clear()
	for f in _folk.duplicate(): if phase != FETCH or f[2] != job.from: _forget(f)


func open() -> Array: return offers.filter(func(o: Dictionary) -> bool: return Jobs.cannot(o, roam.player.spec) == "")


## Para los mapas
func list() -> Array:
	return [] if on() else offers.filter(func(o: Dictionary) -> bool: return not Jobs.taken(o)).map(func(o: Dictionary) -> Dictionary:
		return {"kind": "job", "name": o.name, "pos": o.from.pos, "o": o})


## Adónde hay que ir ahora
func target() -> Variant:
	match phase:
		FETCH: return job.from.pos
		CARRY: return job.to[k].pos
		HUNT: return man.car.global_position if man else null
	return null


# --- Aceptar, cargar, entregar ----------------------------------------------------------------------------------------------
func accept(o: Dictionary) -> void:
	if on(): return
	job = o
	loan = false
	k = 0
	hold = 0.0
	_late = false
	phase = FETCH
	Jobs.take(o)
	for q in _rings.values(): q.visible = false
	roam.goals.quiet = true
	roam.set_dest(o.from.pos)
	message.emit({"carga": "Ve a recoger la carga", "viaje": Loc.f("%s te espera", o.who), "captura": "Ve a donde lo han visto"}.get(o.kind, "En marcha"), "go")


func _load_up() -> void:
	k = 0
	t = 0.0
	hold = 0.0
	_late = false
	_dent = 0.0
	_dent_t = -9.0
	_tell = 5.0
	phase = CARRY
	care = float(Jobs.MOOD[job.mood].start) if job.kind == "viaje" else 100.0
	_legs = Jobs.legs(roam.net, job)
	limit = 0.0
	var m: float = {"carga": job.cargo.k if job.kind == "carga" else 0.0, "viaje": Jobs.MOOD[job.mood].k if job.kind == "viaje" else 0.0, "traslado": 2.4}[job.kind]
	for l in _legs: limit += RoadNet.par(l, roam.player.spec) * m + 9.0
	limit = maxf(limit, Jobs.legal(roam.net, job) * (0.80 if m < 1.8 else 1.05 if m < 2.3 else 1.25) + 9.0 * _legs.size())      # sin prisas, da tiempo respetando los límites
	limit = roundf(limit + 6.0)
	roam.player.mass = roam.player.spec.mass + (float(job.cargo.kg) if job.kind == "carga" else 75.0 if job.kind == "viaje" else 0.0)      # lo que pesa se nota al frenar
	roam.goals.quiet = true
	roam.set_dest(job.to[0].pos)


func _drop_off() -> void:
	var at: Dictionary = job.to[k]
	k += 1
	if k < job.to.size():
		message.emit(Loc.f("Entrega %d de %d", [k, job.to.size()]), "go")
		roam.goals._prize_snd.play()
		if job.kind == "carga": roam.player.mass = roam.player.spec.mass + float(job.cargo.kg) * (1.0 - float(k) / job.to.size())
		roam.set_dest(job.to[k].pos)
		hold = 0.0
		return
	if job.kind == "viaje": _get_out(at)
	_win()


func stars() -> int:
	if job.kind == "captura": return clampi(5 - int(t / 45.0), 2, 5)
	var time := clampf((limit - t) / limit * 2.2 + 0.25, 0.0, 1.0) if t < limit else 0.0
	var v := care / 100.0 * (1.0 if job.kind == "viaje" else 0.68) + (0.0 if job.kind == "viaje" else 0.32 * time)
	if job.kind == "viaje" and t > limit: v -= 0.35
	return clampi(1 + roundi(v * 4.5 - 0.3), 1, 5)


func _win() -> void:
	var n := stars()
	var base := Jobs.pay(job)
	var got := float(base)
	if job.kind != "captura":
		if job.kind != "viaje": got *= 0.35 + 0.65 * care / 100.0
		if t > limit: got *= maxf(0.4, 1.0 - (t - limit) / limit)
	var tip := roundi(base * float([0, 0.0, 0.0, 0.10, 0.25, 0.50][n]) / 10.0) * 10
	var pay := roundi(got / 10.0) * 10
	var s := Jobs.state()
	var had := Jobs.rank()
	s.done = int(s.done) + 1
	s.rep = int(s.rep) + n + int(job.rank)
	s.paid = int(s.paid) + pay + tip
	if n == 5: s.five = int(s.five) + 1
	s.kinds[job.kind] = int(s.kinds.get(job.kind, 0)) + 1
	var info := {"ok": true, "job": job, "stars": n, "pay": pay, "tip": tip, "base": base, "t": t, "limit": limit, "care": care, "rank": Jobs.rank(), "up": Jobs.rank() > had, "why": ""}
	message.emit(Loc.f("%s  %s", [{"carga": "¡Entregado!", "viaje": "¡Hemos llegado!", "traslado": "Coche entregado", "captura": "¡Detenido!"}[job.kind], "★".repeat(n) + "☆".repeat(5 - n)]), "record")
	roam.goals._pay(Loc.f("%s: %s", [Jobs.KIND[job.kind], job.name]), pay, 22 + roundi(12.0 * float(job.km)) + n * 6)
	if tip > 0: roam.goals._pay("Propina", tip)
	roam.goals.weekly("job", "", n)
	if info.up: message.emit(Loc.f("Rango nuevo: %s", Jobs.RANK[Jobs.rank()]), "record")
	_stop()
	ended.emit(info)


func fail(why: String, quiet := false) -> void:
	if not on(): return
	var s := Jobs.state()
	s.rep = maxi(0, int(s.rep) - (0 if quiet or phase == FETCH else 2))
	var info := {"ok": false, "job": job, "stars": 0, "pay": 0, "tip": 0, "base": Jobs.pay(job), "t": t, "limit": limit, "care": care, "rank": Jobs.rank(), "up": false, "why": why}
	if not quiet: message.emit(why, "warn")
	_stop()
	if not quiet: ended.emit(info)


func _stop() -> void:
	phase = NONE
	hold = 0.0
	_goal.visible = false
	_beam.visible = false
	if roam.player: roam.player.mass = roam.player.spec.mass
	if roam.police and roam.session == null: roam.police.off = false
	roam.goals.quiet = false
	roam.set_dest(null)
	_asked = ""


# --- Marcha ----------------------------------------------------------------------------------------------------------------
func _physics_process(dt: float) -> void:
	if roam == null or not roam.ready_to_run or roam.session: return
	if man: _hunt(dt)
	if phase == CARRY: _carry(dt)
	_acc += dt
	if _acc < 0.1: return
	var h := _acc
	_acc = 0.0
	_step(h)


func _step(h: float) -> void:
	var p := roam.player.global_position
	_people(roam.me())
	if phase == NONE:
		if Jobs.edition() != ed: refresh()
		_offer_rings(roam.me(), h)
		return
	var to: Variant = target()
	if to == null: return
	if roam.dest == null: roam.set_dest(to)
	elif phase == HUNT and (roam.dest as Vector3).distance_to(to) > 60.0: roam.set_dest(to)
	var ring: bool = phase != HUNT and not (phase == FETCH and job.kind == "captura")
	var d := Vector2(to.x - p.x, to.z - p.z).length()
	_goal.visible = ring and d < 600.0
	_beam.visible = ring and d < 1500.0 and d > 14.0
	if ring:
		_goal.position = to + Vector3(0, 1.2, 0)
		(_goal.mesh.material as StandardMaterial3D).albedo_color.a = lerpf(0.12, 0.85, clampf((d - 6.0) / 6.0, 0.0, 1.0))      # desde dentro no tiñe la vista
		_beam.position = to + Vector3(0, 30.0, 0)
	if phase == FETCH and job.kind == "captura":
		if d < 300.0 and man == null and roam.world.solid_at(to): _spawn_man()
		return
	if phase == HUNT: return
	if d > Jobs.TAKE or absf(p.y - to.y) > 4.0 or absf(roam.player.speed) > 1.5 or roam.foot.on:
		hold = 0.0
		return
	if roam.wanted():
		if hold == 0.0: message.emit("Despista antes a la policía", "warn")
		hold = 0.001
		return
	hold += h / (1.6 if phase == FETCH else 1.1)
	if phase == FETCH: _board()
	if hold < 1.0 or (phase == FETCH and job.kind == "viaje" and _folk.any(func(f: Array) -> bool: return f[2] == job.from and f[0] != null and f[0].walk != Vector3.INF)): return
	hold = 0.0
	if phase == FETCH:
		for f in _folk.duplicate(): if f[2] == job.from and (job.kind == "viaje"): _forget(f)
		for f in _folk: if f[2] == job.from and f[1]: f[1].visible = false
		_load_up()
		message.emit("Llévalo con cuidado" if job.kind == "carga" else TRIPS % job.to[0].at, "go")
		if job.kind == "viaje": _talk("hola", true)
	else: _drop_off()
const TRIPS := "Destino: %s"


## Tiempo, golpes, g y lo que piense el viajero
func _carry(dt: float) -> void:
	var c := roam.player
	t += dt
	_tell = maxf(0.0, _tell - dt)
	if t > limit and not _late:
		_late = true
		message.emit("Vas tarde: cada segundo cobras menos", "warn")
	if t > limit * 2.0 + 30.0:
		fail("Has tardado demasiado")
		return
	var g := Vector2(c.g_lat * (0.3 if c.spec.bike else 1.0), c.g_long).length()      # una moto tumba: la carga casi no nota la curva
	if c.global_basis.y.y < 0.3: care -= 30.0 * dt
	match job.kind:
		"carga": care -= maxf(0.0, g - float(job.cargo.g)) * float(job.cargo.rate) * dt
		"viaje": _feel(c, g, dt)
	care = clampf(care, 0.0, 100.0)
	if care <= 0.0: fail({"carga": "La carga ha quedado hecha pedazos", "viaje": Loc.f("%s se baja en marcha: no quiere seguir", job.who), "traslado": "El coche está para el desguace"}[job.kind])


## Un choque son varios contactos seguidos: cuenta el más fuerte, no la suma
func _bump(dv: float, _p: Vector3) -> void:
	if phase != CARRY or dv < 0.35: return
	var bad := 0.0
	match job.kind:
		"carga": bad = minf(75.0, (dv - 0.3) * float(job.cargo.hit))
		"traslado": bad = minf(45.0, (dv - 0.3) * 6.5)
		"viaje": bad = minf(12.0, (dv - 0.3) * 6.0) if job.mood == "caña" else minf(30.0, (dv - 0.3) * 10.0)
	if t - _dent_t > 1.6: _dent = 0.0
	_dent_t = t
	care -= maxf(0.0, bad - _dent)
	_dent = maxf(_dent, bad)
	if job.kind == "viaje": _talk("golpe", dv > 0.8)


func _feel(c: VehicleBody, g: float, dt: float) -> void:
	var v := absf(c.speed)
	var lim: float = roam.goals.here[0].limit if roam.goals.on_road else 14.0
	var up := 0.0
	match String(job.mood):
		"prisa":
			if v < lim * 0.45: up = -2.6 if v > 1.0 else -1.7
			elif v > lim * 1.05: up = 1.7
		"calma":
			up = 0.7
			if g > 0.50: up = -9.0 * (g - 0.40)
			if v > lim * 1.18: up = minf(up, -3.2)
		"mareo":
			up = 0.8
			if absf(c.g_lat) > 0.34: up = -13.0 * (absf(c.g_lat) - 0.26)
		"caña":
			up = -0.7
			if v > lim * 1.5 and v > 20.0: up = 2.2
			var vel := c.linear_velocity
			vel.y = 0.0
			if v > 9.0 and vel.angle_to(-c.global_basis.z) > 0.22 and c.wheels.any(func(w: WheelState) -> bool: return w.contact): up = 6.5
			if c.wheels.any(func(w: WheelState) -> bool: return w.contact):
				if _air > 0.35:
					care += minf(16.0, _air * 22.0)
					_talk("bien", true)
				_air = 0.0
			else: _air += dt
			if Engine.get_physics_frames() % 6 == 0: _shaves(c)
	care += up * dt
	if up < -2.0: _talk("mal")
	elif up > 1.5 or (up > 0.6 and care > 88.0 and _tell <= 0.0 and randf() < 0.002): _talk("bien")


## Adelantar rozando a los demás
func _shaves(c: VehicleBody) -> void:
	for id in _near.keys(): if t - float(_near[id]) > 3.0: _near.erase(id)
	for o in roam.traffic.cars:
		var id: int = o.get_instance_id()
		if _near.has(id): continue
		var l := c.to_local(o.global_position)
		if absf(l.x) > 3.0 or absf(l.z) > 2.6 or absf(l.y) > 2.0 or (c.linear_velocity - o.linear_velocity).length() < 11.0: continue
		_near[id] = t
		care += 6.0
		_talk("bien", true)


func _talk(what: String, now := false) -> void:
	if job.kind != "viaje" or (_tell > 0.0 and not now) or (now and _tell > 4.5): return
	_tell = 7.0
	var l: Array = Jobs.SAY[what][job.mood]
	said.emit(job.who, l[randi() % l.size()])


# --- Fugitivos ---------------------------------------------------------------------------------------------------------------
func _spawn_man() -> void:
	man = Runaway.new()
	var me := roam.player.spec.index
	var best := "tarvos_ponente"
	var bd := 1e9
	var g := RandomNumberGenerator.new()
	g.seed = int(job.seed)
	for id: String in Police.FLEET:
		if id == "dunmore_marshal" or not Packs.has(Packs.light(id)): continue
		var d := absf(VehicleSpec.peek(id).index + 40.0 - me * 0.92) + g.randf() * 60.0
		if d < bd:
			bd = d
			best = id
	man.setup(roam, best, int(job.seed), Police.kit_for(best, me * 0.88))
	roam.add_child(man.car)
	var xf := Jobs.pose(roam.net, job.from)
	man.car.global_transform = xf
	man.place(xf.translated(Vector3(0, 0.05, 0)), 0.0)
	roam.cars.append(man.car)
	roam.fx.add_car(man.car)
	roam.traffic.others = roam.traffic.others + [man.car]


func _hunt(dt: float) -> void:
	man.tick(dt)
	var d := man.dist
	if phase == NONE or phase == CARRY or (phase == FETCH and job.kind != "captura"):      # ya no es asunto tuyo
		if d > 160.0: _drop_man()
		return
	if phase == FETCH:
		if man.state == Runaway.RUN:
			phase = HUNT
			t = 0.0
			limit = 240.0
			if roam.police: roam.police.off = true      # vas de su parte
			message.emit("¡Ahí está! ¡Que no escape!", "warn")
			said.emit("EMISORA", "Tiene permiso para usar la fuerza. No lo pierda.")
		return
	t += dt
	if man.state == Runaway.DONE:
		said.emit("EMISORA", "Buen trabajo. Nos hacemos cargo.")
		_win()
	elif man.far > 9.0: fail("Se ha escapado")
	elif t > limit: fail("Se ha hecho tarde: ha cambiado de coche")


func _drop_man() -> void:
	roam.cars.erase(man.car)
	roam.fx.remove_car(man.car)
	var c := man.car
	roam.traffic.others = roam.traffic.others.filter(func(o: Node) -> bool: return o != c)
	roam.people.others = roam.people.others.filter(func(o: Variant) -> bool: return is_instance_valid(o) and o != c)
	c.queue_free()
	man = null


# --- Quien espera, y los círculos ---------------------------------------------------------------------------------------------
func _offer_rings(p: Vector3, h: float) -> void:
	var at := {}
	for o in offers:
		if Jobs.taken(o): continue
		var d: float = p.distance_to(o.from.pos)
		if not _rings.has(o.i):
			if d > 480.0: continue
			var r := Goals.ring_mesh(COL if Jobs.cannot(o, roam.player.spec) == "" else Color(0.55, 0.60, 0.62), 5.0, 2.2)
			r.position = o.from.pos + Vector3(0, 0.9, 0)
			add_child(r)
			_rings[o.i] = r
		_rings[o.i].visible = d < 480.0
		(_rings[o.i].mesh.material as StandardMaterial3D).albedo_color.a = lerpf(0.12, 0.85, clampf((d - 5.0) / 5.0, 0.0, 1.0))
		if d < 6.5: at = o
	if at.is_empty() or roam.foot.on:      # a pie, los encargos se piden hablando
		_asked = ""
		if hold > 0.0 and roam.goals.active.get("kind", "") == "job": roam.goals.active = {}
		hold = 0.0
		return
	if _asked == str(at.i) or roam.engaged() != "" or not roam.goals.route.is_empty(): return
	var slow := absf(roam.player.speed) < 1.5
	hold = hold + h if slow else 0.001
	roam.goals.active = {"kind": "job", "name": at.name, "text": "Preparado…" if slow else "Para aquí para ver el encargo", "value": 0.0, "frac": clampf(hold / 0.8, 0.0, 1.0)}
	if hold > 0.8:
		hold = 0.0
		_asked = str(at.i)
		roam.goals.active = {}
		asked.emit(at)


## Monta y recoge a la gente de los encargos según te acercas
func _people(p: Vector3) -> void:
	var want: Array = []
	if phase == NONE:
		for o in offers: if not Jobs.taken(o) and o.kind in ["carga", "viaje"]: want.append([o.from, o.kind])
	elif phase == FETCH and job.kind in ["carga", "viaje"]: want.append([job.from, job.kind])
	elif phase == CARRY and job.kind != "viaje": want.append([job.to[k], "espera"])
	for f in _folk.duplicate():
		var d := p.distance_to(f[2].pos)
		if d > 190.0 or (d > 60.0 and not want.any(func(w: Array) -> bool: return w[0] == f[2])): _forget(f)
	for w in want:
		var at: Dictionary = w[0]
		if p.distance_to(at.pos) > 150.0 or _folk.any(func(f: Array) -> bool: return f[2] == at) or _folk.size() >= BAGS: continue
		var q := Jobs.kerb(roam.net, at)
		if not roam.world.solid_at(q[0]): continue
		_folk.append([_stand(q), _box(q) if w[1] == "carga" else null, at])


func _stand(q: Array) -> People.Person:
	roam.people.crowd([[q[0], q[1], q[2], 0]], PERSON)
	return roam.people.folk[-1]


func _box(q: Array) -> MeshInstance3D:
	if _boxes == null:
		_boxes = BoxMesh.new()
		_boxes.size = Vector3(0.62, 0.46, 0.46)
		_boxes.material = Track._std(Color(0.55, 0.38, 0.22), 0.85)
	var mi := MeshInstance3D.new()
	mi.mesh = _boxes
	add_child(mi)
	var side: Vector3 = (q[1] as Vector3).cross(Vector3.UP)
	mi.global_transform = Transform3D(Basis.looking_at(q[1]), _floor(q[0] + side * 0.75) + Vector3(0, 0.23, 0))
	return mi


func _floor(p: Vector3) -> Vector3:
	var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 3, 0), p - Vector3(0, 4, 0), 1))
	return h.position if not h.is_empty() else p


func _forget(f: Array) -> void:
	_folk.erase(f)
	if f[0]: roam.people.folk.erase(f[0])
	if f[1]: f[1].queue_free()


## La puerta del acompañante más cercana a la acera
func _door(at: Vector3) -> Vector3:
	var c := roam.player
	var l := c.to_local(at)
	var q := c.to_global(Vector3(1.05 * (1.0 if l.x > 0.0 else -1.0), 0, 0.1))
	return _floor(q)


## El viajero se acerca al coche en cuanto te paras
func _board() -> void:
	if job.kind != "viaje": return
	for f in _folk: if f[2] == job.from and f[0] and f[0].walk == Vector3.INF and f[0].home.distance_to(_door(f[0].home)) > 0.3: f[0].walk = _door(f[0].home)


func _get_out(at: Dictionary) -> void:
	var q := Jobs.kerb(roam.net, at)
	var w := _stand([_door(q[0]), q[1], at.pos.y])
	w.grounded = true
	w.walk = _floor(q[0])
	w.face = atan2(-q[1].x, -q[1].z)
	_folk.append([w, null, at])
	_tell = 0.0
	said.emit(job.who, Jobs.SAY["adiós" if stars() >= 3 else "adiós_mal"][job.mood][0])


func dots() -> Array:
	return [[Vector2(man.car.global_position.x, man.car.global_position.z), Color(1.0, 0.75, 0.1), ""]] if man and phase in [FETCH, HUNT] and man.dist < 500.0 else []


## Al viajar o entrar en una carrera se deja lo que se llevaba
func clear() -> void:
	fail("", true)
	if man: _drop_man()
	for f in _folk.duplicate(): _forget(f)
	hold = 0.0
