extends Node3D
## Postales de un circuito para revisarlo: --  carpeta circuito hora clima calidad vista[,vista…]
## vista: fracción de vuelta (0..1), "aire" o "salida"
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	Settings.data.gfx = Settings.PRESETS["pc"][int(a[4])].duplicate()
	Settings.lite = int(a[4]) == 0
	Settings.apply_viewport(get_viewport())
	var t0 := Time.get_ticks_msec()
	var tr := Track.new()
	add_child(tr)
	await tr.load_track(a[1])
	print("%s cargado en %d ms" % [a[1], Time.get_ticks_msec() - t0])
	var at := Atmosphere.new()
	add_child(at)
	at.setup(int(a[3]), float(a[2]))
	tr.set_night(at.night)
	Settings.data.racing_line = false
	var cam := Camera3D.new()
	cam.far = 9000.0
	cam.fov = 62.0
	add_child(cam)
	cam.current = true
	var d := tr.data
	for v: String in a[5].split(","):
		var s := 0.0
		if v == "aire":
			var c := Vector3.ZERO
			var r := 0.0
			for i in d.n: c += Vector3(d.x[i], d.y[i], d.z[i]) / d.n
			for i in d.n: r = maxf(r, Vector2(d.x[i] - c.x, d.z[i] - c.z).length())
			cam.global_position = c + Vector3(0.25, 0.75, 0.95) * r * 1.35
			cam.look_at(c)
		else:
			s = d.start_s - 30.0 if v == "salida" else float(v) * d.length
			var f := d.frame(s, d.sample(d.line, s) if v != "salida" else 2.0, 1.7)
			cam.global_transform = f
			cam.look_at(d.point(s + 40.0, d.sample(d.line, s + 40.0)) + Vector3(0, 1.4, 0))
		for i in 3:
			tr.update_lamps(s)
			at.follow(cam.global_position, Vector3.ZERO, false, cam.global_position.y - 1.5)
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [a[0], a[1], v])
	print("dibujos ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " primitivas ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()
