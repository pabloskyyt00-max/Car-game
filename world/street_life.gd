class_name StreetLife
extends Node3D
## Todo lo que da vida a la calle cuando vas a pie: bancos, quioscos y catalejos, personajes con historia, retadores aparcados junto a la
## carretera, coches olvidados bajo una lona, objetos perdidos, apuestas y carreras a pie.
signal talk(q: Dictionary)                 ## alguien quiere hablar contigo: {kind, …}. Lo abre el menú.
signal said(who: String, text: String)
signal message(text: String, kind: String)
signal paid(text: String, credits: int)
signal over(q: Dictionary)                 ## se acabó un reto
const TAG := 4
const SHOW := 210.0
const HIDE := 290.0
var roam: Roam
var things: Array = []       ## mobiliario: {kind, pos, yaw, node}
var cast: Array = []         ## personajes: {c (ficha), pos, yaw, who (Person)}
var foes: Array = []         ## retadores de esta tanda (ver StreetTalk.foes), con {who, car, look}
var finds: Array = []        ## coches olvidados: {i, pos, yaw, id, node}
var areas: Array = []
var bet := {}                ## lo que tienes entre manos: {kind: "dare" | "meta" | "sigue" | "pie" | "perdido", …}
var dash: Dash
var wake := 0.0              ## segundos que quedan de café
var ed := -1
var _meshes := {}
var _t := 0.0
var _item: Node3D
var _runner: MultiMeshInstance3D
var _ring: MeshInstance3D
var _count := 0
var _rng := RandomNumberGenerator.new()


func setup(r: Roam) -> void:
	roam = r
	_rng.randomize()
	_furnish()
	for c in StreetTalk.CAST:
		var q := _where(c.at)
		cast.append({"c": c, "pos": q[0], "yaw": q[1], "who": null})
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/sitios.json"))
	for a in d.areas:
		var e: RoadNet.Edge = r.net.edges[int(a.e)]
		var f := e.dir(float(a.s)) * float(a.way)
		areas.append({"pos": Vector3(a.pos[0], a.pos[1], a.pos[2]), "yaw": atan2(-f.x, -f.z), "at": a.at, "side": Vector3(-f.z, 0, f.x).normalized()})
	for k in 3:      # y en las plazas, sobre el enlosado que rodea los parterres
		var m := _plaza(k)
		areas.append({"pos": Vector3(m.x - 26.0, r.people.ground_y(m.y), m.y + 1.0), "yaw": 0.0, "at": Loc.f("la plaza %s", ["de la Costa", "de los Jardines", "del Muelle"][k]), "side": Vector3.RIGHT})
	for i in d.ocultos.size():
		var a: Dictionary = d.ocultos[i]
		var f := (r.net.edges[int(a.e)] as RoadNet.Edge).dir(float(a.s))
		finds.append({"i": i, "pos": Vector3(a.pos[0], a.pos[1], a.pos[2]), "yaw": atan2(-f.x, -f.z) + 0.35 * sin(i * 2.4), "at": a.at, "node": null})
	r.goals.scored.connect(_scored)
	r.foot.sources.append(near)
	refresh()


func refresh() -> void:
	ed = StreetTalk.edition()
	for f in foes: _hide_foe(f)
	foes = [] if roam.online else StreetTalk.foes(ed, areas, float(roam.player.spec.index))
	for f in foes:
		var g := RandomNumberGenerator.new()
		g.seed = int(f.seed)
		f.look = Look.random(g)
		f.person = null
		f.node = null


# --- Sitios --------------------------------------------------------------------------------------------------------------------
## Centro de cada plaza (0 a 2) y del parque (3)
func _plaza(k: int) -> Vector2:
	var nd := roam.net.nodes
	var c: Vector2i = People.PLAZAS[k] if k < 3 else Vector2i(7, 1)
	var n := 1 if k < 3 else 2
	var a: Vector3 = nd["c%d_%d" % [c.x, c.y]]
	var b: Vector3 = nd["c%d_%d" % [c.x + n, c.y + n]]
	var m := Vector2((a.x + b.x) * 0.5, (a.z + b.z) * 0.5)
	for q in roam.people.blocks: if not q[1] and (q[0] as Rect2).has_point(m): return (q[0] as Rect2).get_center()
	return m


func _where(at: Array) -> Array:
	match at[0]:
		"plaza":
			var m := _plaza(int(at[1])) + Vector2(at[2], at[3])
			return [Vector3(m.x, roam.people.ground_y(m.y), m.y), deg_to_rad(float(at[4]))]
		"acera":
			var h := roam.net.locate(Vector3(at[1], roam.people.ground_y(at[2]), at[2]), 160.0)
			var e: RoadNet.Edge = h[0]
			var s := clampf(float(h[1]), e.ia + 8.0, e.length - e.ib - 8.0)
			var p := e.side(s, e.hw + 1.5)
			var f := e.point(s) - p
			return [p, atan2(-f.x, -f.z)]
	return [Vector3(at[1], roam.people.ground_y(at[2]) if at[2] > 540.0 else 362.0, at[2]), deg_to_rad(float(at[3]))]      # el que no está en la ciudad está en el mirador


func _furnish() -> void:
	var put := func(k: String, x: float, z: float, deg: float) -> void: things.append({"kind": k, "pos": Vector3(x, roam.people.ground_y(z), z), "yaw": deg_to_rad(deg), "node": null})
	for k in 3:
		var m := _plaza(k)
		for x in [-24.0, -14.0, 14.0, 24.0]:
			for s in [-1.0, 1.0]: put.call("banco", m.x + x, m.y + 7.35 * s, 180.0 if s > 0.0 else 0.0)
		for x in [-19.0, 19.0]: put.call("papelera", m.x + x, m.y - 7.4, 0.0)
		put.call("quiosco", m.x + 21.0, m.y, -90.0)
		for q in [[15.5, -2.0], [15.8, 1.9], [12.4, -0.3]]: put.call("terraza", m.x + float(q[0]), m.y + float(q[1]), 90.0)
	var p := _plaza(3)
	for a in [-46.0, -24.0, 24.0, 46.0]:
		for s in [-1.0, 1.0]:
			put.call("banco", p.x + a, p.y + 4.7 * s, 180.0 if s > 0.0 else 0.0)
			put.call("banco", p.x + 4.7 * s, p.y + a, -90.0 if s > 0.0 else 90.0)
	put.call("quiosco", 33.4, 1494.4, 180.0)
	for x in [26.8, 23.6, 40.4, 43.8]: put.call("terraza", x, 1494.4, 0.0)
	for x in [-90.0, -60.0, -30.0, 5.0, 60.0, 80.0, 160.0, 200.0, 250.0, 300.0]: put.call("banco", x, 1495.9, 0.0)
	for x in [-45.0, 14.0, 70.0, 180.0, 275.0]:
		put.call("papelera", x, 1495.6, 0.0)
		put.call("catalejo", x + 3.0, 1499.9, 0.0)


func _ground(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 4.0, 0), p - Vector3(0, 9.0, 0), 1)
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	return h.position if not h.is_empty() else p


# --- Montar y recoger ------------------------------------------------------------------------------------------------------------
func _physics_process(dt: float) -> void:
	if not roam.ready_to_run: return
	wake = maxf(0.0, wake - dt)
	if roam.foot.body: roam.foot.body.pep = 1.12 if wake > 0.0 else 1.0
	_run_bet(dt)
	_t -= dt
	if _t > 0.0: return
	_t = 0.25
	if not roam.online and ed != StreetTalk.edition() and bet.is_empty() and not roam.held and roam.foot.state != OnFoot.TALK and foes.all(func(f: Dictionary) -> bool: return f.node == null or f.pos.distance_to(roam.me()) > 60.0): refresh()
	step()


func step(all := false) -> void:
	var p := roam.me()
	var made := 0
	for q in things:
		var d: float = q.pos.distance_to(p)
		if q.node and d > HIDE:
			q.node.queue_free()
			q.node = null
		elif q.node == null and d < SHOW and (all or made < 3) and roam.world.solid_at(q.pos):
			_mount(q)
			made += 1
	for q in cast:
		var d: float = q.pos.distance_to(p)
		if q.who and d > 170.0: _forget(q)
		elif q.who == null and d < 130.0 and roam.world.solid_at(q.pos) and roam.session == null:
			q.who = _stand(q.pos, q.yaw, q.c.look, int(q.c.pose))
			q.who.who = {"cast": q.c.id, "who": q.c.who}
	for f in foes:
		var d: float = f.pos.distance_to(p)
		if f.node and (d > 260.0 or roam.session): _hide_foe(f)
		elif f.node == null and d < 190.0 and not f.beat and roam.session == null and roam.world.solid_at(f.pos) and dash == null: _show_foe(f)
	if not roam.online:
		var got: Array = StreetTalk.state().finds
		for f in finds:
			var d: float = f.pos.distance_to(p)
			var had: bool = f.i in got or float(f.i) in got
			if f.node and (d > 260.0 or had and not f.get("open", false)):
				f.node.queue_free()
				f.node = null
				f.open = false
			elif f.node == null and d < 200.0 and not had and roam.world.solid_at(f.pos): _cover(f)
	if dash and dash.state >= Dash.WON and bet.is_empty() and dash.car.global_position.distance_to(p) > 150.0: _drop_dash()


func _stand(p: Vector3, yaw: float, look: Dictionary, pose := 0) -> People.Person:
	var f := Vector3(-sin(yaw), 0, -cos(yaw))
	var w: People.Person = roam.people.crowd([[p, f, p.y, pose]], TAG)[0]
	if look.size(): _dress(w, look)
	return w


static func _dress(w: People.Person, a: Dictionary) -> void:
	w.body = int(a.body)
	w.kind = People.FAR_OF[w.body]
	w.size = Avatar.height(a)
	w.col = Avatar.TOPS[int(a.top)]
	w.col.a = Avatar.SKINS[int(a.skin)]
	w.look = float(a.pants) + 8.0 * float(a.hair)


func _forget(q: Dictionary) -> void:
	roam.people.folk.erase(q.who)
	q.who = null


func _mesh_of(k: String) -> Mesh:
	if _meshes.is_empty():
		var sc: Node = (load("res://assets/props/calle.glb") as PackedScene).instantiate()
		for n in ["Banco", "Quiosco", "Terraza", "Papelera", "Catalejo"]: _meshes[n.to_lower()] = (sc.find_child(n, true, false) as MeshInstance3D).mesh
		sc.free()
	return _meshes[k]


func _mount(q: Dictionary) -> void:
	var at := _ground(q.pos)
	var b := StaticBody3D.new()
	b.collision_layer = 2
	b.collision_mask = 0
	add_child(b)
	b.global_transform = Transform3D(Basis(Vector3.UP, q.yaw), at)
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh_of(q.kind)
	mi.visibility_range_end = 200.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if Lite.on() else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	b.add_child(mi)
	for s in {"banco": [[0, 0.24, -0.09, 1.84, 0.48, 0.5], [0, 0.6, -0.17, 1.84, 0.7, 0.12]], "quiosco": [[0, 0.62, 0.1, 2.74, 1.24, 2.26], [0, 1.8, -0.9, 2.6, 1.4, 0.1]], "terraza": [[0, 0.37, 0, 0.7, 0.75, 0.7], [-0.68, 0.4, 0, 0.42, 0.8, 0.42], [0.68, 0.4, 0, 0.42, 0.8, 0.42]], "papelera": [[0, 0.47, 0, 0.42, 0.95, 0.42]], "catalejo": [[0, 0.75, 0, 0.3, 1.5, 0.3]]}[q.kind]:
		var cs := CollisionShape3D.new()
		var x := BoxShape3D.new()
		x.size = Vector3(s[3], s[4], s[5])
		cs.shape = x
		cs.position = Vector3(s[0], s[1], s[2])
		b.add_child(cs)
	q.node = b
	if q.kind == "quiosco" and not cast.any(func(c: Dictionary) -> bool: return c.pos.distance_to(q.pos) < 2.0):
		var g := RandomNumberGenerator.new()
		g.seed = hash([roundi(q.pos.x), "quiosco"])
		var w := _stand(b.to_global(Vector3(-0.1, 0.10, -0.25)), float(q.yaw) + PI, Avatar.random(g))
		w.who = {"shop": true, "who": Jobs.WHO[g.randi() % Jobs.WHO.size()]}
		b.tree_exiting.connect(func() -> void: if is_instance_valid(roam.people): roam.people.folk.erase(w))


# --- Retadores ---------------------------------------------------------------------------------------------------------------------
func _show_foe(f: Dictionary) -> void:
	if not Packs.has(Packs.light(f.car)):
		Packs.ask(Packs.light(f.car))
		return
	var c := Car.still(f.car, f.look, f.who)
	add_child(c)
	var at := Transform3D(Basis(Vector3.UP, f.yaw), f.pos)
	c.place(rest(c, at))
	c.pose_still()
	f.node = c
	var g := RandomNumberGenerator.new()
	g.seed = int(f.seed) + 5
	var hw: float = c.spec.dimensions.x * 0.5
	var p := _ground(at * Vector3(0, 0, float(c.spec.vis.z_front) - 0.75) + (f.side as Vector3) * 0.2)
	f.person = _stand(p, float(f.yaw) + 0.25, Avatar.random(g), [0, 2, 0, 7][g.randi() % 4])
	f.person.who = {"foe": int(f.i), "who": f.who}
	f.wide = hw


func _hide_foe(f: Dictionary) -> void:
	if f.get("node"): f.node.queue_free()
	if f.get("person"): roam.people.folk.erase(f.person)
	f.node = null
	f.person = null


const HI := ["¡Hola!", "¡Buenas!", "¡Eh, hola!", "¿Qué tal?", "¡Muy buenas!", "¡Buen paseo!"]
## Saludas con la mano: quien te ve contesta
func hail(at: Vector3, dir: Vector3) -> void:
	var w := roam.people.greet(at, dir)
	if w == null: return
	if w.who.is_empty(): w.who = StreetTalk.person(hash([w.get_instance_id(), int(w.look), w.kind]))
	await get_tree().create_timer(0.7, false).timeout
	if roam.foot.on: said.emit(w.who.who, HI[_rng.randi() % HI.size()])


## Apoya un coche en sus cuatro ruedas
func rest(c: Car, xf: Transform3D) -> Transform3D:
	var p := []
	for w in c.wheels: p.append(_ground(xf * Vector3(w.anchor.x, 0, w.anchor.z)))
	var f: Vector3 = ((p[0] + p[1]) - (p[2] + p[3])).normalized()
	var s: Vector3 = ((p[1] + p[3]) - (p[0] + p[2])).normalized()
	var b := Basis.looking_at(f, s.cross(f).normalized())
	return Transform3D(b, (p[0] + p[1] + p[2] + p[3]) * 0.25 - b * Vector3(0, 0, (c.wheels[0].anchor.z + c.wheels[2].anchor.z) * 0.5))


## Por qué no se puede aceptar ahora ("" si se puede)
func cannot(stake := 0) -> String:
	if not bet.is_empty(): return "Termina antes lo que tienes entre manos"
	var why := roam.engaged()
	if why == "" and stake > 0 and StreetTalk.pays() and Career.free_money() < stake: why = "No te llega el dinero"
	return why


## Reto en la calle: os ponéis los dos en paralelo y a correr entre el tráfico
func plan_for(f: Dictionary) -> Dictionary:
	if f.has("plan"): return f.plan
	f.plan = {}
	var h := roam.net.locate(f.pos, 80.0)
	if h.is_empty() or h[0].lanes.is_empty(): return {}
	var e: RoadNet.Edge = h[0]
	var s := clampf(float(h[1]), e.ia + 12.0, e.length - e.ib - 12.0)
	var fwd := Vector3(-sin(float(f.yaw)), 0, -cos(float(f.yaw)))
	var way := 1.0 if e.dir(s).dot(fwd) >= 0.0 else -1.0
	for w: float in [way, -way]:
		f.plan = Dash.plan(roam, e.point(s), e.dir(s) * w, int(f.seed))
		if f.plan.size():
			f.plan.merge({"e": e, "s": s, "way": w})
			break
	return f.plan


func start_dash(f: Dictionary, stake: int) -> bool:
	var to := plan_for(f)
	if to.is_empty() or not StreetTalk.put(stake, Loc.f("Apuesta con %s", f.who)): return false
	_drop_dash()
	var e: RoadNet.Edge = to.e
	var s: float = to.s
	var way: float = to.way
	var lane := float(e.lanes[0])
	var pose := func(lat: float) -> Transform3D: return Transform3D(Basis.looking_at(e.dir(s) * way), RoadNet.level(e, e.side(s, lat * way)))
	roam.foot.home()
	_hide_foe(f)
	for c in roam.traffic.cars.duplicate():
		if c.global_position.distance_to(e.point(s)) < 45.0:
			roam.traffic.cars.erase(c)
			c.queue_free()
	roam._drop(pose.call(maxf(lane, 1.7)))
	roam.rig.follow_reset()
	dash = Dash.new()
	dash.setup(roam, f, to, stake, f.get("tune", Police.kit_for(f.car, float(roam.player.spec.index) * lerpf(0.86, 1.04, float(f.hard)))))
	roam.add_child(dash.car)
	var x: Transform3D = pose.call(-maxf(lane, 1.7))
	var g := _ground(x.origin)
	x.origin = g + Vector3(0, 0.06, 0)
	dash.place(x, 0.0)
	roam.cars.append(dash.car)
	roam.fx.add_car(dash.car)
	roam.traffic.others = roam.traffic.others + [dash.car]
	bet = {"kind": f.kind, "foe": f, "stake": stake}
	_count = 0
	roam.goals.pause(true)
	if roam.police: roam.police.off = true
	roam.player.frozen_controls = true
	roam.set_dest(to.pos)
	return true


func _end_dash(won: bool, why := "") -> void:
	var f: Dictionary = bet.foe
	var st := int(bet.stake)
	bet = {}
	roam.goals.pause(roam.session != null)
	if roam.police: roam.police.off = false
	roam.player.frozen_controls = false
	roam.set_dest(null)
	StreetTalk.mark(int(f.ed), int(f.i))
	f.beat = true
	var l := StreetTalk.settle(Loc.f("Reto con %s", f.who), won, st, 60 + int(120.0 * float(f.hard)), "won")
	message.emit(why if why != "" else ("¡Reto ganado!" if won else "Has perdido el reto"), "record" if won else "warn")
	said.emit(f.who, StreetTalk.WIN[_rng.randi() % StreetTalk.WIN.size()] if won else StreetTalk.LOSE[_rng.randi() % StreetTalk.LOSE.size()])
	for q in l: paid.emit(q[0], int(q[1]))
	over.emit({"kind": f.kind, "won": won, "stake": st})


func _drop_dash() -> void:
	if dash == null: return
	var c := dash.car
	roam.cars.erase(c)
	roam.fx.remove_car(c)
	roam.traffic.others = roam.traffic.others.filter(func(o: Node) -> bool: return o != c)
	roam.people.others = roam.people.others.filter(func(o: Variant) -> bool: return is_instance_valid(o) and o != c)
	c.queue_free()
	dash = null


# --- Coches olvidados ----------------------------------------------------------------------------------------------------------------
func _cover(f: Dictionary) -> void:
	if not f.has("lot"):
		f.lot = Scrap.make(hash(["lona", f.i]), [2, 4, 1, 6, 3, 5, 7, 4, 6, 7][int(f.i) % 10], [], "", "granero")
		f.lot.place = f.at
	if not Packs.has(Packs.light(f.lot.id)):
		Packs.ask(Packs.light(f.lot.id))
		return
	var n := Tarp.new()
	add_child(n)
	n.global_transform = Transform3D(Basis(Vector3.UP, f.yaw), _ground(f.pos))
	n.setup(f.lot, int(f.i))
	f.node = n


func uncover(f: Dictionary) -> void:
	f.open = true
	f.node.lift()
	Kit.sound("ui_ok")


## Por qué no te lo puedes llevar
func cannot_take(f: Dictionary) -> String:
	if Scrap.bays_used() >= int(Scrap.data().bays): return "No te queda sitio en el taller"
	if Career.free_money() < Scrap.tow_cost(f.lot): return "No te llega para la grúa"
	return ""


func take(f: Dictionary) -> bool:
	if cannot_take(f) != "": return false
	var tow := Scrap.tow_cost(f.lot)
	if not Career.spend_extra(tow, Loc.f("Grúa: %s", VehicleSpec.peek(f.lot.id).display_name())): return false
	StreetTalk.state().finds.append(int(f.i))
	Scrap._adopt(f.lot, 0, tow, "grua")
	f.open = false
	for q in Career.add_xp(120) + Career.check_achievements(): paid.emit(q[0], q[1])
	SaveGame.save_game()
	return true


## Una pista del más cercano que quede: un punto a unos metros, no el sitio exacto
func hint() -> Variant:
	var got: Array = StreetTalk.state().finds
	var best: Variant = null
	var bd := INF
	for f in finds:
		if f.i in got or float(f.i) in got: continue
		var d: float = f.pos.distance_to(roam.me())
		if d < bd:
			bd = d
			best = f.pos
	return best


# --- Lo que se puede hacer desde donde estás -------------------------------------------------------------------------------------
func near(p: Vector3) -> Array:
	var l := []
	if roam.session: return l
	for q in things:
		if q.node == null or q.pos.distance_squared_to(p) > 25.0: continue
		var n: Node3D = q.node
		match q.kind:
			"banco": l.append({"at": n.to_global(Vector3(0, 0, 0.2)), "r": 1.7, "text": "Sentarte", "act": _sit.bind(n), "pri": 0.5})
			"catalejo": l.append({"at": n.global_position, "r": 1.5, "text": "Mirar por el catalejo", "act": roam.foot.scope.bind(n)})
	for w in roam.people.folk:
		if not w.grounded or w.fright > 0.0 or w.walk != Vector3.INF: continue
		var d := w.pos.distance_squared_to(p)
		if d > (9.0 if w.who.has("shop") or w.who.get("cast", "") == "marga" else 5.0): continue
		var text := "Hablar"
		if w.who.has("shop"): text = "Pedir un café"
		elif w.who.has("who"): text = Loc.f("Hablar con %s", w.who.who)
		var job := {}
		if roam.jobs and w.tag == JobKeeper.PERSON:
			for o in roam.jobs.offers: if not Jobs.taken(o) and w.home.distance_to(Jobs.kerb(roam.net, o.from)[0]) < 3.0: job = o
			if job.is_empty() or roam.jobs.on(): continue
			text = Loc.f("Hablar con %s", job.who)
		l.append({"at": w.pos, "r": 3.0, "text": text, "act": _greet.bind(w, job), "pri": -0.3 if w.who.has("cast") or w.who.has("foe") else 0.0})
	for f in finds:
		if f.node and not f.get("open", false) and f.pos.distance_squared_to(p) < 30.0: l.append({"at": f.pos, "r": 4.6, "text": "Levantar la lona", "act": _find.bind(f), "car": true})
	if _item and bet.get("kind", "") == "perdido" and not bet.got and _item.global_position.distance_squared_to(p) < 6.0: l.append({"at": _item.global_position, "r": 2.2, "text": Loc.f("Recoger %s", bet.what[1]), "act": _pick_up, "pri": -1.0})
	if bet.get("kind", "") == "foto":
		var fr := frame()
		if fr.ok: l.append({"at": p, "r": 1.0, "text": "Hacer la foto", "act": func() -> void: talk.emit({"kind": "snap", "mark": int(frame().mark)}), "pri": -5.0})
	for k in roam.meets.live:
		var m: Meet = roam.meets.live[k]
		if m.near() > float(m.place.r) + 12.0: continue
		for i in m.cars.size():
			if m.cars[i] == null: continue
			var g := OnFoot._gap_to(m.cars[i], p)
			if g < 1.2: l.append({"at": m.cars[i].global_position, "r": 9.0, "text": Loc.f("Ver el %s de %s", [m.cars[i].spec.model, String(m.guests[i].who).get_slice(" ", 0)]), "act": func() -> void: talk.emit({"kind": "meet", "meet": m, "i": i}), "pri": 1.5 + g, "car": true})
	return l


func _sit(n: Node3D) -> void:
	roam.foot.sit(n.to_global(Vector3(0, 0, 0.16)), n.global_rotation.y + PI, func() -> void: talk.emit({"kind": "bench"}))


func _find(f: Dictionary) -> void:
	uncover(f)
	roam.foot.begin_talk(f.pos + Vector3(0, 0.6, 0), true)
	talk.emit({"kind": "find", "find": f})


## Se para a hablar contigo
func _greet(w: People.Person, job: Dictionary) -> void:
	var p := roam.foot.pos()
	w.talk = p
	if not w.who.has("who") and job.is_empty():
		w.who = StreetTalk.person(hash([w.get_instance_id(), int(w.look), w.kind]))
	if w.tag != JobKeeper.PERSON and not w.who.is_empty():
		var s := StreetTalk.state()
		var id := String(w.who.get("cast", w.who.who + str(int(w.who.get("seed", 0)) % 1000)))
		if not s.met.has(id) and s.met.size() < 400: s.met[id] = 1
	roam.foot.begin_talk(w.pos + Vector3(0, 1.60 * w.size, 0))
	var q := {"kind": "folk", "w": w}
	if job.size(): q = {"kind": "job", "job": job, "w": w}
	elif w.who.has("cast"): q.kind = "cast"
	elif w.who.has("foe"):
		q.kind = "foe"
		for f in foes: if int(f.i) == int(w.who.foe): q.foe = f
	elif w.who.has("shop"): q.kind = "shop"
	elif bet.get("kind", "") == "perdido" and bet.w == w: q.kind = "back"
	talk.emit(q)


func bye(w: People.Person) -> void:
	if w: w.talk = Vector3.INF


# --- Apuestas, recados y carreras a pie --------------------------------------------------------------------------------------------
func start_dare(d: Dictionary, who: String, stake: int) -> bool:
	if d.is_empty() or not StreetTalk.put(stake, Loc.f("Apuesta con %s", who)): return false
	bet = {"kind": "dare", "d": d, "who": who, "stake": stake, "t": float(d.time), "best": 0.0}
	roam.set_dest(d.pos)
	message.emit(Loc.f("Tienes %s", LapTimer.fmt(float(d.time)).get_slice(".", 0)), "go")
	return true


func _scored(kind: String, name_: String, v: float) -> void:
	if bet.get("kind", "") != "dare" or bet.d.kind != kind or bet.d.name != name_: return
	bet.best = maxf(float(bet.best), v)
	if v >= float(bet.d.need): _end_dare(true)
	else: message.emit(Loc.f("Te falta poco: %s de %s", [Goals.show_value(kind, v), Goals.show_value(kind, float(bet.d.need))]), "info")


func _end_dare(won: bool) -> void:
	var q := bet
	bet = {}
	var l := StreetTalk.settle(Loc.f("Apuesta con %s", q.who), won, int(q.stake), 60, "cups")
	message.emit("¡Apuesta ganada!" if won else "Se acabó el tiempo: apuesta perdida", "record" if won else "warn")
	said.emit(q.who, "Vale, vale. Retiro lo dicho." if won else "Ya decía yo…")
	for n in l: paid.emit(n[0], int(n[1]))
	over.emit({"kind": "dare", "won": won, "stake": q.stake})


## Algo perdido en la acera, a menos de dos calles
func start_lost(w: People.Person) -> bool:
	var b := roam.people.block_at(w.pos)
	if b < 0: return false
	var r: Rect2 = roam.people.blocks[b][0]
	var per := 2.0 * (r.size.x + r.size.y)
	var s := _rng.randf_range(0.22, 0.78) * per + roam.people.along(b, w.pos)
	var q: Vector2 = roam.people._around(r, s, 1.7)[0]
	var at := _ground(Vector3(q.x, roam.people.ground_y(q.y), q.y))
	var what: Array = StreetTalk.LOST[_rng.randi() % StreetTalk.LOST.size()]
	roam.people.pin(w)
	_item = _make_item(at)
	bet = {"kind": "perdido", "what": what, "w": w, "who": w.who.who, "got": false, "at": at, "from": w.pos, "t": 420.0}
	return true


func _make_item(at: Vector3) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	n.global_position = at
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.20, 0.045, 0.13)
	var m := Track._std(Color(0.42, 0.16, 0.07), 0.55)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.75, 0.30)
	m.emission_energy_multiplier = 0.35
	b.material = m
	mi.mesh = b
	mi.position.y = 0.03
	n.add_child(mi)
	var ring := Goals.ring_mesh(Color(1.0, 0.82, 0.30, 0.7), 0.42, 0.5)
	ring.position.y = 0.05
	n.add_child(ring)
	return n


func _pick_up() -> void:
	bet.got = true
	Kit.sound("ui_ok")
	_item.queue_free()
	_item = null
	message.emit(Loc.f("Tienes %s: llévaselo a %s", [bet.what[1], bet.who]), "go")
	roam.set_dest(null)


## Lo devuelve: gratitud y algo de dinero
func give_back() -> Array:
	var w: People.Person = bet.w
	var n := 200 + 50 * (_rng.randi() % 7)
	bet = {}
	roam.people.unpin(w)
	return StreetTalk.settle("Recompensa", true, n / 2, 50, "found")


## Llevar a alguien de la calle: un encargo de viajero hecho a medida. {} si desde aquí no se puede
func make_lift(w: People.Person) -> Dictionary:
	var h := roam.net.locate(w.pos, 60.0)
	if h.is_empty() or h[0].lanes.is_empty(): return {}
	var e: RoadNet.Edge = h[0]
	var s := clampf(float(h[1]), minf(e.ia + 12.0, e.length * 0.5), maxf(e.length - e.ib - 12.0, e.length * 0.5))
	var way := 1 if e.side(s, 3.0).distance_to(w.pos) < e.side(s, -3.0).distance_to(w.pos) else -1
	var g := RandomNumberGenerator.new()
	g.seed = int(w.who.get("seed", 1))
	var mood: String = ["prisa", "calma", "mareo"][g.randi() % 3] if w.who.get("kind", "") != "prisa" else "prisa"
	var o := {"ed": roam.jobs.ed, "i": 90 + absi(g.randi()) % 900, "kind": "viaje", "who": w.who.who, "rank": 0, "mood": mood, "name": Loc.f("%s · %s", [w.who.who, Loc.low(String(Jobs.MOOD[mood].name))]), "text": Loc.f("%s. %s", [Jobs.TRIP[g.randi() % Jobs.TRIP.size()], Jobs.MOOD[mood].tip]),
		"from": {"pos": RoadNet.level(e, e.side(s, float(e.lanes[-1]) * way)), "e": e.i, "s": s, "way": way, "at": e.name}, "to": []}
	for t in 60:
		var to := Jobs._spot(roam.net, g, g.randf() < 0.6)
		var d: float = (to.pos as Vector3).distance_to(o.from.pos)
		if d < 750.0 or d > 3600.0: continue
		o.to = [to]
		break
	if o.to.is_empty(): return {}
	o.km = Jobs._length(roam.net, o) / 1000.0
	return o


## Se queda esperando en el bordillo a que llegues con el coche
func start_lift(w: People.Person, o: Dictionary) -> void:
	roam.people.folk.erase(w)
	roam.jobs.accept(o)
	roam.jobs._people(roam.me())
	if roam.jobs._folk.size():
		var n: People.Person = roam.jobs._folk[-1][0]
		n.body = w.body; n.kind = w.kind; n.size = w.size; n.col = w.col; n.look = w.look
	message.emit(Loc.f("Trae el coche: %s te espera aquí", o.who), "go")


## «¿Nos haces una foto?»: posa, y la foto se hace de verdad
func start_photo(w: People.Person) -> void:
	roam.people.pin(w)
	w.pose = 8
	w.usual = 8
	bet = {"kind": "foto", "w": w, "who": w.who.who, "t": 150.0}
	message.emit(Loc.f("Encuadra a %s de cuerpo entero y haz la foto", bet.who), "go")


## Cómo queda ahora mismo la foto: {ok, say, mark 0 a 3}
func frame() -> Dictionary:
	var w: People.Person = bet.w
	var cam := roam.rig.cam
	var feet := w.pos + Vector3(0, 0.05, 0)
	var head := w.pos + Vector3(0, 1.75 * w.size, 0)
	if not cam.is_position_in_frustum((feet + head) * 0.5): return {"ok": false, "say": Loc.f("Mira hacia %s", bet.who), "mark": 0}
	var sz := get_viewport().get_visible_rect().size
	var a := cam.unproject_position(head) / sz
	var b := cam.unproject_position(feet) / sz
	var tall := b.y - a.y
	if tall < 0.16: return {"ok": true, "say": "Muy lejos: acércate", "mark": 1}
	if a.y < 0.02: return {"ok": true, "say": "Le cortas la cabeza", "mark": 1}
	if b.y > 0.99: return {"ok": true, "say": "Le cortas los pies", "mark": 1}
	if absf(a.x - 0.5) > 0.34: return {"ok": true, "say": "Céntrale un poco", "mark": 2}
	return {"ok": true, "say": "¡Ahí, perfecto!", "mark": 3}


## La foto ya está hecha
func shot(mark: int) -> void:
	if bet.get("kind", "") != "foto": return
	var w: People.Person = bet.w
	var who: String = bet.who
	bet = {}
	w.pose = 0
	w.usual = 0
	roam.people.unpin(w)
	StreetTalk.state().fotos = int(StreetTalk.state().get("fotos", 0)) + 1
	said.emit(who, ["Bueno… se me reconoce, creo.", "Bueno… se me reconoce, creo.", "¡Gracias! Ha quedado bien.", "¡Qué foto! Esta la enmarco. Toma, invítate a algo."][mark])
	if mark >= 2:
		for n in StreetTalk.settle("Propina por la foto", true, 60 if mark == 3 else 25, 20 * mark, "fotos_bien"): paid.emit(n[0], int(n[1]))


## A pie, una vuelta a la manzana. El otro corre de verdad por la acera; se gana llegando antes.
func start_run(who: String, look: Dictionary, stake: int, hard: float) -> bool:
	var p := roam.foot.pos()
	var b := roam.people.block_at(p, true)
	if b < 0 or not StreetTalk.put(stake, Loc.f("Apuesta con %s", who)): return false
	var r: Rect2 = roam.people.blocks[b][0]
	var per := 2.0 * (r.size.x - 5.6 + r.size.y - 5.6)
	var s0 := roam.people.along(b, p)
	var pos := func(s: float, inset: float) -> Vector3:
		var q: Vector2 = roam.people._around(r, s, inset)[0]
		return Vector3(q.x, roam.people.ground_y(q.y), q.y)
	var h: Vector2 = roam.people._around(r, s0, 2.8)[1]
	roam.foot.body.place(_ground(pos.call(s0, 3.5)), atan2(-h.x, -h.y))
	roam.foot.yaw = atan2(-h.x, -h.y)
	_runner = Avatar.figure(look)
	add_child(_runner)
	var gates := []
	for k in 8: gates.append(s0 + per * (k + 1) / 8.0)
	bet = {"kind": "pie", "who": who, "stake": stake, "b": b, "s0": s0, "s": 0.0, "per": per, "pos": pos, "gates": gates, "k": 0, "t": -3.0, "v": lerpf(4.7, 5.55, hard), "breath": 1.0, "phase": 0.0, "me": 0.0, "done": false}
	_count = 0
	_ring = Goals.ring_mesh(Color(0.30, 0.95, 0.55), 2.2, 1.6)
	add_child(_ring)
	_ring.global_position = pos.call(gates[0], 2.6)
	roam.goals.pause(true)
	return true


func _end_run(won: bool, why := "") -> void:
	var q := bet
	bet = {}
	roam.foot.body.race = false
	var gone := _runner
	get_tree().create_timer(6.0).timeout.connect(func() -> void: if is_instance_valid(gone): gone.queue_free())
	_runner = null
	_ring.queue_free()
	_ring = null
	var l := StreetTalk.settle(Loc.f("Carrera a pie con %s", q.who), won, int(q.stake), 60, "foot")
	message.emit(why if why != "" else ("¡Has ganado la carrera!" if won else Loc.f("Ha ganado %s", q.who)), "record" if won else "warn")
	said.emit(q.who, "Uf… uf… vale. Ganas tú." if won else "¿Ves? Menos coche.")
	for n in l: paid.emit(n[0], int(n[1]))
	over.emit({"kind": "pie", "won": won, "stake": q.stake})


func _run_bet(dt: float) -> void:
	if dash:
		dash.tick(dt)
		if bet.get("kind", "") in ["meta", "sigue"]:
			if dash.state == Dash.WAIT: _beeps(dash.t)
			elif roam.player.frozen_controls and dash.state == Dash.GO:
				roam.player.frozen_controls = false
				_beeps(0.0)
			if dash.state == Dash.WON: _end_dash(true)
			elif dash.state == Dash.LOST: _end_dash(false, "Se te ha escapado" if dash.follow and dash.away > Dash.GRACE else "")
	match bet.get("kind", ""):
		"dare":
			bet.t = float(bet.t) - dt
			if float(bet.t) <= 0.0 and roam.goals.active.is_empty(): _end_dare(false)      # si estás en ello, se te deja acabar
		"perdido":
			bet.t = float(bet.t) - dt
			if float(bet.t) <= 0.0 or not bet.w in roam.people.folk: drop()
		"foto":
			bet.t = float(bet.t) - dt
			if float(bet.t) <= 0.0 or not bet.w in roam.people.folk or roam.me().distance_to(bet.w.pos) > 60.0: drop()
		"pie": _run(dt)


func _beeps(t: float) -> void:
	var n := 4 if t >= 0.0 else clampi(int(t + 4.0), 0, 3)
	if n <= _count: return
	_count = n
	roam._beep("light_go" if n == 4 else "light_on")


func _run(dt: float) -> void:
	var w := roam.foot.body
	bet.t = float(bet.t) + dt
	var t := float(bet.t)
	_beeps(t)
	var put := func(s: float, v: float) -> void:
		var a: Vector3 = _ground(bet.pos.call(float(bet.s0) + s, 2.1))
		var h: Vector2 = roam.people._around(roam.people.blocks[int(bet.b)][0], float(bet.s0) + s, 2.1)[1]
		_runner.global_position = a
		_runner.rotation.y = rotate_toward(_runner.rotation.y, atan2(-h.x, -h.y), dt * 7.0) if v > 0.0 else atan2(-h.x, -h.y)
		bet.phase = fposmod(float(bet.phase) + dt * (v * TAU / 2.3 if v > 0.0 else 1.6), TAU)
		Avatar.pose(_runner, bet.phase, 2.0 if v > 0.0 else 0.0, 0)
	if t < 0.0:
		w.still = true
		put.call(0.0, 0.0)
		return
	w.still = false
	w.race = true
	var v := float(bet.v) * (1.0 + 0.10 * sin(t * 0.21 + float(bet.per)))
	bet.s = float(bet.s) + v * dt
	put.call(float(bet.s), v)
	var gates: Array = bet.gates
	var g: Vector3 = bet.pos.call(gates[int(bet.k)], 2.6)
	bet.me = float(bet.per) * int(bet.k) / 8.0 + maxf(0.0, float(bet.per) / 8.0 - Vector2(g.x - w.global_position.x, g.z - w.global_position.z).length())
	if Vector2(g.x - w.global_position.x, g.z - w.global_position.z).length() < 3.4:
		bet.k = int(bet.k) + 1
		if int(bet.k) >= gates.size():
			_end_run(true)
			return
		_ring.global_position = _ground(bet.pos.call(gates[int(bet.k)], 2.6))
		Kit.sound("ui_move")
	if float(bet.s) >= float(bet.per): _end_run(false)
	elif not roam.foot.on or w.global_position.distance_to(g) > 220.0: _end_run(false, "Has dejado la carrera")


## Te retiras de lo que tengas entre manos
func drop() -> void:
	match bet.get("kind", ""):
		"dare": _end_dare(false)
		"meta", "sigue": _end_dash(false, "Has dejado el reto")
		"pie": _end_run(false, "Has dejado la carrera")
		"foto":
			bet.w.pose = 0
			bet.w.usual = 0
			roam.people.unpin(bet.w)
			bet = {}
		"perdido":
			if _item: _item.queue_free()
			_item = null
			roam.people.unpin(bet.w)
			bet = {}


## Al viajar o entrar en una carrera
func clear() -> void:
	drop()
	_drop_dash()


func busy() -> bool: return bet.get("kind", "") in ["meta", "sigue", "pie"]


## Panel de la pantalla: {title, text, frac, bad}
func card() -> Dictionary:
	match bet.get("kind", ""):
		"meta", "sigue": return dash.card()
		"dare":
			var d: Dictionary = bet.d
			return {"title": Loc.f("Apuesta con %s · %s", [bet.who, d.name]), "text": Loc.f("%s · mínimo %s", [LapTimer.fmt(maxf(0.0, float(bet.t))).get_slice(".", 0), Goals.show_value(d.kind, float(d.need))]), "frac": float(bet.t) / float(d.time), "bad": float(bet.t) < 30.0}
		"pie":
			if float(bet.t) < 0.0: return {"title": "Vuelta a la manzana", "text": "%d" % ceili(-float(bet.t)), "frac": 0.0}
			var d := float(bet.me) - float(bet.s)
			return {"title": Loc.f("Vuelta a la manzana · quedan %d m", roundi(float(bet.per) - float(bet.me))), "text": Loc.f("Vas %d m por delante" if d >= 0.0 else "Vas %d m por detrás", roundi(absf(d))), "frac": float(bet.me) / float(bet.per), "bad": d < 0.0, "breath": roam.foot.body.breath}
		"foto": return {"title": Loc.f("Una foto para %s", bet.who), "text": frame().say, "frac": float(bet.t) / 150.0}
		"perdido":
			var p := roam.me()
			var d := p.distance_to(bet.at if not bet.got else bet.from)
			if bet.got: return {"title": Loc.f("Tienes %s de %s", [bet.what[1], bet.who]), "text": Loc.f("Llévaselo: %d m", roundi(d)), "frac": 1.0}
			return {"title": Loc.f("%s ha perdido %s", [bet.who, bet.what[0]]), "text": "¡Está por aquí!" if d < 9.0 else ("Caliente" if d < 28.0 else ("Templado" if d < 65.0 else "Frío")), "frac": clampf(1.0 - d / 130.0, 0.02, 1.0)}
	return {}


## Para el mapa: [[posición, color, texto], …]
func dots() -> Array:
	var l := []
	var p := roam.me()
	for q in cast: if q.pos.distance_to(p) < 900.0: l.append([Vector2(q.pos.x, q.pos.z), Color(0.35, 0.95, 0.65), ""])
	if roam.session == null: for f in foes: if not f.beat: l.append([Vector2(f.pos.x, f.pos.z), Color(1.0, 0.35, 0.65), ""])
	if dash and not bet.is_empty(): l.append([Vector2(dash.car.global_position.x, dash.car.global_position.z), Color(1.0, 0.16, 0.18), ""])
	return l


## Avance por la acera de la manzana de la carrera a pie
func g_along(p: Vector3) -> float: return roam.people.along(int(bet.b), p)
