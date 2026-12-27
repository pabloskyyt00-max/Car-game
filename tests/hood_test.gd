extends Node3D
## Capós: -- [foto=id,id,…] [prefijo=…]. Sin foto, recorre el catálogo entero: abre, comprueba motor y tapa, cierra y mira que el coche quede como estaba.
var bad := 0


func ok(c: bool, t: String) -> void:
	if not c:
		bad += 1
		print("FALLO  ", t)


func _ready() -> void:
	var o := {"foto": "", "prefijo": "capo", "parte": "0", "de": "1"}
	for a in OS.get_cmdline_user_args(): if "=" in a: o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	SaveGame.set_block_signals(true)
	Settings.data.quality = 2
	if o.foto != "":
		await shoot(o)
		return
	var ids := VehicleSpec.list_ids()
	var why := {}
	var n := 0
	var worst := 0.0
	for i in ids.size():
		if i % int(o.de) != int(o.parte): continue
		var id: String = ids[i]
		var no := HoodKit.cannot(id, Look.of({}))
		if no != "":
			why[no] = why.get(no, []) + [id]
			continue
		var c := Car.still(id, Look.of({"paint": 3}))
		add_child(c)
		var before := mats(c)
		var t0 := Time.get_ticks_usec()
		var k := HoodKit.lift(c, true, true)
		worst = maxf(worst, (Time.get_ticks_usec() - t0) / 1000.0)
		ok(k != null, id + ": no se abre")
		if k:
			n += 1
			ok(k._was.size() > 1, id + ": no hay tapa que cortar")
			var lid: Node = k.hinge.get_child(0)
			var box := AABB()
			for q: MeshInstance3D in lid.get_children():
				var b := q.transform * q.mesh.get_aabb()
				box = b if box.size == Vector3.ZERO else box.merge(b)
			ok(box.size.z > 0.3 and box.size.x > 0.5, "%s: tapa de %s" % [id, box.size])
			var hi := 0.0      # lo más alto de la chapa del lado de la tapa: lo que hay detrás de la bisagra (luna, techo) no se mueve
			for q: MeshInstance3D in lid.get_children():
				for v: Vector3 in q.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
					var u := q.transform * v
					if absf(u.x) < 0.45 and (u.z - k.hinge.position.z) * (1.0 if k.zone == 3 else -1.0) < 0.02: hi = maxf(hi, u.y)
			ok(absf(k.hinge.position.y - hi) < 0.55, "%s: bisagra a %.2f y la tapa llega a %.2f" % [id, k.hinge.position.y, hi])
			if not c.spec.is_electric():
				var m: Node3D = k.rig.get_child(0)
				ok(m.get_child_count() > 8, id + ": motor sin piezas")
				var e := AABB()
				for q: MeshInstance3D in m.get_children():
					if q.mesh == null: continue
					var b := m.transform * q.transform * q.mesh.get_aabb()
					e = b if e.size == Vector3.ZERO else e.merge(b)
				ok(e.position.y > -0.02 and e.position.z > float(k.pan.bz[0]) - 0.05 and e.end.z < float(k.pan.bz[1]) + 0.25, "%s: motor fuera del coche %s" % [id, e])
			HoodKit.lift(c, false, true)
			k.drop()
			await get_tree().process_frame
			var after := mats(c)
			ok(after == before, id + ": al cerrar no queda como estaba")
			ok(HoodKit.of(c) == null, id + ": sigue puesto")
		c.free()
		if i % 12 == 0: await get_tree().process_frame
	print("Se abren %d. No: %s" % [n, why.keys().map(func(w: String) -> String: return "%s (%d)" % [w, why[w].size()])])
	print("Lo que más tarda: %.0f ms" % worst)
	print("CAPOS %s: %s" % [o.parte, "CORRECTO" if bad == 0 else "%d FALLOS" % bad])
	get_tree().quit(bad)


func mats(c: Car) -> Array:
	var r := []
	for m: MeshInstance3D in c.visual.find_children("*", "MeshInstance3D", true, false):
		if m.is_queued_for_deletion() or m.mesh == null: continue
		for i in m.mesh.get_surface_count(): r.append(m.get_surface_override_material(i))
	return r


func shoot(o: Dictionary) -> void:
	var we := WorldEnvironment.new()
	var en := Environment.new()
	en.background_mode = Environment.BG_SKY
	en.sky = Sky.new()
	en.sky.sky_material = ProceduralSkyMaterial.new()
	en.ambient_light_energy = 1.0
	en.tonemap_mode = Environment.TONE_MAPPER_AGX
	we.environment = en
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 150, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var f := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	pm.material = StandardMaterial3D.new()
	(pm.material as StandardMaterial3D).albedo_color = Color(0.22, 0.22, 0.23)
	f.mesh = pm
	add_child(f)
	var cam := Camera3D.new()
	cam.fov = 42
	add_child(cam)
	cam.make_current()
	for id: String in String(o.foto).split(","):
		var why := HoodKit.cannot(id, Look.of({}))
		var sp := VehicleSpec.peek(id)
		var l := {"paint": 0, "pattern": 2, "c2": 1, "c3": 0} if sp.takes_kit() else {"paint": 0}
		var c := Car.still(id, Look.of(l))
		add_child(c)
		c.position.y = c.spec.wheel_radius - c.wheels[0].anchor.y - c.wheels[0].compression
		c.pose_still()
		var k := HoodKit.lift(c, true, true)
		if k == null: print(id, ": ", why)
		var z := -1.0 if k == null or k.zone == 3 else 1.0
		cam.position = Vector3(1.5, 1.95, z * 3.7)
		cam.look_at(Vector3(0, 0.75, z * 1.35))
		for i in 6: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [o.prefijo, id])
		c.free()
	get_tree().quit()
