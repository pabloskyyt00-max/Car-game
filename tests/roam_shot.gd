extends Node
## Capturas del modo libre con HUD: salida=carpeta pre=a en=2 hora=17 clima=0 calidad=2 camara=2 seg=4 vel=20 destino=x,z lite=0
func _ready() -> void:
	var o := {"salida": "user://", "pre": "a", "en": "0", "hora": "17", "clima": "0", "calidad": "2", "camara": "2", "seg": "3", "vel": "0", "destino": "", "coche": "tarvos_seren_gt", "trafico": "1.0", "pose": "", "arg": ""}
	for a in OS.get_cmdline_user_args(): if "=" in a: o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	SaveGame.data = SaveGame._defaults()
	Settings.data.camera = int(o.camara)
	Settings.data.dynamic_res = false
	Settings.set_quality(int(o.calidad))
	var g := Roam.new()
	add_child(g)
	var cfg := Roam.default_roam()
	cfg.merge({"vehicle": o.coche, "trial": true, "uid": 0, "start": int(o.en), "seed": 5, "traffic": float(o.trafico), "weather": int(o.clima), "hour": float(o.hora), "hour_speed": 0.0}, true)
	get_viewport().disable_3d = true
	await g.build(cfg)
	if o.pose != "":      # tramo,avance,carril,sentido
		var q: PackedFloat64Array = String(o.pose).split_floats(",")
		var e: RoadNet.Edge = g.net.edges[int(q[0])]
		await g.travel(Transform3D(Basis.looking_at(e.dir(q[1]) * q[3]), RoadNet.level(e, e.side(q[1], q[2] * q[3]))))
	g.player.place(g.player.global_transform, float(o.vel))
	if o.destino != "": g.set_dest(Vector3(String(o.destino).split_floats(",")[0], 30, String(o.destino).split_floats(",")[1]))
	g.set_physics_process(false)
	for i in int(float(o.seg) * 30.0):
		g.player.input.throttle = 0.25 if float(o.vel) > 0.0 else 0.0
		g.world.update_lamps(g.player.global_position, -g.rig.cam.global_basis.z)      # lo haría la partida, que aquí está parada
		await get_tree().process_frame
	get_viewport().disable_3d = false
	for i in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [o.salida, o.pre])
	print("captura %s · %d dibujos · %d k primitivas · %d coches" % [o.pre, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0), g.traffic.cars.size()])
	if String(o.arg).begins_with("lod"):      # tu coche con las versiones simplificadas que trae su modelo
		for b: float in [1.0, 0.02]:
			for n: GeometryInstance3D in g.player.find_children("*", "GeometryInstance3D", true, false): n.lod_bias = b
			g.ui.visible = false
			for i in 4: await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_lod%d.png" % [o.salida, o.pre, int(b * 100.0)])
			print("lod %.2f · %d k" % [b, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0)])
	if o.arg == "gente":
		for l in [g.people._mm, g.people._fine]: for m: MultiMesh in l: print("gente: %d a la vista de %d · %d triángulos" % [m.visible_instance_count, m.instance_count, m.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 3])
	if o.arg == "piezas":      # lo que pesa cada familia de piezas, de mayor a menor
		var by := {}
		for n: GeometryInstance3D in g.find_children("*", "GeometryInstance3D", true, false):
			if not n.is_visible_in_tree(): continue
			var p: Node = n
			while p.get_parent() != g and p.get_script() == null: p = p.get_parent()
			by.get_or_add("%s/%s/%s" % [p.get_script().resource_path.get_file() if p.get_script() else p.name, String(n.get_parent().name).rstrip("0123456789@").left(20), String(n.name).rstrip("0123456789").trim_prefix("@").left(18)], []).append(n)
		var l := []
		g.ui.visible = false
		for k in by:
			var r := []
			for v in 2:
				for n in by[k]: if is_instance_valid(n): n.visible = v == 1
				for i in 2: await get_tree().process_frame
				r.append([Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0])
			l.append([r[1][1] - r[0][1], r[1][0] - r[0][0], k, by[k].size()])
		l.sort()
		l.reverse()
		for q in l.slice(0, 26): print("  %6.1f k · %3d dibujos · %-60s (%d)" % [q[0], q[1], q[2], q[3]])
	if o.arg == "desglose":      # cuánto cuesta cada cosa
		var f := func(n: String) -> void:
			for i in 3: await get_tree().process_frame
			print("  %-22s %4d dibujos · %d k" % [n, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0)])
		await f.call("todo")
		g.ui.visible = false
		await f.call("sin HUD")
		g.traffic.visible = false
		await f.call("sin tráfico")
		g.player.visible = false
		await f.call("sin tu coche")
		for b in g.world._bld: b.visible = false
		await f.call("sin edificios")
		for c in g.world.chunks.values(): for q in c.inst: q[1].visible = false
		await f.call("sin árboles ni farolas")
		g.atmo.sun.shadow_enabled = false
		await f.call("sin sombras")
	get_tree().quit()
