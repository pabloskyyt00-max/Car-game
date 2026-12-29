extends Node3D
## Busca sitio para las casas: solares llanos junto a una carretera (arista=N) o fachadas largas y lisas (calle=a,b,c…)
var w: OpenWorld
var o := {"arista": "", "calle": ""}


func ray(a: Vector3, b: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 3))


func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if "=" in a: o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	w = OpenWorld.new()
	add_child(w)
	await w.load_world("aldamar", Vector3(0, 20, 1000))
	if o.arista != "":
		for i in o.arista.split(","): await lots(w.net.edges[int(i)])
	else:
		for i in o.calle.split(","): await walls(w.net.edges[int(i)])
	get_tree().quit()


func at(p: Vector3) -> void:
	await w.fill(p)
	for i in 3: await get_tree().physics_frame


func lots(e: RoadNet.Edge) -> void:
	var s := e.ia + 30.0
	var key := Vector2i(-9, -9)
	while s < e.length - e.ib - 30.0:
		var c := e.point(s)
		if w.key_of(c) != key:
			key = w.key_of(c)
			await at(c)
		for side in [1.0, -1.0]:
			var a := e.point(s - 13.0)
			var b := e.point(s + 13.0)
			if absf(a.y - b.y) > 1.0 or e.dir(s - 13.0).angle_to(e.dir(s + 13.0)) > 0.09: continue
			var lo := 1e9
			var hi := -1e9
			var bad := 0
			for i in 9:
				for j in 8:
					var q := e.side(s, side * (e.hw + 3.0 + j * 3.0)) + e.dir(s) * (i - 4) * 3.2
					var h := ray(q + Vector3(0, 60, 0), q - Vector3(0, 40, 0))
					if h.is_empty():
						bad += 1
						continue
					lo = minf(lo, h.position.y - c.y)
					hi = maxf(hi, h.position.y - c.y)
					var l := w.net.locate(h.position, 30.0)
					if not l.is_empty() and l[0] != e and l[3] < l[0].hw + 3.0: bad += 5
			if bad > 0 or hi > 0.6 or lo < -3.2: continue
			var trees := 0
			var m := e.side(s, side * (e.hw + 13.0))
			for k in w.chunks: for t in w.chunks[k].inst: if String(t[0]).begins_with("tree") and t[1].is_inside_tree():
				var mm: MultiMesh = t[1].multimesh
				for i in mm.instance_count: if Vector2(mm.get_instance_transform(i).origin.x + t[1].position.x - m.x, mm.get_instance_transform(i).origin.z + t[1].position.z - m.z).length() < 15.0: trees += 1
			print("SOLAR %s e=%d s=%.0f lado=%d  pos %.0f,%.1f,%.0f  desnivel %.1f a %.1f  árboles %d" % [e.name, e.i, s, side, m.x, c.y, m.z, lo, hi, trees])
		s += 15.0
		if int(s) % 5 == 0: await get_tree().physics_frame


func walls(e: RoadNet.Edge) -> void:
	await at(e.point(e.length * 0.5))
	for side in [1.0, -1.0]:
		var run := 0
		var d0 := -1.0
		var s := e.ia
		while s <= e.length - e.ib + 1.0:
			var f := e.side(s, side * (e.hw + 0.8))
			var out := (e.side(s, side * 10.0) - e.side(s, 0.0)).normalized()
			var d := []
			for y in [0.9, 2.5, 4.0]:
				var h := ray(f + Vector3(0, y, 0), f + Vector3(0, y, 0) + out * 30.0)
				d.append(-1.0 if h.is_empty() or absf(h.normal.y) > 0.1 or h.normal.dot(-out) < 0.99 else (h.position - f).dot(out))
			var good: bool = d[0] > 1.0 and absf(d[0] - d[1]) < 0.4 and absf(d[0] - d[2]) < 0.4
			if good and (run == 0 or absf(d[0] - d0) < 0.05): run += 1
			else:
				if run >= 14: print("FACHADA %s e=%d s=%.0f lado=%d largo %d a %.1f m del bordillo" % [e.name, e.i, s - run * 0.5 - 0.5, side, run, d0])
				run = 1 if good else 0
			d0 = d[0]
			s += 1.0
		if run >= 14: print("FACHADA %s e=%d s=%.0f lado=%d largo %d a %.1f m" % [e.name, e.i, s - run * 0.5 - 0.5, side, run, d0])
