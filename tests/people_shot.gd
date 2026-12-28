extends Node
## Retratos de los peatones: salida=png calidad=2 hora=17 clima=0 que=calle|corro|paraguas|susto|paseo lejos=5 en=x,z
func _ready() -> void:
	var o := {"salida": "/tmp/p.png", "calidad": "2", "hora": "17", "clima": "0", "que": "calle", "lejos": "5", "en": "0,1010", "n": "0"}
	for a in OS.get_cmdline_user_args(): if "=" in a: o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	SaveGame.set_block_signals(true)
	SaveGame.data = SaveGame._defaults()
	Settings.data.dynamic_res = false
	Settings.set_quality(int(o.calidad))
	RenderingServer.render_loop_enabled = false
	var g := Roam.new()
	add_child(g)
	var cfg := Roam.default_roam()
	cfg.merge({"vehicle": "kessin_340c", "trial": true, "uid": 0, "start": 0, "seed": 7, "traffic": 1.0, "weather": int(o.clima), "hour": float(o.hora), "hour_speed": 0.0}, true)
	await g.build(cfg)
	var at := String(o.en).split_floats(",")
	await g.travel(Transform3D(Basis.looking_at(Vector3.RIGHT), Vector3(at[0], g.people.ground_y(at[1]) + 0.4, at[1])))
	g.ui.visible = false
	for i in 120: await get_tree().physics_frame
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 45
	var k := 0
	for que in String(o.que).split(","):
		k += 1
		var l := g.people.folk.filter(func(w: People.Person) -> bool:
			match que:
				"cerca": return w.pos.distance_to(g.player.global_position) < 40.0
				"corro": return w.state == People.STAND and w.pose == 0
				"movil": return w.pose == 2
				"paraguas": return w.pose == 1
				"mujer": return w.kind == 1
				"mochila": return w.kind == 3 and w.state == People.WALK
			return w.state == People.WALK)
		l.sort_custom(func(a: People.Person, b: People.Person) -> bool: return a.pos.distance_to(g.player.global_position) < b.pos.distance_to(g.player.global_position))
		if l.is_empty():
			print("nadie así: ", que)
			continue
		var best: People.Person = l[mini(int(o.n), l.size() - 1)]
		if que == "susto":
			g.player.global_position = best.pos + Vector3(-9, 0.4, 0.5)
			g.player.linear_velocity = Vector3(16, 0, 0)
			for i in 16: await get_tree().physics_frame
		else: for i in 8: await get_tree().physics_frame
		g.people.set_process(false)
		var f := Vector3(-sin(best.yaw), 0, -cos(best.yaw))
		var far := float(o.lejos)
		cam.global_position = best.pos + f.rotated(Vector3.UP, 0.6) * far + Vector3(0, 1.0 + far * 0.12, 0)
		cam.look_at(best.pos + Vector3(0, 0.95 if far > 2.0 else 1.5, 0))
		cam.current = true
		RenderingServer.render_loop_enabled = true
		for i in 4: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(String(o.salida).replace(".png", "_%d.png" % k))
		RenderingServer.render_loop_enabled = false
		g.people.set_process(true)
	get_tree().quit()
