extends Node
## La misma escena en una edición: salida=archivo calidad=0..2 pista=valdoria hora=17 clima=0 vueltas de cámara: ang=35 dist=6.5 alto=1.2 [mundo=1] [s=avance]
func _ready() -> void:
	var o := {"salida": "user://a.png", "calidad": "2", "pista": "valdoria", "hora": "17.3", "clima": "0", "ang": "35", "dist": "6.5", "alto": "1.2", "s": "-1", "coche": "tarvos_seren_gt", "fov": "42", "rivales": "3", "quita": "", "fot": "40", "msaa": "0"}
	for a in OS.get_cmdline_user_args(): if "=" in a: o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	SaveGame.data = SaveGame._defaults()
	Settings.set_quality(int(o.calidad))
	Settings.data.dynamic_res = false
	Settings.data.racing_line = false
	Settings.data.camera = CameraRig.CHASE      # desde fuera: con la cámara de dentro el piloto de la moto no lleva cuerpo ni casco
	Settings.data.gfx.msaa = int(o.msaa)      # sin tarjeta gráfica el MSAA tarda muchísimo
	for k in String(o.quita).split(",", false): Settings.data.gfx[k] = false
	var g := Game.new()
	add_child(g)
	var cfg := Game.default_config()
	cfg.merge({"mode": RaceSession.Mode.RACE, "track": o.pista, "vehicle": o.coche, "trial": true, "uid": 0, "rivals": int(o.rivales), "weather": int(o.clima), "hour": float(o.hora), "seed": 5, "grid": 0}, true)
	var t1 := Time.get_ticks_msec()
	g.loading.connect(func(a: String, _f: float) -> void: print("%5d ms %s" % [Time.get_ticks_msec() - t1, a]))
	get_viewport().disable_3d = true
	await g.build(cfg)
	g.ui.visible = false
	var c := g.player
	if float(o.s) >= 0.0: c.place(g.track.data.frame(float(o.s), g.track.data.sample(g.track.data.line, float(o.s)), 0.02), 0.0)
	for i in 20: await get_tree().physics_frame
	g.rig.set_process(false)
	var ang := deg_to_rad(float(o.ang))
	g.rig.cam.fov = float(o.fov)
	g.rig.cam.global_position = c.global_transform * (Vector3(sin(ang), 0, -cos(ang)) * float(o.dist) + Vector3(0, float(o.alto), 0))
	g.rig.cam.look_at(c.global_position + Vector3(0, 0.6, 0))
	g.atmo.env.sky.process_mode = Sky.PROCESS_MODE_QUALITY      # la claridad del cielo, completa desde el primer fotograma
	RenderingServer.environment_set_sdfgi_frames_to_converge(RenderingServer.ENV_SDFGI_CONVERGE_IN_5_FRAMES)      # solo en la foto: que la luz global acabe pronto
	RenderingServer.environment_set_sdfgi_frames_to_update_light(RenderingServer.ENV_SDFGI_UPDATE_LIGHT_IN_1_FRAME)
	get_viewport().disable_3d = false
	var t := Time.get_ticks_msec()
	for i in int(o.fot):
		await get_tree().process_frame
		if i < 3: print("fotograma %d a los %d ms" % [i, Time.get_ticks_msec() - t])
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(o.salida)
	print("captura %s · %d dibujos · %d ms por fotograma · sonda %s" % [o.salida.get_file(), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), (Time.get_ticks_msec() - t) / int(o.fot), g.mirror])
	get_tree().quit()
