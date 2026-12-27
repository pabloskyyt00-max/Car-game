extends Node
## Peatones sin dibujar: están todos en la acera, no pisan la calzada, se apartan y nunca les toca un coche.  [seg=30] [calidad=1] [hora=12] [clima=0]
var o := {"seg": "30", "calidad": "1", "hora": "12", "clima": "0", "coche": "kessin_340c"}
var bad := 0


func check(ok: bool, what: String) -> void:
	print(("  bien  " if ok else "  FALLO ") + what)
	if not ok: bad += 1


func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if "=" in a: o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	SaveGame.set_block_signals(true)
	SaveGame.data = SaveGame._defaults()
	Settings.set_quality(int(o.calidad))
	var g := Roam.new()
	add_child(g)
	var cfg := Roam.default_roam()
	cfg.merge({"vehicle": o.coche, "trial": true, "uid": 0, "start": 0, "seed": 7, "traffic": 0.0, "weather": int(o.clima), "hour": float(o.hora), "hour_speed": 0.0}, true)
	await g.build(cfg)
	var pe := g.people
	print("manzanas y paseos: %d · malla %s triángulos" % [pe.blocks.size(), pe._mm.map(func(m: MultiMesh) -> int: return m.mesh.get_faces().size() / 3)])
	check(pe.folk.size() >= mini(pe._want(), 10), "al empezar hay %d personas (se quieren %d)" % [pe.folk.size(), pe._want()])
	var off := 0
	var seen := 0
	var walked := 0.0
	var was := {}
	var close := 0
	for i in int(float(o.seg) * 2.0):
		for k in 60: await get_tree().physics_frame
		for w in pe.folk:
			if not g.world.solid_at(w.pos): continue
			seen += 1
			var q := PhysicsRayQueryParameters3D.create(w.pos + Vector3(0, 1.5, 0), w.pos - Vector3(0, 1.5, 0), 1)
			var h := g.get_world_3d().direct_space_state.intersect_ray(q)
			var on := not h.is_empty() and int(h.collider.get_meta("surface")) == 5 and absf(h.position.y - w.pos.y) < 0.09
			if not on:
				off += 1
				if off < 6: print("     fuera de la acera: ", w.pos, " ", h.get("position"), " ", h.collider.get_meta("surface") if h else null)
			var id := w.get_instance_id()
			if was.has(id) and w.state == People.WALK: walked += w.pos.distance_to(was[id])
			was[id] = w.pos
			for z in pe.folk: if z != w and z.pos.distance_to(w.pos) < 0.28: close += 1
	check(off == 0 and seen > pe.folk.size() * float(o.seg), "%d comprobaciones, %d fuera de la acera" % [seen, off])
	check(walked > pe.folk.size() * float(o.seg) * 0.4, "han andado %.0f m entre todos" % walked)
	print("  nota  %d solapes de %d" % [close / 2, seen])
	# un coche a toda velocidad por la acera, a lo largo de varias manzanas
	var scared := 0
	var met := 0
	for lap in 10:
		var v := [6.0, 12.0, 20.0, 30.0, 45.0][lap % 5] as float
		var lane := [1.0, 1.9, 2.8][lap % 3] as float
		var z0 := 1010.0 + 8.0 + lane
		await g.travel(Transform3D(Basis.looking_at(Vector3.RIGHT), Vector3(-560, pe.ground_y(z0) + 0.4, z0)))
		pe.fill()
		var t := 0.0
		var x := -560.0
		while x < 560.0 and t < 40.0:
			await get_tree().physics_frame
			var dt := get_physics_process_delta_time()
			t += dt
			x += v * dt
			g.player.global_transform = Transform3D(Basis.looking_at(Vector3.RIGHT), Vector3(x, pe.ground_y(z0) + 0.35, z0))
			g.player.linear_velocity = Vector3(v, 0, 0)
			g.player.angular_velocity = Vector3.ZERO
			for w in pe.folk:
				if w.pos.distance_to(g.player.global_position) < 6.0: met += 1
				if w.fright > 1.5: scared += 1
		print("     a %.0f km/h por la acera: %d contactos" % [v * 3.6, pe.hits])
	check(pe.hits == 0 and scared > 0 and met > 0, "nadie atropellado (%d contactos, %d sustos, %d cruces)" % [pe.hits, scared, met])
	print("RESULTADO ", "TODO CORRECTO" if bad == 0 else "%d FALLOS" % bad)
	get_tree().quit(1 if bad else 0)
