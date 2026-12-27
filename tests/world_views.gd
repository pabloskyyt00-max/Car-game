extends Node3D
## Postales del mundo abierto: hora=17 calidad=2 clima=0 vistas=x,z,alto,rumbo,inclinación;… salida=carpeta
func _ready() -> void:
	var o := {"hora": "17", "calidad": "3", "clima": "0", "vistas": "0,900,3,0,0", "salida": "user://", "pre": "m"}
	for a in OS.get_cmdline_user_args():
		if "=" in a: o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	Settings.set_quality(int(o.calidad))
	Settings.apply_viewport(get_viewport())
	var atmo := Atmosphere.new()
	add_child(atmo)
	atmo.setup(int(o.clima), float(o.hora))
	var w := OpenWorld.new()
	add_child(w)
	var cam := Camera3D.new()
	cam.near = 0.1
	cam.far = 12000.0
	cam.fov = 62.0
	add_child(cam)
	cam.make_current()
	var first := true
	var i := 0
	for v in String(o.vistas).split(";"):
		var q := v.split_floats(",")
		var p := Vector3(q[0], 0, q[1])
		var t0 := Time.get_ticks_msec()
		get_viewport().disable_3d = true
		if first: await w.load_world("aldamar", p)
		else: await w.fill(p)
		first = false
		get_viewport().disable_3d = false
		var h := w.net.locate(p, 200.0)
		var y: float = h[0].point(h[1]).y if not h.is_empty() else 40.0
		cam.global_position = Vector3(q[0], y + q[2], q[1])
		cam.rotation = Vector3(deg_to_rad(q[4]), deg_to_rad(-q[3]), 0)      # rumbo: 0 norte, 90 este
		w.set_night(atmo.night)
		w.clock = 3.0
		w.update_lamps(cam.global_position, -cam.global_basis.z)
		atmo.shelter = w.net.shelter(cam.global_position)
		atmo.follow(cam.global_position, Vector3.ZERO, false, y)
		for k in 5: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_%d.png" % [o.salida, o.pre, i])
		print("vista %d · %d ms · %d dibujos · %d k primitivas" % [i, Time.get_ticks_msec() - t0, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0)])
		i += 1
	get_tree().quit()
