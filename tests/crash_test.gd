extends Node3D
## Golpes que se ven: -- foto=<id,id> golpes=<lista> [prefijo=…] | prueba=datos|catalogo|vivo|taller|cinta [parte= de=]
var bad := 0


func ok(c: bool, t: String) -> void:
	if not c: bad += 1
	if not c or not _quiet: print(("bien   " if c else "FALLO  ") + t)
var _quiet := false


## Golpes con nombre, a la medida de cada coche
static func hit(sp: VehicleSpec, k: String, dv: float) -> Array:
	var pan := ZoneMap.panels(sp.id)
	var f := float(pan.bz[0])
	var r := float(pan.bz[1])
	var x := sp.dimensions.x * 0.46
	match k:
		"morro": return Crash.make(Vector3(0, 0.5, f + 0.03), Vector3(0, 0, 1), 0.6, dv, 1.0)
		"izq": return Crash.make(Vector3(-x * 0.75, 0.5, f + 0.12), Vector3(0.35, 0, 0.94).normalized(), 0.12, dv, 3.0)
		"dcha": return Crash.make(Vector3(x * 0.75, 0.5, f + 0.12), Vector3(-0.35, 0, 0.94).normalized(), 0.12, dv, 3.0)
		"cola": return Crash.make(Vector3(0.2, 0.55, r - 0.03), Vector3(0, 0, -1), 0.5, dv, 1.0)
		"puerta": return Crash.make(Vector3(-x, 0.6, -0.1), Vector3(1, 0, 0), 0.15, dv, 4.0)
		"puertad": return Crash.make(Vector3(x, 0.6, -0.1), Vector3(-1, 0, 0), 0.15, dv, 4.0)
		"roce": return Crash.make(Vector3(-x, 0.55, 0.3), Vector3(1, 0, 0), 0.8, 0.5, 20.0)
		"techo": return Crash.make(Vector3(0.1, sp.dimensions.y - 0.05, 0.1), Vector3(0, -1, 0), 0.3, dv, 3.0)
	return []


func _ready() -> void:
	var o := {"foto": "", "golpes": "morro:6", "prefijo": "golpe", "prueba": "", "parte": "0", "de": "1", "calidad": "2", "lejos": "0", "vista": "0"}
	for a in OS.get_cmdline_user_args(): if "=" in a: o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	SaveGame.set_block_signals(true)
	Settings.data.quality = int(o.calidad)
	if o.foto != "": await shoot(o)
	else: await call("_" + o.prueba, o)
	print("RESULTADO %s: %s" % [o.prueba if o.prueba else "foto", "CORRECTO" if bad == 0 else "%d FALLOS" % bad])
	get_tree().quit(bad)


func shoot(o: Dictionary) -> void:
	var we := WorldEnvironment.new()
	var en := Environment.new()
	en.background_mode = Environment.BG_SKY
	en.sky = Sky.new()
	en.sky.sky_material = ProceduralSkyMaterial.new()
	en.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = en
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.7, 0)
	sun.shadow_enabled = true
	sun.light_energy = 1.4
	add_child(sun)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	pm.material = StandardMaterial3D.new()
	(pm.material as StandardMaterial3D).albedo_color = Color(0.30, 0.30, 0.31)
	fl.mesh = pm
	add_child(fl)
	var cam := Camera3D.new()
	cam.fov = 38
	add_child(cam)
	cam.make_current()
	var n := 0
	for id in String(o.foto).split(","):
		var hs := []
		var sp := VehicleSpec.load_id(id)
		for g in String(o.golpes).split(","): Crash.add(hs, hit(sp, g.get_slice(":", 0), float(g.get_slice(":", 1))))
		var l := Look.of({"paint": [0, 1, 5, 6, 3, 9][n % 6], "hits": hs, "pattern": 1 if n % 2 else 0, "c2": 0, "wing": 3 if o.has("aleron") else 0})
		var c := Car.still(id, l) if o.lejos == "0" else Car.still(id, l)
		add_child(c)
		c.pose_still()
		print(id, " estado ", Crash.state(hs, id), " nivel ", Crash.level(hs))
		for v in String(o.vista).split("+"):
			var a: Array = [[-0.62, 5.6, 1.35], [2.5, 5.6, 1.35], [0.0, 4.6, 1.1], [-1.55, 5.4, 1.0], [-0.5, 3.0, 1.5], [1.55, 5.4, 1.0]][int(v)]
			var d := Vector3(sin(a[0]), 0, -cos(a[0])) * float(a[1])
			cam.position = d + Vector3(0, a[2], 0)
			cam.look_at(Vector3(0, 0.55, 0))
			RenderingServer.render_loop_enabled = false      # sin --fixed-fps no vale
			for i in 4: await get_tree().process_frame
			RenderingServer.render_loop_enabled = true
			for i in 2: await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s_%s_%s.png" % [o.prefijo, id, v])
		c.free()
		n += 1


# --- Datos --------------------------------------------------------------------------------------------------------------------
func _datos(_o: Dictionary) -> void:
	var sp := VehicleSpec.load_id("tarvos_seren_gt")
	var l := []
	var last := {}
	var up := true
	for i in 12:
		Crash.add(l, hit(sp, "morro", 1.6))
		var s := Crash.state(l, sp.id)
		if last.size(): for k in ["front", "hood", "wing"]: up = up and int(s[k]) >= int(last[k])
		last = s
	ok(l.size() == 1, "doce golpes en el mismo sitio son uno (%d)" % l.size())
	ok(up and int(last.front) == 2 and int(last.hood) == 2, "a base de golpes se cae el parachoques y luego el capó: %s" % last)
	ok(float(l[0][6]) <= 0.34, "la hondura tiene tope: %.2f" % l[0][6])
	for i in 200: Crash.add(l, Crash.make(Vector3(randf_range(-0.9, 0.9), 0.5, randf_range(-2, 2)), Vector3(1 if i % 2 else -1, 0, 0), 0.1, randf_range(0.5, 5.0), 3.0))
	ok(l.size() <= Crash.MOST, "la lista no crece sin fin: %d" % l.size())
	ok(Crash.checked(l).size() == l.size(), "lo que hace el juego pasa su propio control")
	ok(Crash.checked(JSON.parse_string(JSON.stringify(l))) == Crash.checked(l), "guardar y cargar no cambia nada")
	ok(var_to_bytes(l).size() < 4000, "lo que ocupa por la red: %d bytes" % var_to_bytes(l).size())
	for t in [null, 3, "x", [1, 2], [[1, 2, 3]], [["a", 0, 0, 0, 0, 1, 0, 0, 0, 0, 0]], [[NAN, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0]], [[INF, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0]], [[9, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0]], [[0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]], {"a": 1}]:
		ok(Crash.checked(t).is_empty(), "no se cuela %s" % str(t))
	var wild := Crash.checked([[0, 0.5, -2, 0, 0, 9, 99, 99, 99, 1e9, 99]])
	ok(wild.size() == 1 and wild[0][6] <= 0.34 and wild[0][7] <= 1.0 and is_equal_approx(wild[0][5], 1.0), "lo exagerado se recorta: %s" % [wild])
	# el taller, el mercado y el aspecto
	var c := Career.new_car(sp.id, 2)
	ok(Career.repair_cost(c) == 0, "nuevo no cuesta nada")
	c.hits = [hit(sp, "morro", 6.0)]
	var one := Career.part_cost(c, "aero")
	Crash.add(c.hits, hit(sp, "puerta", 5.0))
	var two := Career.part_cost(c, "aero")
	ok(one > 0 and two > one, "la chapa se paga: %d Cr un golpe, %d dos" % [one, two])
	ok(Career.damage_level(c) > 0.05, "cuenta como daño: %.2f" % Career.damage_level(c))
	ok(Look.of_car(c).hits.size() == 2, "el aspecto del coche los lleva")
	ok(Look.checked(Look.of_car(c)).hits.size() == 2, "y por la red también")
	var m := Market.checked(JSON.parse_string(JSON.stringify(Market.parcel(c))))
	ok(m.get("hits", []).size() == 2, "se vende con sus golpes")
	ok(not Market.checked(Market.parcel(Career.new_car(sp.id, 2))).has("hits"), "sin golpes no lleva lista")
	# la cinta
	var t := Tape.new()
	t.actors = {1: {"car": sp.id, "look": Look.of({}), "name": "", "tune": {}, "me": true, "cop": -1}}
	t.dents = [[5.0, 1, hit(sp, "morro", 6.0)], [12.0, 1, hit(sp, "cola", 6.0)], [20.0, 1, hit(sp, "puerta", 6.0)]]
	t.chunks = [{"t": 10.0, "ids": PackedInt32Array([1])}]
	var r := t.slice(10.0, 15.0)
	ok(r.actors[1].look.hits.size() == 1 and r.dents.size() == 1 and float(r.dents[0][0]) == 12.0, "un trozo de cinta empieza con los golpes de antes y trae los suyos")
	ok(t.actors[1].look.hits.is_empty(), "y no toca la cinta entera")


# --- Todo el catálogo ---------------------------------------------------------------------------------------------------------
func _seen(c: Car) -> Array:
	var r := []
	for m: MeshInstance3D in c.visual.find_children("*", "MeshInstance3D", true, false):
		if not m.is_queued_for_deletion(): r.append([m.get_path(), m.visible, m.mesh])
	return r


func _catalogo(o: Dictionary) -> void:
	_quiet = true
	var ids := VehicleSpec.list_ids()
	var n := 0
	var slow := 0.0
	var none := []      # sin parachoques de fábrica
	for i in ids.size():
		if i % int(o.de) != int(o.parte): continue
		var id: String = ids[i]
		var c := Car.still(id, Look.of({"paint": 2, "wing": 2}))
		add_child(c)
		c.pose_still()
		var before := _seen(c)
		var low := 9.0
		for m: MeshInstance3D in c.visual.find_children("*", "MeshInstance3D", true, false): if m.mesh and m.mesh.get_surface_count() and not String(m.get_parent().name).contains("Wheel"): low = minf(low, (c.visual.global_transform.affine_inverse() * m.global_transform * m.mesh.get_aabb()).position.y)
		var sp := c.spec
		var hard := []
		for g in [["morro", 20.0], ["cola", 13.0], ["puerta", 7.0], ["puertad", 2.6], ["techo", 5.0]]: Crash.add(hard, hit(sp, g[0], g[1]))
		var t0 := Time.get_ticks_usec()
		var cv := CrashVisual.of(c.visual)
		cv.restore([hit(sp, "morro", 6.0), hit(sp, "cola", 6.5)])
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		slow = maxf(slow, ms)
		var pan := ZoneMap.panels(id)
		for k in ["front", "rear"]:
			if not cv.parts.has(k): none.append("%s (%s)" % [id, k])
			if cv.parts.has(k): ok(cv.parts[k].get_child_count() > 0, "%s: %s sin nada" % [id, k])
		cv.restore(hard)
		ok(cv.parts.is_empty() or cv.parts.keys() == ["wing"], "%s: sigue colgando %s" % [id, cv.parts.keys()])
		ok(int(cv.state.front) == 2 and int(cv.state.rear) == 2, id + ": parachoques")
		if pan.get("h"): ok(int(cv.state.hood) == 2, id + ": capó")
		var box := AABB()
		var pts := 0
		for s: Crumple.Sheet in cv.sheets:
			if s.node == null or not s.node.visible: continue
			for p: Vector3 in s.v if s.ready else PackedVector3Array():
				if not p.is_finite(): bad += 1; print("FALLO  %s: vértice perdido" % id); break
				box = AABB(p, Vector3.ZERO) if pts == 0 else box.expand(p)
				pts += 1
		ok(pts > 1000, "%s: %d vértices" % [id, pts])
		ok(box.size.x < sp.dimensions.x + 0.6 and box.size.z < sp.dimensions.z + 0.6 and box.position.y > minf(low, 0.0) - 0.3, "%s: la chapa se sale %s, de fábrica llega a %.2f" % [id, box, low])
		cv.clear()
		await get_tree().process_frame
		ok(_seen(c) == before, "%s: reparado no queda como estaba" % id)
		c.free()
		n += 1
	ok(none.size() <= 2, "coches sin nada que colgar: %s" % [none])
	print("Sin parachoques: %s" % [none])
	print("Coches: %d. Lo que más tarda en rehacerse: %.0f ms" % [n, slow])


# --- Contra una pared, de verdad -----------------------------------------------------------------------------------------------
func _wall(at: Vector3, size: Vector3) -> StaticBody3D:
	var w := StaticBody3D.new()
	w.collision_layer = 2
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	w.add_child(cs)
	add_child(w)
	w.position = at
	return w


func _vivo(_o: Dictionary) -> void:
	var g := StaticBody3D.new()
	g.collision_layer = 1
	g.set_meta("surface", 0)
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	g.add_child(cs)
	add_child(g)
	_wall(Vector3(0, 1.5, -40), Vector3(30, 3, 1))
	var side := _wall(Vector3(103, 1.5, -100), Vector3(1, 3, 400))
	for id in ["tarvos_seren_gt", "hoshiro_oni", "brennard_colossus"]:
		var c := Car.create(id, {"paint": 1}, true, "Tú")
		add_child(c)
		c.damage_enabled = true
		var got := []
		c.dented.connect(func(h: Array) -> void: got.append(h))
		c.place(Transform3D(Basis(), Vector3(0, 0.05, 0)))
		CrashVisual.of(c.visual).warm()
		for i in 30: await get_tree().physics_frame
		while c.visual.crash._task >= 0: await get_tree().process_frame
		ok(c.hits().is_empty(), id + ": quieto no se abolla")
		c.linear_velocity = Vector3(0, 0, -16)
		var worst := 0.0
		for i in 240:
			var t0 := Time.get_ticks_usec()
			await get_tree().process_frame
			worst = maxf(worst, (Time.get_ticks_usec() - t0) / 1000.0)
		var t1 := Time.get_ticks_msec()
		while c.visual.crash and (c.visual.crash._task >= 0 or c.visual.crash._more or c.visual.crash._queue.size() > 0) and Time.get_ticks_msec() - t1 < 4000: await get_tree().process_frame
		ok(got.size() > 0 and c.hits().size() > 0, "%s a 58 km/h contra un muro: %d golpes" % [id, got.size()])
		if c.hits().is_empty(): continue
		var h: Array = c.hits()[0]
		ok(h[2] < c.spec.front_z and h[5] > 0.7, "%s: delante y hacia atrás: %s" % [id, h])
		ok(int(c.visual.crash.state.front) == 2, "%s: sin parachoques delantero (%s) %s" % [id, c.visual.crash.state, got])
		ok(Bits._now != null and Bits._now._parts.size() > 0, id + ": la pieza está en el suelo")
		for q in Bits._now._parts: ok(q[0].position.y > -0.3 and q[0].position.y < 1.5 and absf(q[0].position.z) < 60.0, "%s: pieza en %s" % [id, q[0].position])
		ok(c.audio._smash != null, id + ": ha sonado")
		print("       fotograma más largo %.0f ms; del golpe a verlo, %s ms" % [worst, c.visual.crash.get_meta("late", [])])
		# lo que se guarda
		SaveGame.data.garage.append(Career.new_car(id, 1))
		var e: Dictionary = SaveGame.data.garage[-1]
		e.uid = 7000 + SaveGame.data.garage.size()
		Career.store_condition(int(e.uid), c, 1.0)
		ok(e.get("hits", []).size() == c.hits().size(), id + ": se guarda con sus golpes")
		SaveGame.data.money = 10000000
		var cost := Career.repair_cost(e)
		var can := Career.repair(int(e.uid))
		ok(cost > 0 and can and not e.has("hits") and Career.repair_cost(e) == 0, "%s: arreglarlo cuesta %d Cr y queda como nuevo (%s, %s, quedan %d, %s)" % [id, cost, can, e.has("hits"), Career.repair_cost(e), e.dmg])
		c.repair()
		ok(c.hits().is_empty() and c.visual.crash.sheets.is_empty(), id + ": reparado en boxes, sin golpes")
		# rozando un muro largo
		got.clear()
		c.place(Transform3D(Basis(), Vector3(102.5 - c.spec.dimensions.x * 0.5 - 0.15, 0.05, 80)))
		c.linear_velocity = Vector3(1.2, 0, -30)
		for i in 150: await get_tree().process_frame
		var rub := got.filter(func(q: Array) -> bool: return q[3] < -0.5 and q[10] > 0.25)
		ok(rub.size() > 0, "%s: rozar el muro deja la pintura en él (%d de %d)" % [id, rub.size(), got.size()])
		ok(int(Crash.state(c.hits(), id).front) < 2, id + ": rozar no arranca el parachoques: %s" % [c.hits()])
		c.queue_free()
		await get_tree().process_frame
	side.queue_free()
	# apagado en los ajustes
	Settings.data.dents = false
	var q := Car.create("hoshiro_oni", {"hits": [hit(VehicleSpec.load_id("hoshiro_oni"), "morro", 9.0)]}, true, "Tú")
	add_child(q)
	q.place(Transform3D(Basis(), Vector3(0, 0.05, 0)))
	q.linear_velocity = Vector3(0, 0, -16)
	for i in 200: await get_tree().process_frame
	ok(q.hits().is_empty(), "con los golpes a la vista apagados, no se ven")
	Settings.data.dents = true
	q.queue_free()
	await get_tree().process_frame


## Cuánto cuesta cada parte del trabajo
func _coste(_o: Dictionary) -> void:
	for id in ["tarvos_seren_gt", "hoshiro_oni"]:
		var c := Car.still(id, Look.of({"paint": 2}))
		add_child(c)
		var cv := CrashVisual.of(c.visual)
		cv.tame = true
		cv._collect()
		var t := Time.get_ticks_usec()
		var n := 0
		for s: Crumple.Sheet in cv.sheets:
			Crumple.open(s)
			n += s.v0.size()
		print("%s: %d chapas, %d vértices, abrir %.0f ms" % [id, cv.sheets.size(), n, (Time.get_ticks_usec() - t) / 1000.0])
		cv.hits = [hit(c.spec, "morro", 18.0)]
		cv._queue = cv.hits.duplicate()
		cv._begin()
		var by := {}
		while cv._work.size() > 0:
			var q: Array = cv._work.back()
			var k := "%d %s" % [q[0], q[1] if q[0] in [1, 2, 3] else ""]
			t = Time.get_ticks_usec()
			cv._crunch(1)
			by[k] = by.get(k, 0.0) + (Time.get_ticks_usec() - t) / 1000.0
		t = Time.get_ticks_usec()
		cv._finish()
		print("coste ", by, " poner %.0f ms" % ((Time.get_ticks_usec() - t) / 1000.0))
		c.free()


# --- En el mundo abierto: contra el tráfico, y después en la repetición -----------------------------------------------------------
func _until(f: Callable, secs: float) -> bool:
	for i in int(secs * 60.0):
		if f.call(): return true
		await get_tree().process_frame
	return f.call()


func _busy(c: CrashVisual) -> bool: return c._task >= 0 or c._more or not c._queue.is_empty() or not c._work.is_empty()


## Fotos del momento. Solo se dibujan los últimos fotogramas: hace falta --fixed-fps
func _snap(g: Roam, tc: TrafficCar, o: Dictionary) -> void:
	var p := g.player
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 52
	for k in 3:
		for i in [9, 26, 60][k]: await get_tree().process_frame
		await _until(func() -> bool: return not _busy(p.visual.crash) and not _busy(tc.crash_vis), 3.0)
		var a := p.global_position.lerp(tc.global_position, 0.5)
		var f := -p.global_basis.z
		cam.global_position = a + p.global_basis.x * [5.0, -4.6, 3.2][k] + f * [1.5, 1.0, 2.8][k] + Vector3(0, [1.5, 1.7, 1.3][k], 0)
		cam.look_at(a + Vector3(0, 0.5, 0) if k < 2 else p.global_position + Vector3(0, 0.5, 0))
		cam.make_current()
		cam.reset_physics_interpolation()
		get_tree().paused = true
		RenderingServer.render_loop_enabled = true
		for i in 4: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [o.prefijo, k])
		RenderingServer.render_loop_enabled = false
		get_tree().paused = false
	g.rig.cam.make_current()
	cam.queue_free()


func _mundo(o: Dictionary) -> void:
	if o.has("retrato"): RenderingServer.render_loop_enabled = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	Settings.data.quality = int(o.calidad)
	var g := Roam.new()
	g.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(g)
	var c: Dictionary = Roam.default_roam()
	c.merge({"seed": 4, "traffic": 1.0, "police": 0, "look": Look.of({})}, true)      # sin los golpes que traiga la partida
	await g.build(c)
	var p := g.player
	ok(p.visual.crash != null and p.visual.crash.sheets.size() > 0, "la chapa se va leyendo al cargar")
	ok(await _until(func() -> bool: return g.traffic.cars.any(func(t: TrafficCar) -> bool: return t.driving and t.v > 4.0), 20.0), "hay tráfico")
	await _until(func() -> bool: return g.replay.can(), 14.0)
	var tc: TrafficCar = null
	var before := g.replay.clock
	for n in 6:
		for t in g.traffic.cars: if t.driving and t.v > 4.0 and (tc == null or tc.crash_vis == null): tc = t
		if tc == null: break
		var f := tc.forward()
		before = g.replay.clock
		p.place(Transform3D(Basis.looking_at(f, Vector3.UP), tc.global_position - f * (tc.half_len + 5.5) + Vector3(0, 0.15, 0)))
		p.linear_velocity = f * (tc.v + 17.0)
		await _until(func() -> bool: return is_instance_valid(tc) and tc.crash_vis != null, 2.5)
		if is_instance_valid(tc) and tc.crash_vis: break
		tc = null
	ok(tc != null, "le doy a un coche")
	if tc == null: return
	if o.has("retrato"): await _snap(g, tc, o)
	await _until(func() -> bool: return not _busy(tc.crash_vis) and not _busy(p.visual.crash), 4.0)
	ok(tc.crash_vis.hits.size() > 0 and tc.crash_vis.sheets.any(func(s: Crumple.Sheet) -> bool: return s.node != null), "y se queda abollado: %s" % [tc.crash_vis.state])
	var h: Array = tc.crash_vis.hits[0]
	ok(h[2] > 0.5 and h[5] < -0.3, "por detrás: %s" % [h])
	ok(p.hits().size() > 0, "y el mío también: %s" % [p.hits()])
	for i in 60: await get_tree().process_frame
	var mine := p.hits().duplicate(true)
	# la repetición: antes del golpe, sano; después, como quedó; al salir, igual
	var rp := g.replay
	ok(rp.tape.dents.size() > 0, "%d golpes en la cinta" % rp.tape.dents.size())
	rp.open()
	await get_tree().process_frame
	rp.seek(maxf(rp.a, before - 0.5))
	ok(p.hits().is_empty(), "antes del golpe el coche está entero")
	rp.play(true)
	ok(await _until(func() -> bool: return p.hits().size() > 0, 12.0), "al verlo pasar, se abolla")
	rp.seek(rp.b)
	ok(p.hits() == mine, "al final, como quedó (%d de %d)" % [p.hits().size(), mine.size()])
	rp.seek(rp.a)
	ok(p.hits().is_empty(), "y otra vez al principio, entero")
	rp.close()
	ok(p.hits() == mine, "al cerrar, el coche sigue con sus golpes")
	await get_tree().process_frame
	g.queue_free()
	await get_tree().process_frame


## Rehacer: los coches iguales no se estropean la malla unos a otros, y al rebobinar sale siempre lo mismo.
## Con golpes flojos solo se rompe un faro o un cristal y no se corta nada: ahí es donde se tocaban las listas compartidas.
func _rehacer(o: Dictionary) -> void:
	for id: String in String(o.get("coches", "tarvos_seren_gt,solenne_pico,kessin_540,norrland_nord_e,dunmore_bison")).split(","):
		var sp := VehicleSpec.load_id(id)
		var a := Car.still(id, {})
		var b := Car.still(id, {})
		add_child(a)
		add_child(b)
		await get_tree().process_frame
		var full := (a.visual.far.body_mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		for soft in [true, false]:
			var hs := []
			for g in [["izq", 3.0]] if soft else [["morro", 9.0], ["izq", 8.0], ["cola", 9.0], ["puerta", 8.0], ["techo", 9.0]]: Crash.add(hs, hit(sp, g[0], g[1]))
			var first := []
			var same := true
			var whole := true
			var grown := 0
			for turn: Car in [a, a, b, a, b]:
				var q := CrashVisual.of(turn.visual)
				q.clear()
				q.restore(hs)
				var now := []
				for s: Crumple.Sheet in q.sheets:
					if s.ready and (s.v.size() != s.v0.size() or s.n.size() != s.v.size() or s.c.size() != s.v.size()): whole = false
					if s.node and s.ix.size() >= 3 and s.node.mesh.get_surface_count() == 0: whole = false
					if s.kind == 2 and s.v.size() > full: grown += 1
					now.append("%s %d %s %d %d" % [s.key, s.surface, s.part, s.v.size(), s.ix.size()])
				if first.is_empty(): first = now
				elif first != now: same = false
			var st := Crash.state(hs, id)
			var t := "%s, golpe %s" % [id, "flojo" if soft else "fuerte"]
			ok(whole, t + ": todas las chapas se pueden pintar")
			ok(same, t + ": cinco veces, cinco iguales")
			ok(st.lamp.max() + st.pane.max() > 0 and (grown == 5 or not soft), t + ": con faros o cristales rotos en la versión ligera (%d; cortes %s)" % [grown, [st.front, st.rear, st.hood, st.mirror]])
		a.free()
		b.free()
