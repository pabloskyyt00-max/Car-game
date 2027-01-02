extends Node
## Capturas de partida de verdad para la ficha de la tienda: salida=ruta.png que=carrera|ciudad|moto|tramo|noche|quedada|concesionario|garaje hora= clima= seg= pista= coche= tactil=1
var m: Control


func _ready() -> void:
	var o := {"salida": "/tmp/s.png", "que": "carrera", "hora": "17.5", "clima": "0", "seg": "18", "pista": "valdoria", "coche": "tarvos_vento", "tactil": "0", "lod": "0.8", "calidad": "1", "camara": "2", "pintura": "0", "pose": "40,60,1,1", "sitio": "0", "dib": "3", "msaa": "1", "vel": "0"}
	for a in OS.get_cmdline_user_args(): if "=" in a: o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	Cloud.leave()
	Cloud.url = "http://127.0.0.1:9"
	SaveGame.set_block_signals(true)
	SaveGame.new_game()
	SaveGame.data.money = 90000000
	SaveGame.data.licences = ["D", "C", "B", "A", "S", "R"]
	for id: String in ["solenne_pico", "hoshiro_kanna", o.coche]: Career.buy(id, int(o.pintura))
	SaveGame.data.money = 184500
	Settings.data.cloud_asked = true
	Settings.data.edition_seen = true
	Settings.set_quality(int(o.calidad))
	Settings.data.dynamic_res = false
	Settings.data.racing_line = false
	Settings.data.camera = int(o.camara)
	Settings.data.gfx.merge({"scale": 1.0, "taa": false, "msaa": int(o.msaa), "foliage": 1.0, "crowd": 1.0, "particles": 1.0, "lod": float(o.lod), "draw_dist": 3000.0}, true)
	RenderingServer.render_loop_enabled = false      # solo vale con --fixed-fps
	m = load("res://ui/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(m)
	for i in 4: await get_tree().process_frame
	if o.tactil == "1":
		Settings.data.touch_force = true
		m._scale_ui()
	match o.que:
		"concesionario": m.go(m.dealer.page_dealer)
		"garaje": m.go(m.garage.page_garage)
		"personalizar": m.go(m.custom.page.bind(int(Career.garage()[-1].uid)))
		_:
			var roam: bool = o.que in ["ciudad", "quedada", "limite"]
			var cfg: Dictionary = Roam.default_roam() if roam else Game.default_config()
			cfg.merge({"weather": int(o.clima), "hour": float(o.hora), "hour_speed": 0.0, "track": o.pista, "rivals": 9, "laps": 2, "seed": 6, "traffic": 1.0}, true)
			if o.que == "tramo": cfg = Rally.loose_cfg(o.pista, int(o.clima), float(o.hora), Career.garage()[-1])
			print("empieza a los %d ms" % Time.get_ticks_msec())
			await m.start(cfg)
			print("montado a los %d ms" % Time.get_ticks_msec())
			var g: Game = m.game
			if roam:
				var w := g as Roam
				if o.que == "limite":      # la hora punta; con maqueta=1 se inventan los puntos, solo para mirar el marcador (no vale para la tienda)
					var at: int = w.net.meta.routes.size() + int(o.sitio)
					await w.travel(w.goals.start_pose(at))
					w.goals.start_route(at)
					while w.goals.route.state == 1: await get_tree().process_frame
					var l: LimitRun = w.goals.route.limit
					w.pilot = true
					for i in int(float(o.seg) * 60.0):
						if o.has("maqueta") and i % 120 == 0: l.score(0.9, w.player.speed * 3.6)
						await get_tree().process_frame
					o.seg = "0.3"
				elif o.que == "quedada":
					var k := int(o.sitio)
					w.meets.ed = Meets.edition(w.meets.clock())
					w.meets.open = [{"ed": 77, "place": k, "theme": "tuning", "seed": hash([77, k]), "key": "x"}]
					await w.travel(Meet.spot(Meets.PLACES[k].bay, Meets.PLACES[k].y))
				else:
					var q := String(o.pose).split_floats(",")      # tramo, avance, carril, sentido
					var e: RoadNet.Edge = w.net.edges[int(q[0])]
					await w.travel(Transform3D(Basis.looking_at(e.dir(q[1]) * q[3]), RoadNet.level(e, e.side(q[1], q[2] * q[3]))))
					w.pilot = true
			else:
				while g.session.state != RaceSession.State.RUNNING: await get_tree().process_frame
				g.session._give_ai(g.player, 0.97, 0.5, 1.0, 3)
	for i in int(float(o.seg) * 60.0): await get_tree().process_frame
	if o.has("cam"):      # foto limpia para la cabecera: cam=x,y,z,mira_y,ángulo desde el coche y sin marcador
		var c := String(o.cam).split_floats(",")
		var k := Camera3D.new()
		m.game.player.add_child(k)
		k.look_at_from_position(m.game.player.to_global(Vector3(c[0], c[1], c[2])), m.game.player.to_global(Vector3(c[5] if c.size() > 5 else 0.0, c[3], 0.0)))
		k.fov = c[4]
		k.far = 6000.0
		k.make_current()
		m.game.hud.visible = false
		m.game.set_process(false)      # si no, la partida vuelve a poner su cámara
	print("posado a los %d ms" % Time.get_ticks_msec())
	RenderingServer.render_loop_enabled = true
	for i in int(o.dib):
		await RenderingServer.frame_post_draw
		print("dibujo %d a los %d ms" % [i, Time.get_ticks_msec()])
	var img := get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(o.salida)
	print("captura %s %s" % [o.salida.get_file(), img.get_size()])
	get_tree().quit()
