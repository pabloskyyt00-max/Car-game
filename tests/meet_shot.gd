extends Node
## Fotos de una quedada: salida=/ruta/base sitio=0-4 tema=tuning calidad=2 hora=17 clima=0 ed=77 vistas=aire,centro,dj,puesto,arco,coche3
func _ready() -> void:
	var o := {"salida": "/tmp/q", "sitio": "0", "tema": "tuning", "calidad": "2", "hora": "17", "clima": "0", "ed": "77", "vistas": "aire,centro,dj,puesto,arco"}
	for a in OS.get_cmdline_user_args(): if "=" in a: o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	SaveGame.set_block_signals(true)
	SaveGame.data = SaveGame._defaults()
	Settings.data.dynamic_res = false
	Settings.set_quality(int(o.calidad))
	RenderingServer.render_loop_enabled = false
	var g := Roam.new()
	add_child(g)
	var cfg := Roam.default_roam()
	cfg.merge({"vehicle": "hoshiro_ronin", "trial": true, "uid": 0, "start": 0, "seed": 7, "traffic": 0.5, "weather": int(o.clima), "hour": float(o.hora), "hour_speed": 0.0}, true)
	await g.build(cfg)
	var k := int(o.sitio)
	var q := {"ed": int(o.ed), "place": k, "theme": o.tema, "seed": hash([int(o.ed), k]), "key": "x"}
	g.meets.ed = Meets.edition(g.meets.clock())
	g.meets.open = [q]
	var t0 := Time.get_ticks_msec()
	await g.travel(Meet.spot(Meets.PLACES[k].bay, Meets.PLACES[k].y))
	print("viaje y montaje: %d ms" % (Time.get_ticks_msec() - t0))
	var m: Meet = g.meets.live.x
	for i in 60: await get_tree().physics_frame
	print("coches %d, gente %d (tag 2)" % [m.cars.filter(func(c: Variant) -> bool: return c != null).size(), g.people.folk.filter(func(w: People.Person) -> bool: return w.tag == 2 and w.grounded).size()])
	g.ui.visible = false
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 55
	cam.far = 3000
	var h := m.hub
	for v in String(o.vistas).split(","):
		var a := Transform3D()
		match v:
			"aire": a = Transform3D(Basis(), h.origin + Vector3(-34, 30, 34)).looking_at(h.origin)
			"dentro": a = Transform3D(Basis(), h * Vector3(-3.0, 1.7, 6.0)).looking_at(h * Vector3(4, 0.8, -12))
			"centro": a = Transform3D(Basis(), h.origin + (Meet.spot(m.place.dj, h.origin.y).origin - h.origin) * 0.15 + Vector3(0, 1.75, 0)).looking_at(Meet.spot(m.place.dj, h.origin.y).origin + Vector3(0, 1.2, 0))
			_:
				var at := Meet.spot(m.place[{"dj": "dj", "puesto": "truck", "arco": "arch"}[v]], h.origin.y) if not v.begins_with("coche") else (m.cars[int(v.trim_prefix("coche"))] as Car).global_transform
				a = Transform3D(Basis(), at * {"dj": Vector3(2.6, 2.0, -7.5), "puesto": Vector3(-3.2, 1.8, -6.0), "arco": Vector3(3.0, 2.4, 15.0)}.get(v, Vector3(-3.0, 1.3, -4.6))).looking_at(at * Vector3(0, {"arco": 2.4}.get(v, 0.9), 0))
		cam.global_transform = a
		cam.current = true
		RenderingServer.render_loop_enabled = true
		for i in (10 if int(o.calidad) > 0 else 3): await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [o.salida, v])
		RenderingServer.render_loop_enabled = false
	get_tree().quit()
