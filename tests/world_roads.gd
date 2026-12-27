extends Node3D
## Repasa las 222 carreteras del mundo abierto con rayos: suelo continuo, a su altura, de asfalto y sin obstáculos en los carriles.
## Con «flujo» mide cuánto cuesta ir cargando losetas a 250 km/h.
func _ready() -> void:
	var w := OpenWorld.new()
	add_child(w)
	var bad := 0
	if "flujo" in OS.get_cmdline_user_args():
		await w.load_world("aldamar", Vector3(2000, 30, 500))
		var tr := w.net.trace(w.net.route(Vector3(1990, 40, 600), Vector3(-1900, 30, -100)), 5.0)
		var t := []
		var s := 0.0
		var len := 0.0
		for i in tr.size() - 1: len += tr[i].distance_to(tr[i + 1])
		w.set_process(false)
		var k := 0
		var hole := 0
		while k < tr.size() - 1:
			var t0 := Time.get_ticks_usec()
			w.update(tr[k])
			w._process(1.0 / 60.0)
			t.append((Time.get_ticks_usec() - t0) / 1000.0)
			await get_tree().process_frame
			if not w.solid_at(tr[k]): hole += 1
			s += 70.0 / 60.0
			while k < tr.size() - 1 and s > tr[k].distance_to(tr[k + 1]):
				s -= tr[k].distance_to(tr[k + 1])
				k += 1
		var sum := 0.0
		for v in t: sum += v
		t.sort()
		print("flujo: %.1f km, %d fotogramas · media %.2f ms · percentil 99 %.1f ms · peor %.1f ms · fotogramas sin suelo %d" % [len / 1000.0, t.size(), sum / t.size(), t[int(t.size() * 0.99)], t[-1], hole])
		get_tree().quit(1 if hole > 0 else 0)
		return
	w.net = RoadNet.load_id("aldamar")
	w.id = "aldamar"
	for x in 20:
		for z in 20:
			if not FileAccess.file_exists("res://assets/world/aldamar/c_%02d_%02d.bin" % [x, z]): continue
			for q in w._parse("c_%02d_%02d.bin" % [x, z]).cols:
				var sh := ConcavePolygonShape3D.new()
				sh.backface_collision = int(q[0]) >= 100
				sh.set_faces(q[1])
				var b := StaticBody3D.new()
				b.collision_layer = 2 if int(q[0]) >= 100 else 1
				b.set_meta("surface", int(q[0]))
				var cs := CollisionShape3D.new()
				cs.shape = sh
				b.add_child(cs)
				add_child(b)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var sp := get_world_3d().direct_space_state
	var rays := 0
	var why := {}
	var ex := []
	var note := func(kind: String, e: RoadNet.Edge, s: float, lat: float, v: float) -> void:
		why[kind] = int(why.get(kind, 0)) + 1
		if ex.size() < 14: ex.append("%s: tramo %d %s a %.0f m, lateral %.1f (%.2f) en %s" % [kind, e.i, e.name, s, lat, v, e.side(s, lat).round()])
	for e in w.net.edges:
		var lats := [0.0] if e.type != 3 else []
		for l in e.lanes: lats.append_array([float(l), -float(l), float(l) + 1.0, -float(l) - 1.0])
		var s := e.ia
		while s < e.length - e.ib:
			for lat: float in lats:
				var p := RoadNet.level(e, e.side(s, lat))
				var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 2.5, 0), p - Vector3(0, 3, 0), 3))
				rays += 1
				if h.is_empty(): note.call("agujero", e, s, lat, 0.0)
				elif h.collider.collision_layer == 2: note.call("obstáculo", e, s, lat, h.position.y - p.y)
				elif absf(h.position.y - p.y) > 0.18: note.call("altura", e, s, lat, h.position.y - p.y)
				elif int(h.collider.get_meta("surface")) != 0: note.call("fuera del asfalto", e, s, lat, h.collider.get_meta("surface"))
				var n := e.side(minf(s + 5.0, e.length - e.ib), lat)
				n = RoadNet.level(e, n)
				var f := sp.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.6, 0), n + Vector3(0, 0.6, 0), 3))
				rays += 1
				if not f.is_empty(): note.call("choque de frente", e, s, lat, f.position.y - p.y)
			s += 5.0
	# el paso por las glorietas y los cruces
	for r in w.net.meta.routes.size():
		var tr := w.net.trace(w.net.route(Vector3(-600, 13, 1130), [Vector3(2086, 47, 266), Vector3(367, 47, -898), Vector3(-1943, 29, -186), Vector3(949, 110, -1655), Vector3(-945, 362, -2305), Vector3(-560, 24, 215), Vector3(20, 6, 1484), Vector3(600, 13, 1130)][r]), 3.0)
		for k in tr.size() - 1:
			var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(tr[k] + Vector3(0, 2.5, 0), tr[k] - Vector3(0, 3, 0), 3))
			rays += 1
			if h.is_empty() or h.collider.collision_layer == 2 or absf(h.position.y - tr[k].y) > 0.6:
				why["recorrido"] = int(why.get("recorrido", 0)) + 1
				if ex.size() < 20: ex.append("recorrido %d en %s: %s" % [r, tr[k].round(), "agujero" if h.is_empty() else "%.2f" % (h.position.y - tr[k].y)])
	for q in ex: print("  ", q)
	for k in why: bad += why[k]
	print("carreteras: %d rayos en %d tramos · fallos %s" % [rays, w.net.edges.size(), why])
	get_tree().quit(1 if bad else 0)
