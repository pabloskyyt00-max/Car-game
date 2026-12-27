extends Node
## Quedadas en el mundo, sin gráficos. Uso: -- sitio=0-4 [calidad=4]
## Comprueba el terreno de cada plaza, que nada se solape, que se puede entrar conduciendo, el círculo, los golpes, el público y la recogida.
var bad := 0
var g: Roam


func ok(c: bool, t: String) -> void:
	print("  bien  " if c else "FALLO  ", t)
	if not c: bad += 1


func _ready() -> void:
	var o := {"sitio": "0", "calidad": "2", "tema": "tuning"}
	for a in OS.get_cmdline_user_args(): if "=" in a: o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	SaveGame.set_block_signals(true)
	SaveGame.data = SaveGame._defaults()
	Settings.set_quality(int(o.calidad))
	g = Roam.new()
	add_child(g)
	var cfg := Roam.default_roam()
	cfg.merge({"vehicle": "hoshiro_ronin", "trial": true, "uid": 0, "start": 0, "seed": 7, "traffic": 0.0, "weather": 0, "hour": 22.0, "hour_speed": 0.0}, true)
	await g.build(cfg)
	var k := int(o.sitio)
	var pl: Dictionary = Meets.PLACES[k]
	print("== ", pl.name)
	g.meets.open = [{"ed": 77, "place": k, "theme": o.tema, "seed": hash([77, k]), "key": "x"}]
	g.meets.ed = Meets.edition(g.meets.clock())
	var other: int = (k + 1) % 5 if k != 0 else 2      # se llega desde otra quedada, que se recoge mientras se monta esta (la 1 está junto a la salida)
	g.meets.open.append({"ed": 77, "place": other, "theme": o.tema, "seed": hash([77, other]), "key": "y"})
	await g.travel(g.meets.gate(g.meets.open[1]))
	ok(g.meets.live.has("y"), "montada la primera")
	await g.travel(g.meets.gate(g.meets.open[0]))
	ok(g.meets.live.has("x"), "montada al llegar")
	if not g.meets.live.has("x"):
		get_tree().quit(1)
		return
	var m: Meet = g.meets.live.x
	for i in 90: await get_tree().physics_frame
	var full := 0
	for w in pl.rows: full += int(w[3])
	ok(m.cars.size() == mini(Meet.room(), full) and not m.cars.has(null), "%d coches aparcados" % m.cars.size())
	var sp := g.get_world_3d().direct_space_state
	# cada coche: suelo llano, sin muros dentro, sin tocar a otro
	var tilt := 0.0
	var gap := 0.0
	for c: Car in m.cars:
		tilt = maxf(tilt, rad_to_deg(acos(clampf(c.global_basis.y.y, -1, 1))))
		for w in c.wheels:
			var at := c.global_transform * Vector3(w.anchor.x, 0, w.anchor.z)
			gap = maxf(gap, absf(at.y - float(m._floor(at.x, at.z)[0])))
		var q := PhysicsShapeQueryParameters3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(c.spec.dimensions.x + 0.5, c.spec.dimensions.y * 0.7, c.spec.dimensions.z + 0.4)
		q.shape = b
		q.transform = c.global_transform * Transform3D(Basis(), Vector3(0, c.spec.dimensions.y * 0.55 + 0.1, (float(c.spec.vis.z_front) + float(c.spec.vis.z_rear)) * 0.5))
		q.collision_mask = 2 | 4 | 16
		q.exclude = [c.get_rid()]
		for h in sp.intersect_shape(q, 6): ok(false, "%s choca con %s (%s) en %s" % [c.spec.id, h.collider.name, h.collider.collision_layer, c.global_position.snapped(Vector3.ONE * 0.1)])
	ok(tilt < 7.0 and gap < 0.09, "terreno: inclinación %.1f°, rueda más levantada %.0f mm" % [tilt, gap * 1000.0])
	# el mobiliario no está metido en paredes
	for n in [["dj", Vector3(6.4, 2.0, 1.6)], ["truck", Vector3(4.6, 2.0, 4.2)]]:
		var q := PhysicsShapeQueryParameters3D.new()
		var b := BoxShape3D.new()
		b.size = n[1]
		q.shape = b
		var a := m._on_ground(Meet.spot(pl[n[0]]))
		q.transform = a * Transform3D(Basis(), Vector3(0, 1.35, 0.0 if n[0] == "dj" else 1.3))
		q.collision_mask = 2 | 4
		for h in sp.intersect_shape(q, 12): if not m.is_ancestor_of(h.collider): ok(false, "%s tapado por %s" % [n[0], "%s %s capa %d, forma %s" % [h.collider.name, h.collider.global_position, h.collider.collision_layer, h.collider.get_child(0).shape]])
	for t in pl.tents:
		var q := PhysicsShapeQueryParameters3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(3.0, 1.9, 3.0)
		q.shape = b
		q.transform = m._on_ground(Meet.spot(t)) * Transform3D(Basis(), Vector3(0, 1.4, 0))
		q.collision_mask = 2 | 4
		for h in sp.intersect_shape(q, 12): ok(false, "carpa %s tapada por %s" % [t, h.collider.name])
	# público
	var mine := g.people.folk.filter(func(w: People.Person) -> bool: return w.tag == 2)
	var inside := 0
	for w in mine:
		for c: Car in m.cars:
			var l := c.to_local(w.pos)
			if absf(l.x) < c.spec.dimensions.x * 0.5 and l.z > float(c.spec.vis.z_front) and l.z < float(c.spec.vis.z_rear): inside += 1
	ok(mine.size() >= m._rows.size() * 0.9 and mine.all(func(w: People.Person) -> bool: return w.grounded), "gente: %d de %d en su sitio" % [mine.size(), m._rows.size()])
	ok(inside == 0, "%d personas metidas en un coche" % inside)
	if pl.has("walk"): ok(g.people.folk.filter(func(w: People.Person) -> bool: return w.tag == 0 and w.pos.z > 1487.0 and w.pos.distance_to(m.hub.origin) < 48.0).is_empty(), "nadie pasea entre los coches")
	# entrar conduciendo: de la puerta al círculo, a paso de peatón y sin tocar nada
	var hits := [0]
	g.player.collided.connect(func(dv: float, _p: Vector3) -> void:
		if dv < 0.4: return
		hits[0] += 1
		print("  golpe a ", g.player.global_position))
	var asked := []
	g.meet_wanted.connect(func(x: Meet) -> void: asked.append(x))
	g.pilot = true
	var pts := m.way_in()
	var t := 0.0
	var i := 0
	while t < 45.0 and asked.is_empty():
		var p := g.player.global_position
		while i < pts.size() - 1 and Vector2(pts[i].x - p.x, pts[i].z - p.z).length() < 4.5: i += 1
		var l := g.player.to_local(pts[i])
		var last := i == pts.size() - 1
		var d := Vector2(pts[-1].x - p.x, pts[-1].z - p.z).length()
		var want := 0.0 if last and d < 1.3 else (minf(5.0, 1.2 + d * 0.5) if last else 5.5)
		g.pilot_input = [clampf(atan2(l.x, -l.z) * 1.8, -1, 1), clampf((want - g.player.speed) * 0.5, 0, 0.6), clampf((g.player.speed - want) * 0.6, 0, 1) if want > 0.0 else 1.0]
		await get_tree().physics_frame
		t += 1.0 / 120.0
		if OS.has_environment("VER") and int(t * 120) % 120 == 0: print("t %.0f v %.1f i %d d %.1f in %s marcha %d congelado %s manos %s rpm %.0f" % [t, g.player.speed, i, d, g.pilot_input, g.player.gear, g.player.freeze, g.player.frozen_controls, g.player.rpm()], " fm %.1f omegas %s y %.2f suelo %.2f contacto %s" % [g.player.input.handbrake, g.player.wheels.map(func(w: WheelState) -> float: return snappedf(w.omega, 0.1)), g.player.global_position.y, m._floor(g.player.global_position.x, g.player.global_position.z)[0], g.player.wheels.map(func(w: WheelState) -> bool: return w.contact)], " sueño %s lv %s" % [g.player.sleeping, g.player.linear_velocity])
	ok(asked.size() == 1 and asked[0] == m, "al parar en el círculo se abre la quedada (%.0f s, a %.1f m)" % [t, m.near()])
	ok(hits[0] == 0, "%d golpes al entrar" % hits[0])
	g.pilot_input = [0, 0, 1]
	for f in 60: await get_tree().physics_frame
	ok(asked.size() == 1, "no se vuelve a abrir sola")
	# acelerones y golpes
	var cheer := g.people.cheer(g.player.global_position, 34.0, 1.0)
	ok(cheer > 0, "%d personas animan" % cheer)
	Meets._edit(m.o).fame = 20
	var c: Car = m.cars[0]
	m.bumped(c.to_global(Vector3(c.spec.dimensions.x * 0.5, 0.6, 0)), 2.0)
	m.bumped(c.to_global(Vector3(c.spec.dimensions.x * 0.5, 0.6, 0)), 2.0)
	ok(Meets.fame() == 17 and m.touched.size() == 1, "tocar un coche cuesta fama una sola vez")
	m.bumped(g.player.to_global(Vector3(0, 0, -2)), 2.0)
	ok(m.touched.size() == 1, "un golpe con otra cosa no cuenta")
	m.rev(0, 1.0)
	for f in 30: m.rev(0, 1.0)
	ok(c.audio != null and c.rpm() > c.spec.redline * 0.6, "el motor sube a %d rpm" % c.rpm())
	m.hush(0)
	# recogida
	var n0 := g.people.folk.size()
	g.pilot_input = []
	print("  cota ", m.hub.origin.y)
	await g.travel(Transform3D(Basis(), Vector3(-5.4, 16.0, 1040.0) if k != 1 else Vector3(-840, 24.5, 290)))
	for f in 90: await get_tree().process_frame
	ok(g.meets.live.is_empty() and g.people.folk.filter(func(w: People.Person) -> bool: return w.tag == 2).is_empty() and g.people.shut.is_empty(), "al alejarse se recoge todo")
	print("SITIO %d: %s" % [k, "CORRECTO" if bad == 0 else "%d FALLOS" % bad])
	get_tree().quit(bad)
