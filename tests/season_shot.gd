extends Node
## Fotos de un mismo sitio en las cuatro estaciones, montando el mundo una sola vez.
## salida=carpeta pre=a pose=tramo,avance,carril,sentido | en=N   estaciones=0123 clima=0 hora=12 camara=2 calidad=1 coche=id
func _ready() -> void:
	var o := {"salida": "user://", "pre": "a", "en": "3", "pose": "", "estaciones": "0123", "clima": "0", "hora": "12", "camara": "2", "calidad": "1", "coche": "kessin_340c", "nieve": "", "alto": "0", "hud": "0"}
	for a in OS.get_cmdline_user_args(): if "=" in a: o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	SaveGame.set_block_signals(true)
	SaveGame.data = SaveGame._defaults()
	Settings.data.camera = int(o.camara)
	Settings.data.dynamic_res = false
	Settings.set_quality(int(o.calidad))
	RenderingServer.render_loop_enabled = false      # solo se dibuja lo que se guarda; hace falta --fixed-fps
	var g := Roam.new()
	add_child(g)
	var cfg := Roam.default_roam()
	cfg.merge({"vehicle": o.coche, "trial": true, "uid": 0, "start": int(o.en), "seed": 5, "traffic": 1.0, "weather": int(o.clima), "hour": float(o.hora), "hour_speed": 0.0, "season": 3}, true)
	await g.build(cfg)
	var n := 0
	for ps in String(o.pose).split(";"):
		if ps != "":
			var q: PackedFloat64Array = ps.split_floats(",")
			var e: RoadNet.Edge = g.net.edges[int(q[0])]
			await g.travel(Transform3D(Basis.looking_at(e.dir(q[1]) * q[3]), RoadNet.level(e, e.side(q[1], q[2] * q[3]))))
		g.ui.visible = o.hud == "1"
		for i in 40: await get_tree().process_frame
		for c in String(o.estaciones):
			var a := g.atmo
			var s := int(c)
			a.season = s
			a.snow = false
			a.setup(int(o.clima), float(o.hora), 0.0)
			if o.nieve != "" and s == Season.WINTER: a.road_snow = float(o.nieve)
			a._apply(0.0)
			RenderingServer.render_loop_enabled = true
			var cam := g.rig.cam
			var was := cam.global_transform
			for i in 4: await get_tree().process_frame
			if float(o.alto) > 0.0:
				g.rig.set_process(false)
				cam.global_position = was.origin + Vector3(0, float(o.alto), 0)
				cam.look_at(was.origin - was.basis.z * float(o.alto) * 2.5)
				for i in 3: await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s%d_%d.png" % [o.salida, o.pre, n, s])
			RenderingServer.render_loop_enabled = false
			g.rig.set_process(true)
		n += 1
	print("LISTO")
	get_tree().quit()
