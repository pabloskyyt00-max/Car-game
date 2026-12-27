extends Node
## Fotos de los encargos: salida=/ruta/base vistas=espera,sube,lleva,captura,tablon,ficha,recibo hora=17 clima=0 calidad=1 tactil=0
var g: Roam
var m: Control
var o := {"salida": "/tmp/j", "vistas": "espera", "hora": "17", "clima": "0", "calidad": "1", "coche": "hoshiro_kanna", "tactil": "0"}


func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if "=" in a: o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	Cloud.leave()
	Cloud.url = "http://127.0.0.1:9"
	SaveGame.set_block_signals(true)
	SaveGame.new_game()
	SaveGame.data.money = 900000
	Career.buy(o.coche, 5)
	SaveGame.data.money = 48250
	Settings.data.dynamic_res = false
	Settings.data.free_police = 0
	Settings.data.camera = 1
	Settings.set_quality(int(o.calidad))
	RenderingServer.render_loop_enabled = false      # solo vale con --fixed-fps
	m = load("res://ui/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(m)
	for i in 4: await get_tree().process_frame
	if o.tactil == "1":
		Settings.data.touch_force = true
		m._scale_ui()
	var cfg := Roam.default_roam()
	cfg.merge({"start": 0, "seed": 7, "traffic": 1.0, "weather": int(o.clima), "hour": float(o.hora), "hour_speed": 0.0, "police": 0}, true)
	m.start(cfg)
	while m.game == null or not m.game.ready_to_run or m._loading: await get_tree().process_frame
	g = m.game
	Jobs.state().rep = 20
	Jobs.state().done = 6
	for v in String(o.vistas).split(","):
		match v:
			"espera", "sube", "lleva":
				var q := _find("viaje" if v == "sube" else "carga")
				g.jobs.offers = [q]
				var e := g.net.edges[int(q.from.e)]
				await m.roam_travel(g.net.behind(e, float(q.from.s), float(q.from.way), 13.0 if v == "espera" else 1.0))
				if v != "espera": g.jobs.accept(q)
				g.player.input.handbrake = 1.0
				for i in {"espera": 150, "sube": 190, "lleva": 420}[v]: await get_tree().physics_frame
				if v == "sube" or v == "espera":
					var c := Camera3D.new()
					add_child(c)
					c.fov = 50
					var p := g.player.global_transform
					var k := Jobs.kerb(g.net, q.from)
					c.global_transform = Transform3D(Basis(), p * (Vector3(-3.6, 1.9, 5.6) if v == "espera" else Vector3(-4.2, 1.7, -4.6))).looking_at((k[0] as Vector3).lerp(p.origin, 0.4) + Vector3(0, 0.8, 0))
					c.current = true
					await _shot(v)
					c.queue_free()
					g.rig.cam.current = true
				else:
					var h := g.net.edges[int(q.to[0].e)]
					g.player.place(g.net.behind(h, float(q.to[0].s), float(q.to[0].way), 45.0), 12.0)
					await g.world.fill(q.to[0].pos)
					g.jobs.care = 87.0
					g.rig.follow_reset()
					for i in 40: await get_tree().physics_frame
					await _shot(v)
				g.jobs.fail("", true)
			"captura":
				var q := _find("captura")
				await m.roam_travel(g.net.behind(g.net.edges[int(q.from.e)], float(q.from.s), float(q.from.way), 40.0))
				g.jobs.accept(q)
				for i in 260: await get_tree().physics_frame
				if g.jobs.man:
					var x: Transform3D = g.jobs.man.car.global_transform
					g.player.place(x.translated_local(Vector3(0.6, 0.1, 9.0)), g.jobs.man.car.speed)
					g.rig.follow_reset()
				for i in 30: await get_tree().physics_frame
				await _shot(v)
				g.jobs.fail("", true)
			"tablon", "ficha":
				m.pause()
				m.go(m.jobs.page_board if v == "tablon" else m.jobs.page_job.bind(_find("carga")))
				for i in 8: await get_tree().process_frame
				await _shot(v)
				m.resume()
			"recibo":
				m.pause()
				m.stack.clear()
				m.go(m.jobs.page_done.bind({"ok": true, "job": _find("traslado"), "stars": 4, "pay": 2310, "tip": 640, "base": 2560, "t": 131.0, "limit": 158.0, "care": 88.0, "rank": 1, "why": ""}))
				for i in 8: await get_tree().process_frame
				await _shot(v)
				m.resume()
	get_tree().quit()


func _find(kind: String) -> Dictionary:
	for ed in range(1003, 1200): for q in Jobs.list(g.net, ed): if q.kind == kind and int(q.rank) <= 1 and g.net.edges[int(q.from.e)].type == RoadNet.AVENUE: return q
	return {}


func _shot(n: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in (8 if int(o.calidad) > 0 else 4): await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [o.salida, n])
	print("foto %s %d ms" % [n, Time.get_ticks_msec()])
	RenderingServer.render_loop_enabled = false
