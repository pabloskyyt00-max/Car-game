extends Node
## Fotos de un tramo. -- tramo=<id> vistas=s1,s2,… modo=coche|alto|lado hora=13 clima=0 salida=/ruta edicion=
func _ready() -> void:
	var arg := {}
	for a in OS.get_cmdline_user_args():
		var q := a.split("=")
		arg[q[0]] = q[1] if q.size() > 1 else ""
	Settings.data.cloud_asked = true
	RenderingServer.render_loop_enabled = false      # solo se dibuja lo que se guarda; exige --fixed-fps 60
	if arg.has("edicion"): Settings.set_quality(int(arg.edicion))
	var t0 := Time.get_ticks_msec()
	var st := Stage.new()
	get_tree().root.add_child.call_deferred(st)
	await get_tree().process_frame
	await st.load_track(arg.tramo)
	print("carga %d ms" % (Time.get_ticks_msec() - t0))
	var at := Atmosphere.new()
	get_tree().root.add_child(at)
	at.setup(int(arg.get("clima", "0")), float(arg.get("hora", "13")))
	st.set_night(at.night)
	var cam := Camera3D.new()
	cam.fov = 68
	cam.far = 9000
	get_tree().root.add_child(cam)
	cam.current = true
	var d := st.sd
	var k := 0
	for s in String(arg.get("vistas", "62,500,1500,3000")).split(","):
		var v := float(s)
		var p := d.point(v, 0.0)
		var f := d.forward(v)
		match arg.get("modo", "coche"):
			"alto":
				cam.position = p - f * 40.0 + Vector3(0, 38, 0)
				cam.look_at(p + f * 40.0)
			"lado":
				cam.position = p + d.right(v) * 9.0 + Vector3(0, 3.5, 0)
				cam.look_at(p + f * 14.0)
			_:
				cam.position = p - f * 5.5 + Vector3(0, 1.7, 0)
				cam.look_at(p + f * 14.0 + Vector3(0, 0.9, 0))
		for i in 6: await get_tree().process_frame
		at.follow(cam.global_position, Vector3.ZERO, false, p.y)
		for i in 4: await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
		for i in 3: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [arg.salida, k])
		RenderingServer.render_loop_enabled = false
		print("foto %d a los %d ms" % [k, Time.get_ticks_msec() - t0])
		k += 1
	get_tree().quit()
