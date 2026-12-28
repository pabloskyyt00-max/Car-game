extends Node
## Fotos de las repeticiones: salida=/ruta/base que=circuito|calle|tramo|mundo calidad=1 seg=30 tactil=0 tiempos=0.2,0.6
var m: Control


func _ready() -> void:
	var o := {"salida": "/tmp/r", "que": "circuito", "calidad": "1", "seg": "30", "tactil": "0", "tiempos": "0.3,0.7", "camaras": "", "hora": "17.5", "pista": "valdoria", "clima": "0"}
	for a in OS.get_cmdline_user_args(): if "=" in a: o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	Cloud.leave()
	Cloud.url = "http://127.0.0.1:9"
	SaveGame.set_block_signals(true)
	SaveGame.new_game()
	SaveGame.data.money = 900000
	Career.buy("kessin_340c", 5)
	Settings.data.dynamic_res = false
	Settings.data.cloud_asked = true
	Settings.data.edition_seen = true
	Settings.set_quality(int(o.calidad))
	RenderingServer.render_loop_enabled = false      # solo vale con --fixed-fps
	m = load("res://ui/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(m)
	for i in 4: await get_tree().process_frame
	if o.tactil == "1":
		Settings.data.touch_force = true
		m._scale_ui()
	if o.que == "lista":
		await _list(o)
		return
	var roam: bool = o.que in ["mundo", "calle"]
	var cfg: Dictionary = Roam.default_roam() if roam else Game.default_config()
	cfg.merge({"weather": int(o.clima), "hour": float(o.hora), "track": o.pista, "rivals": 7, "laps": 1, "seed": 6}, true)
	if o.que == "tramo":
		Career.buy("hoshiro_kanna", 5)
		cfg = Rally.loose_cfg(o.get("tramo", "cortijo"), int(o.clima), float(o.hora), Career.garage()[-1])
	if o.que == "mundo": cfg.police = 2
	await m.start(cfg)
	var g: Game = m.game
	if o.que == "calle":
		await (g as Roam).start_race(o.get("carrera", "ronda"), 0)
	if o.que == "mundo": (g as Roam).pilot = true
	else:
		while g.session.state != RaceSession.State.RUNNING: await get_tree().process_frame
		g.session._give_ai(g.player, 0.97, 0.5, 1.0, 3)
	for i in int(float(o.seg) * 60.0): await get_tree().process_frame
	m.pause()
	m.replays.show("todo")
	for i in 3: await get_tree().process_frame
	var r := g.replay
	print("grabado %.0f s, %d coches" % [r.tape.length(), r.tape.actors.size()])
	var cams := range(1, ReplayCam.NAMES.size()) if o.camaras == "" else Array(o.camaras.split(",")).map(func(x: String) -> int: return int(x))
	for t in String(o.tiempos).split(","):
		for c in cams:
			r.set_speed(1.0)
			r.seek(lerpf(r.a, r.b, float(t)) - 1.0)
			r.play(true)
			r.cam.set_mode(c)
			for i in 60: await get_tree().process_frame
			m.replays._wake()
			m.replays._bar.visible = c == cams[0]
			await _shot("%s_%s_%d" % [o.salida, t, c])
	get_tree().quit()


func _list(o: Dictionary) -> void:
	for q in ReplayStore.list(): ReplayStore.erase(q[0])
	m.stack = [m.page_home]
	m._rebuild()
	await _shot(o.salida + "_portada")
	m.go(m.replays.page_list)
	await _shot(o.salida + "_vacia")
	var t := Tape.new()
	t.chunks = [{"t": 0.0, "ids": PackedInt32Array(), "d": PackedByteArray(), "x": PackedByteArray(), "xi": PackedInt32Array(), "sky": []}]
	for h in [["Circuito de Valdoria", "Kessin 340 C", 2, 8], ["Ronda de Aldamar", "Kessin 340 C", 1, 6], ["Comarca de Aldamar", "Hoshiro Kanna", 0, 0]]: ReplayStore.save(t, {"title": h[0], "car": h[1], "pos": h[2], "of": h[3]})
	m.replays._ask = ReplayStore.list()[1][0]
	m._rebuild()
	await _shot(o.salida + "_lista")
	for q in ReplayStore.list(): ReplayStore.erase(q[0])
	get_tree().quit()


func _shot(p: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(p + ".png")
	RenderingServer.render_loop_enabled = false
